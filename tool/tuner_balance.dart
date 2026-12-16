// ignore_for_file: avoid_print
// The tuner (see Tune in lib/game_engine/combat/equipment.dart) in the
// hands of builder bots (tool/builder_bot.dart). It charges slowly, so it
// is only as good as fights are long; what it tunes stays tuned.
//
// First, how long the bots' fights last at each stage, and so how often a
// tuner of each tier would charge in them. Then each build plan played as
// planned and with a tuner in place of one card of its first triangle,
// tuning the card clockwise from it, plus a slow, tanky fortress plan, the
// ship the tuner is for: fights won, brawls won, and how far the tuned
// card got.
//
//   dart run tool/tuner_balance.dart [seeds per plan]
import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/brawl/brawl_events.dart';
import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/equipment.dart';

import 'builder_bot.dart';

const _engine = BrawlEngine();

String pct(List<num> xs, int p) {
  if (xs.isEmpty) return '-';
  final s = [...xs]..sort();
  final v = s[(s.length - 1) * p ~/ 100];
  return v is double ? v.toStringAsFixed(1) : '$v';
}

/// Slow and hard to kill: the ship the tuner is meant for.
const fortress = BuildPlan(
  'fortress',
  [
    'laser',
    'missiles',
    'fire_control',
    'plating',
    'plating',
    'repair',
    'shield',
    'fabricator',
    'plating',
  ],
  ['missile_crate', 'feedstock'],
);

/// Fully tuned cards of [family] aboard.
int maxedCards(BrawlState s, String family) => s.loadout.all
    .map(equipmentById)
    .where((c) => c.family == family && c.tuned >= maxTune)
    .length;

/// What one plan did over [seeds] brawls. With [tunerSlot], [plan] is the
/// base plan, and a tuner goes in that slot until every card the plan has
/// there to tune is tuned all the way; then the ship goes back to [plan],
/// keeping the tuning. Reports how much tuning the triforce carried, in
/// fully tuned cards' worth, at each checkpoint.
void play(BuildPlan plan, int seeds, {int? tunerSlot}) {
  const checkpoints = [5, 10, 15, 20, 25];
  final tuning = BuildPlan('${plan.name}, tuner in ${tunerSlot ?? '-'}', [
    for (final (i, f) in plan.slots.indexed) i == tunerSlot ? 'tuner' : f,
  ], plan.hold);
  final family = tunerSlot == null ? '' : plan.slots[clockwise(tunerSlot)];
  final wanted = plan.slots.where((f) => f == family).length;
  final won = <int>[];
  var brawls = 0;
  final worth = {for (final f in checkpoints) f: <double>[]};
  for (var seed = 0; seed < seeds; seed++) {
    final species = Species.values[seed % Species.values.length];
    final run = playBuilder(
      _engine.start(species, seed: seed),
      plan,
      maxFights: 30,
      replan: tunerSlot == null
          ? null
          : (s) => maxedCards(s, family) < wanted ? tuning : plan,
      watch: (step, before, after) {
        if (step != 'shop') return;
        final total = after.loadout.slots.whereType<String>().fold(
          0,
          (t, id) => t + equipmentById(id).tuned,
        );
        worth[after.round]?.add(total / maxTune);
      },
    );
    won.add(run.state.fightsWon);
    if (run.state.flags.contains(wonBrawl)) brawls++;
  }
  final tuned = tunerSlot == null
      ? ''
      : '   tuned cards by fight '
            '${[for (final f in checkpoints) '$f: ${pct(worth[f]!, 50)}'].join(', ')}';
  print(
    '  ${tuning.name.padRight(32)} fights won p10 ${pct(won, 10).padLeft(2)} '
    'median ${pct(won, 50).padLeft(2)} p90 ${pct(won, 90).padLeft(2)}   '
    'won the brawl ${(100 * brawls ~/ seeds).toString().padLeft(2)}%$tuned',
  );
}

void main(List<String> args) {
  final seeds = args.isEmpty ? 60 : int.parse(args.first);

  print('How long the bots\' fights last (seconds), and the tuner charges');
  print('a fight that long gives each tier:');
  final lengths = <(int, int), List<double>>{};
  const stages = [(1, 4), (5, 9), (10, 14), (15, 19), (20, 24), (25, 30)];
  for (final plan in [...buildPlans, fortress]) {
    for (var seed = 0; seed < seeds ~/ 2; seed++) {
      final run = playBuilder(
        _engine.start(Species.values[seed % 5], seed: seed),
        plan,
        maxFights: 30,
      );
      for (final f in run.fights) {
        for (final stage in stages) {
          if (f.round >= stage.$1 && f.round <= stage.$2) {
            (lengths[stage] ??= []).add(f.seconds);
          }
        }
      }
    }
  }
  final charge = [
    for (final t in [1, 2, 3]) equipmentById('tuner_$t').cooldown!,
  ];
  for (final stage in stages) {
    final xs = lengths[stage] ?? [];
    String charges(int p) {
      if (xs.isEmpty) return '-';
      final s = double.parse(pct(xs, p));
      return [for (final c in charge) (s / c).floor()].join('/');
    }

    print(
      '  fights ${'${stage.$1}–${stage.$2}'.padRight(6)} '
      'p25 ${pct(xs, 25).padLeft(3)} s  median ${pct(xs, 50).padLeft(3)} s  '
      'p75 ${pct(xs, 75).padLeft(3)} s   charges basic/upgraded/super: '
      'p25 ${charges(25)}, median ${charges(50)}, p75 ${charges(75)}',
    );
  }

  print('\nEach plan as planned, and with a tuner in its first triangle:');
  for (final plan in [...buildPlans, fortress]) {
    play(plan, seeds);
    // Bottom right, so it tunes the bottom left: the second weapon, or the
    // first plan's second laser.
    play(plan, seeds, tunerSlot: 2);
    // Bottom left, tuning the top: the main weapon, in place of the second.
    play(plan, seeds, tunerSlot: 1);
  }
}
