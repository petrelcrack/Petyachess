/// Мини-книга дебютов для MVP. В проде заменить на TSV из github.com/lichess-org/chess-openings
/// (CC0, ~3500 вариантов с ECO) и искать самый длинный совпавший префикс так же.
class Opening {
  const Opening(this.eco, this.name, this.line, [this.plan = '']);
  final String eco, name, plan;
  final String line; // SAN через пробел
  List<String> get moves => line.split(' ');
}

const openings = <Opening>[
  Opening('C60', 'Испанская партия', 'e4 e5 Nf3 Nc6 Bb5', 'Давление на e5 через связку коня c6; план белых — c3 и d4.'),
  Opening('C50', 'Итальянская партия', 'e4 e5 Nf3 Nc6 Bc4', 'Слон бьёт по f7; медленный план c3, d3/d4, рокировка.'),
  Opening('C50', 'Джуоко пиано', 'e4 e5 Nf3 Nc6 Bc4 Bc5'),
  Opening('C55', 'Защита двух коней', 'e4 e5 Nf3 Nc6 Bc4 Nf6', 'Острая игра: Ng5 с атакой f7 против контратаки чёрных.'),
  Opening('C45', 'Шотландская партия', 'e4 e5 Nf3 Nc6 d4', 'Ранний размен в центре, свободная игра фигурами.'),
  Opening('C42', 'Русская партия', 'e4 e5 Nf3 Nf6', 'Симметрия и надёжность; не копируйте ходы белых бездумно.'),
  Opening('C41', 'Защита Филидора', 'e4 e5 Nf3 d6', 'Солидно, но пассивно; следите за ловушками на f7.'),
  Opening('C30', 'Королевский гамбит', 'e4 e5 f4', 'Жертва пешки ради центра и линии f.'),
  Opening('B20', 'Сицилианская защита', 'e4 c5', 'Асимметрия: чёрные играют на ферзевом фланге, белые — на королевском.'),
  Opening('B90', 'Сицилианская, вариант Найдорфа', 'e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6'),
  Opening('C00', 'Французская защита', 'e4 e6', 'Прочная цепь e6–d5; подрывы c5 и f6.'),
  Opening('B10', 'Защита Каро-Канн', 'e4 c6', 'Надёжная пешечная структура; белопольный слон выводится до e6.'),
  Opening('B01', 'Скандинавская защита', 'e4 d5', 'Ранний ферзь — не теряйте темпы при отступлении.'),
  Opening('B02', 'Защита Алехина', 'e4 Nf6', 'Провокация пешечного центра с последующим подрывом.'),
  Opening('B07', 'Защита Пирца', 'e4 d6 d4 Nf6'),
  Opening('D06', 'Ферзевый гамбит', 'd4 d5 c4', 'Борьба за центр; пешку c4 обычно не удержать — и не нужно.'),
  Opening('D20', 'Принятый ферзевый гамбит', 'd4 d5 c4 dxc4'),
  Opening('D30', 'Отказанный ферзевый гамбит', 'd4 d5 c4 e6'),
  Opening('D10', 'Славянская защита', 'd4 d5 c4 c6'),
  Opening('D02', 'Лондонская система', 'd4 d5 Bf4', 'Схема: e3, Nf3, c3, Bd3, Nbd2 — почти против всего.'),
  Opening('E60', 'Староиндийская защита', 'd4 Nf6 c4 g6', 'Чёрные отдают центр, затем атакуют его и короля.'),
  Opening('E20', 'Защита Нимцовича', 'd4 Nf6 c4 e6 Nc3 Bb4'),
  Opening('A80', 'Голландская защита', 'd4 f5'),
  Opening('A40', 'Гамбит Энглунда', 'd4 e5'),
  Opening('A10', 'Английское начало', 'c4'),
  Opening('A04', 'Начало Рети', 'Nf3'),
  Opening('B00', 'Королевская пешка', 'e4'),
  Opening('A40', 'Ферзевая пешка', 'd4'),
];

class Trap {
  const Trap(this.name, this.line, this.lesson);
  final String name, line, lesson;
  List<String> get moves => line.split(' ');
}

/// Ловушки: если партия прошла по линии хотя бы до «крючка» (минимум 2/3 линии) — показываем разбор.
const traps = <Trap>[
  Trap('Детский мат', 'e4 e5 Bc4 Nc6 Qh5 Nf6 Qxf7#',
      'Пешка f7 защищена только королём. Против Qh5 + Bc4 — g6 или Qe7, а не Nf6.'),
  Trap('Дурацкий мат', 'f3 e5 g4 Qh4#', 'Ослабление диагонали e1–h4 пешками f и g.'),
  Trap('Мат Легаля', 'e4 e5 Nf3 d6 Bc4 Bg4 Nc3 g6 Nxe5 Bxd1 Bxf7+ Ke7 Nd5#',
      'Взятие ферзя ведёт к мату лёгкими фигурами. Связка коня — не абсолютная.'),
  Trap('Ловушка Блэкберна–Шиллинга', 'e4 e5 Nf3 Nc6 Bc4 Nd4 Nxe5 Qg5 Nxf7 Qxg2 Rf1 Qxe4+ Be2 Nf3#',
      'Жадное Nxe5 открывает g2. Против Nd4 спокойно Nxd4 или рокировка.'),
  Trap('Ловушка в гамбите Энглунда', 'd4 e5 dxe5 Nc6 Nf3 Qe7 Bf4 Qb4+ Bd2 Qxb2 Bc3 Bb4 Qd2 Bxc3 Qxc3 Qc1#',
      'После Qxb2 белым нужно Nc3, а не Bc3 — иначе связка и мат на c1.'),
];

class OpeningInfo {
  OpeningInfo(this.opening, this.bookPlies, this.trap);
  final Opening? opening;
  final int bookPlies; // сколько полуходов совпало с книгой = момент выхода из теории
  final Trap? trap;
}

OpeningInfo detectOpening(List<String> sans) {
  Opening? best;
  for (final o in openings) {
    final m = o.moves;
    if (m.length > sans.length) continue;
    var ok = true;
    for (var i = 0; i < m.length; i++) {
      if (_strip(m[i]) != _strip(sans[i])) {
        ok = false;
        break;
      }
    }
    if (ok && (best == null || m.length > best.moves.length)) best = o;
  }

  Trap? hit;
  for (final t in traps) {
    final m = t.moves;
    var n = 0;
    while (n < m.length && n < sans.length && _strip(m[n]) == _strip(sans[n])) {
      n++;
    }
    if (n >= (m.length * 2 / 3).ceil()) hit = t;
  }
  return OpeningInfo(best, best?.moves.length ?? 0, hit);
}

String _strip(String san) => san.replaceAll(RegExp(r'[+#!?]'), '');
