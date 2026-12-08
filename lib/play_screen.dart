import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';

import '../analysis/chess_utils.dart';
import '../bots/bot_brain.dart';
import '../bots/bot_profile.dart';
import 'analysis_screen.dart';

GameData gameDataFor(Position pos, Move? lastMove, PlayerSide playerSide) => GameData(
      fen: pos.fen,
      lastMove: lastMove,
      playerSide: playerSide,
      sideToMove: pos.turn,
      kingSquareInCheck: pos.isCheck ? pos.board.kingOf(pos.turn) : null,
      validMoves: makeLegalMoves(pos),
    );

/// bot == null → игра вдвоём на одном экране.
class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key, this.bot, this.playerSide = Side.white});
  final BotProfile? bot;
  final Side playerSide;

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  Position pos = Chess.initial;
  Move? lastMove;
  final fens = <String>[Chess.initial.fen], sans = <String>[], ucis = <String>[];
  late final ChessboardController ctrl;
  BotBrain? brain;
  bool thinking = false;
  String? result;

  bool get _botTurn => widget.bot != null && pos.turn != widget.playerSide;

  @override
  void initState() {
    super.initState();
    ctrl = ChessboardController(game: _game());
    if (widget.bot != null) {
      brain = BotBrain(widget.bot!);
      if (_botTurn) _botMove();
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  GameData _game() {
    final PlayerSide side;
    if (result != null || thinking) {
      side = PlayerSide.none;
    } else if (widget.bot == null) {
      side = PlayerSide.both;
    } else {
      side = widget.playerSide == Side.white ? PlayerSide.white : PlayerSide.black;
    }
    return gameDataFor(pos, lastMove, side);
  }

  void _apply(Move m) {
    final (next, san) = pos.makeSan(m);
    pos = next;
    lastMove = m;
    sans.add(san);
    ucis.add(m.uci);
    fens.add(pos.fen);
    if (pos.isGameOver) {
      final w = pos.outcome?.winner;
      result = w == null ? '1/2-1/2' : (w == Side.white ? '1-0' : '0-1');
    }
    ctrl.updatePosition(_game());
    setState(() {});
    if (result == null && _botTurn) _botMove();
  }

  Future<void> _botMove() async {
    setState(() => thinking = true);
    ctrl.updatePosition(_game());
    final uci = await brain!.chooseMove(pos);
    if (!mounted) return;
    thinking = false;
    final m = legalMove(pos, uci);
    if (m != null) _apply(m);
  }

  void _undo() {
    if (thinking || sans.isEmpty) return;
    final n = (widget.bot != null && sans.length >= 2) ? 2 : 1;
    for (var i = 0; i < n; i++) {
      sans.removeLast();
      ucis.removeLast();
      fens.removeLast();
    }
    pos = positionFromFen(fens.last);
    lastMove = ucis.isEmpty ? null : Move.parse(ucis.last);
    result = null;
    ctrl.updatePosition(_game(), animate: false);
    setState(() {});
  }

  GameRecord _record() => GameRecord(fens: List.of(fens), sans: List.of(sans), ucis: List.of(ucis), headers: {
        'White': widget.bot != null && widget.playerSide == Side.black ? widget.bot!.name : 'Я',
        'Black': widget.bot != null && widget.playerSide == Side.white ? widget.bot!.name : 'Я',
        'Result': result ?? '*',
      });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size.width;
    final status = result != null
        ? 'Партия окончена: $result'
        : thinking
            ? '${widget.bot!.emoji} ${widget.bot!.name} думает…'
            : (pos.turn == Side.white ? 'Ход белых' : 'Ход чёрных');
    return Scaffold(
      appBar: AppBar(title: Text(widget.bot?.name ?? 'Вдвоём')),
      body: Column(children: [
        Chessboard(
          controller: ctrl,
          size: size,
          orientation: widget.playerSide,
          onMove: (m, {viaDragAndDrop}) => _apply(m),
        ),
        Padding(padding: const EdgeInsets.all(12), child: Text(status)),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(_record().toPgn().split('\n').last),
          ),
        ),
      ]),
      bottomNavigationBar: BottomAppBar(
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          TextButton.icon(onPressed: _undo, icon: const Icon(Icons.undo), label: const Text('Отменить')),
          FilledButton.icon(
            onPressed: sans.isEmpty
                ? null
                : () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => AnalysisScreen(game: _record()))),
            icon: const Icon(Icons.insights),
            label: const Text('Разбор'),
          ),
        ]),
      ),
    );
  }
}
