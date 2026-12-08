import 'dart:convert';

import 'package:http/http.dart' as http;

import '../analysis/chess_utils.dart';

/// Импорт партий по нику через публичные API (без ключей).
class ImportService {
  static const _ua = {'User-Agent': 'FairChess/0.1 (open-source chess app)'};

  /// Lichess: NDJSON/PGN-поток последних партий.
  static Future<List<GameRecord>> lichess(String user, {int max = 20}) async {
    final uri = Uri.parse('https://lichess.org/api/games/user/${Uri.encodeComponent(user)}'
        '?max=$max&clocks=false&evals=false&opening=true');
    final r = await http.get(uri, headers: {..._ua, 'Accept': 'application/x-chess-pgn'});
    if (r.statusCode != 200) throw Exception('Lichess: HTTP ${r.statusCode}');
    return GameRecord.fromMultiPgn(utf8.decode(r.bodyBytes));
  }

  /// Chess.com: список месячных архивов → последний (и предпоследний, если мало партий).
  static Future<List<GameRecord>> chessCom(String user, {int max = 20}) async {
    final name = user.toLowerCase();
    final a = await http.get(Uri.parse('https://api.chess.com/pub/player/$name/games/archives'), headers: _ua);
    if (a.statusCode != 200) throw Exception('Chess.com: HTTP ${a.statusCode}');
    final archives = (jsonDecode(a.body)['archives'] as List).cast<String>().reversed;

    final out = <GameRecord>[];
    for (final url in archives.take(2)) {
      final m = await http.get(Uri.parse(url), headers: _ua);
      if (m.statusCode != 200) continue;
      final games = (jsonDecode(m.body)['games'] as List).reversed;
      for (final g in games) {
        final pgn = g['pgn'] as String?;
        if (pgn == null || g['rules'] != 'chess') continue;
        try {
          out.add(GameRecord.fromPgn(pgn));
        } catch (_) {/* пропускаем битые */}
        if (out.length >= max) return out;
      }
    }
    return out;
  }
}
