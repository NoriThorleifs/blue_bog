import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../functions/sound.dart';
import '../../game_engine/brawl/brawl.dart';
import '../../game_engine/combat/combat.dart';
import '../../providers/brawl_provider.dart';
import 'event_art.dart';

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
    if (brawl.lost && !lostFight && brawl.ending == null) {
      SoundBoard.instance.play(Sfx.shipBreaks);
    }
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
    final ending = brawl.ending;
    final body = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ending?.title ?? (brawl.retired ? 'Victory' : 'Ship lost'),
              style: text.displaySmall?.copyWith(
                shadows: const [Shadow(blurRadius: 8)],
              ),
            ),
            const SizedBox(height: 8),
            if (ending != null) ...[
              Text(
                ending.text,
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 16),
            ],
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
    );
    return Scaffold(
      body: SafeArea(
        child: ending == null
            ? body
            : EventBackdrop(
                eventId: ending.art,
                background: Theme.of(context).scaffoldBackgroundColor,
                child: (top) => Padding(
                  padding: EdgeInsets.only(top: top),
                  child: body,
                ),
              ),
      ),
    );
  }
}
