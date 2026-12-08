import 'package:flutter/material.dart';

import '../analysis/chess_utils.dart';
import '../data/import_service.dart';
import 'analysis_screen.dart';

class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final nick = TextEditingController();
  final pgn = TextEditingController();
  String source = 'lichess';
  bool loading = false;
  String? error;
  List<GameRecord> games = [];

  Future<void> _load() async {
    if (nick.text.trim().isEmpty) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final n = nick.text.trim();
      games = source == 'lichess' ? await ImportService.lichess(n) : await ImportService.chessCom(n);
      if (games.isEmpty) error = 'Партий не найдено. Проверьте ник.';
    } catch (e) {
      error = 'Не удалось загрузить: $e. Нужен интернет только для импорта — анализ работает оффлайн.';
    }
    if (mounted) setState(() => loading = false);
  }

  void _open(GameRecord g) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => AnalysisScreen(game: g)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Импорт партий')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'lichess', label: Text('Lichess')),
            ButtonSegment(value: 'chesscom', label: Text('Chess.com')),
          ],
          selected: {source},
          onSelectionChanged: (s) => setState(() => source = s.first),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: nick,
          decoration: const InputDecoration(labelText: 'Ник', border: OutlineInputBorder()),
          onSubmitted: (_) => _load(),
        ),
        const SizedBox(height: 8),
        FilledButton(onPressed: loading ? null : _load, child: const Text('Загрузить последние партии')),
        if (loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        if (error != null) Padding(padding: const EdgeInsets.all(8), child: Text(error!)),
        for (final g in games)
          ListTile(
            title: Text(g.title),
            subtitle: Text('${g.headers['Opening'] ?? g.headers['ECO'] ?? ''} · ${(g.sans.length + 1) ~/ 2} ходов'),
            onTap: () => _open(g),
          ),
        const Divider(height: 32),
        TextField(
          controller: pgn,
          maxLines: 6,
          decoration: const InputDecoration(labelText: 'Или вставьте PGN', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () {
            try {
              _open(GameRecord.fromPgn(pgn.text));
            } catch (_) {
              setState(() => error = 'PGN не распознан');
            }
          },
          child: const Text('Разобрать PGN'),
        ),
      ]),
    );
  }
}
