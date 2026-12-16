import 'dart:math';

import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/brawl/brawl_events.dart';
import 'package:blue_bog/game_engine/brawl/brawl_outcomes.dart';
import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/combat.dart';
import 'package:blue_bog/game_engine/combat/equipment.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';
import 'package:blue_bog/game_engine/engine.dart' show IllegalMove;
import 'package:blue_bog/game_engine/market.dart';
import 'package:blue_bog/game_engine/rng.dart';
import 'package:blue_bog/game_engine/run_state.dart';
import 'package:flutter_test/flutter_test.dart';

const engine = BrawlEngine();

void main() {
  test('no human or map-only cards in a brawl', () {
    for (final species in Species.values) {
      final s = engine.start(species, seed: 3);
      for (final id in [
        ...s.loadout.all,
        for (final o in s.market.offers) o.cardId,
      ]) {
        expect(
          brawlExcludedFamilies,
          isNot(contains(equipmentById(id).family)),
          reason: '${species.name}: $id',
        );
      }
    }
  });

  test('every brawl station is a full market', () {
    final s = engine.start(Species.tern, seed: 1);
    expect(s.market.tradingPost, isFalse);
    expect(s.market.offers, hasLength(Market.size));
  });

  test('the median price sits between the cheapest and dearest station', () {
    final s = engine.start(Species.tern, seed: 7);
    final grain = equipmentById('goods_grain');
    final prices = [
      for (final id in brawlStations.keys) commodityPrice(grain, id, s.seed),
    ];
    final median = engine.median(s, grain.id);
    expect(
      median,
      greaterThanOrEqualTo(prices.reduce((a, b) => a < b ? a : b)),
    );
    expect(median, lessThanOrEqualTo(prices.reduce((a, b) => a > b ? a : b)));
    expect(engine.median(s, 'laser_1'), equipmentById('laser_1').price);
  });

  test('leaving a station brings an event, then a dock', () {
    for (var seed = 0; seed < 40; seed++) {
      final s = engine.start(Species.tern, seed: seed);
      final out = engine.launch(s);
      expect(out.currentEvent, isNotNull);
      expect(out.docked, isFalse);
      expect(() => engine.buy(out, 0), throwsA(isA<IllegalMove>()));
      final chosen = engine.choose(out, _staysOut(out));
      expect(chosen.result, isNotNull);
      final docked = _landed(engine.proceed(chosen));
      expect(docked.docked, isTrue);
      expect(docked.round, 2);
      expect(docked.station, isNot(s.station));
      expect(s.round, 1, reason: 'the old state is untouched');
    }
  });

  test('the Bhrun start with the biggest hold and the toughest ship', () {
    const engine = BrawlEngine();
    final ships = {
      for (final species in Species.values)
        species: engine.start(species, seed: 1),
    };
    final bhrun = ships[Species.bhrun]!;
    expect(bhrun.loadout.cargo, 'cargo_pod_3');
    for (final MapEntry(key: species, value: s) in ships.entries) {
      if (species == Species.bhrun) continue;
      expect(bhrun.loadout.holdCapacity, greaterThan(s.loadout.holdCapacity));
      expect(bhrun.stats.maxHull, greaterThan(s.stats.maxHull));
    }
  });

  group('the human colony', () {
    test('a brawl starts with the species\' colony aboard', () {
      for (final species in Species.values) {
        final s = engine.start(species, seed: 1);
        expect(s.humans.count, species.startingHumans);
        expect(s.stats.housing, greaterThanOrEqualTo(s.humans.count));
        expect(s.loadout.colony, contains('habitat_2'));
      }
    });

    test('docking grows the colony and pays its businesses', () {
      var docks = 0;
      for (var seed = 0; seed < 20; seed++) {
        final s = engine.start(Species.tern, seed: seed);
        s.loadout.add('shop_2');
        final out = engine.launch(s);
        final docked = _landed(
          engine.proceed(engine.choose(out, _staysOut(out))),
        );
        if (docked.lost) continue;
        docks++;
        expect(docked.humans.count, greaterThan(s.humans.count));
        expect(docked.log, contains(startsWith('The colony')));
      }
      expect(docks, greaterThan(10));
    });

    test('selling the housing sends the humans away', () {
      final s = engine.start(Species.gor, seed: 2);
      final habitat = s.loadout.colony.indexOf('habitat_2');
      final after = engine.sell(s, ColonySpot(habitat));
      expect(after.humans.count, 0);
      expect(after.log, contains(contains('left the colony')));
    });
  });

  test('selling the last pod keeps the one crate aboard', () {
    final s = engine.start(Species.al, seed: 4);
    expect(s.loadout.cargo, 'cargo_pod_1');
    expect(s.loadout.hold, ['feedstock_1']);
    final after = engine.sell(s, const CargoSpot());
    expect(after.loadout.cargo, isNull);
    expect(after.loadout.slots, contains('feedstock_1'));
  });

  test('the enemies keep getting harder', () {
    for (var seed = 0; seed < 20; seed++) {
      expect(
        brawlEnemy(20, seed).hull,
        greaterThan(brawlEnemy(1, seed).hull * 5),
      );
    }
  });

  test('late enemies grow every fight, without a wall', () {
    int tiers(EnemyTemplate e) => [
      ...e.loadout.slots.whereType<String>(),
      ...e.loadout.hold,
    ].fold(0, (t, id) => t + equipmentById(id).tier.index);
    for (final ship in [...brawlPools.last, ...lateArrivals]) {
      for (var r = openingFights + 2; r <= brawlFinalFight; r++) {
        final now = brawlScaled(ship, r);
        final before = brawlScaled(ship, r - 1);
        expect(now.hull, greaterThan(before.hull), reason: '${ship.name} $r');
        // At most one card a tier per fight.
        expect(tiers(now) - tiers(before), inInclusiveRange(0, 1));
      }
      // By the final fight they carry mostly Super cards.
      final cards = brawlScaled(
        ship,
        brawlFinalFight,
      ).loadout.slots.whereType<String>().map(equipmentById);
      expect(
        cards.where((c) => c.tier == Tier.superior).length,
        greaterThan(cards.where((c) => c.tier != Tier.unique).length / 2),
        reason: ship.name,
      );
    }
  });

  test('late scrap pays for the ship, not its growth', () {
    final early = brawlScrap(1200, openingFights);
    final late = brawlScrap(
      (1200 * brawlHullScale(brawlFinalFight)).round(),
      brawlFinalFight,
    );
    expect(late, closeTo(early, 2));
  });

  test('salvage comes out of a wreck a tier lower', () {
    expect(BrawlEngine.battered('laser_3'), 'laser_2');
    expect(BrawlEngine.battered('missiles_2'), 'missiles_1');
    expect(BrawlEngine.battered('shield_1'), 'shield_1');
  });

  test('the same ship never comes up twice in a row', () {
    for (var seed = 0; seed < 50; seed++) {
      for (var r = 2; r <= 20; r++) {
        expect(brawlEnemy(r, seed).name, isNot(brawlEnemy(r - 1, seed).name));
      }
    }
  });

  test('late brawls meet more than the dreadnought', () {
    final names = {
      for (var seed = 0; seed < 20; seed++)
        for (var r = 11; r <= 30; r++) brawlEnemy(r, seed).name,
    };
    expect(names.length, brawlPools.last.length + lateArrivals.length);
  });

  test('elites come up once, and only in their window', () {
    final s = engine.start(Species.gor, seed: 1);
    bool open(String id) => brawlEventsById[id]!.condition!(s);
    for (final (id, from, to) in [
      ('shakedown', 4, 5),
      ('gor_duel', 8, 10),
      ('unmerged_foundry', 11, 14),
    ]) {
      s
        ..flags.clear()
        ..round = from - 1;
      expect(open(id), isFalse);
      s.round = from;
      expect(open(id), isTrue);
      s.round = to + 1;
      expect(open(id), isFalse);
      s
        ..round = to
        ..flags.add(id);
      expect(open(id), isFalse);
    }
  });

  test('every elite fight, and every final boss, pays a unique trophy', () {
    final elites = [
      for (final e in brawlEvents)
        for (final c in e.choices)
          for (final o in c.outcomes)
            for (final f in o.effects.whereType<Fight>())
              if (f.winCards.isNotEmpty) f,
    ];
    expect(
      {for (final f in elites) f.special},
      {
        SpecialEnemy.lastVote,
        SpecialEnemy.gorChampion,
        SpecialEnemy.unmergedFoundry,
        SpecialEnemy.satan,
        SpecialEnemy.idunFlagship,
        SpecialEnemy.uploadedFlagship,
      },
    );
    for (final f in elites) {
      expect(f.special, isNotNull);
      for (final id in f.winCards) {
        expect(equipmentById(id).tier, Tier.unique);
      }
    }
  });

  test('Nobody boards at 40 seconds, and the captain is lost', () {
    final r = fight(
      Combatant(name: 'you', loadout: CombatLoadout.of(['shield_3'])),
      Combatant(name: 'Nobody', loadout: SpecialEnemy.nobody.template.loadout),
      tractorBeam: true,
    );
    expect(r.outcome, CombatOutcome.loss);
    expect(r.seconds, 40);
    expect(r.events.last.kind, CombatEventKind.boarded);
  });

  test('beating Nobody pays well, but his teleporter stays his', () {
    const id = 'nobody_boarding_teleporter';
    var wins = 0;
    for (var seed = 0; seed < 40; seed++) {
      // A Nobody who didn't do his homework: this is about the pay.
      final s = engine.start(Species.tern, seed: seed)
        ..round = 9
        ..event = 'nobody'
        ..nobodyKit = nobodyShip(['plating'], Tier.basic, 300)
        ..loadout = (Loadout()
          ..add('teleporter_3')
          ..add('teleport_charges_3'));
      final after = engine.proceed(engine.choose(s, 1));
      if (after.lost) continue;
      wins++;
      expect(after.loadout.all, isNot(contains(id)));
      expect(after.flags, contains('nobody'));
    }
    expect(wins, greaterThan(0));
  });

  group('Nobody\'s homework', () {
    /// A ship for [species] at fight 9 with [slots] in its triforce.
    BrawlState ship(
      List<String> slots, {
      Species species = Species.bhrun,
      List<String> hold = const [],
    }) {
      final s = engine.start(species, seed: 3).clone()
        ..round = 9
        ..loadout = Loadout(
          slots: [...slots, ...List.filled(9 - slots.length, null)],
          cargo: 'cargo_pod_2',
          hold: [...hold],
          colony: ['habitat_2', ...List.filled(8, null)],
        );
      return s..hull = s.stats.maxHull;
    }

    List<String> kit(BrawlState s) => [
      for (final id in prepareNobody(s).loadout.slots.whereType<String>())
        if (id != boardingTeleporter.id) equipmentById(id).family,
    ];

    test('he brings his training first, whatever the ship', () {
      for (final species in Species.values) {
        final s = ship(
          ['laser_1', 'missiles_1'],
          species: species,
          hold: ['missile_crate_1'],
        );
        expect(kit(s), contains(nobodyTraining[species]), reason: '$species');
      }
    });

    test('his homework answers what the ship fires', () {
      expect(
        kit(ship(['laser_2', 'laser_2', 'fire_control_2'])),
        contains('shield'),
      );
      expect(
        kit(
          ship(
            ['missiles_2', 'missiles_2', 'quick_fuzes_2'],
            hold: ['missile_crate_2', 'missile_crate_2'],
          ),
        ),
        contains('fabricator'),
      );
      expect(
        kit(
          ship(
            ['teleporter_2', 'teleporter_2', 'fire_control_2'],
            hold: ['teleport_charges_2', 'teleport_charges_2'],
          ),
        ),
        contains('jammer'),
      );
    });

    test('against Hell\'s fire he brings jammers', () {
      expect(
        kit(ship(['brimstone_2', 'brimstone_2', 'fire_control_2'])),
        contains('jammer'),
      );
    });

    test('his cards come at the tier of the ship\'s best weapon', () {
      Set<Tier> tiers(BrawlState s) => {
        for (final id in prepareNobody(s).loadout.slots.whereType<String>())
          if (id != boardingTeleporter.id) equipmentById(id).tier,
      };
      expect(tiers(ship(['laser_1', 'plating_3'])), {Tier.basic});
      expect(tiers(ship(['laser_1', 'lance_2'])), {Tier.upgraded});
      expect(tiers(ship(['laser_1', 'rail_3'])), {Tier.superior});
    });

    test('nothing he brings speeds up the boarding', () {
      final s = ship(['shield_3', 'plating_3', 'repair_3']);
      final nobody = prepareNobody(s);
      final r = fight(
        Combatant(name: 'you', loadout: s.loadout.forCombat),
        Combatant(name: 'Nobody', loadout: nobody.loadout, baseHull: 300),
        tractorBeam: true,
      );
      expect(r.outcome, CombatOutcome.loss);
      expect(r.seconds, 40);
    });

    test('he prepares as the ship leaves the dock, and sticks to it', () {
      final s = ship(
        ['laser_2', 'laser_2', 'fire_control_2'],
        hold: ['missiles_2', 'missiles_2', 'missile_crate_2'],
      )..humans = const HumanResources(count: 0, loyalty: 50, drift: 0);
      final met = engine.launch(s);
      expect(met.event, 'nobody_abandoned');
      final prepared = met.nobodyKit!;
      // The captain reads his kit and swaps the missiles in.
      var swapped = engine.arrange(met, const HoldSpot(0), const SlotSpot(0));
      final next = swapped.loadout.hold.indexOf('missiles_2');
      swapped = engine.arrange(swapped, HoldSpot(next), const SlotSpot(1));
      expect(swapped.loadout.slots.take(2), ['missiles_2', 'missiles_2']);
      final plan = const Fight(special: SpecialEnemy.nobody);
      expect(identical(engine.enemyFor(swapped, plan), prepared), isTrue);
    });

    test('a weapon he didn\'t prepare for gets through where his target '
        'doesn\'t', () {
      final lasers = ship(['laser_2', 'laser_2', 'fire_control_2']);
      final nobody = prepareNobody(lasers);
      int through(List<String> slots, List<String> hold) {
        final r = fight(
          Combatant(
            name: 'you',
            loadout: CombatLoadout.of(slots, hold: hold),
          ),
          Combatant(name: 'Nobody', loadout: nobody.loadout, baseHull: 1 << 30),
          tractorBeam: true,
        );
        return (1 << 30) +
            Combatant(name: '', loadout: nobody.loadout, baseHull: 0).maxHull -
            r.enemyHull;
      }

      final prepared = through(['laser_2', 'laser_2', 'fire_control_2'], []);
      final surprise = through(
        ['missiles_2', 'missiles_2', 'quick_fuzes_2'],
        ['missile_crate_2', 'missile_crate_2'],
      );
      expect(surprise, greaterThan(prepared * 2));
    });

    test('his sensor report names his cards and what each is for', () {
      final s = ship([
        'laser_2',
        'laser_2',
        'fire_control_2',
      ], species: Species.tern)..event = 'nobody';
      final text = s.currentEvent!.textFor(s);
      expect(text, contains('Shield Array'));
      expect(text, contains('what he always brings against Tern ships'));
      expect(text, contains('boarding teleporter'));
    });

    test('when he\'s hunting, running is a gamble', () {
      var caught = 0, away = 0;
      for (var seed = 0; seed < 40; seed++) {
        final s = engine.start(Species.tern, seed: seed).clone()
          ..humans = const HumanResources(count: 0, loyalty: 50, drift: 0);
        final met = engine.launch(s);
        expect(met.event, 'nobody_abandoned');
        final ran = engine.choose(met, 0);
        if (ran.plannedFight?.special == SpecialEnemy.nobody) {
          caught++;
        } else {
          away++;
          final lost = (met.stats.maxHull * nobodyRunCost).round();
          expect(ran.hull, met.hull - lost);
        }
        expect(ran.flags, contains('nobody'));
      }
      expect(caught, greaterThan(5));
      expect(away, greaterThan(5));
    });
  });

  test('no event, shop or pool can hand out the boarding teleporter', () {
    const id = 'nobody_boarding_teleporter';
    for (final e in brawlEvents) {
      for (final c in e.choices) {
        for (final o in c.outcomes) {
          for (final effect in o.effects) {
            final ids = switch (effect) {
              GainCards(:final ids) => ids,
              GainRandom(:final pool) => pool,
              Fight(:final winCards) => winCards,
              _ => const <String>[],
            };
            expect(ids, isNot(contains(id)), reason: e.id);
          }
        }
      }
    }
    expect([
      for (final f in [...equipmentFamilies, ...hellFamilies])
        for (final t in f.tiers) t.id,
    ], isNot(contains(id)));
  });

  test('a shortage multiplies the price, a glut divides it', () {
    final seen = <SupplyShock>{};
    for (final id in brawlStations.keys) {
      for (var round = 1; round <= 60; round++) {
        final shock = supplyAt(id, 7, round);
        for (final goodId in ['goods_grain', 'goods_ice']) {
          final good = equipmentById(goodId);
          final usual = commodityPrice(good, id, 7);
          final now = commodityPrice(good, id, 7, time: round);
          if (shock?.goodId != goodId) {
            expect(now, usual);
          } else if (shock!.shortage) {
            expect(now, greaterThanOrEqualTo((usual * 2.4).floor()));
          } else {
            expect(now, lessThanOrEqualTo((usual * 0.46).ceil()));
          }
        }
        if (shock != null) seen.add(shock);
      }
    }
    expect(seen, SupplyShock.values.toSet());
  });

  test('supply shocks last a season, then move on', () {
    final seasons = [
      for (var round = 0; round < 90; round += supplySeason)
        supplyAt('orcha', 3, round),
    ];
    expect(seasons.toSet().length, greaterThan(1));
    for (var round = 0; round < 60; round++) {
      expect(
        supplyAt('orcha', 3, round),
        supplyAt('orcha', 3, round - round % supplySeason),
      );
    }
  });

  test('the galactic median ignores supply shocks', () {
    final grain = equipmentById('goods_grain');
    final median = medianPrice(grain, brawlStations.keys, 7);
    final prices = [
      for (final id in brawlStations.keys) commodityPrice(grain, id, 7),
    ]..sort();
    expect(median, inInclusiveRange(prices.first, prices.last));
  });

  test('a hauler\'s cargo is plundered when it is destroyed', () {
    final hauler = brawlPools[1].firstWhere((e) => e.cargo.isNotEmpty);
    expect(hauler.cargo, isNotEmpty);
    expect(hauler.forAct(3).cargo, hauler.cargo);
  });

  test('salvage merged after a fight leaves the replay as it was', () {
    var s = engine.start(Species.tern, seed: 0);
    for (var seed = 0; seed < 200; seed++) {
      s = _fightOnce(engine.start(Species.tern, seed: seed));
      if (s.lastCombat?.salvage.isNotEmpty ?? false) break;
    }
    final record = s.lastCombat!;
    expect(record.salvage, isNotEmpty);
    for (final e in record.result.events) {
      final slots = e.side == 0 ? record.player.slots : record.enemy.slots;
      expect(slots[e.slot], isNotNull);
    }
  });

  group('Hell', () {
    BrawlState inHell(String event, {int turns = 2}) =>
        engine.start(Species.tern, seed: 9).clone()
          ..inHell = true
          ..hellTurns = turns
          ..event = event;

    test('the chewer\'s bite is a way in, and Hell has no shipyard', () {
      var s = engine.start(Species.tern, seed: 1).clone()..event = 'chewer';
      s = engine.choose(s, 1);
      expect(s.inHell, isTrue);
      expect(s.plannedFight, isNull);
      s = engine.proceed(s..hull = 300);
      expect(s.hellTurns, 1);
      expect(s.hull, 300 - BrawlEngine.hellCorrosionMin);
      expect(s.currentEvent!.hell, isTrue);
      expect(engine.repairCost(s), isNull);
      expect(() => engine.reroll(s), throwsA(isA<IllegalMove>()));
    });

    test('every choice the Mourner offers says what it will do', () {
      for (final choice in brawlEventsById['hell_mourner']!.choices) {
        expect(choice.consequence, isNotNull, reason: choice.label);
        expect(choice.outcomes, hasLength(1), reason: 'no dice');
      }
    });

    test('asked for the way home, the Mourner lets you go, and only that', () {
      var s = inHell('hell_mourner')..hull = 50;
      s = _landed(engine.proceed(engine.choose(s, 0)));
      expect(s.lost, isFalse);
      expect(s.loadout.all, isNot(contains('hell_clock')));
      expect(s.inHell, isFalse);
      expect(s.docked, isTrue);
      expect(s.flags, contains(metMourner));
    });

    test(
      'asked for the clock, the Mourner gives it and leaves you in Hell',
      () {
        final s = engine.choose(inHell('hell_mourner')..hull = 50, 1);
        expect(s.lost, isFalse);
        expect(s.hull, 1, reason: 'the climb out is never lethal');
        expect(s.loadout.all, contains('hell_clock'));
        expect(s.flags, containsAll([metMourner, hasHellClock]));
        expect(s.inHell, isTrue);
      },
    );

    test('firing on the Mourner ends the brawl on its own screen', () {
      final s = engine.choose(inHell('hell_mourner'), 2);
      expect(s.lost, isTrue);
      expect(s.ending, isNotNull);
      expect(s.ending!.art, 'hell_mourner');
    });

    test('with no room, the clock takes the cheapest card\'s place', () {
      final s = inHell('hell_mourner');
      while (s.loadout.add('plating_1') != null) {}
      final after = engine.choose(s, 1);
      expect(after.loadout.all, contains('hell_clock'));
    });

    test('the Mourner only turns up once', () {
      final s = inHell('hell_clocks')..flags.add(metMourner);
      final mourner = brawlEventsById['hell_mourner']!;
      expect(mourner.condition!(s), isFalse);
    });

    test('there is one Hell Clock per brawl, from either event', () {
      final found = inHell('hell_clocks')..flags.add(hasHellClock);
      expect(engine.canChoose(found, 1), isFalse, reason: 'no second clock');
      final mourner = inHell('hell_mourner')..flags.add(hasHellClock);
      expect(engine.canChoose(mourner, 0), isTrue, reason: 'the way home');
      expect(engine.canChoose(mourner, 1), isFalse, reason: 'no second clock');
      final fresh = inHell('hell_clocks');
      expect(engine.canChoose(fresh, 1), isTrue);
    });
  });

  group('tags', () {
    test('Hell Brandy can be used to tag a card Hellish, and is used up', () {
      final l = Loadout()
        ..add('laser_1')
        ..add('cargo_pod_1')
        ..add('goods_brandy');
      expect(l.hold, ['goods_brandy']);
      expect(l.use(const HoldSpot(0), const SlotSpot(0)), isTrue);
      expect(l.slots[0], 'laser_1#hellish');
      expect(l.hold, isEmpty);
      final card = equipmentById('laser_1#hellish');
      expect(card.has(CardTag.hellish), isTrue);
      expect(card.name, 'Laser');
      expect(card.damage, 30);
    });

    test('a card can\'t take the same tag twice', () {
      final l = Loadout()
        ..add('brimstone_1')
        ..add('cargo_pod_1')
        ..add('goods_brandy');
      expect(l.canUse(const HoldSpot(0), const SlotSpot(0)), isFalse);
    });

    test('Hell Brandy is rare in shops', () {
      var shops = 0;
      var withBrandy = 0;
      for (var seed = 0; seed < 400; seed++) {
        final s = engine.start(Species.tern, seed: seed);
        shops++;
        if (s.market.offers.any((o) => o.cardId == 'goods_brandy')) {
          withBrandy++;
        }
      }
      // About one shop in eight, against two in three for an ordinary good.
      expect(withBrandy / shops, inInclusiveRange(0.05, 0.25));
    });

    test('Hell Brandy still sells like any commodity', () {
      final brandy = equipmentById('goods_brandy');
      expect(brandy.kind, CardKind.commodity);
      expect(brandy.grantsTag, CardTag.hellish);
    });

    test('a tagged copy merges with plain ones, and keeps the tag', () {
      final l = Loadout()
        ..add('laser_1#hellish')
        ..add('laser_1');
      expect(l.copiesOf('laser_1'), 2);
      l.add('laser_1');
      expect(l.all, ['laser_2#hellish']);
    });

    test('Hell cards are never sold at stations', () {
      for (var seed = 0; seed < 50; seed++) {
        final s = engine.start(Species.gor, seed: seed);
        for (final offer in s.market.offers) {
          expect(equipmentById(offer.cardId).has(CardTag.hellish), isFalse);
        }
      }
    });

    test('hellfire goes through shields but burns the shooter', () {
      final result = fight(
        Combatant(name: 'a', loadout: CombatLoadout.of(['brimstone_1'])),
        Combatant(name: 'b', loadout: CombatLoadout.of(['shield_1'])),
      );
      final first = result.events.firstWhere(
        (e) => e.kind == CombatEventKind.hellfireHit,
      );
      expect(first.value, 32);
      expect(result.hull, lessThan(baseHull));
    });

    test(
      'the Cursed Orb fires every other Hellish-tagged card at the start',
      () {
        final result = fight(
          Combatant(
            name: 'a',
            loadout: CombatLoadout.of(['hell_clock', 'brimstone_1', 'laser_1']),
          ),
          Combatant(name: 'b', loadout: CombatLoadout.of(['laser_1'])),
        );
        final opening = result.events.where((e) => e.time == 0).toList();
        expect(opening, hasLength(1));
        expect(opening.single.kind, CombatEventKind.hellfireHit);
        final plain = result.events.where((e) => e.time == 0 && e.slot == 2);
        expect(plain, isEmpty, reason: 'the plain laser waits its turn');
      },
    );

    test('a Laser tagged Hellish fires at the start with the orb', () {
      final result = fight(
        Combatant(
          name: 'a',
          loadout: CombatLoadout.of(['hell_clock', 'laser_1#hellish']),
        ),
        Combatant(name: 'b', loadout: CombatLoadout.of(['laser_1'])),
      );
      expect(result.events.first.time, 0);
      expect(result.events.first.kind, CombatEventKind.laserHit);
    });

    test('the Hell Clock speeds up Hellish cards, and only them', () {
      final timers = cooldownSeconds(
        CombatLoadout.of(['hell_clock', 'laser_1#hellish', 'laser_1']),
      );
      // A 5 s laser firing half again as often.
      expect(timers[1], closeTo(3.3, 0.05));
      expect(timers[2], 5);
    });

    test('the Hell Clock starts Hellish cards half charged, and only them', () {
      final result = fight(
        Combatant(
          name: 'a',
          loadout: CombatLoadout.of(['hell_clock', 'brimstone_1', 'laser_1']),
        ),
        Combatant(name: 'b', loadout: CombatLoadout.of(['plating_1'])),
      );
      double first(int slot) => result.events
          .firstWhere((e) => e.side == 0 && e.slot == slot && e.time > 0)
          .time;
      // Brimstone fires at the start, then every 5 s / 1.5, from half
      // charged: 1.7 s. The plain laser waits its full 5 s.
      expect(first(1), closeTo(1.7, 0.05));
      expect(first(2), closeTo(5, 0.05));
    });
  });

  group('in transit', () {
    /// Fights once from [s], choosing the first option that stays out of
    /// Hell, and returns the state just after the fight.
    BrawlState afterFight(BrawlState s) {
      final out = engine.launch(s);
      return engine.proceed(engine.choose(out, _staysOut(out)));
    }

    test('something happens in transit after some fights, not all', () {
      var transits = 0, docks = 0;
      for (var seed = 0; seed < 60; seed++) {
        final s = afterFight(engine.start(Species.tern, seed: seed));
        if (s.lost) continue;
        if (s.inTransit) {
          transits++;
          expect(s.currentEvent!.aftermath, isTrue);
          expect(s.docked, isFalse);
          final docked = engine.proceed(engine.choose(s, 0));
          expect(docked.docked, isTrue, reason: 'one event, then the dock');
        } else {
          docks++;
          expect(s.docked, isTrue);
        }
      }
      expect(transits, greaterThan(5));
      expect(docks, greaterThan(transits));
    });

    test('the war for Neo Terra starts the draft at fight 5', () {
      final s = engine.start(Species.tern, seed: 2).clone()..round = 5;
      final war = afterFight(s);
      if (war.lost) return;
      expect(war.event, 'neo_terra_war');
      final docked = engine.proceed(engine.choose(war, 0));
      expect(docked.drafted, isTrue);
      expect(docked.log, contains(contains('left for the front')));
    });

    test('veterans come home after a tour, helmets and all', () {
      final s = engine.start(Species.tern, seed: 2).clone()
        ..round = 9
        ..flags.add(draftOn)
        ..counters[draftRoundKey] = 5;
      final veterans = brawlEventsById['veterans_home']!;
      expect(veterans.condition!(s), isTrue);
      final helmet = brawlEventsById['the_helmet']!;
      expect(helmet.condition!(s), isFalse);
      expect(helmet.condition!(s..flags.add('veterans_home')), isTrue);
    });

    test('leaving Hell after a while can bring Hellborn aboard', () {
      final s = engine.start(Species.tern, seed: 2).clone()
        ..leavingHell = true
        ..hellTurns = 3
        ..humans = const HumanResources(count: 100, loyalty: 50, drift: 0);
      final headcount = brawlEventsById['hell_headcount']!;
      expect(headcount.condition!(s), isTrue);
      final lines = <String>[];
      for (final e in headcount.choices.first.outcomes.single.effects) {
        applyBrawlEffect(s, GameRng(1), e, lines);
      }
      expect(s.humans.count, 120);
      expect(s.hellbornCell, 1);
    });

    test('a wrong warp skips the trouble, or drops you in Hell', () {
      var skipped = 0, hell = 0;
      for (var seed = 0; seed < 40; seed++) {
        final s = engine.start(Species.tern, seed: seed).clone()
          ..flags.add('wrong_warp');
        final out = engine.launch(s);
        expect(out.event, 'wrong_warp');
        final after = engine.choose(out, 0);
        expect(after.flags, isNot(contains('wrong_warp')));
        if (after.inHell) {
          hell++;
        } else {
          skipped++;
          expect(after.plannedFight, isNull);
        }
      }
      expect(skipped, greaterThan(hell));
      expect(hell, greaterThan(0));
    });

    test('a colony on strike stops patching the hull', () {
      final s = engine.start(Species.tern, seed: 2).clone()
        ..hull = 200
        ..humans = const HumanResources(count: 200, loyalty: 10, drift: 0)
        ..flags.add(colonyStrike);
      final out = engine.launch(s);
      final docked = engine.proceed(engine.choose(out, _staysOut(out)));
      if (docked.lost || docked.inTransit) return;
      expect(docked.log, isNot(contains(contains('patched'))));
    });

    group('firing on Neo Terra', () {
      /// A ship that beats the defence platform, with a colony that loves
      /// its captain, crossing the exclusion zone's line.
      BrawlState crossing({int seed = 2, int humans = 300}) {
        final s = engine.start(Species.tern, seed: seed).clone()
          ..round = 9
          ..hullUpgrades = 6
          ..event = 'neo_terra'
          ..humans = HumanResources(count: humans, loyalty: 90, drift: 0)
          ..loadout = Loadout(
            slots: [
              'laser_3',
              'laser_3',
              'fire_control_3',
              'jammer_3',
              'shield_capacitor_3',
              'shield_3',
              'plating_3',
              'plating_3',
              'shield_3',
            ],
            colony: ['habitat_2', ...List.filled(8, null)],
          );
        return s..hull = s.stats.maxHull;
      }

      BrawlState won({int seed = 2, int humans = 300}) {
        final after = engine.proceed(
          engine.choose(crossing(seed: seed, humans: humans), 1),
        );
        expect(after.lastCombat!.result.outcome, CombatOutcome.win);
        return after;
      }

      test('the choice warns, and winning sets the colony to mutiny', () {
        final cross = brawlEventsById['neo_terra']!.choices[1];
        expect(cross.consequence, contains('turn on you'));
        final s = won();
        expect(s.humans.loyalty, 0);
        expect(s.inTransit, isTrue);
        expect(s.event, 'neo_terra_mutiny');
      });

      test('fighting for the bridge kills the captain, or wins at a cost', () {
        var dead = 0, held = 0;
        for (var seed = 0; seed < 30; seed++) {
          final s = won(seed: seed);
          final after = engine.choose(s, 0);
          if (after.lost) {
            dead++;
            expect(after.ending!.art, 'neo_terra_mutiny');
            continue;
          }
          held++;
          expect(after.humans.count, lessThan(s.humans.count));
          expect(after.humans.loyalty, 0);
          expect(after.flags, contains(colonyStrike));
          final docked = engine.proceed(after);
          expect(docked.docked, isTrue);
          expect(docked.flags, isNot(contains(mutinyDue)));
        }
        expect(dead, greaterThan(0));
        expect(held, greaterThan(0));
      });

      test('cutting the colony loose loses it, and Nobody hears', () {
        final s = engine.choose(won(), 1);
        expect(s.humans.count, 0);
        expect(s.loadout.colony.whereType<String>(), isEmpty);
        expect(s.flags, isNot(contains(colonySeceded)));
        final docked = engine.proceed(s);
        expect(docked.flags, isNot(contains(mutinyDue)));
        expect(engine.launch(docked).event, 'nobody_abandoned');
      });

      test('a ship with no humans aboard has nobody to mutiny', () {
        final s = won(humans: 0);
        expect(s.event, isNot('neo_terra_mutiny'));
        expect(_landed(s).flags, isNot(contains(mutinyDue)));
      });

      test('keeping to the lane costs the colony nothing', () {
        final s = _landed(engine.proceed(engine.choose(crossing(), 0)));
        if (s.lost) return;
        expect(s.humans.loyalty, greaterThan(0));
        expect(s.event, isNot('neo_terra_mutiny'));
      });
    });
  });

  group('colony gifts', () {
    BrawlState colony(int loyalty, {int round = 6}) =>
        engine.start(Species.tern, seed: 3).clone()
          ..round = round
          ..humans = HumanResources(count: 250, loyalty: loyalty, drift: 0);
    final gifts = [
      for (final e in brawlEvents)
        if (e.id.startsWith('gift_')) e,
    ];

    test('only a happy colony gives gifts', () {
      for (final gift in gifts) {
        expect(gift.condition!(colony(40)), isFalse, reason: gift.id);
      }
      final content = colony(65)..hull = 300;
      expect(gifts.where((g) => g.condition!(content)), isNotEmpty);
      final devoted = colony(90)..hull = 300;
      expect(
        gifts.where((g) => g.condition!(devoted)).length,
        greaterThan(gifts.where((g) => g.condition!(content)).length),
      );
    });

    test('at most one gift every three fights', () {
      final s = colony(90)..counters['colony_gift'] = 5;
      expect(gifts.where((g) => g.condition!(s)), isEmpty);
      s.round = 8;
      expect(gifts.where((g) => g.condition!(s)), isNotEmpty);
    });

    List<String> apply(BrawlState s, BrawlEffect effect) {
      final lines = <String>[];
      applyBrawlEffect(s, GameRng(1), effect, lines);
      return lines;
    }

    test('spare parts copy a card in the triforce', () {
      final s = colony(70);
      final before = s.loadout.copiesOf('shield_1');
      apply(s, const GainCopy());
      final lasers = s.loadout.all.where((id) => id.startsWith('laser'));
      expect(
        lasers.contains('laser_2') || s.loadout.copiesOf('shield_1') > before,
        isTrue,
      );
    });

    test('ammunition matches a launcher and its tier', () {
      final s = colony(90)..loadout.slots[5] = 'missiles_2';
      s.loadout.hold.clear();
      apply(s, const GainAmmo());
      expect(s.loadout.all, contains('missile_crate_2'));
    });

    test('shipwrights add a hull upgrade for good', () {
      final s = colony(90);
      final max = s.stats.maxHull;
      apply(s, const HullUpgrade());
      expect(s.stats.maxHull, max + ShipStats.hullPerUpgrade);
    });

    test('the volunteers come up between the station and the fight', () {
      final volunteers = brawlEventsById['gift_boarders']!;
      expect(volunteers.aftermath, isFalse, reason: 'not in transit');
      expect(volunteers.hell, isFalse);
      // Launching a devoted colony's ship turns them up for some seeds,
      // and taking them up boards the very fight that follows.
      var offered = 0;
      for (var seed = 0; seed < 200 && offered < 3; seed++) {
        final out = engine.launch(colony(90)..rngState = seed);
        if (out.currentEvent?.id != volunteers.id) continue;
        offered++;
        final chosen = engine.choose(out, 0);
        expect(chosen.flags, contains(boardingParty));
        final fought = engine.proceed(chosen);
        expect(fought.lastCombat, isNot(out.lastCombat));
        expect(
          fought.lastCombat!.result.snapshots.first.hull[1],
          (fought.lastCombat!.enemyMaxHull * boardedHull).round(),
        );
      }
      expect(offered, greaterThan(0));
    });

    test('pirates turn up a hidden choice for a ship with a hospital', () {
      BrawlState pirates({required bool hospital}) {
        final s = colony(60)..event = 'shakedown';
        if (hospital) s.loadout.colony[1] = 'hospital_1';
        return s;
      }

      int option(BrawlState s) => s.currentEvent!.choices.indexWhere(
        (c) => c.label == 'Show them the hospital',
      );
      final without = pirates(hospital: false);
      expect(engine.shows(without, option(without)), isFalse);
      expect(engine.canChoose(without, option(without)), isFalse);

      final s = pirates(hospital: true);
      expect(engine.shows(s, option(s)), isTrue);
      final chosen = engine.choose(s, option(s));
      expect(chosen.plannedFight, isNull, reason: 'they wave you off');
      expect(chosen.humans.loyalty, 64);
      expect(chosen.flags, contains('shakedown'));
      final after = engine.proceed(chosen);
      expect(after.lastCombat, s.lastCombat, reason: 'no fight');
    });

    test('a boarding party holes the next enemy before the fight', () {
      var fights = 0;
      for (var seed = 0; seed < 20; seed++) {
        final s = colony(90)
          ..rngState = seed
          ..flags.add(boardingParty);
        final out = engine.launch(s);
        final fought = engine.proceed(engine.choose(out, _staysOut(out)));
        final record = fought.lastCombat;
        if (record == null) continue;
        fights++;
        expect(fought.flags, isNot(contains(boardingParty)));
        expect(
          record.result.snapshots.first.hull[1],
          (record.enemyMaxHull * boardedHull).round(),
        );
      }
      expect(fights, greaterThan(0));
    });
  });

  group('the end', () {
    String h(String id) => '$id#hellish';

    /// The author's god run, rebuilt: a full build, with a colony that
    /// likes its captain unless told otherwise.
    BrawlState godRun({int round = 20, int loyalty = 70}) {
      final s = engine.start(Species.tern, seed: 7).clone()
        ..round = round
        ..hullUpgrades = 8
        ..humans = HumanResources(count: 250, loyalty: loyalty, drift: 0)
        ..loadout = Loadout(
          slots: [
            h('laser_3'),
            h('lance_3'),
            h('rail_3'),
            h('teleporter_3'),
            'hell_clock',
            h('fabricator_3'),
            h('shield_3'),
            'plating_3',
            'plating_3',
          ],
          cargo: 'cargo_pod_2',
          hold: ['teleport_charges_3', 'feedstock_3'],
          colony: ['habitat_2', ...List.filled(8, null)],
        );
      return s..hull = s.stats.maxHull;
    }

    BrawlState fightIt(BrawlState s) => engine.proceed(engine.choose(s, 0));

    test('a full build sets its flag the first time, and says so', () {
      final s = godRun();
      expect(s.flags, isNot(contains(fullBuild)));
      final launched = engine.launch(s);
      expect(launched.flags, contains(fullBuild));
      expect(launched.log.join(), contains('Every slot'));

      final short = godRun()..loadout.slots[0] = 'laser_2';
      expect(engine.launch(short).flags, isNot(contains(fullBuild)));
    });

    test('a full build draws the herald in Hell, sooner and more often', () {
      final herald = brawlEventsById['hell_herald']!;
      final s = godRun()
        ..inHell = true
        ..hellTurns = 1;
      expect(herald.condition!(s), isFalse);
      expect(herald.weight!(s), 1);
      s.flags.add(fullBuild);
      expect(herald.condition!(s), isTrue);
      expect(herald.weight!(s), greaterThan(4));
    });

    test('killing the herald with a full build brings Satan', () {
      BrawlState herald(BrawlState s) => s
        ..inHell = true
        ..hellTurns = 1
        ..event = 'hell_herald';
      final summoned = fightIt(herald(godRun()..flags.add(fullBuild)));
      expect(summoned.lastCombat!.result.outcome, CombatOutcome.win);
      expect(summoned.flags, contains(satanSummoned));
      expect(summoned.event, 'satan');

      final plain = godRun()..loadout.slots[0] = h('laser_2');
      final ignored = fightIt(herald(plain));
      expect(ignored.lastCombat!.result.outcome, CombatOutcome.win);
      expect(ignored.flags, isNot(contains(satanSummoned)));
      expect(ignored.event, isNot('satan'));
    });

    test('beating Satan wins, then the captain retires or goes on', () {
      final s = godRun()..flags.addAll([fullBuild, satanSummoned]);
      expect(s.nextEnemy.name, 'Satan');
      final met = engine.launch(s);
      expect(met.event, 'satan');
      final fought = fightIt(met);
      expect(fought.lost, isFalse);
      expect(fought.awaitingVerdict, isTrue);
      expect(fought.bossesBeaten, ['Satan']);
      expect(fought.docked, isFalse);
      expect(fought.loadout.all, contains('trophy_broken_seal'));
      expect(() => engine.launch(fought), throwsA(isA<IllegalMove>()));

      final retired = engine.retire(fought);
      expect(retired.retired, isTrue);
      expect(retired.docked, isFalse);

      final onward = engine.goEndless(fought);
      expect(onward.endless, isTrue);
      expect(onward.docked, isTrue);
      // Won already, so fight 27 brings no other final boss.
      final later = onward.clone()..round = brawlFinalFight;
      expect(engine.launch(later).event, isNot('uploaded_flagship'));
    });

    test('at fight 27 a colony that likes you brings the Uploaded', () {
      final early = engine.launch(godRun(round: brawlFinalFight - 1));
      expect(early.event, isNot('uploaded_flagship'));
      // A lasers-and-shields build with no Hell Clock, so nothing fires
      // before the first moment recorded.
      final s = godRun(round: brawlFinalFight);
      s.loadout.slots.setAll(0, [
        'laser_3',
        'laser_3',
        'fire_control_3',
        'shield_3',
        'shield_capacitor_3',
        'shield_3',
        'plating_3',
        'fabricator_3',
        'repair_3',
      ]);
      s.hull = s.stats.maxHull;
      expect(s.nextEnemy.name, 'The Ascension');
      final met = engine.launch(s);
      expect(met.event, 'uploaded_flagship');
      final fought = fightIt(met);
      final record = fought.lastCombat!;
      expect(
        record.result.snapshots.first.hull[1],
        (record.enemyMaxHull * SpecialEnemy.uploadedFlagshipHull).round(),
        reason: 'it fought its way here, and starts holed',
      );
      expect(fought.awaitingVerdict, isTrue);
      expect(fought.bossesBeaten, ['Shining-head']);
      expect(fought.loadout.all, contains('trophy_voice_below'));
      expect(fought.humans.count, greaterThan(0));
    });

    test('at fight 27 a colony that still dislikes you leaves with Idun', () {
      final s = godRun(round: brawlFinalFight, loyalty: secedeBelow - 1);
      expect(s.nextEnemy.name, 'The Matriarch');
      final met = engine.launch(s);
      expect(met.event, 'secession');
      final chosen = engine.choose(met, 0);
      expect(chosen.humans.count, 0);
      expect(chosen.loadout.colony.whereType<String>(), isEmpty);
      expect(chosen.plannedFight!.special, SpecialEnemy.idunFlagship);
      final fought = engine.proceed(chosen);
      expect(fought.awaitingVerdict, isTrue);
      expect(fought.bossesBeaten, ['Lady Idun']);
      expect(fought.loadout.all, contains('trophy_fission'));
      // The colony left by its own vote, so Nobody doesn't come for it.
      final onward = engine.goEndless(fought);
      expect(engine.launch(onward).event, isNot('nobody_abandoned'));
    });

    test('a weak ship that reaches fight 27 dies there', () {
      final s = engine.start(Species.gor, seed: 3).clone()
        ..round = brawlFinalFight;
      expect(fightIt(engine.launch(s)).lost, isTrue);
    });

    test('past the win, every fight gets steeply harder', () {
      for (var seed = 0; seed < 10; seed++) {
        // Against the same ship at the same act, without the growth.
        final enemy = brawlEnemy(brawlFinalFight + 10, seed);
        final plain = brawlScaled(
          [
            ...brawlPools.last,
            ...lateArrivals,
          ].firstWhere((e) => e.name == enemy.name),
          brawlFinalFight + 10,
        );
        expect(enemy.hull, greaterThan(plain.hull * 8));
      }
    });

    test('putting every human off the ship brings Nobody at once', () {
      final s = engine.start(Species.tern, seed: 5).clone()
        ..humans = const HumanResources(count: 0, loyalty: 50, drift: 0);
      expect(engine.launch(s).event, 'nobody_abandoned');
      final met = s.clone()..flags.add('nobody');
      expect(engine.launch(met).event, isNot('nobody_abandoned'));
    });

    test('a Human Hospital or better keeps Nobody from turning up', () {
      final nobody = brawlEventsById['nobody']!;
      BrawlState ship(String? hospital) =>
          engine.start(Species.tern, seed: 5).clone()
            ..round = 12
            ..loadout.colony[1] = hospital;
      expect(nobody.condition!(ship(null)), isTrue);
      expect(nobody.condition!(ship('hospital_1')), isTrue, reason: 'a Clinic');
      expect(nobody.condition!(ship('hospital_2')), isFalse);
      expect(nobody.condition!(ship('hospital_3')), isFalse);
    });

    test('a Grumbling colony secedes at fight 27; a Content one stays', () {
      expect(
        engine.launch(godRun(round: brawlFinalFight, loyalty: 59)).event,
        'secession',
      );
      expect(
        engine.launch(godRun(round: brawlFinalFight, loyalty: 60)).event,
        'uploaded_flagship',
      );
    });

    test('the Broken Seal outguns every Super card', () {
      double perSecond(Equipment e) => (e.damage ?? 0) / (e.cooldown ?? 1);
      final best = equipmentCatalog.values
          .where((e) => e.tier == Tier.superior)
          .map(perSecond)
          .reduce(max);
      expect(perSecond(equipmentById('trophy_broken_seal')), greaterThan(best));
    });
  });

  group('the final bosses\' weapons', () {
    test('a fission missile ignores drones, and takes them all out', () {
      final r = fight(
        Combatant(name: 'Idun', loadout: CombatLoadout.of(['idun_fission'])),
        Combatant(
          name: 'drones',
          loadout: CombatLoadout.of(
            ['fabricator_3', 'plating_3'],
            hold: ['feedstock_3'],
          ),
        ),
      );
      final hit = r.events.firstWhere(
        (e) => e.kind == CombatEventKind.fissionHit,
      );
      expect(hit.value, greaterThan(0));
      expect(r.at(hit.time).drones[1], 0);
      expect(
        r.events.where((e) => e.kind == CombatEventKind.missileIntercepted),
        isEmpty,
      );
    });

    test('a broadcast turns the enemy\'s drones to its side', () {
      final r = fight(
        Combatant(
          name: 'Shining-head',
          loadout: CombatLoadout.of(['shining_broadcast']),
        ),
        Combatant(
          name: 'drones',
          loadout: CombatLoadout.of(
            ['fabricator_3', 'shield_3', 'plating_3'],
            hold: ['feedstock_3'],
          ),
        ),
      );
      final turned = r.events.firstWhere(
        (e) => e.kind == CombatEventKind.dronesHijacked,
      );
      expect(r.at(turned.time).drones[0], turned.value);
      expect(
        r.events
            .where((e) => e.kind == CombatEventKind.broadcastHit)
            .every((e) => e.value! > 0),
        isTrue,
        reason: 'shields don\'t stop it',
      );
    });
  });

  group('the wreckage', () {
    BrawlState full() {
      final s = engine.start(Species.tern, seed: 4).clone();
      for (var i = 0; i < 9; i++) {
        s.loadout.slots[i] ??= 'plating_1';
      }
      while (s.loadout.hold.length < s.loadout.holdCapacity) {
        s.loadout.hold.add('goods_ore');
      }
      return s;
    }

    test('a card with no room waits in the wreckage', () {
      final s = full()..event = 'wreck';
      final lines = <String>[];
      gainCard(s, 'missiles_1', lines);
      expect(s.wreckage, ['missiles_1']);
      expect(lines.single, contains('wreckage'));
    });

    test('jettison something to take it, before moving on', () {
      final s = full()..wreckage = ['missiles_1'];
      expect(() => engine.salvage(s, 0), throwsA(isA<IllegalMove>()));
      final room = engine.jettison(s, const SlotSpot(8));
      expect(room.loadout.slots[8], isNull);
      final taken = engine.salvage(room, 0);
      expect(taken.wreckage, isEmpty);
      expect(taken.loadout.all, contains('missiles_1'));
      expect(engine.launch(s).wreckage, isEmpty, reason: 'left behind');
    });
  });
}

/// Launches and takes a choice that stays out of Hell.
BrawlState _fightOnce(BrawlState s) {
  final out = engine.launch(s);
  return engine.proceed(engine.choose(out, _staysOut(out)));
}

/// The first choice the captain can make that can't lead into Hell.
int _staysOut(BrawlState s) {
  final choices = s.currentEvent!.choices;
  return [
    for (var i = 0; i < choices.length; i++)
      if (engine.canChoose(s, i) &&
          !choices[i].outcomes.any((o) => o.effects.any((e) => e is EnterHell)))
        i,
  ].first;
}

/// Passes through anything that happens in transit, to the dock.
BrawlState _landed(BrawlState s) {
  while (s.inTransit && !s.lost) {
    s = engine.proceed(engine.choose(s, _staysOut(s)));
  }
  return s;
}
