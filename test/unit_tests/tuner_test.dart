import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/combat.dart';
import 'package:blue_bog/game_engine/combat/equipment.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';
import 'package:flutter_test/flutter_test.dart';

Combatant ship(List<String?> slots, {int hull = 100000}) => Combatant(
  name: 'ship',
  loadout: CombatLoadout([...slots, ...List.filled(9 - slots.length, null)]),
  baseHull: hull,
);

int percentOf(String id) => (equipmentById(id).action! as Tune).percent;

void main() {
  // A tuner in the bottom left of a triangle works on its top.
  group('the tuner', () {
    test('reaches the card clockwise from it, if that card charges', () {
      final gear = [
        for (final id in ['laser_1', 'tuner_1', 'plating_1']) equipmentById(id),
        ...List.filled(6, null),
      ];
      expect(linkTargets(gear, 1), [0]);
      // From the top it would reach the plating, which never charges.
      gear[0] = equipmentById('tuner_1');
      expect(linkTargets(gear, 0), isEmpty);
    });

    test('charges slowly, and does nothing in a quick fight', () {
      final quick = fight(ship(['laser_2', 'tuner_1']), ship([], hull: 200));
      expect(quick.seconds, lessThan(equipmentById('tuner_1').cooldown!));
      expect(quick.tuned, everyElement(0));
    });

    test('in a long fight it speeds its card up at once, every charge', () {
      final r = fight(ship(['laser_1', 'tuner_1']), ship([]));
      final tunes = r.events.where((e) => e.kind == CombatEventKind.tuned);
      expect(tunes.map((e) => e.time), [20, 40, 60]);
      expect(tunes.every((e) => e.slot == 0), isTrue);
      expect(r.tuned[0], 3 * percentOf('tuner_1'));
      // A Super tuner doubles the laser's fire rate within the fight.
      final fast = fight(ship(['laser_1', 'tuner_3']), ship([]));
      final plain = fight(ship(['laser_1']), ship([]));
      expect(fast.tuned[0], maxTune);
      expect(fast.shots[0], greaterThan(plain.shots[0] * 1.5));
    });

    test('merged tuners charge sooner and tune harder', () {
      final tiers = [
        for (final t in [1, 2, 3]) equipmentById('tuner_$t'),
      ];
      expect(tiers[1].cooldown, lessThan(tiers[0].cooldown!));
      expect(tiers[2].cooldown, lessThan(tiers[1].cooldown!));
      expect(percentOf('tuner_2'), greaterThan(percentOf('tuner_1')));
      expect(percentOf('tuner_3'), greaterThan(percentOf('tuner_2')));
    });

    test('stops at twice as fast', () {
      final r = fight(ship(['laser_1~48', 'tuner_3']), ship([]));
      expect(r.tuned[0], maxTune - 48);
      final tunes = r.events.where((e) => e.kind == CombatEventKind.tuned);
      expect(tunes.single.value, 2);
      // A card tuned all the way leaves the tuner nothing to work on.
      final gear = [
        for (final id in ['laser_1~50', 'tuner_1']) equipmentById(id),
        ...List.filled(7, null),
      ];
      expect(linkTargets(gear, 1), isEmpty);
    });
  });

  group('tuning kept for good', () {
    test('is written into the id, with tags and growth', () {
      const id = 'laser_1#hellish+30~20';
      final card = equipmentById(id);
      expect(card.tuned, 20);
      expect(card.grown, 30);
      expect(card.has(CardTag.hellish), isTrue);
      expect(card.cooldown, equipmentById('laser_1').cooldown);
      expect(card.chargeTime, closeTo(card.cooldown! * 0.8, 0.05));
      expect(baseId(id), 'laser_1');
      expect(grownBy(id), 30);
      expect(tunedBy(id), 20);
      expect(grownId(id, 5), 'laser_1#hellish+35~20');
      expect(tunedId('laser_1+30', 10), 'laser_1+30~10');
      expect(tunedId('laser_1', 80), 'laser_1~$maxTune');
      expect(taggedId('laser_1+30~20', {CardTag.hellish}), id);
    });

    test('a tuned card charges faster from the start of every fight', () {
      final tuned = cooldownSeconds(CombatLoadout.of(['laser_1~50']));
      final plain = cooldownSeconds(CombatLoadout.of(['laser_1']));
      expect(tuned[0], closeTo(plain[0]! / 2, 0.1));
    });

    test('the loadout keeps what a fight tuned', () {
      final l = Loadout(
        slots: ['laser_1~8', 'tuner_1', ...List.filled(7, null)],
      );
      final lines = l.keepGrowth(List.filled(9, 0), tuned: [8, 0, 0]);
      expect(l.slots[0], 'laser_1~16');
      expect(lines.single, contains('16% faster'));
    });

    test('merging keeps the best tuning of the three', () {
      final l =
          Loadout(slots: ['laser_1~20', null, null, ...List.filled(6, null)])
            ..add('laser_1~8')
            ..add('laser_1');
      expect(l.all, ['laser_2~20']);
    });
  });
}
