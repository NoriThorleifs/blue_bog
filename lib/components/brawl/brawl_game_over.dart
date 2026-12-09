import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../functions/sound.dart';
import '../../game_engine/brawl/brawl.dart';
import '../../game_engine/combat/combat.dart';
import '../../providers/brawl_provider.dart';

class GameOver extends ConsumerStatefulWidget {
  const GameOver({super.key, required this.brawl});
  final BrawlState brawl;

  @override
  ConsumerState<GameOver> createState() => _GameOverState();
}

class _GameOverState extends ConsumerState<GameOver> {
  @override
  void initState() {
    super.initState();
    // A lost fight already broke the ship on the combat screen; Hell's sea
    // or a lethal event breaks it here.
    final brawl = widget.brawl;
    final lostFight = brawl.lastCombat?.result.outcome == CombatOutcome.loss;
    if (brawl.lost && !lostFight) SoundBoard.instance.play(Sfx.shipBreaks);
  }

  @override
  Widget build(BuildContext context) {
    final brawl = widget.brawl;
    final text = Theme.of(context).textTheme;
    final beaten = switch (brawl.bossesBeaten) {
      [] => 'the brawl',
      [final one] => one,
      [...final most, final last] => '${most.join(', ')} and $last',
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  brawl.retired ? 'Victory' : 'Ship lost',
                  style: text.displaySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  brawl.retired
                      ? 'You beat $beaten and retired on top, after '
                            '${brawl.fightsWon} fights, with '
                            '${brawl.credits} credits.'
                      : '${brawl.endless ? 'You beat $beaten, then ' : 'You '}'
                            'survived ${brawl.fightsWon} '
                            '${brawl.fightsWon == 1 ? 'fight' : 'fights'} and '
                            'died with ${brawl.credits} credits.',
                  textAlign: TextAlign.center,
                  style: text.bodyLarge,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () =>
                      ref.read(brawlProvider.notifier).start(brawl.species),
                  icon: const Icon(Icons.replay),
                  label: Text('Brawl again as ${brawl.species.name}'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    ref.read(brawlProvider.notifier).abandon();
                    context.go('/');
                  },
                  child: const Text('Back to the title'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
