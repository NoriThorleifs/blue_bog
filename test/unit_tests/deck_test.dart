import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/colony.dart';
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/equipment.dart';
import 'package:blue_bog/game_engine/content/content.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';
import 'package:blue_bog/game_engine/engine.dart';
import 'package:blue_bog/game_engine/galaxy/galaxy.dart';
import 'package:blue_bog/game_engine/market.dart';
import 'package:blue_bog/game_engine/rng.dart';
import 'package:blue_bog/game_engine/run_state.dart';
import 'package:blue_bog/game_engine/story/keys.dart';
import 'package:blue_bog/game_engine/story/rules.dart';
import 'package:flutter_test/flutter_test.dart';

final engine = GameEngine(storyContent);

RunState _dismiss(RunState s) {
  while (s.pending != null) {
    s = s.pending!.result == null ? engine.choose(s, 0) : engine.acknowledge(s);
  }
  return s;
}

/// A fresh Ál run, docked at Orcha Station (which always has a market).
RunState _atOrcha() =>
    _dismiss(engine.newRun(Species.al, seed: 5)).clone()..credits = 500;

void main() {
  group('merging', () {
    test('one is a card, two are two cards, three merge into an upgrade', () {
      final l = Loadout();
      l.add('laser_1');
      l.add('laser_1');
      expect(l.all, ['laser_1', 'laser_1']);
      final log = l.add('laser_1');
      expect(l.all, ['laser_2']);
      expect(log, ['Three Laser merged into Twin Lasers.']);
    });

    test('nine basics chain into one super card worth more than nine', () {
      final l = Loadout();
      for (var i = 0; i < 9; i++) {
        l.add('plating_1');
      }
      expect(l.all, ['plating_3']);
      expect(equipmentById('plating_3').tier, Tier.superior);
      expect(equipmentById('plating_3').hull, 1600 + superFrameHull);
      expect(equipmentById('plating_3').price, 9 * 30);
    });

    test('merged cards gain perks the cards they were made from lack', () {
      expect(equipmentById('laser_1').perks, isEmpty);
      expect(equipmentById('laser_2').perk<Quicker>(), isNotNull);
      expect(equipmentById('laser_2').cooldown, lessThan(5));
      expect(equipmentById('laser_3').perk<Veteran>(), isNotNull);
      expect(equipmentById('missiles_2').ammo[Ammo.missiles], 6);
      expect(equipmentById('laser_2').describePerks(), isNotEmpty);
    });

    test('colony cards and cargo pods only triple: their perks are the '
        'bonus', () {
      expect(equipmentById('habitat_3').housing, 900);
      expect(equipmentById('cargo_pod_3').hold, 27);
      expect(equipmentById('shop_2').perk<FlatIncome>(), isNotNull);
    });

    test('damage gained for good is kept through tags and merges', () {
      final grown = grownId('lance_2', 30);
      expect(grown, 'lance_2+30');
      expect(
        equipmentById(grown).damage,
        equipmentById('lance_2').damage! + 30,
      );
      expect(taggedId(grown, {CardTag.hellish}), 'lance_2#hellish+30');
      expect(baseId('lance_2#hellish+30'), 'lance_2');
      expect(grownBy(grownId(grown, 12)), 42);

      final l = Loadout()
        ..add(grownId('lance_2', 10))
        ..add(grownId('lance_2', 5));
      l.add('lance_2');
      expect(l.all, ['lance_3+15']);
    });

    test('three Plasma Spears make a Sunspear with all their growth', () {
      final l = Loadout(
        slots: [
          grownId('lance_2', 24),
          grownId('lance_2', 9),
          null,
          ...List.filled(6, null),
        ],
      );
      final log = l.add(grownId('lance_2', 3))!;
      final sunspear = equipmentById(l.slots[0]!);
      expect(sunspear.name, 'Sunspear');
      expect(grownBy(sunspear.id), 36);
      expect(sunspear.damage, equipmentById('lance_3').damage! + 36);
      expect(log, ['Three Plasma Spear merged into Sunspear.']);
    });

    test('a card tagged Hellish with Brandy stays Hellish when it merges', () {
      final l = Loadout(
        slots: ['laser_1', ...List.filled(8, null)],
        cargo: 'cargo_pod_1',
        hold: ['goods_brandy'],
      );
      expect(l.use(const HoldSpot(0), const SlotSpot(0)), isTrue);
      expect(l.slots[0], 'laser_1#hellish');
      l
        ..add('laser_1')
        ..add('laser_1');
      expect(l.slots[0], 'laser_2#hellish');
      expect(equipmentById(l.slots[0]!).has(CardTag.hellish), isTrue);
      // And on up a tier, with the tag and a veteran's growth together.
      final up = Loadout(
        slots: [
          grownId('lance_2#hellish', 10),
          'lance_2',
          ...List.filled(7, null),
        ],
      )..add(grownId('lance_2', 5));
      expect(up.slots[0], 'lance_3#hellish+15');
    });

    test('a veteran card keeps what it gained in a fight', () {
      final l = Loadout(slots: ['lance_2', 'laser_1', ...List.filled(7, null)]);
      final lines = l.keepGrowth([4, 6, 0, 0, 0, 0, 0, 0, 0]);
      expect(l.slots[0], 'lance_2+8');
      expect(l.slots[1], 'laser_1', reason: 'basic lasers don\'t grow');
      expect(lines, hasLength(1));
    });

    test('commodities never merge', () {
      final l = Loadout();
      for (var i = 0; i < 3; i++) {
        l.add('goods_grain');
      }
      expect(l.all, ['goods_grain', 'goods_grain', 'goods_grain']);
    });

    test('without a hold, cargo has to take a slot', () {
      final l = Loadout();
      expect(l.holdCapacity, 0);
      l.add('missile_crate_1');
      expect(l.slots.first, 'missile_crate_1');
      l.add('cargo_pod_1');
      expect(l.cargo, 'cargo_pod_1');
      expect(l.holdCapacity, 3);
      l.add('goods_ore');
      expect(l.hold, ['goods_ore']);
    });
  });

  group('the cargo bay', () {
    test('only a cargo pod goes there, and only that pod opens the hold', () {
      final l = Loadout()
        ..add('cargo_pod_1')
        ..add('cargo_pod_1');
      expect(l.cargo, 'cargo_pod_1');
      expect(l.hold, ['cargo_pod_1'], reason: 'the spare waits in the hold');
      expect(l.holdCapacity, 3);
      l.add('laser_1');
      expect(Loadout.fits('laser_1', const CargoSpot()), isFalse);
      expect(l.whyNotMove(const SlotSpot(0), const CargoSpot()), isNotNull);
    });

    test('a third pod merges into the cargo bay, with no slot needed', () {
      final l = Loadout(slots: List.filled(9, 'plating_1'))
        ..add('cargo_pod_1')
        ..add('cargo_pod_1');
      final log = l.add('cargo_pod_1');
      expect(log, isNotNull);
      expect(l.cargo, 'cargo_pod_2');
      expect(l.holdCapacity, 9);
    });
  });

  group('the colony grid', () {
    Loadout colony(List<String> cards) =>
        Loadout(colony: [...cards, ...List.filled(9 - cards.length, null)]);

    test('a merged shop pays a flat sum however few humans', () {
      final rng = GameRng(1);
      expect(Colony.dividends(colony(['shop_1']), 0, rng), 0);
      expect(Colony.dividends(colony(['shop_2']), 0, rng), 15);
      expect(Colony.dividends(colony(['shop_3']), 100, rng), 60 + 9);
    });

    test('merged habitats draw more humans to sign on', () {
      int joined(String habitat) => Colony.growth(
        humans: 0,
        housing: 900,
        loyalty: 50,
        station: true,
        humanStation: true,
        rng: GameRng(7),
        signOn: ShipStats.of(colony([habitat])).signOn,
      ).joined;
      expect(joined('habitat_3'), greaterThan(joined('habitat_1')));
    });

    test('hospitals mean more babies born and grown', () {
      int born(List<String> cards) => Colony.growth(
        humans: 400,
        housing: 900,
        loyalty: 50,
        station: false,
        humanStation: false,
        rng: GameRng(7),
        hospital: ShipStats.of(colony(['habitat_3', ...cards])).hospital,
      ).born;
      expect(born([]), 4, reason: '1% of the colony');
      expect(born(['hospital_1']), 6, reason: 'a Clinic: 1.5%');
      expect(born(['hospital_2']), 10, reason: 'a Human Hospital: 2.5%');
      expect(born(['hospital_3']), 20, reason: 'a Hospital Deck: the 5% cap');
      expect(born(['hospital_3', 'hospital_1']), 20);
      expect(
        equipmentById('hospital_1').describe().join(),
        contains('+0.5% of the colony'),
      );
      expect(
        equipmentById('hospital_3').describe().join(),
        contains('+4% of the colony'),
      );
    });

    test('Hull Keepers patch the hull past 75%', () {
      final plain = ShipStats.of(colony(['crawlspace_1']));
      final keepers = ShipStats.of(colony(['crawlspace_3']));
      expect(Colony.patched(370, 0, plain), 375);
      expect(Colony.patched(370, 0, keepers), 370 + 90);
    });

    test('colony cards go to the colony, and nothing else does', () {
      final l = Loadout()
        ..add('habitat_1')
        ..add('laser_1');
      expect(l.colony.first, 'habitat_1');
      expect(l.slots.first, 'laser_1');
      expect(l.colonyCards.single.housing, 100);
      expect(l.whyNotMove(const ColonySpot(0), const SlotSpot(1)), isNotNull);
      expect(l.whyNotMove(const SlotSpot(0), const ColonySpot(1)), isNotNull);
      expect(l.whyNotMove(const ColonySpot(0), const ColonySpot(4)), isNull);
    });

    test('colony cards never go into a fight', () {
      final l = Loadout()
        ..add('habitat_1')
        ..add('shop_1');
      expect(l.forCombat.slots.whereType<String>(), isEmpty);
    });

    test('docking at a station pays the colony\'s dividends', () {
      final s = _atOrcha();
      s.loadout.add('shop_2');
      final route = engine
          .routesFrom(s)
          .firstWhere(
            (r) => !r.isSublight && s.galaxy[r.to].tags.contains(Tag.station),
          );
      final after = engine.travel(s, route.to);
      expect(after.log.map((e) => e.text), contains(startsWith('The colony')));
    });

    test('the captain pays no wages', () {
      final s = _atOrcha()..hull = 500;
      final after = engine.hold(s.clone()..market = null);
      final paidToday = after.log.where(
        (e) => e.turn == s.turn && e.text.contains('payroll'),
      );
      expect(paidToday, isEmpty);
      expect(after.credits, greaterThanOrEqualTo(s.credits));
    });
  });

  group('the ship', () {
    test('every captain gets 500 hull, and plating adds to it', () {
      expect(ShipStats.of(Loadout()).maxHull, 500);
      final plated = Loadout(slots: ['plating_1', ...List.filled(8, null)]);
      expect(ShipStats.of(plated).maxHull, 600);
      expect(ShipStats.of(plated, hullUpgrades: 2).maxHull, 800);
    });

    test('merged cards are bigger machines: their frames add hull', () {
      Loadout one(String id) => Loadout(slots: [id, ...List.filled(8, null)]);
      expect(ShipStats.of(one('laser_1')).maxHull, 500);
      expect(ShipStats.of(one('laser_2')).maxHull, 500 + frameHull[1]);
      expect(ShipStats.of(one('laser_3')).maxHull, 500 + superFrameHull);
      expect(ShipStats.of(one('plating_2')).maxHull, 500 + 400 + frameHull[1]);
      // Supplies and cargo pods are crates, not machines.
      expect(equipmentById('feedstock_3').hull, 0);
      expect(equipmentById('cargo_pod_3').hull, 0);
      // The Hell Clock stands in for a Super card.
      expect(ShipStats.of(one('hell_clock')).maxHull, 500 + superFrameHull);
    });

    test('equipment in the hold does nothing', () {
      final l = Loadout(cargo: 'cargo_pod_1', hold: ['plating_1']);
      expect(ShipStats.of(l).maxHull, 500);
    });

    test(
      'every species starts with housing for its humans and a cargo pod',
      () {
        for (final species in Species.values) {
          final s = engine.newRun(species, seed: 1);
          expect(s.humans.count, greaterThanOrEqualTo(75));
          expect(s.stats.housing, greaterThanOrEqualTo(s.humans.count));
          expect(s.stats.holdCapacity, greaterThan(0));
          expect(s.hull, 500 + s.loadout.slotted.fold(0, (t, e) => t + e.hull));
        }
      },
    );

    test('selling the housing is the only way to send humans away', () {
      final s = _atOrcha();
      final count = s.humans.count;
      final habitat = s.loadout.colony.indexWhere(
        (id) => id?.startsWith('habitat') ?? false,
      );
      final loadout = s.loadout.copy()..takeOut(ColonySpot(habitat));
      expect(engine.humansLostWith(s, loadout), count);
      final after = engine.sell(s, ColonySpot(habitat));
      expect(after.humans.count, 0);
    });
  });

  group('markets', () {
    test('Orcha Station and the Center always have one', () {
      for (var seed = 0; seed < 20; seed++) {
        final g = engine.newRun(Species.tern, seed: seed).galaxy;
        expect(g[Sys.orcha].tags, contains(Tag.market));
        expect(g[Sys.center].tags, contains(Tag.market));
      }
    });

    test('other stations may have a market or a trading post', () {
      var markets = 0, posts = 0;
      for (var seed = 0; seed < 30; seed++) {
        final g = engine.newRun(Species.tern, seed: seed).galaxy;
        for (final sys in g.systems.values) {
          if (sys.id == Sys.orcha || sys.id == Sys.center) continue;
          if (sys.tags.contains(Tag.market)) markets++;
          if (sys.tags.contains(Tag.tradingPost)) posts++;
        }
      }
      expect(markets, greaterThan(0));
      expect(posts, greaterThan(markets));
    });

    test('a trading post deals only in supplies and commodities', () {
      final s = _atOrcha()
        ..market = Market.roll(Sys.orcha, GameRng(1), 1, tradingPost: true);
      expect(s.market!.offers, hasLength(Market.tradingPostSize));
      for (final o in s.market!.offers) {
        expect(equipmentById(o.cardId).kind, isNot(CardKind.equipment));
      }
      final laser = s.loadout.slots.indexOf('laser_1');
      expect(
        () => engine.sell(s, SlotSpot(laser)),
        throwsA(isA<IllegalMove>()),
      );
      expect(engine.repairCost(s..hull = 100), isNull);
      expect(engine.hullUpgradeCost(s), isNull);
      final feedstock = s.loadout.hold.indexOf('feedstock_1');
      expect(
        engine.sell(s, HoldSpot(feedstock)).credits,
        greaterThan(s.credits),
      );
    });

    test('a market rolls 27 offers per visit', () {
      final s = _atOrcha();
      expect(s.market, isNotNull);
      expect(s.market!.offers, hasLength(Market.size));
    });

    test('buying takes credits and puts the card on the ship', () {
      final s = _atOrcha();
      final offer = s.market!.offers.indexWhere(
        (o) => equipmentById(o.cardId).kind == CardKind.commodity,
      );
      final o = s.market!.offers[offer];
      final after = engine.buy(s, offer);
      expect(after.credits, s.credits - o.price);
      expect(after.cards, contains(o.cardId));
      expect(after.market!.offers[offer].sold, isTrue);
      expect(() => engine.buy(after, offer), throwsA(isA<IllegalMove>()));
    });

    test('equipment sells for half its value', () {
      final s = _atOrcha();
      final laser = s.loadout.slots.indexOf('laser_1');
      final after = engine.sell(s, SlotSpot(laser));
      expect(after.credits, s.credits + 15);
    });

    test(
      'selling the last pod drops the crate in the hold into a free slot',
      () {
        final s = _atOrcha();
        expect(s.loadout.hold, ['feedstock_1']);
        final after = engine.sell(s, const CargoSpot());
        expect(after.loadout.slots, contains('feedstock_1'));
        expect(after.loadout.hold, isEmpty);
        expect(after.credits, s.credits + 10);
      },
    );

    test('selling a pod is refused if the hold would spill with no room', () {
      final s = _atOrcha();
      for (var i = 0; i < 9; i++) {
        s.loadout.slots[i] ??= 'plating_1';
      }
      expect(
        () => engine.sell(s, const CargoSpot()),
        throwsA(isA<IllegalMove>()),
      );
    });

    test('commodity prices differ between markets but not between visits', () {
      final grain = equipmentById('goods_grain');
      final prices = {
        for (final id in ['a', 'b', 'c', 'd', 'e', 'f'])
          commodityPrice(grain, id, 1),
      };
      expect(prices.length, greaterThan(2));
      expect(commodityPrice(grain, 'a', 1), commodityPrice(grain, 'a', 1));
    });

    test('the first rerolls cost 5, then each costs more', () {
      var s = _atOrcha();
      final first = s.market!.offers.map((o) => o.cardId).toList();
      s = engine.rerollMarket(s);
      expect(s.credits, 495);
      expect(s.market!.offers.map((o) => o.cardId), isNot(first));
      s = engine.rerollMarket(s);
      s = engine.rerollMarket(s);
      expect(s.credits, 485);
      s = engine.rerollMarket(s);
      expect(s.credits, 475);
      s = engine.rerollMarket(s);
      expect(s.credits, 460);
    });

    test('shops only sell basic cards', () {
      final rng = GameRng(3);
      for (var i = 0; i < 20; i++) {
        final market = Market.roll('orcha', rng, 1);
        for (final offer in market.offers) {
          final card = equipmentById(offer.cardId);
          if (card.kind == CardKind.commodity) continue;
          expect(card.tier, Tier.basic, reason: offer.cardId);
        }
      }
    });

    test('the shipyard repairs hull and sells upgrades at rising prices', () {
      var s = _atOrcha()..hull = 100;
      final cost = engine.repairCost(s)!;
      s = engine.repair(s);
      expect(s.hull, s.stats.maxHull);
      expect(s.credits, 500 - cost);

      s = s.clone()..credits = 1000;
      s = engine.upgradeHull(s);
      expect(s.stats.maxHull, greaterThanOrEqualTo(600));
      expect(s.credits, 950);
      s = engine.upgradeHull(s);
      expect(s.credits, 850);
    });
  });

  group('combat in the story', () {
    test('a story fight is a real fight, recorded for the replay', () {
      final s = _atOrcha()..pending = const PendingEvent('consumer_scouts');
      final after = engine.choose(s, 0);
      final fight = after.lastCombat;
      expect(fight, isNotNull);
      expect(fight!.result.events, isNotEmpty);
      expect(after.hull, fight.result.hull);
    });

    test('humans patch the hull between turns, but only to 75%', () {
      final s = _atOrcha()..hull = 100;
      final after = _dismiss(engine.hold(s));
      expect(after.hull, greaterThan(100));
      final patched = s.clone()..hull = (s.stats.maxHull * 0.75).floor();
      expect(_dismiss(engine.hold(patched)).hull, patched.hull);
    });

    test('the colony grows into empty housing', () {
      var s = _atOrcha()
        ..humans = const HumanResources(count: 0, loyalty: 90, drift: 0);
      for (var i = 0; i < 10; i++) {
        s = _dismiss(engine.hold(s.clone()..credits = 500));
      }
      expect(s.humans.count, greaterThan(0));
    });
  });

  group('fuel', () {
    test('jumps burn fuel, and an empty tank grounds you', () {
      var s = _dismiss(engine.newRun(Species.gor, seed: 5));
      final route = engine.routesFrom(s).firstWhere((r) => !r.isSublight);
      expect(engine.travel(s, route.to).fuel, s.fuel - 1);
      s = s.clone()..fuel = 0;
      expect(() => engine.travel(s, route.to), throwsA(isA<IllegalMove>()));
    });

    test('a Fuel Rats tab comes due, and not paying has consequences', () {
      var s = _dismiss(engine.newRun(Species.gor, seed: 5)).clone()
        ..counters[Counter.fuelRatsDebt] = 70
        ..credits = 0;
      var collected = false;
      for (var i = 0; i < 8 && !collected; i++) {
        s = engine.hold(s);
        collected = s.pending?.eventId == 'fuel_rats_collect';
        s = _dismiss(s);
      }
      expect(collected, isTrue);
      expect(s.counter(Counter.fuelRatsDebt), 0);
      expect(s.has(Flag.fuelRatsEnemy), isTrue);
    });

    test('stranded with nobody to call, you can still get moving', () {
      final s = _dismiss(engine.newRun(Species.gor, seed: 5)).clone()
        ..fuel = 0
        ..credits = 0
        ..flags.add(Flag.fuelRatsEnemy);
      expect(const FuelBelow(1).test(s), isTrue);
      expect(
        engine.hold(s).pending?.eventId,
        anyOf('stranded_alone', 'mutiny'),
      );
    });
  });

  group('courier jobs', () {
    // Tern start at the Center, one jump from Orcha Station.
    RunState courierAtCenter(int seed) =>
        _dismiss(engine.newRun(Species.tern, seed: seed)).clone()
          ..pending = const PendingEvent('courier_job');

    test('before the raid, the crate nearly always goes to Orcha', () {
      var toOrcha = 0;
      for (var seed = 0; seed < 40; seed++) {
        final s = engine.choose(courierAtCenter(seed), 0);
        expect(s.deliveries, hasLength(1));
        expect(s.cards, contains('parcel_sealed'));
        if (s.deliveries.single.to == Sys.orcha) toOrcha++;
      }
      expect(toOrcha, greaterThan(32));
    });

    test('after the raid, it goes anywhere nearby', () {
      var toOrcha = 0;
      for (var seed = 0; seed < 40; seed++) {
        final start = courierAtCenter(seed)..flags.add(Flag.orchaRaid);
        if (engine.choose(start, 0).deliveries.single.to == Sys.orcha) {
          toOrcha++;
        }
      }
      expect(toOrcha, lessThan(32));
    });

    test('delivering pays, and mission cargo cannot be sold', () {
      var s = engine.acknowledge(engine.choose(courierAtCenter(1), 0));
      final to = s.deliveries.single.to;
      final market = Market.roll(Sys.orcha, GameRng(1), 1);
      expect(market.buys(equipmentById('parcel_sealed')), isFalse);

      s = s.clone()
        ..location = to
        ..pending = const PendingEvent('parcel_delivered');
      final credits = s.credits;
      final after = engine.choose(s, 0);
      expect(after.credits, credits + 45);
      expect(after.cards, isNot(contains('parcel_sealed')));
      expect(after.deliveries, isEmpty);
    });

    test('opening the crate to find eggs loses the fee', () {
      var s = engine.acknowledge(engine.choose(courierAtCenter(1), 0));
      s = s.clone()..location = s.deliveries.single.to;
      for (var seed = 0; seed < 30; seed++) {
        final attempt = s.clone()
          ..rngState = seed
          ..pending = const PendingEvent('parcel_delivered');
        final after = engine.choose(attempt, 1);
        if (after.eventQueue.contains('roach_hatchling')) {
          expect(after.credits, s.credits);
          expect(after.deliveries, isEmpty);
          return;
        }
      }
      fail('never found eggs');
    });
  });
}
