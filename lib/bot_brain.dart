import 'dart:math';

import 'package:dartchess/dartchess.dart';

import '../analysis/chess_utils.dart';
import '../engine/stockfish_service.dart';
import 'bot_profile.dart';

/// Признаки хода-кандидата, которые нужны стилям.
class _Features {
  bool check = false;
  int captureValue = 0; // ценность взятой фигуры
  int movingValue = 0;
  int kingDistance = 7; // расстояние от клетки прибытия до вражеского короля
  bool pawnStormTowardKing = false;
  int sacrifice = 0; // сколько материала отдаём по главной линии (через 3 полухода)
  int trapScore = 0; // только для ловушечника
}

class BotBrain {
  BotBrain(this.profile, {Random? rng}) : _rng = rng ?? Random();

  final BotProfile profile;
  final Random _rng;
  final _engine = StockfishService.instance;

  /// Возвращает UCI-ход бота.
  Future<String> chooseMove(Position pos) async {
    final fen = pos.fen;
    final res = await _engine.analyse(fen, multiPv: profile.multiPv, movetimeMs: profile.movetimeMs);
    if (res.lines.isEmpty) return res.bestMove;

    final best = res.best.score;

    // 1) «Зевок»: новичок иногда берёт любой кандидат, даже плохой.
    if (profile.blunderChance > 0 && _rng.nextDouble() < profile.blunderChance) {
      return res.lines[_rng.nextInt(res.lines.length)].move;
    }

    // 2) Кандидаты в пределах допуска по оценке.
    final candidates = res.lines.where((l) => best - l.score <= profile.maxLossCp).toList();
    if (candidates.length == 1) return candidates.first.move;

    // 3) Стилевой бонус для каждого.
    final side = pos.turn;
    final material0 = materialBalance(fen, side);
    final enemyKing = kingSquare(fen, side.opposite);

    final scored = <(EngineLine, double)>[];
    for (final (i, line) in candidates.indexed) {
      final f = _features(fen, side, line, material0, enemyKing);
      if (profile.style == BotStyle.trapper && i < 3) {
        f.trapScore = await _trapScore(fen, line.move);
      }
      scored.add((line, line.score + _styleBonus(f, best)));
    }

    // 4) Выбор: softmax с температурой (0 — детерминированно лучший).
    return _softmaxPick(scored).move;
  }

  _Features _features(String fen, Side side, EngineLine line, int material0, String? enemyKing) {
    final f = _Features();
    final board = fenPieces(fen);
    final uci = line.move;
    final from = uci.substring(0, 2), to = uci.substring(2, 4);
    final mover = board[from]?.toLowerCase() ?? 'p';
    f.movingValue = pieceValue[mover]!;
    final target = board[to];
    if (target != null) {
      f.captureValue = pieceValue[target.toLowerCase()]!;
    } else if (mover == 'p' && from[0] != to[0]) {
      f.captureValue = 1; // взятие на проходе
    }

    final after = playLine(fen, [uci], 1);
    f.check = positionFromFen(after).isCheck;

    if (enemyKing != null) {
      f.kingDistance = chebyshev(to, enemyKing);
      f.pawnStormTowardKing = mover == 'p' && (fileOf(to) - fileOf(enemyKing)).abs() <= 1;
    }

    // Жертва = по лучшей линии через 3 полухода у нас меньше материала, а оценка в допуске.
    final after3 = playLine(fen, line.pv, 3);
    f.sacrifice = max(0, material0 - materialBalance(after3, side));
    return f;
  }

  double _styleBonus(_Features f, int bestScore) {
    switch (profile.style) {
      case BotStyle.aggressive:
        return (f.check ? 40 : 0) +
            f.captureValue * 8 +
            (7 - f.kingDistance) * 8 +
            (f.pawnStormTowardKing ? 20 : 0) +
            f.sacrifice * 25.0; // жертвы — в радость
      case BotStyle.solid:
        final ahead = bestScore > 80;
        final trade = f.captureValue > 0 && f.captureValue >= f.movingValue;
        return (ahead && trade ? 35 : 0) - // когда лучше — упрощаем
            f.sacrifice * 60.0 - // никаких авантюр
            (f.pawnStormTowardKing ? 15 : 0);
      case BotStyle.trapper:
        return f.trapScore.toDouble() + (f.check ? 10 : 0);
      case BotStyle.novice:
        // Новичок любит «хватать» и шаховать, плюс шум.
        return f.captureValue * 15 + (f.check ? 25 : 0) + _rng.nextDouble() * 40;
    }
  }

  /// Ловушка: после нашего хода у соперника есть «естественные» ответы (взятия/шахи),
  /// которые проигрывают много. Короткий поиск MultiPV=4 из позиции соперника.
  Future<int> _trapScore(String fen, String uci) async {
    final after = playLine(fen, [uci], 1);
    final r = await _engine.analyse(after, multiPv: 4, movetimeMs: 150);
    if (r.lines.length < 2) return 0;
    final bestReply = r.best.score;
    final board = fenPieces(after);
    var score = 0;
    for (final l in r.lines.skip(1)) {
      final drop = bestReply - l.score;
      if (drop < 150) continue;
      score += 20; // плохой ответ существует
      final natural = board.containsKey(l.move.substring(2, 4)) ||
          positionFromFen(playLine(after, [l.move], 1)).isCheck;
      if (natural) score += 50; // и он выглядит соблазнительно — это и есть ловушка
    }
    return score;
  }

  EngineLine _softmaxPick(List<(EngineLine, double)> scored) {
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    final t = profile.temperature;
    if (t <= 0) return scored.first.$1;
    final top = scored.first.$2;
    final w = scored.map((s) => exp((s.$2 - top) / t)).toList();
    var x = _rng.nextDouble() * w.reduce((a, b) => a + b);
    for (var i = 0; i < w.length; i++) {
      x -= w[i];
      if (x <= 0) return scored[i].$1;
    }
    return scored.first.$1;
  }
}
