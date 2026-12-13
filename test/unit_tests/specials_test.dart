import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/brawl/brawl_events.dart';
import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/combat.dart';
import 'package:blue_bog/game_engine/combat/equipment.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';
import 'package:blue_bog/game_engine/market.dart';
import 'package:blue_bog/game_engine/rng.dart';
import 'package:blue_bog/game_engine/run_state.dart';
import 'package:flutter_test/flutter_test.dart';

const engine = BrawlEngine();

/// A ship with cards in exactly the slots given.
Combatant at(
  Map<int, String> cards, {
  int hull = 100000,
  int? start,
  String name = 'ship',
}) => Combatant(
  name: name,
  loadout: CombatLoadout([for (var i = 0; i < 9; i++) cards[i]]),
  baseHull: hull,
  hull: start,
);

Combatant dummy([Map<int, String> cards = const {}]) =>
    at(cards, name: 'target');

List<CombatEvent> hits(CombatResult r, int side, int slot) => [
  for (final e in r.events)
    if (e.side == side && e.slot == slot && e.kind != CombatEventKind.repaired)
      e,
];

int damageOf(String id) => equipmentById(id).damage!;

void main() {
  group('links', () {
    test('clockwise runs top, bottom right, bottom left in each triangle', () {
      expect(
        [for (var i = 0; i < 9; i++) clockwise(i)],
        [
          2, 0, 1, 5, 3, 4, 8, 6, 7, //
        ],
      );
    });

    test('a mirror process fires the card clockwise from it twice', () {
      final plain = fight(at({2: 'laser_1'}), dummy());
      final echoed = fight(
        at({0: 'special_mirror_process', 2: 'laser_1'}),
        dummy(),
      );
      // The last echo may fall past the time limit.
      expect(
        hits(echoed, 0, 2).length,
        inInclusiveRange(
          2 * hits(plain, 0, 2).length - 1,
          2 * hits(plain, 0, 2).length,
        ),
      );
      final [first, second, ...] = hits(echoed, 0, 2);
      expect(second.time - first.time, closeTo(0.2, 1e-9));
    });

    test('a link with nothing clockwise from it does nothing', () {
      final gear = [
        equipmentById('special_mirror_process'),
        equipmentById('laser_1'),
        ...List<Equipment?>.filled(7, null),
      ];
      expect(linkTargets(gear, 0), isEmpty);
      final r = fight(at({0: 'special_mirror_process', 1: 'laser_1'}), dummy());
      final plain = fight(at({1: 'laser_1'}), dummy());
      expect(hits(r, 0, 1).length, hits(plain, 0, 1).length);
    });

    test('a counting frame on top multiplies every third shot below it', () {
      final r = fight(
        at({0: 'special_counting_frame', 1: 'laser_1', 2: 'laser_1'}),
        dummy(),
      );
      final d = damageOf('laser_1');
      final x = (equipmentById('special_counting_frame').link! as CountingFrame)
          .times;
      expect(hits(r, 0, 1).take(6).map((e) => e.value), [
        d, d, x * d, d, d, x * d, //
      ]);
      final below = fight(
        at({1: 'special_counting_frame', 0: 'laser_1', 2: 'laser_1'}),
        dummy(),
      );
      expect(hits(below, 0, 0).map((e) => e.value).toSet(), {d});
    });

    test('a yoke drives a matched pair harder and faster', () {
      final plain = fight(at({1: 'laser_1', 2: 'laser_1'}), dummy());
      final yoked = fight(
        at({0: 'special_bhrun_yoke', 1: 'laser_1', 2: 'laser_1'}),
        dummy(),
      );
      expect(hits(yoked, 0, 1).first.value, damageOf('laser_1') * 125 ~/ 100);
      expect(hits(yoked, 0, 1).length, greaterThan(hits(plain, 0, 1).length));
      final odd = fight(
        at({0: 'special_bhrun_yoke', 1: 'laser_1', 2: 'lance_1'}),
        dummy(),
      );
      expect(hits(odd, 0, 1).first.value, damageOf('laser_1'));
    });

    test('a whetstone hones the weapon clockwise from it for good', () {
      final l = Loadout(
        slots: [
          'special_gor_whetstone',
          null,
          'laser_2',
          ...List.filled(6, null),
        ],
      );
      final lines = l.keepGrowth([0, 0, 5, 0, 0, 0, 0, 0, 0]);
      final percent =
          (equipmentById('special_gor_whetstone').link! as Hone).percent;
      final gain = damageOf('laser_2') * percent ~/ 100;
      expect(l.slots[2], 'laser_2+$gain');
      expect(lines.single, contains('whetstone'));
      // Growth on growth: the next fight hones the base damage again.
      l.keepGrowth([0, 0, 5, 0, 0, 0, 0, 0, 0]);
      expect(l.slots[2], 'laser_2+${2 * gain}');
    });
  });

  group('the Fuel Rats\' flamer', () {
    test('burns straight through a demon\'s defences', () {
      final r = fight(
        at({0: 'special_rat_flamer'}),
        dummy({0: 'teeth_1', 1: 'shield_3'}),
      );
      final first = hits(r, 0, 0).first;
      expect(first.kind, CombatEventKind.flameHit);
      expect(
        first.value,
        (equipmentById('special_rat_flamer').action! as Flame).vsHell,
      );
    });

    test('is a weak laser against anything not of Hell', () {
      final r = fight(at({0: 'special_rat_flamer'}), dummy({1: 'shield_3'}));
      final flamer = equipmentById('special_rat_flamer');
      expect(hits(r, 0, 0), isNotEmpty);
      for (final e in hits(r, 0, 0)) {
        expect(e.value ?? 0, lessThanOrEqualTo(flamer.damage!));
      }
    });

    test('won\'t fire beside a Hellish card, and can\'t be made Hellish', () {
      final r = fight(
        at({0: 'special_rat_flamer', 4: 'laser_1#hellish'}),
        dummy(),
      );
      expect(hits(r, 0, 0), isEmpty);
      expect(hits(r, 0, 4), isNotEmpty);
      expect(
        equipmentById('special_rat_flamer').canTake(CardTag.hellish),
        isFalse,
      );
    });
  });

  group('Hell\'s relics', () {
    test('the soul furnace feeds its user', () {
      final r = fight(at({0: 'relic_soul_furnace'}, start: 1000), dummy());
      expect(
        r.events.where(
          (e) =>
              e.side == 0 && e.slot == 0 && e.kind == CombatEventKind.repaired,
        ),
        isNotEmpty,
      );
    });

    test('the behemoth heart gives one second wind below a third', () {
      final heart = at({0: 'relic_behemoth_heart'}, hull: 2000, name: 'heart');
      final r = fight(at({0: 'laser_3', 1: 'laser_3', 2: 'laser_3'}), heart);
      final winds = [
        for (final e in r.events)
          if (e.side == 1 &&
              e.kind == CombatEventKind.repaired &&
              (e.value ?? 0) > 100)
            e,
      ];
      expect(winds, hasLength(1));
      expect(
        winds.single.value,
        closeTo(heart.maxHull ~/ 2, heart.maxHull * 0.1),
      );
    });

    test('the devourer\'s jaw slows the enemy\'s guns', () {
      final slow = fight(at({0: 'relic_devourers_jaw'}), at({0: 'laser_1'}));
      final normal = fight(at({0: 'plating_1'}), at({0: 'laser_1'}));
      expect(hits(slow, 1, 0).length, lessThan(hits(normal, 1, 0).length));
    });

    test('the chewer\'s tooth bites through a duelling ward', () {
      final r = fight(
        at({0: 'relic_chewers_tooth'}),
        dummy({0: 'gor_duelling_ward'}),
      );
      expect(
        hits(r, 0, 0).map((e) => e.kind),
        everyElement(CombatEventKind.hellfireHit),
      );
    });
  });

  group('brawl', () {
    test('specials fill a shop only when asked to, each once', () {
      final m = Market.roll(
        'orcha',
        GameRng(1),
        1,
        stock: brawlFamilies,
        time: specialsFrom,
        specials: lateSpecials,
        specialOdds: 1,
      );
      final ids = [for (final o in m.offers) o.cardId];
      for (final e in lateSpecials) {
        expect(ids.where((id) => id == e.id), hasLength(1), reason: e.id);
      }
    });

    test('shops stock specials only late, and never one the ship has', () {
      Set<String> seen(int round) {
        var s = engine.start(Species.tern, seed: 4).clone()
          ..round = round
          ..credits = 1 << 40;
        s.loadout.slots[8] = 'special_mirror_process';
        final found = <String>{};
        for (var i = 0; i < 400; i++) {
          s = engine.reroll(s);
          for (final o in s.market.offers) {
            if (equipmentById(o.cardId).family.startsWith('special_')) {
              found.add(o.cardId);
            }
          }
        }
        return found;
      }

      expect(seen(specialsFrom - 1), isEmpty);
      final late = seen(specialsFrom);
      expect(late, isNotEmpty);
      expect(late, isNot(contains('special_mirror_process')));
    });

    test(
      'Hell eats more of the hull and sends worse demons the longer you stay',
      () {
        BrawlState hell(int turns) =>
            engine.start(Species.tern, seed: 9).clone()
              ..round = 12
              ..inHell = true
              ..hellTurns = turns;
        expect(
          engine.corrosion(hell(10)),
          greaterThan(engine.corrosion(hell(1))),
        );
        expect(
          engine.demonFor(hell(4), 0).hull,
          greaterThan(engine.demonFor(hell(1), 0).hull),
        );
        // Even a dive at fight 3 meets demons of the mid game.
        final early = engine.start(Species.tern, seed: 9).clone()..round = 3;
        expect(
          engine.demonLevel(early),
          greaterThanOrEqualTo(BrawlEngine.hellFloor),
        );
      },
    );

    test('a hoard always yields a relic, and comes from the second turn', () {
      final hoard = brawlEventsById['hell_hoard']!;
      BrawlState s(int turns) => engine.start(Species.tern, seed: 2).clone()
        ..inHell = true
        ..hellTurns = turns
        ..event = 'hell_hoard';
      expect(hoard.condition!(s(1)), isFalse);
      expect(hoard.condition!(s(2)), isTrue);
      for (var seed = 0; seed < 6; seed++) {
        final start = s(2)..rngState = seed;
        final took = engine.choose(start, 0);
        final got = [...took.loadout.all, ...took.wreckage].map(baseId);
        expect(
          hellRelics.where((e) => got.contains(e.id)),
          hasLength(1),
          reason: 'seed $seed',
        );
      }
    });

    test('the herald always carries a relic', () {
      final s = engine.start(Species.tern, seed: 7).clone()
        ..round = 20
        ..hullUpgrades = 8
        ..humans = HumanResources(count: 250, loyalty: 70, drift: 0)
        ..loadout = Loadout(
          // The Hell Clock build: Hell's own weapons are the way to beat
          // its demons.
          slots: [
            'laser_3#hellish',
            'lance_3#hellish',
            'rail_3#hellish',
            'teleporter_3#hellish',
            'hell_clock',
            'fabricator_3#hellish',
            'shield_3#hellish',
            'plating_3',
            'plating_3',
          ],
          cargo: 'cargo_pod_2',
          hold: ['teleport_charges_3', 'feedstock_3'],
          colony: ['habitat_2', ...List.filled(8, null)],
        )
        ..inHell = true
        ..hellTurns = 1
        ..event = 'hell_herald';
      final fought = engine.proceed(
        engine.choose(s..hull = s.stats.maxHull, 0),
      );
      expect(fought.lastCombat!.result.outcome, CombatOutcome.win);
      final got = [...fought.loadout.all, ...fought.wreckage].map(baseId);
      expect(hellRelics.any((e) => got.contains(e.id)), isTrue);
    });

    test('a late special or a relic counts toward a full build', () {
      final l = Loadout(
        slots: [
          'special_mirror_process',
          'relic_behemoth_heart',
          ...List.filled(7, 'plating_3'),
        ],
      );
      final s = engine.start(Species.tern, seed: 1).clone()..loadout = l;
      expect(s.hasFullBuild, isTrue);
      l.slots[0] = 'plating_2';
      expect(s.hasFullBuild, isFalse);
    });
  });
}
