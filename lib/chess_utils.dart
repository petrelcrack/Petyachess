import 'package:dartchess/dartchess.dart';

const pieceValue = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9, 'k': 0};
const pieceNameRu = {'p': 'пешку', 'n': 'коня', 'b': 'слона', 'r': 'ладью', 'q': 'ферзя', 'k': 'короля'};

/// Простая карта «клетка → символ фигуры» из FEN (заглавные — белые).
/// Независима от внутренних типов dartchess, удобно для эвристик.
Map<String, String> fenPieces(String fen) {
  final rows = fen.split(' ').first.split('/');
  final m = <String, String>{};
  for (var r = 0; r < 8; r++) {
    var f = 0;
    for (final ch in rows[r].split('')) {
      final n = int.tryParse(ch);
      if (n != null) {
        f += n;
      } else {
        m['${'abcdefgh'[f]}${8 - r}'] = ch;
        f++;
      }
    }
  }
  return m;
}

bool isWhitePiece(String p) => p == p.toUpperCase();

/// Материальный баланс в пешках с точки зрения стороны [side].
int materialBalance(String fen, Side side) {
  var w = 0, b = 0;
  fenPieces(fen).forEach((_, p) {
    final v = pieceValue[p.toLowerCase()]!;
    isWhitePiece(p) ? w += v : b += v;
  });
  return side == Side.white ? w - b : b - w;
}

int fileOf(String sq) => sq.codeUnitAt(0) - 97;
int rankOf(String sq) => int.parse(sq[1]) - 1;
int chebyshev(String a, String b) {
  final df = (fileOf(a) - fileOf(b)).abs(), dr = (rankOf(a) - rankOf(b)).abs();
  return df > dr ? df : dr;
}

String? kingSquare(String fen, Side side) {
  final k = side == Side.white ? 'K' : 'k';
  for (final e in fenPieces(fen).entries) {
    if (e.value == k) return e.key;
  }
  return null;
}

Position positionFromFen(String fen) => Chess.fromSetup(Setup.parseFen(fen));

/// UCI → легальный ход. Stockfish пишет рокировку как e1g1, dartchess внутри хранит
/// её как «король бьёт ладью» (e1h1) — поддерживаем оба варианта.
Move? legalMove(Position pos, String uci) {
  final m = Move.parse(uci);
  if (m == null) return null;
  if (pos.isLegal(m)) return m;
  const castle = {'e1g1': 'e1h1', 'e1c1': 'e1a1', 'e8g8': 'e8h8', 'e8c8': 'e8a8'};
  final alt = castle[uci];
  if (alt != null) {
    final m2 = Move.parse(alt);
    if (m2 != null && pos.isLegal(m2)) return m2;
  }
  return null;
}

/// Проиграть первые [plies] ходов PV и вернуть FEN (останавливается на нелегальном ходе).
String playLine(String fen, List<String> uciMoves, int plies) {
  Position pos = positionFromFen(fen);
  for (final u in uciMoves.take(plies)) {
    final m = legalMove(pos, u);
    if (m == null) break;
    pos = pos.play(m);
  }
  return pos.fen;
}

String sanOf(String fen, String uci) {
  final pos = positionFromFen(fen);
  final m = legalMove(pos, uci);
  if (m == null) return uci;
  return pos.makeSan(m).$2;
}

/// Партия как плоская последовательность: fens[i] — позиция ДО хода i, fens.last — финал.
class GameRecord {
  GameRecord({required this.fens, required this.sans, required this.ucis, this.headers = const {}});

  final List<String> fens;
  final List<String> sans;
  final List<String> ucis;
  final Map<String, String> headers;

  String get title {
    final w = headers['White'] ?? 'Белые', b = headers['Black'] ?? 'Чёрные';
    return '$w — $b ${headers['Result'] ?? ''}'.trim();
  }

  static GameRecord fromPgn(String pgn) {
    final game = PgnGame.parsePgn(pgn);
    Position pos = PgnGame.startingPosition(game.headers);
    final fens = <String>[pos.fen], sans = <String>[], ucis = <String>[];
    for (final node in game.moves.mainline()) {
      final move = pos.parseSan(node.san);
      if (move == null) break; // битый PGN — берём что успели
      final (next, san) = pos.makeSan(move);
      sans.add(san);
      ucis.add(move.uci);
      pos = next;
      fens.add(pos.fen);
    }
    return GameRecord(fens: fens, sans: sans, ucis: ucis, headers: Map.of(game.headers));
  }

  static List<GameRecord> fromMultiPgn(String pgn) =>
      PgnGame.parseMultiGamePgn(pgn).map((g) => fromPgn(g.makePgn())).toList();

  String toPgn() {
    final b = StringBuffer();
    headers.forEach((k, v) => b.writeln('[$k "$v"]'));
    b.writeln();
    for (var i = 0; i < sans.length; i++) {
      if (i.isEven) b.write('${i ~/ 2 + 1}. ');
      b.write('${sans[i]} ');
    }
    b.write(headers['Result'] ?? '*');
    return b.toString();
  }
}
