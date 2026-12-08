import 'dart:async';

import 'package:multistockfish/multistockfish.dart';

/// Одна линия MultiPV. Оценка — с точки зрения СТОРОНЫ, КОТОРАЯ ХОДИТ.
class EngineLine {
  EngineLine({required this.multipv, required this.depth, this.cp, this.mate, required this.pv});

  final int multipv;
  final int depth;
  final int? cp;
  final int? mate; // >0 — мы ставим мат, <0 — нам
  final List<String> pv; // UCI-ходы

  String get move => pv.first;

  /// Единая шкала в сантипешках: мат = ±(10000 - 10*N), чтобы короткий мат был «лучше» длинного.
  int get score {
    if (mate != null) return mate! > 0 ? 10000 - mate! * 10 : -10000 - mate! * 10;
    return cp ?? 0;
  }
}

class SearchResult {
  SearchResult(this.bestMove, this.lines);
  final String bestMove;
  final List<EngineLine> lines; // отсортированы по multipv (1 = лучший)
  EngineLine get best => lines.first;
}

/// Единственный экземпляр движка + очередь задач.
/// multistockfish разрешает один движок на flavor, поэтому все запросы (бот, анализ,
/// тренажёр) идут последовательно. Сам Stockfish считает в нативных потоках, UI не фризится:
/// в Dart только парсинг строк stdout.
class StockfishService {
  StockfishService._();
  static final StockfishService instance = StockfishService._();

  Stockfish? _sf;
  StreamSubscription<String>? _sub;
  Future<void>? _starting;
  Future<void> _queue = Future.value();

  Completer<void>? _ready;
  Completer<SearchResult>? _search;
  final Map<int, EngineLine> _lines = {};

  int threads = 2; // телефону хватает; больше — греется и садит батарею
  int hashMb = 64;

  Future<void> _ensureStarted() {
    return _starting ??= () async {
      _sf = await Stockfish.create(); // flavor light по умолчанию
      _sub = _sf!.stdout.listen(_onLine);
      _send('setoption name Threads value $threads');
      _send('setoption name Hash value $hashMb');
      await _isReady();
    }();
  }

  void _send(String cmd) => _sf!.stdin = cmd;

  Future<void> _isReady() {
    _ready = Completer<void>();
    _send('isready');
    return _ready!.future;
  }

  /// Поиск по позиции. Задачи выполняются строго по очереди.
  Future<SearchResult> analyse(
    String fen, {
    int multiPv = 1,
    int? depth,
    int movetimeMs = 300,
    int skillLevel = 20,
  }) {
    final task = _queue.then((_) => _run(fen, multiPv, depth, movetimeMs, skillLevel));
    _queue = task.then((_) {}, onError: (_) {});
    return task;
  }

  Future<SearchResult> _run(String fen, int multiPv, int? depth, int movetimeMs, int skill) async {
    await _ensureStarted();
    _send('setoption name MultiPV value $multiPv');
    _send('setoption name Skill Level value $skill');
    await _isReady();

    _lines.clear();
    final c = _search = Completer<SearchResult>();
    _send('position fen $fen');
    _send(depth != null ? 'go depth $depth' : 'go movetime $movetimeMs');

    return c.future.timeout(
      Duration(milliseconds: (depth != null ? 15000 : movetimeMs + 5000)),
      onTimeout: () {
        _send('stop'); // движок ответит bestmove и завершит c
        return c.future;
      },
    );
  }

  /// Прервать текущий расчёт (например, пользователь ушёл с экрана).
  void stop() {
    if (_sf != null) _send('stop');
  }

  void _onLine(String line) {
    if (line == 'readyok') {
      _ready?.complete();
      _ready = null;
    } else if (line.startsWith('info ') && line.contains(' pv ')) {
      final l = _parseInfo(line);
      if (l != null) _lines[l.multipv] = l;
    } else if (line.startsWith('bestmove')) {
      final best = line.split(' ')[1];
      final sorted = _lines.values.toList()..sort((a, b) => a.multipv.compareTo(b.multipv));
      if (sorted.isEmpty && best != '(none)') {
        sorted.add(EngineLine(multipv: 1, depth: 0, cp: 0, pv: [best]));
      }
      _search?.complete(SearchResult(best, sorted));
      _search = null;
    }
  }

  EngineLine? _parseInfo(String line) {
    final t = line.split(' ');
    int depth = 0, multipv = 1;
    int? cp, mate;
    List<String> pv = const [];
    for (var i = 0; i < t.length; i++) {
      switch (t[i]) {
        case 'depth':
          depth = int.parse(t[i + 1]);
        case 'multipv':
          multipv = int.parse(t[i + 1]);
        case 'cp':
          cp = int.parse(t[i + 1]);
        case 'mate':
          mate = int.parse(t[i + 1]);
        case 'pv':
          pv = t.sublist(i + 1);
          i = t.length;
      }
    }
    if (pv.isEmpty) return null;
    return EngineLine(multipv: multipv, depth: depth, cp: cp, mate: mate, pv: pv);
  }

  void dispose() {
    _sub?.cancel();
    _sf?.dispose();
    _sf = null;
    _starting = null;
  }
}
