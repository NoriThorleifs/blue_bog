// A brawl bot that builds the way a practised captain does: it commits to
// one archetype, buys copies of its cards to merge them, rerolls to find
// them, sells the filler it started with, keeps the best copy of each card
// in its planned slot and buys hull upgrades with what's left. Used by
// tool/brawl_sim.dart and tool/late_game.dart to see the late game, which
// the simpler bots never reach.
import 'dart:math';

import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/brawl/brawl_event_model.dart';
import 'package:blue_bog/game_engine/brawl/brawl_events.dart' show mutinyDue;
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/combat.dart';
import 'package:blue_bog/game_engine/combat/equipment.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';
import 'package:blue_bog/game_engine/engine.dart' show IllegalMove;
import 'package:blue_bog/game_engine/market.dart' show hullPerCredit;

const _engine = BrawlEngine();

/// A build to aim for: a family for each triforce slot, and supplies for
/// the hold, every one of them to be merged up to Super.
class BuildPlan {
  const BuildPlan(this.name, this.slots, this.hold);
  final String name;
  final List<String> slots;
  final List<String> hold;

  Iterable<String> get families => {...slots, ...hold, 'cargo_pod'};

  /// Basic cards' worth of [family] the plan wants: nine for each Super,
  /// and an upgraded cargo pod.
  int need(String family) => family == 'cargo_pod'
      ? 3
      : 9 * [...slots, ...hold].where((f) => f == family).length;
}

/// The station-card archetypes (Hell's need Hell): the full builds in
/// tool/boss_balance.dart.
const buildPlans = [
  BuildPlan(
    'lasers and shields',
    [
      'laser',
      'laser',
      'fire_control',
      'shield',
      'shield_capacitor',
      'shield',
      'plating',
      'fabricator',
      'repair',
    ],
    ['feedstock'],
  ),
  BuildPlan(
    'missiles and drones',
    [
      'missiles',
      'missiles',
      'quick_fuzes',
      'fabricator',
      'fabricator',
      'plating',
      'plating',
      'shield',
      'repair',
    ],
    ['missile_crate', 'feedstock'],
  ),
  BuildPlan(
    'teleport bombs',
    [
      'teleporter',
      'teleporter',
      'fire_control',
      'jammer',
      'shield',
      'plating',
      'fabricator',
      'plating',
      'repair',
    ],
    ['teleport_charges', 'feedstock'],
  ),
  BuildPlan(
    'lance and rail',
    [
      'lance',
      'rail',
      'ion',
      'shield',
      'capacitors',
      'plating',
      'fabricator',
      'plating',
      'flak',
    ],
    ['feedstock'],
  ),
];

const _worth = [1, 3, 9, 0];

int _worthOf(String id) => _worth[equipmentById(id).tier.index];

/// Basic cards' worth of [family] aboard.
int owned(Loadout l, String family) => l.all
    .where((id) => equipmentById(id).family == family)
    .fold(0, (t, id) => t + _worthOf(id));

BrawlState _try(BrawlState s, BrawlState Function() f) {
  try {
    return f();
  } on IllegalMove {
    return s;
  }
}

/// A card aboard that isn't part of [plan], to sell to make room: the
/// cheapest one in the hold or a slot. Commodities only if [sellGoods].
CardSpot? _filler(BrawlState s, BuildPlan plan, {bool sellGoods = true}) {
  CardSpot? best;
  var bestPrice = 1 << 30;
  for (final spot in s.loadout.occupiedSpots) {
    if (spot is ColonySpot || spot is CargoSpot) continue;
    final card = equipmentById(s.loadout.at(spot)!);
    if (plan.families.contains(card.family)) continue;
    if (card.kind == CardKind.mission) continue;
    if (!sellGoods && card.kind == CardKind.commodity) continue;
    if (!s.market.buys(card)) continue;
    if (card.price < bestPrice) {
      best = spot;
      bestPrice = card.price;
    }
  }
  return best;
}

/// Shops at a station like a practised captain building toward [plan].
/// Unless [sellGoods] is false (a trader is holding them for a better
/// price), commodities are sold wherever they fetch the usual price.
BrawlState shopFor(BrawlState s, BuildPlan plan, {bool sellGoods = true}) {
  // Commodities are for selling where they pay.
  for (var i = s.loadout.hold.length - 1; i >= 0 && sellGoods; i--) {
    final id = s.loadout.hold[i];
    if (equipmentById(id).kind == CardKind.commodity &&
        _engine.sellValue(s, id) >= _engine.median(s, id)) {
      s = _try(s, () => _engine.sell(s, HoldSpot(i)));
    }
  }
  if (_engine.repairCost(s) != null) s = _try(s, () => _engine.repair(s));

  bool wanted(String id) {
    final card = equipmentById(id);
    return plan.families.contains(card.family) &&
        owned(s.loadout, card.family) < plan.need(card.family);
  }

  for (var rolls = 0; ; rolls++) {
    for (final (i, offer) in s.market.offers.indexed) {
      if (offer.sold || !wanted(offer.cardId)) continue;
      if (s.credits < offer.price) continue;
      var next = _try(s, () => _engine.buy(s, i));
      while (identical(next, s)) {
        // No room: sell something that isn't part of the plan.
        final spot = _filler(s, plan, sellGoods: sellGoods);
        if (spot == null) break;
        s = _try(s, () => _engine.sell(s, spot));
        next = _try(s, () => _engine.buy(s, i));
      }
      s = next;
    }
    final price = s.market.rerollPrice;
    if (s.credits < price + 30 || price > max(10, s.credits ~/ 25)) break;
    if (!plan.families.any((f) => owned(s.loadout, f) < plan.need(f))) break;
    s = _try(s, () => _engine.reroll(s));
  }
  // What's left goes into the hull, once the build is well along.
  while (_engine.hullUpgradeCost(s) * 2 <= s.credits) {
    s = _try(s, () => _engine.upgradeHull(s));
    if (s.credits < _engine.hullUpgradeCost(s)) break;
  }
  return arrange(s, plan);
}

/// Puts the best copy of each planned card in its planned slot, and fills
/// the rest with the best of whatever else is aboard.
BrawlState arrange(BrawlState s, BuildPlan plan) {
  final l = s.loadout;
  final spots = [
    for (var i = 0; i < Loadout.slotCount; i++)
      if (l.slots[i] != null) SlotSpot(i) as CardSpot,
    for (var i = 0; i < l.hold.length; i++)
      if (equipmentById(l.hold[i]).kind == CardKind.equipment &&
          !equipmentById(l.hold[i]).isCargoBay)
        HoldSpot(i),
  ];
  final taken = <CardSpot>{};
  final target = List<CardSpot?>.filled(Loadout.slotCount, null);
  // The best tier, and of those the most tuned; but a tuner gets the least
  // tuned, so it has something to work on.
  CardSpot? best(bool Function(Equipment) ok, {bool forTuner = false}) {
    CardSpot? pick;
    var score = -1;
    for (final spot in spots) {
      if (taken.contains(spot)) continue;
      final card = equipmentById(l.at(spot)!);
      final tuned = forTuner ? maxTune - card.tuned : card.tuned;
      final value = card.tier.index * 1000 + tuned;
      if (!ok(card) || value <= score) continue;
      pick = spot;
      score = value;
    }
    if (pick != null) taken.add(pick);
    return pick;
  }

  // What a tuner works on is filled last.
  final tuned = {
    for (final (i, f) in plan.slots.indexed)
      if (f == 'tuner') clockwise(i),
  };
  for (final i in [
    for (var i = 0; i < Loadout.slotCount; i++)
      if (!tuned.contains(i)) i,
    ...tuned,
  ]) {
    target[i] = best(
      (c) => c.family == plan.slots[i],
      forTuner: tuned.contains(i),
    );
  }
  for (var i = 0; i < Loadout.slotCount; i++) {
    target[i] ??= best((c) => c.action != null || c.hull > 0);
  }
  // Swap each target into place. A swap moves whatever was in the slot to
  // where the target came from, so keep track of where things went.
  final ids = [for (final t in target) t == null ? null : l.at(t)];
  for (var i = 0; i < Loadout.slotCount; i++) {
    final id = ids[i];
    if (id == null || s.loadout.slots[i] == id) continue;
    CardSpot? from;
    for (var j = 0; j < Loadout.slotCount; j++) {
      if (j != i && s.loadout.slots[j] == id && ids[j] != id) {
        from = SlotSpot(j);
        break;
      }
    }
    if (from == null) {
      final h = s.loadout.hold.indexOf(id);
      if (h >= 0) from = HoldSpot(h);
    }
    if (from == null) continue;
    final at = from;
    s = _try(s, () => _engine.arrange(s, at, SlotSpot(i)));
  }
  return s;
}

/// One fight's numbers, for the report.
typedef FightStat = ({
  int round,
  String enemy,
  double seconds,
  String outcome,
  double hullLost,
});

/// What happened in one bot brawl.
class BotRun {
  BotRun(this.state, this.fullBuildAt, this.fights, this.banked);
  final BrawlState state;

  /// The fight number at which every slot first held a Super, if ever.
  final int? fullBuildAt;
  final List<FightStat> fights;

  /// Credits in hand on docking, by round.
  final Map<int, int> banked;
}

/// Plays a brawl with [plan], fighting on past the win until the ship is
/// lost or [maxFights] are won. [replan], if given, picks the plan afresh
/// before every shop and choice. [atDock] runs at every dock before the
/// shopping (trading, gambling); with [sellGoods] false the builder leaves
/// commodities to it.
BotRun playBuilder(
  BrawlState s,
  BuildPlan plan, {
  int maxFights = 40,
  int? Function(BrawlState)? pick,
  BuildPlan Function(BrawlState)? replan,
  BrawlState Function(BrawlState)? atDock,
  bool sellGoods = true,
  void Function(String step, BrawlState before, BrawlState after)? watch,
}) {
  int? fullAt;
  final fights = <FightStat>[];
  final banked = <int, int>{};
  var steps = 0;
  while (!s.lost && !s.retired && s.fightsWon < maxFights && steps++ < 2000) {
    if (s.docked) {
      banked[s.round] = s.credits;
      if (atDock != null) s = atDock(s);
      final before = s;
      s = shopFor(s, replan?.call(s) ?? plan, sellGoods: sellGoods);
      watch?.call('shop', before, s);
      fullAt ??= s.hasFullBuild ? s.fightsWon : null;
      s = _engine.launch(s);
      continue;
    }
    if (s.awaitingVerdict) {
      s = _engine.goEndless(s);
      continue;
    }
    if (s.result != null) {
      final before = s;
      s = _engine.proceed(s);
      watch?.call('proceed', before, s);
      final c = s.lastCombat;
      if (c != null && !identical(c, before.lastCombat)) {
        fights.add((
          round: before.round,
          enemy: c.enemyName,
          seconds: c.result.seconds,
          outcome: c.result.outcome.name,
          hullLost: (c.playerStartHull - c.result.hull) / c.playerMaxHull,
        ));
      }
      continue;
    }
    // Rearranging is free anywhere, so keep the build in order before
    // every choice too (salvage lands wherever there's room).
    s = arrange(s, replan?.call(s) ?? plan);
    final event = s.currentEvent!;
    final options = [
      for (var i = 0; i < event.choices.length; i++)
        if (_engine.canChoose(s, i)) i,
    ];
    final choice =
        pick?.call(s) ??
        switch (event.id) {
          'chewer' => 0,
          'hell_mourner' => _engine.canChoose(s, 0) ? 0 : options.first,
          _ => bestChoice(s, options),
        };
    final before = s;
    s = _engine.choose(s, choice);
    watch?.call('choose', before, s);
  }
  return BotRun(s, fullAt, fights, banked);
}

/// How [plan] would go for the ship as it is: the fight's result.
CombatResult simulate(BrawlState s, Fight plan) {
  final enemy = _engine.enemyFor(s, plan);
  final player = Combatant(
    name: 'you',
    loadout: s.loadout.forCombat,
    baseHull: baseHull + s.hullUpgrades * ShipStats.hullPerUpgrade,
    hull: s.hull,
  );
  final full = Combatant(
    name: enemy.name,
    loadout: enemy.loadout,
    baseHull: enemy.hull,
  );
  final foe = plan.startHull < 1
      ? Combatant(
          name: enemy.name,
          loadout: enemy.loadout,
          baseHull: enemy.hull,
          hull: (full.maxHull * plan.startHull).round(),
        )
      : full;
  return fight(player, foe, tractorBeam: plan.tractorBeam);
}

/// Credits' worth of a fight: its scrap if won, a disaster if lost. A
/// win's [Fight.winEffects] are worth what [value] says.
double _fightValue(
  BrawlState s,
  Fight plan, [
  double Function(BrawlEffect)? value,
]) {
  final r = simulate(s, plan);
  final hullCost = (s.hull - r.hull) / hullPerCredit;
  return switch (r.outcome) {
    CombatOutcome.loss => -100000,
    CombatOutcome.escape => -hullCost - 20,
    CombatOutcome.win =>
      _engine.enemyFor(s, plan).hull / 10 * plan.scrap +
          plan.winCredits +
          30 * plan.winCards.length +
          plan.winEffects.fold(0.0, (t, e) => t + (value?.call(e) ?? 0)) -
          hullCost,
  };
}

/// Picks the choice a careful captain would: the best expected value in
/// credits, after looking at any fight it leads to.
int bestChoice(BrawlState s, List<int> options) {
  final event = s.currentEvent!;
  final planned = s.plannedFight;
  final baseline = planned == null ? 0.0 : _fightValue(s, planned);
  double value(BrawlEffect e) => switch (e) {
    // A mutiny is coming: fighting it risks the captain, so the bot would
    // cut the colony loose.
    SetFlag(flag: mutinyDue) => value(const CastOff()),
    GainCredits(:final amount) => amount.toDouble(),
    HullChange(:final amount, :final ofMax, :final lethal) => () {
      final change = amount + s.stats.maxHull * ofMax;
      return lethal && change < 0 && -change >= s.hull
          ? -100000.0
          : change / hullPerCredit;
    }(),
    GainCards(:final ids) => 30.0 * ids.length,
    GainRandom(:final count) => 30.0 * count,
    GainCopy() => 60,
    GainAmmo() => 40,
    HullUpgrade() => 100,
    LoseCargo() => -30,
    Fight() => _fightValue(s, e, value) - baseline,
    NoFight() => -baseline,
    EnterHell() => -100000,
    LeaveHell() => 1000,
    EndBrawl() => -1000000,
    Secede() || CastOff() => -500,
    ColonyChange(:final loyalty, :final humans) => 3.0 * loyalty + humans / 20,
    _ => 0,
  };
  var best = options.first;
  var bestValue = double.negativeInfinity;
  for (final i in options) {
    final outcomes = event.choices[i].outcomes;
    final total = outcomes.fold(0.0, (t, o) => t + o.weight);
    final v = outcomes.fold(
      0.0,
      (t, o) =>
          t + o.weight / total * o.effects.fold(0.0, (t, e) => t + value(e)),
    );
    if (v > bestValue) {
      best = i;
      bestValue = v;
    }
  }
  return best;
}
