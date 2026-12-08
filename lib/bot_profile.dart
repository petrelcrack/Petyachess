enum BotStyle { aggressive, solid, trapper, novice }

/// Профиль бота = параметры поиска + параметры «характера».
/// Stockfish всегда играет на полной силе (Skill 20) и выдаёт N кандидатов (MultiPV);
/// слабость и стиль задаются тем, КАКОЙ из кандидатов мы выбираем.
class BotProfile {
  const BotProfile({
    required this.id,
    required this.name,
    required this.emoji,
    required this.approxElo,
    required this.description,
    required this.style,
    required this.multiPv,
    required this.movetimeMs,
    required this.maxLossCp,
    required this.temperature,
    this.blunderChance = 0,
  });

  final String id, name, emoji, description;
  final int approxElo;
  final BotStyle style;

  final int multiPv; // сколько кандидатов просим у движка
  final int movetimeMs; // время на ход
  final int maxLossCp; // насколько кандидат может быть хуже лучшего хода
  final double temperature; // 0 = всегда лучший по стилю; больше = больше случайности
  final double blunderChance; // шанс сыграть ход вне допуска (зевок)
}

const bots = <BotProfile>[
  BotProfile(
    id: 'aggro',
    name: 'Бешеный Тимур',
    emoji: '🔥',
    approxElo: 1600,
    description: 'Лезет в атаку при любой возможности: шахи, жертвы, пешечный штурм. '
        'Инициатива для него важнее лишней пешки.',
    style: BotStyle.aggressive,
    multiPv: 6,
    movetimeMs: 500,
    maxLossCp: 70,
    temperature: 15,
  ),
  BotProfile(
    id: 'solid',
    name: 'Бетон',
    emoji: '🧱',
    approxElo: 1700,
    description: 'Душит позицией. Меняет фигуры, когда впереди, не рискует и не даёт контригры.',
    style: BotStyle.solid,
    multiPv: 4,
    movetimeMs: 600,
    maxLossCp: 30,
    temperature: 5,
  ),
  BotProfile(
    id: 'trap',
    name: 'Лис',
    emoji: '🦊',
    approxElo: 1500,
    description: 'Ставит ловушки: ищет ходы, после которых естественный ответ проигрывает. '
        'Иногда рискует ради подвоха.',
    style: BotStyle.trapper,
    multiPv: 5,
    movetimeMs: 400,
    maxLossCp: 100,
    temperature: 20,
  ),
  BotProfile(
    id: 'novice',
    name: 'Вася',
    emoji: '🐣',
    approxElo: 900,
    description: 'Играет недавно. Часто ошибается и зевает — идеален для отработки тактики.',
    style: BotStyle.novice,
    multiPv: 8,
    movetimeMs: 150,
    maxLossCp: 250,
    temperature: 60,
    blunderChance: 0.12,
  ),
];
