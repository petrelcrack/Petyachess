import 'package:chessground/chessground.dart';
import 'package:flutter/material.dart';

import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Прогружаем фигуры заранее, чтобы доска не мигала пустой на первом кадре.
  await ChessgroundImages.instance.loadAll(
    PieceSet.stauntyAssets,
    devicePixelRatio: WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio,
  );
  runApp(const FairChessApp());
}

class FairChessApp extends StatelessWidget {
  const FairChessApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Честные шахматы',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF2E6B4F), useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: const Color(0xFF2E6B4F), brightness: Brightness.dark, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}
