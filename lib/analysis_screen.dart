import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';

import '../analysis/chess_utils.dart';
import '../analysis/game_analyzer.dart';
import '../data/journal_db.dart';
import 'trainer_screen.dart';

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key, required this.game});
  final GameRecord game;

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  final analyzer = GameAnalyzer(movetimeMs: 300);
  GameReview? review;
  double progress = 0;
  int? selected; // индекс хода
  Side orientation = Side.white;

  @override
  void initState() {
    super.initState();
    analyzer
        .analyse(widget.game, onProgress: (p) => mounted ? setState(() => progress = p) : null)
        .then((r) => mounted ? setState(() => review = r) : null)
        .catchError((_) {});
  }

  @override
  void dispose() {
    analyzer.cancel();
    super.dispose();
  }

  Color _color(MoveClass c) => switch (c) {
        MoveClass.blunder => Colors.red.shade400,
        MoveClass.mistake => Colors.orange.shade400,
        MoveClass.inaccuracy => Colors.amber.shade300,
        MoveClass.good => Colors.transparent,
      };

  Future<void> _save(MoveReview m) => JournalDb.instance.add(JournalEntry(
        fen: m.fenBefore,
        playedSan: m.san,
        bestUci: m.bestUci,
        bestSan: m.bestSan,
        kind: m.cls.ru,
        phase: m.phase.ru,
        explanation: m.explanation,
      ));

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final size = MediaQuery.of(context).size.width;
    final fen = selected == null ? g.fens.last : g.fens[selected! + 1];
    final r = review;

    return Scaffold(
      appBar: AppBar(title: const Text('Разбор партии'), actions: [
        IconButton(
          icon: const Icon(Icons.swap_vert),
          onPressed: () => setState(() => orientation = orientation.opposite),
        ),
      ]),
      body: ListView(children: [
        StaticChessboard(size: size, orientation: orientation, fen: fen),
        if (r == null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 8),
              Text('Stockfish разбирает партию на телефоне… ${(progress * 100).round()}%'),
            ]),
          )
        else ...[
          _summary(r),
          _moveList(r),
          if (selected != null) _detail(r.moves[selected!]),
        ],
      ]),
    );
  }

  Widget _summary(GameReview r) {
    final o = r.opening;
    final errs = r.errors.toList();
    int count(Side s, MoveClass c) => errs.where((m) => m.mover == s && m.cls == c).length;
    String line(Side s) =>
        'точность ${(s == Side.white ? r.accuracyWhite : r.accuracyBlack).toStringAsFixed(0)}%, '
        'зевков ${count(s, MoveClass.blunder)}, ошибок ${count(s, MoveClass.mistake)}, '
        'неточностей ${count(s, MoveClass.inaccuracy)}';
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(o.opening != null ? '${o.opening!.eco} ${o.opening!.name}' : 'Дебют не определён',
              style: Theme.of(context).textTheme.titleMedium),
          if (o.opening != null) Text('Книга до ${(o.bookPlies + 1) ~/ 2}-го хода. ${o.opening!.plan}'),
          if (o.trap != null) ...[
            const SizedBox(height: 8),
            Text('Ловушка: ${o.trap!.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(o.trap!.lesson),
          ],
          const SizedBox(height: 8),
          Text('Белые: ${line(Side.white)}'),
          Text('Чёрные: ${line(Side.black)}'),
          if (r.endgameNote != null) ...[const SizedBox(height: 8), Text(r.endgameNote!)],
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: errs.isEmpty
                ? null
                : () async {
                    for (final m in errs.where((m) => m.cls != MoveClass.inaccuracy)) {
                      await _save(m);
                    }
                    if (mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('Ошибки и зевки сохранены в дневник')));
                    }
                  },
            child: const Text('Сохранить ошибки в дневник'),
          ),
        ]),
      ),
    );
  }

  Widget _moveList(GameReview r) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Wrap(spacing: 4, runSpacing: 4, children: [
          for (final (i, m) in r.moves.indexed)
            ChoiceChip(
              label: Text(m.moveLabel),
              selected: selected == i,
              backgroundColor: _color(m.cls).withValues(alpha: 0.35),
              onSelected: (_) => setState(() => selected = i),
            ),
        ]),
      );

  Widget _detail(MoveReview m) => Card(
        margin: const EdgeInsets.all(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${m.moveLabel} — ${m.cls.ru} · ${m.phase.ru}',
                style: Theme.of(context).textTheme.titleSmall),
            Text('Оценка: ${(m.evalBefore / 100).toStringAsFixed(1)} → ${(m.evalAfter / 100).toStringAsFixed(1)}'),
            if (m.cls != MoveClass.good) ...[
              const SizedBox(height: 6),
              Text(m.explanation),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                FilledButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TrainerScreen(
                        fen: m.fenBefore,
                        bestSan: m.bestSan,
                        explanation: m.explanation,
                      ),
                    ),
                  ),
                  child: const Text('Найди лучший ход сам'),
                ),
                OutlinedButton(onPressed: () => _save(m), child: const Text('В дневник')),
              ]),
            ],
          ]),
        ),
      );
}
