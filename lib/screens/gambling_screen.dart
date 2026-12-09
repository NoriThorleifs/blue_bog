import 'package:flutter/material.dart';

import '../components/gambling/blackjack_table.dart';
import '../components/gambling/roulette_table.dart';
import '../components/gambling/twenty_seven_table.dart';
import '../game_engine/brawl/brawl.dart';

/// The station's gambling den, at the table the captain picked.
class GamblingScreen extends StatelessWidget {
  const GamblingScreen({super.key, required this.game});
  final GamblingGame game;

  @override
  Widget build(BuildContext context) => switch (game) {
    GamblingGame.al => const TwentySevenTable(),
    GamblingGame.roulette => const RouletteTable(),
    GamblingGame.blackjack => const BlackjackTable(),
  };
}
