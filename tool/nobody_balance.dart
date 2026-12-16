// ignore_for_file: avoid_print
// Nobody against the ships captains actually fly. Builder bots
// (tool/builder_bot.dart) play brawls; as each one leaves the dock at the
// fights below, Nobody prepares for its ship (prepareNobody) and the two
// fight it out. Prints how often each build beats him at each stage, and
// what he brought most often.
//
//   dart run tool/nobody_balance.dart [seeds per build plan]
import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/combat.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';

import 'builder_bot.dart';

const _engine = BrawlEngine();

const stages = [1, 5, 9, 13, 17, 21, 25];

/// Whether [s]'s ship beats the Nobody prepared for it, and his kit.
(bool, String) meet(BrawlState s) {
  final nobody = prepareNobody(s);
  final r = fight(
    Combatant(
      name: 'you',
      loadout: s.loadout.forCombat,
      baseHull: baseHull + s.hullUpgrades * ShipStats.hullPerUpgrade,
      hull: s.hull,
    ),
    Combatant(name: 'Nobody', loadout: nobody.loadout, baseHull: nobody.hull),
    tractorBeam: true,
  );
  final kit = [
    for (final id in nobody.loadout.slots.skip(1).whereType<String>())
      equipmentById(id).family,
  ]..sort();
  return (r.outcome == CombatOutcome.win, kit.join('+'));
}

String pct(int n, int of) =>
    of == 0 ? '   -' : '${(100 * n / of).round()}%'.padLeft(4);

void main(List<String> args) {
  final seeds = args.isEmpty ? 40 : int.parse(args.first);

  print('Starting ships at fight 1, full hull (a captain who sells out):');
  for (final species in Species.values) {
    final (won, kit) = meet(_engine.start(species, seed: 1));
    print('  ${species.name.padRight(12)} ${won ? 'wins ' : 'loses'}  $kit');
  }

  print('\nBuilder bots as they leave the dock, win rate against Nobody:');
  print(
    '  ${'build'.padRight(20)}${[for (final f in stages) 'f$f'.padLeft(5)].join()}',
  );
  final kits = <String, int>{};
  for (final plan in buildPlans) {
    final wins = {for (final f in stages) f: 0};
    final met = {for (final f in stages) f: 0};
    for (var seed = 0; seed < seeds; seed++) {
      final species = Species.values[seed % Species.values.length];
      final seen = <int>{};
      playBuilder(
        _engine.start(species, seed: seed),
        plan,
        maxFights: stages.last,
        watch: (step, before, after) {
          if (step != 'shop' || !stages.contains(after.round)) return;
          if (!seen.add(after.round)) return;
          final (won, kit) = meet(after);
          met[after.round] = met[after.round]! + 1;
          if (won) wins[after.round] = wins[after.round]! + 1;
          kits[kit] = (kits[kit] ?? 0) + 1;
        },
      );
    }
    print(
      '  ${plan.name.padRight(20)}'
      '${[for (final f in stages) ' ${pct(wins[f]!, met[f]!)}'].join()}'
      '   (ships: ${[for (final f in stages) met[f]].join('/')})',
    );
  }
  final common = kits.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  print('\nHis kits, most common first:');
  for (final e in common.take(10)) {
    print('  ${'${e.value}'.padLeft(4)}  ${e.key}');
  }
}
