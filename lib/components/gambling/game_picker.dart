import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../game_engine/brawl/brawl.dart';
import '../theme.dart';

/// LETS GO GAMBLING! Asks which table, then sits the captain down at it.
Future<void> pickGamblingGame(BuildContext context) async {
  final game = await showDialog<GamblingGame>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('LETS GO GAMBLING!'),
      children: [
        for (final game in GamblingGame.values)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            onTap: () => Navigator.pop(context, game),
            leading: Icon(switch (game) {
              GamblingGame.al => Icons.change_history,
              GamblingGame.roulette => Icons.casino,
              GamblingGame.blackjack => Icons.style,
            }, color: Palette.gateway),
            title: Text(game.label),
            subtitle: Text(game.blurb),
          ),
      ],
    ),
  );
  if (game != null && context.mounted) {
    context.push('/brawl/gambling/${game.name}');
  }
}
