import 'dart:math';

import 'package:dartchess/dartchess.dart';

import '../engine/stockfish_service.dart';
import 'chess_utils.dart';
import 'opening_book.dart';

enum MoveClass { good, inaccuracy, mistake, blunder }

enum GamePhase { opening, middlegame, endgame }

extension MoveClassUi on MoveClass {
  String get symbol => const ['', '?!', '?', '??'][index];
  String get ru => const ['Хороший ход', 'Неточность', 'Ошибка', 'Зевок'][index];
}

extension PhaseUi on GamePhase {
  String get ru => const ['Дебют', 'Миттельшпиль', 'Эндшпиль'][index];
}

class MoveReview {
  MoveReview({
    required this.ply,
    required this.fenBefore,
    required this.san,
    required this.uci,
    required this.mover,
    required this.evalBefore,
    required this.evalAfter,
    required this.bestUci,
    required this.bestSan,
    required this.cls,
    required this.phase,
    required this.explanation,
    required this.accuracy,
  });

  final int ply;
  final String fenBefore, san, uci, bestUci, bestSan;
  final Side mover;
  final int evalBefore, evalAfter; // в сантипешках с точки зрения БЕЛЫХ
  final MoveClass cls;
  final GamePhase phase;
  final String explanation;
  final double accuracy; // 0..100

  String get moveLabel => '${ply ~/ 2 + 1}${mover == Side.white ? '.' : '...'} $san${cls.symbol}';
}

class GameReview {
  GameReview(this.moves, this.opening, this.accuracyWhite, this.accuracyBlack, this.endgameNote);
  final List<MoveReview> moves;
  final OpeningInfo opening;
  final double accuracyWhite, accuracyBlack;
  final String? endgameNote;

  Iterable<MoveReview> get errors => moves.where((m) => m.cls != MoveClass.good);
}

/// Шанс на победу в диапазоне -1..1 (формула lichess).
double winChance(int cp) {
  final c = cp.clamp(-1000, 1000);
  return 2 / (1 + exp(-0.00368208 * c)) - 1;
}

class GameAnalyzer {
  GameAnalyzer({this.movetimeMs = 300});

  final int movetimeMs;
  bool _cancelled = false;
  final _engine = StockfishService.instance;

  void cancel() {
    _cancelled = true;
    _engine.stop();
  }

  Future<GameReview> analyse(GameRecord g, {void Function(double)? onProgress}) async {
    // 1) Оценка каждой позиции (с точки зрения белых) + лучший ход и его линия.
    final evals = <int>[];
    final results = <SearchResult>[];
    for (var i = 0; i < g.fens.length; i++) {
      if (_cancelled) throw StateError('cancelled');
      final pos = positionFromFen(g.fens[i]);
      int whiteEval;
      SearchResult r;
      if (pos.isCheckmate) {
        whiteEval = pos.turn == Side.white ? -10000 : 10000;
        r = SearchResult('(none)', []);
      } else if (pos.isStalemate || pos.isInsufficientMaterial) {
        whiteEval = 0;
        r = SearchResult('(none)', []);
      } else {
        r = await _engine.analyse(g.fens[i], movetimeMs: movetimeMs);
        final s = r.lines.isEmpty ? 0 : r.best.score;
        whiteEval = pos.turn == Side.white ? s : -s;
      }
      evals.add(whiteEval);
      results.add(r);
      onProgress?.call((i + 1) / g.fens.length);
    }

    // 2) Классификация по падению шанса на победу у сходившей стороны.
    final reviews = <MoveReview>[];
    final opening = detectOpening(g.sans);
    final acc = {Side.white: <double>[], Side.black: <double>[]};

    for (var i = 0; i < g.sans.length; i++) {
      final fen = g.fens[i];
      final mover = positionFromFen(fen).turn;
      final sign = mover == Side.white ? 1 : -1;
      final before = evals[i] * sign, after = evals[i + 1] * sign; // с точки зрения ходившего
      final drop = winChance(before) - winChance(after);
      final bestUci = results[i].bestMove;
      final bestSan = bestUci == '(none)' ? '' : sanOf(fen, bestUci);
      final playedBest = bestSan == g.sans[i]; // сравниваем SAN: рокировка в UCI пишется по-разному

      var cls = MoveClass.good;
      if (!playedBest) {
        if (drop >= 0.3) {
          cls = MoveClass.blunder;
        } else if (drop >= 0.2) {
          cls = MoveClass.mistake;
        } else if (drop >= 0.1) {
          cls = MoveClass.inaccuracy;
        }
      }

      // Точность хода (формула lichess на шкале 0..100%).
      final wpDrop = max(0.0, drop * 50);
      final a = (103.1668 * exp(-0.04354 * wpDrop) - 3.1669).clamp(0.0, 100.0);
      acc[mover]!.add(a);

      final phase = detectPhase(fen, i, opening.bookPlies);
      reviews.add(MoveReview(
        ply: i,
        fenBefore: fen,
        san: g.sans[i],
        uci: g.ucis[i],
        mover: mover,
        evalBefore: evals[i],
        evalAfter: evals[i + 1],
        bestUci: bestUci,
        bestSan: bestSan,
        cls: cls,
        phase: phase,
        accuracy: a,
        explanation: cls == MoveClass.good
            ? ''
            : _explain(g, i, mover, before, after, results[i], results[i + 1], bestSan, phase),
      ));
    }

    double avg(List<double> l) => l.isEmpty ? 0 : l.reduce((a, b) => a + b) / l.length;
    return GameReview(reviews, opening, avg(acc[Side.white]!), avg(acc[Side.black]!),
        endgameDescription(g.fens.last));
  }

  /// «Почему ход плохой» — набор правил от самых конкретных к общим.
  String _explain(GameRecord g, int i, Side mover, int before, int after, SearchResult bestRes,
      SearchResult replyRes, String bestSan, GamePhase phase) {
    final fen = g.fens[i], fenAfter = g.fens[i + 1];
    final parts = <String>[];

    // Мат
    if (replyRes.lines.isNotEmpty && replyRes.best.mate != null && replyRes.best.mate! > 0) {
      parts.add('Допускает мат в ${replyRes.best.mate} ход(а).');
    } else if (bestRes.lines.isNotEmpty && bestRes.best.mate != null && bestRes.best.mate! > 0) {
      parts.add('Пропущен мат в ${bestRes.best.mate}: $bestSan.');
    }

    // Потеря материала: играем лучший ответ соперника на 3 полухода и сравниваем материал.
    if (replyRes.lines.isNotEmpty) {
      final m0 = materialBalance(fen, mover);
      final mLine = materialBalance(playLine(fenAfter, replyRes.best.pv, 3), mover);
      final lost = m0 - mLine;
      if (lost >= 2) {
        final reply = replyRes.best.move;
        final victim = fenPieces(fenAfter)[reply.substring(2, 4)];
        final what = victim != null ? ' (${pieceNameRu[victim.toLowerCase()]})' : '';
        parts.add('Теряет материал: ~$lost пешк. по линии ${sanOf(fenAfter, reply)}$what.');
      }
    }

    // Упущенная тактика: лучший ход выигрывал материал.
    if (bestRes.lines.isNotEmpty && parts.isEmpty) {
      final gain = materialBalance(playLine(fen, bestRes.best.pv, 3), mover) - materialBalance(fen, mover);
      if (gain >= 2) parts.add('Упущена тактика: $bestSan выигрывал ~$gain пешк.');
    }

    // Безопасность короля.
    final ks = kingSquare(fen, mover);
    final from = g.ucis[i].substring(0, 2);
    final piece = fenPieces(fen)[from]?.toLowerCase();
    if (ks != null && phase != GamePhase.endgame) {
      if (piece == 'p' && (fileOf(from) - fileOf(ks)).abs() <= 1 && (fileOf(ks) <= 2 || fileOf(ks) >= 5)) {
        parts.add('Ослабляет пешечное укрытие короля.');
      } else if (piece == 'k' && !g.sans[i].startsWith('O-O')) {
        parts.add('Король уходит из безопасности в середине игры.');
      }
    }

    if (parts.isEmpty) {
      parts.add('Позиционная ошибка: оценка упала с ${_fmt(before)} до ${_fmt(after)}.');
    }
    if (bestSan.isNotEmpty) parts.add('Сильнее: $bestSan.');
    return parts.join(' ');
  }

  String _fmt(int cp) => cp.abs() >= 9000 ? (cp > 0 ? 'мат' : '-мат') : (cp / 100).toStringAsFixed(1);
}

/// Фаза по количеству фигур (как в lichess: N,B=1, R=2, Q=4; максимум 24).
GamePhase detectPhase(String fen, int ply, int bookPlies) {
  var phase = 0;
  var queens = 0;
  for (final p in fenPieces(fen).values) {
    switch (p.toLowerCase()) {
      case 'n' || 'b':
        phase += 1;
      case 'r':
        phase += 2;
      case 'q':
        phase += 4;
        queens++;
    }
  }
  if (phase <= 8 || (queens == 0 && phase <= 12)) return GamePhase.endgame;
  if (ply < max(bookPlies, 16) && phase >= 20) return GamePhase.opening;
  return GamePhase.middlegame;
}

/// Тип эндшпиля и ключевые правила.
String? endgameDescription(String fen) {
  final pcs = fenPieces(fen).values.map((p) => p.toLowerCase()).where((p) => p != 'k' && p != 'p').toSet();
  int count(String c) => fenPieces(fen).values.where((p) => p.toLowerCase() == c).length;
  final heavy = count('q') + count('r'), minor = count('n') + count('b');
  if (heavy + minor > 4) return null; // ещё не эндшпиль

  if (pcs.isEmpty) {
    return 'Пешечный эндшпиль. Правила: оппозиция (короли на одной линии через клетку — '
        'ходить невыгодно тому, чья очередь), правило квадрата для проходной, активный король решает.';
  }
  if (pcs.length == 1 && pcs.first == 'r') {
    return 'Ладейный эндшпиль. Ладья — позади проходной; активная ладья важнее пешки; '
        'знать позиции Филидора (защита) и Лусены (выигрыш).';
  }
  if (pcs.length == 1 && pcs.first == 'q') {
    return 'Ферзевый эндшпиль. Главное — вечный шах и безопасность своего короля; проходная далеко — сила.';
  }
  if (pcs.every((p) => p == 'n' || p == 'b')) {
    return 'Лёгкофигурный эндшпиль. Слон сильнее коня при пешках на обоих флангах; '
        'разноцветные слоны — большая ничейная тенденция.';
  }
  return 'Смешанный эндшпиль. Активизируйте короля, создавайте проходную, меняйте фигуры, если впереди по материалу.';
}
