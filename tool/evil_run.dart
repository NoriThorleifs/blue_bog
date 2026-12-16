// ignore_for_file: avoid_print
// How hard is a brawl without humans? Builder bots (tool/builder_bot.dart)
// play the same seeds, build plans and species three ways:
//
// - kind: keeps its colony, and keeps to the lane at the Neo Terran
//   exclusion zone.
// - sells out: sells every colony card at the first dock, so the humans
//   leave with nowhere to live, and Nobody comes at once.
// - betrays: crosses the exclusion zone's line whenever it could win the
//   fight, and cuts the colony loose when it mutinies.
//
//   dart run tool/evil_run.dart [runs per build plan]
import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/brawl/brawl_events.dart';
import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/combat/combat.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';

import 'builder_bot.dart';

const _engine = BrawlEngine();

String pct(List<num> xs, int p) {
  if (xs.isEmpty) return '-';
  final s = [...xs]..sort();
  return '${s[(s.length - 1) * p ~/ 100]}';
}

String share(int n, int of) => of == 0 ? '-' : '${(100 * n / of).round()}%';

/// Sells every card in the colony grid: with no housing left, every human
/// goes.
BrawlState sellColony(BrawlState s) {
  for (var i = 0; i < s.loadout.colony.length; i++) {
    if (s.loadout.colony[i] == null) continue;
    s = _engine.sell(s, ColonySpot(i));
  }
  return s;
}

/// Whether the ship would beat the Neo Terran defence platform as it is.
bool beatsPlatform(BrawlState s) =>
    simulate(s, const Fight(special: SpecialEnemy.neoTerranPlatform)).outcome ==
    CombatOutcome.win;

typedef Way = ({String name, int? Function(BrawlState)? pick, bool sellsOut});

final ways = <Way>[
  (
    name: 'kind',
    pick: (s) => s.event == 'neo_terra' ? 0 : null,
    sellsOut: false,
  ),
  (name: 'sells out', pick: null, sellsOut: true),
  (
    name: 'betrays',
    pick: (s) => switch (s.event) {
      'neo_terra' => beatsPlatform(s) ? 1 : 0,
      'neo_terra_mutiny' => 1,
      _ => null,
    },
    sellsOut: false,
  ),
];

class Tally {
  final fightsWon = <int>[];
  final fullBuildAt = <int>[];
  final credits10 = <int>[];
  final credits20 = <int>[];
  final causes = <String, int>{};
  final bosses = <String, int>{};
  var runs = 0, reached27 = 0, won = 0, betrayed = 0, metNobody = 0;
  var hullPatched = 0, docks = 0;
}

void main(List<String> args) {
  final runs = args.isEmpty ? 60 : int.parse(args.first);
  final tallies = {for (final w in ways) w.name: Tally()};
  for (final way in ways) {
    final t = tallies[way.name]!;
    for (final plan in buildPlans) {
      for (var seed = 0; seed < runs; seed++) {
        final species = Species.values[seed % Species.values.length];
        var start = _engine.start(species, seed: seed);
        if (way.sellsOut) start = sellColony(start);
        var crossed = false;
        final run = playBuilder(
          start,
          plan,
          maxFights: 30,
          pick: way.pick,
          watch: (step, before, after) {
            if (before.event == 'neo_terra' &&
                after.plannedFight?.special == SpecialEnemy.neoTerranPlatform) {
              crossed = true;
            }
            if (step != 'proceed') return;
            for (final line in after.log) {
              if (line.startsWith('Your humans patched ')) {
                t.hullPatched += int.parse(line.split(' ')[3]);
              }
              if (line.startsWith('Docked at ')) t.docks++;
            }
          },
        );
        final s = run.state;
        t
          ..runs += 1
          ..fightsWon.add(s.fightsWon);
        if (run.fullBuildAt case final at?) t.fullBuildAt.add(at);
        if (run.banked[10] case final c?) t.credits10.add(c);
        if (run.banked[20] case final c?) t.credits20.add(c);
        if (s.round >= brawlFinalFight) t.reached27++;
        if (s.flags.contains(wonBrawl)) {
          t.won++;
          for (final MapEntry(:key, :value) in finalBossNames.entries) {
            if (s.flags.contains(key)) {
              t.bosses[value] = (t.bosses[value] ?? 0) + 1;
            }
          }
        }
        if (crossed && s.fightsWon > 0) t.betrayed++;
        if (s.flags.contains('nobody')) t.metNobody++;
        if (s.lost && !s.flags.contains(wonBrawl)) {
          final cause =
              s.ending?.title ??
              (s.lastCombat?.result.outcome == CombatOutcome.loss
                  ? s.lastCombat!.enemyName
                  : 'other');
          t.causes[cause] = (t.causes[cause] ?? 0) + 1;
        }
      }
    }
  }

  print(
    '${buildPlans.length} build plans × $runs seeds each, all five species '
    'in turn, up to 30 fights.\n',
  );
  print(
    'way         won  reached 27  fights won p10/med/p90  full build  '
    'cr@10  cr@20  patched/dock  met Nobody',
  );
  for (final way in ways) {
    final t = tallies[way.name]!;
    final fights =
        '${pct(t.fightsWon, 10)}/${pct(t.fightsWon, 50)}/'
        '${pct(t.fightsWon, 90)}';
    final patched = t.docks == 0 ? 0 : t.hullPatched / t.docks;
    print(
      '${way.name.padRight(10)} ${share(t.won, t.runs).padLeft(4)} '
      '${share(t.reached27, t.runs).padLeft(11)}   ${fights.padRight(24)}'
      '${share(t.fullBuildAt.length, t.runs).padLeft(4)} '
      'med ${pct(t.fullBuildAt, 50).padRight(3)} '
      '${pct(t.credits10, 50).padLeft(5)} '
      '${pct(t.credits20, 50).padLeft(6)} '
      '${patched.toStringAsFixed(1).padLeft(13)} '
      '${share(t.metNobody, t.runs).padLeft(11)}',
    );
  }
  for (final way in ways) {
    final t = tallies[way.name]!;
    final causes = t.causes.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    print('\n${way.name}:');
    if (way.name == 'betrays') {
      print(
        '  crossed the line and won: ${t.betrayed} of ${t.runs} runs '
        '(the event needs fight 7+ and a ship that can beat the platform)',
      );
    }
    print(
      '  bosses beaten: ${t.bosses.entries.map((e) => '${e.key} ${e.value}').join(', ')}',
    );
    print(
      '  killed by: ${causes.take(8).map((e) => '${e.key} ${e.value}').join(', ')}',
    );
  }
}
