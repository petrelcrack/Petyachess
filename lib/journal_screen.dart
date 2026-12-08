import 'package:chessground/chessground.dart';
import 'package:flutter/material.dart';

import '../analysis/chess_utils.dart';
import '../data/journal_db.dart';
import 'trainer_screen.dart';

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  late Future<List<JournalEntry>> entries = JournalDb.instance.all();

  void _reload() => setState(() => entries = JournalDb.instance.all());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Дневник ошибок')),
      body: FutureBuilder<List<JournalEntry>>(
        future: entries,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Здесь будут ваши зевки. Разберите партию и нажмите «В дневник».',
                    textAlign: TextAlign.center),
              ),
            );
          }
          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final e = list[i];
              return Dismissible(
                key: ValueKey(e.id),
                onDismissed: (_) => JournalDb.instance.delete(e.id!),
                child: ListTile(
                  leading: SizedBox(
                    width: 56,
                    child: StaticChessboard(
                      size: 56,
                      orientation: positionFromFen(e.fen).turn,
                      fen: e.fen,
                    ),
                  ),
                  title: Text('${e.kind} · ${e.phase}'),
                  subtitle: Text('Сыграно ${e.playedSan}. Решено раз: ${e.solvedCount}'),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TrainerScreen(
                          fen: e.fen,
                          bestSan: e.bestSan,
                          explanation: e.explanation,
                          journalId: e.id,
                        ),
                      ),
                    );
                    _reload();
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
