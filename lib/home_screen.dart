import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';

import '../bots/bot_profile.dart';
import 'import_screen.dart';
import 'journal_screen.dart';
import 'play_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('Честные шахматы')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('С кем играем?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final b in bots) _BotTile(bot: b, onPlay: (side) => go(PlayScreen(bot: b, playerSide: side))),
          const Divider(height: 32),
          ListTile(
            leading: const Icon(Icons.people_alt_outlined),
            title: const Text('Вдвоём на одном экране'),
            onTap: () => go(const PlayScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Импорт партий'),
            subtitle: const Text('Lichess, Chess.com или PGN'),
            onTap: () => go(const ImportScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Дневник ошибок'),
            subtitle: const Text('Тренируйте свои зевки оффлайн'),
            onTap: () => go(const JournalScreen()),
          ),
        ],
      ),
    );
  }
}

class _BotTile extends StatelessWidget {
  const _BotTile({required this.bot, required this.onPlay});
  final BotProfile bot;
  final void Function(Side) onPlay;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(bot.emoji, style: const TextStyle(fontSize: 36)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(bot.name, style: Theme.of(context).textTheme.titleMedium),
                Text('~${bot.approxElo}', style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          Text(bot.description),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: () => onPlay(Side.black), child: const Text('Играть чёрными')),
            FilledButton(onPressed: () => onPlay(Side.white), child: const Text('Играть белыми')),
          ]),
        ]),
      ),
    );
  }
}
