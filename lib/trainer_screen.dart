import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';

import '../analysis/chess_utils.dart';
import '../data/journal_db.dart';
import '../engine/stockfish_service.dart';
import 'play_screen.dart' show gameDataFor;

/// «Попробуй найти лучший ход сам»: подсказка открывается только по запросу.
/// Засчитываем не только ход движка, но и любой ход, почти не уступающий ему (≤ 40 сп).
class TrainerScreen extends StatefulWidget {
  const TrainerScreen({super.key, required this.fen, required this.bestSan, required this.explanation, this.journalId});
  final String fen, bestSan, explanation;
  final int? journalId;

  @override
  State<TrainerScreen> createState() => _TrainerScreenState();
}

class _TrainerScreenState extends State<TrainerScreen> {
  late Position start = positionFromFen(widget.fen);
  late Position pos = start;
  Move? lastMove;
  late final ChessboardController ctrl;
  final engine = StockfishService.instance;
  int? bestScore;
  String message = 'Найдите лучший ход';
  int hintLevel = 0; // 0 — нет, 1 — фаза/намёк, 2 — ответ
  bool solved = false, checking = false;

  @override
  void initState() {
    super.initState();
    ctrl = ChessboardController(game: _game());
    engine.analyse(widget.fen, movetimeMs: 500).then((r) => bestScore = r.lines.isEmpty ? 0 : r.best.score);
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  GameData _game() => gameDataFor(pos, lastMove,
      solved || checking ? PlayerSide.none : (pos.turn == Side.white ? PlayerSide.white : PlayerSide.black));

  Future<void> _onMove(Move m) async {
    final (next, san) = pos.makeSan(m);
    pos = next;
    lastMove = m;
    setState(() {
      checking = true;
      message = 'Проверяю $san…';
    });
    ctrl.updatePosition(_game());

    var ok = san == widget.bestSan;
    if (!ok) {
      final r = await engine.analyse(pos.fen, movetimeMs: 400);
      final mine = r.lines.isEmpty ? 0 : -r.best.score; // оценка ответа — с точки зрения соперника
      ok = bestScore != null && bestScore! - mine <= 40;
    }
    if (!mounted) return;

    checking = false;
    if (ok) {
      solved = true;
      message = san == widget.bestSan ? 'Верно! $san' : 'Тоже отлично: $san (движок предлагал ${widget.bestSan})';
      if (widget.journalId != null) JournalDb.instance.markSolved(widget.journalId!);
    } else {
      message = '$san — не то. Попробуйте ещё раз.';
      await Future.delayed(const Duration(milliseconds: 700));
      pos = start;
      lastMove = null;
    }
    ctrl.updatePosition(_game(), animate: false);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size.width;
    final hint = switch (hintLevel) {
      1 => 'Подсказка: ${widget.bestSan.contains('x') ? 'ищите взятие' : widget.bestSan.contains('+') ? 'ищите шах' : 'тихий ход'}; '
          'фигура — ${_pieceRu(widget.bestSan)}.',
      2 => 'Ответ: ${widget.bestSan}. ${widget.explanation}',
      _ => null,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Найди ход')),
      body: Column(children: [
        Chessboard(controller: ctrl, size: size, orientation: start.turn, onMove: (m, {viaDragAndDrop}) => _onMove(m)),
        Padding(padding: const EdgeInsets.all(12), child: Text(message, style: Theme.of(context).textTheme.titleMedium)),
        if (hint != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(hint)),
      ]),
      bottomNavigationBar: BottomAppBar(
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(
            onPressed: hintLevel < 2 ? () => setState(() => hintLevel++) : null,
            child: Text(hintLevel == 0 ? 'Подсказка' : 'Показать ответ'),
          ),
        ]),
      ),
    );
  }

  String _pieceRu(String san) => switch (san.isEmpty ? '' : san[0]) {
        'N' => 'конь',
        'B' => 'слон',
        'R' => 'ладья',
        'Q' => 'ферзь',
        'K' => 'король',
        'O' => 'король (рокировка)',
        _ => 'пешка',
      };
}
