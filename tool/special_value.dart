// ignore_for_file: avoid_print
// What a late special or one of Hell's relics is worth to a full build.
// Each full build from tool/boss_balance.dart fights a gauntlet: every late
// ship at fight 24, the three final bosses and the demons a full build
// meets in Hell. Then each special or relic takes the slot where it does
// most good, and the gauntlet runs again.
//
//   dart run tool/special_value.dart
import 'package:blue_bog/game_engine/brawl/brawl_enemies.dart';
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/combat.dart';

import 'boss_balance.dart' show duel, fullBuilds, fullUpgrades;

const round = 24;

final gauntlet = <(String, EnemyTemplate, double)>[
  for (final e in {...brawlPools.last, ...lateArrivals})
    (e.name, brawlScaled(e, round), 1.0),
  ('Idun', SpecialEnemy.idunFlagship.template, 1.0),
  (
    'Ascension',
    SpecialEnemy.uploadedFlagship.template,
    SpecialEnemy.uploadedFlagshipHull,
  ),
  ('Satan', SpecialEnemy.satan.template, 1.0),
  for (final d in demons) (d.name, brawlScaled(d, round + 2 * 2), 1.0),
];

typedef Score = ({int wins, double hull, int bosses, int demons});

Score score(List<String?> slots, List<String> hold) {
  final you = CombatLoadout(slots, hold: hold);
  var wins = 0, bosses = 0, demonWins = 0;
  var hull = 0.0;
  for (final (name, enemy, start) in gauntlet) {
    final r = duel(enemy, you, fullUpgrades, startHull: start);
    if (r.outcome != CombatOutcome.win) continue;
    wins++;
    if (const {'Idun', 'Ascension', 'Satan'}.contains(name)) bosses++;
    if (demons.any((d) => d.name == name)) demonWins++;
    hull += r.hull;
  }
  return (
    wins: wins,
    hull: hull / gauntlet.length,
    bosses: bosses,
    demons: demonWins,
  );
}

String show(Score s) =>
    '${s.wins}/${gauntlet.length} won (bosses ${s.bosses}/3, demons '
    '${s.demons}/${demons.length}), mean hull left ${s.hull.round()}';

void main() {
  final candidates = [...lateSpecials, ...hellRelics];
  for (final MapEntry(key: name, value: (slots, hold)) in fullBuilds.entries) {
    final base = score(slots, hold);
    print('$name: ${show(base)}');
    for (final card in candidates) {
      // Put it in place of any card, then try every swap of two cards, so
      // a link can have its triangle arranged around it.
      Score? best;
      List<String?>? bestSlots;
      for (var d = 0; d < slots.length; d++) {
        final placed = [...slots]..[d] = card.id;
        for (var i = 0; i < slots.length; i++) {
          for (var j = i; j < slots.length; j++) {
            final tried = [...placed];
            final t = tried[i];
            tried[i] = tried[j];
            tried[j] = t;
            final s = score(tried, hold);
            if (best == null ||
                s.wins > best.wins ||
                (s.wins == best.wins && s.hull > best.hull)) {
              best = s;
              bestSlots = tried;
            }
          }
        }
      }
      final dropped = [...slots];
      for (final id in bestSlots!) {
        dropped.remove(id);
      }
      final gain = best!.wins - base.wins;
      print(
        '  ${card.name.padRight(26)} for ${dropped.join(', ')}: '
        '${gain >= 0 ? '+' : ''}$gain wins, hull ${best.hull - base.hull >= 0 ? '+' : ''}'
        '${(best.hull - base.hull).round()}   ${show(best)}',
      );
    }
  }
}
