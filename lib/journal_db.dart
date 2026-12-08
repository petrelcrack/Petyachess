import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class JournalEntry {
  JournalEntry({
    this.id,
    required this.fen,
    required this.playedSan,
    required this.bestUci,
    required this.bestSan,
    required this.kind,
    required this.phase,
    required this.explanation,
    this.solvedCount = 0,
  });

  final int? id;
  final String fen, playedSan, bestUci, bestSan, kind, phase, explanation;
  final int solvedCount;

  Map<String, Object?> toMap() => {
        'id': id,
        'fen': fen,
        'played_san': playedSan,
        'best_uci': bestUci,
        'best_san': bestSan,
        'kind': kind,
        'phase': phase,
        'explanation': explanation,
        'solved_count': solvedCount,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      };

  static JournalEntry fromMap(Map<String, Object?> m) => JournalEntry(
        id: m['id'] as int,
        fen: m['fen'] as String,
        playedSan: m['played_san'] as String,
        bestUci: m['best_uci'] as String,
        bestSan: m['best_san'] as String,
        kind: m['kind'] as String,
        phase: m['phase'] as String,
        explanation: m['explanation'] as String,
        solvedCount: m['solved_count'] as int,
      );
}

/// Локальная БД. Таблица games — задел под историю партий.
class JournalDb {
  JournalDb._();
  static final JournalDb instance = JournalDb._();
  Database? _db;

  Future<Database> get db async => _db ??= await openDatabase(
        p.join(await getDatabasesPath(), 'fair_chess.db'),
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE mistakes(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              fen TEXT NOT NULL, played_san TEXT, best_uci TEXT, best_san TEXT,
              kind TEXT, phase TEXT, explanation TEXT,
              solved_count INTEGER DEFAULT 0, created_at INTEGER,
              UNIQUE(fen, best_uci))''');
          await db.execute('''
            CREATE TABLE games(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              pgn TEXT NOT NULL, source TEXT, created_at INTEGER)''');
        },
      );

  Future<void> add(JournalEntry e) async =>
      (await db).insert('mistakes', e.toMap()..remove('id'), conflictAlgorithm: ConflictAlgorithm.ignore);

  Future<List<JournalEntry>> all() async =>
      (await (await db).query('mistakes', orderBy: 'solved_count ASC, created_at DESC'))
          .map(JournalEntry.fromMap)
          .toList();

  Future<void> markSolved(int id) async =>
      (await db).rawUpdate('UPDATE mistakes SET solved_count = solved_count + 1 WHERE id = ?', [id]);

  Future<void> delete(int id) async => (await db).delete('mistakes', where: 'id = ?', whereArgs: [id]);
}
