import 'dart:math';

import 'catalog.dart';
import 'equipment.dart';

/// One side of a fight.
class Combatant {
  Combatant({
    required this.name,
    required this.loadout,
    int baseHull = baseHull,
    int? hull,
  }) : maxHull = baseHull + _sum(loadout, (e) => e.hull),
       hull = hull ?? baseHull + _sum(loadout, (e) => e.hull);

  final String name;
  final CombatLoadout loadout;
  final int maxHull;

  /// Hull going into the fight. Damage carries over between fights.
  final int hull;

  static int _sum(CombatLoadout l, int Function(Equipment) f) => l.slots
      .whereType<String>()
      .map(equipmentById)
      .where((e) => e.kind == CardKind.equipment)
      .fold(0, (total, e) => total + f(e));
}

enum CombatOutcome { win, loss, escape }

/// Something that happened, for the combat screen to replay.
class CombatEvent {
  const CombatEvent(this.time, this.side, this.slot, this.kind, [this.value]);

  /// Seconds since the fight started.
  final double time;

  /// 0 for the first combatant, 1 for the second.
  final int side;
  final int slot;
  final CombatEventKind kind;
  final int? value;
}

enum CombatEventKind {
  laserHit,
  laserAbsorbed,
  missileHit,
  missileIntercepted,

  /// Value is the hull damage. Every enemy drone goes with it.
  fissionHit,

  /// Value is the hull damage that got through.
  broadcastHit,

  /// Value is the drones turned to the broadcaster's side.
  dronesHijacked,
  teleportHit,

  /// Value is the damage dealt; the firing ship takes a quarter of it.
  hellfireHit,
  shieldsCharged,
  droneBuilt,
  outOfAmmo,

  /// A boarder came aboard, and the ship is lost.
  boarded,

  /// Value is the hull damage that got past the shields.
  ionHit,

  /// Value is the drones shot down.
  flakHit,

  /// Value is the shrapnel damage to the hull.
  flakShrapnel,

  /// Value is the hull repaired.
  repaired,
  jamsReady,

  /// A teleport bomb or a hellfire blast an enemy jam stopped. Value is
  /// the hit it stopped.
  jammed,

  /// A hit the enemy's ward stopped. See [Equipment.ward].
  warded,

  /// A hit got through to the hull, and this ship's ward went up.
  wardUp,

  /// Value is the damage.
  railHit,

  /// Value is the damage the shields turned away.
  railDeflected,

  /// A tuner made the card in this slot charge faster, for good. Value is
  /// how much, in percent. See [Tune].
  tuned,

  /// Value is the hull damage. Against anything of Hell, it lights the
  /// alcohol: see [Flame].
  flameHit,
}

/// A finished fight, kept so the combat screen can replay it.
class FightRecord {
  const FightRecord({
    required this.enemyName,
    required this.player,
    required this.enemy,
    required this.playerMaxHull,
    required this.enemyMaxHull,
    required this.playerStartHull,
    required this.result,
    this.salvage = const [],
    this.scrapCredits = 0,
  });

  final String enemyName;
  final CombatLoadout player;
  final CombatLoadout enemy;
  final int playerMaxHull;
  final int enemyMaxHull;
  final int playerStartHull;
  final CombatResult result;

  /// Cards and credits scrapped from the enemy, if the player won.
  final List<String> salvage;
  final int scrapCredits;
}

/// Both ships' state at a moment in the fight.
class CombatSnapshot {
  const CombatSnapshot(this.time, this.hull, this.shield, this.drones);
  final double time;

  /// Indexed by side: 0 is the first combatant.
  final List<int> hull;
  final List<int> shield;
  final List<int> drones;
}

class CombatResult {
  const CombatResult({
    required this.outcome,
    required this.seconds,
    required this.hull,
    required this.enemyHull,
    required this.events,
    this.snapshots = const [],
    this.shots = const [],
    this.tuned = const [],
  });

  /// From the first combatant's point of view.
  final CombatOutcome outcome;
  final double seconds;
  final int hull;
  final int enemyHull;
  final List<CombatEvent> events;

  /// State after every moment something happened, starting at 0 s.
  final List<CombatSnapshot> snapshots;

  /// How many times the first combatant's card in each slot fired, for
  /// cards that grow with every shot (see [Veteran]).
  final List<int> shots;

  /// How much faster, in percent, a tuner made the first combatant's card
  /// in each slot charge this fight, to keep for good. See [Tune].
  final List<int> tuned;

  /// The latest state at or before [time].
  CombatSnapshot at(double time) {
    var best = snapshots.first;
    for (final s in snapshots) {
      if (s.time > time) break;
      best = s;
    }
    return best;
  }
}

/// Each slot's cooldown in seconds after charge boosts, or null for passive
/// equipment and empty slots. For showing timers.
List<double?> cooldownSeconds(CombatLoadout loadout) {
  final side = _Side(Combatant(name: '', loadout: loadout));
  return [for (final c in side.cooldowns) c == null ? null : c / 10];
}

/// Fights last at most this long, unless a tractor beam holds both ships.
const combatTimeLimit = 60.0;

/// No card fires more often than this, in seconds, however many charge
/// boosts stack on it. Boosts add up with no other cap, so a teleport bomb
/// with enough of them fires every second, for as long as its charges last.
const minCooldown = 1.0;

/// Simulates a fight between [a] and [b]. Deterministic: the same ships
/// always fight the same way.
///
/// Time advances in 0.1 s ticks. On each tick every timer counts down, and
/// everything that fires on the same tick resolves together: shields and
/// drones first, then weapons.
CombatResult fight(Combatant a, Combatant b, {bool tractorBeam = false}) {
  final sides = [_Side(a), _Side(b)];
  final events = <CombatEvent>[];
  CombatSnapshot snap(double time) => CombatSnapshot(
    time,
    [for (final s in sides) max(0, s.hull)],
    [for (final s in sides) s.shield],
    [for (final s in sides) s.drones],
  );
  // Cards like the Cursed Orb wake every other card with a tag before the
  // first tick.
  final opening = [
    for (var s = 0; s < 2; s++)
      for (final slot in sides[s].awakened()) (s, slot),
  ];
  opening.sort((x, y) => _order(sides[x.$1], x.$2) - _order(sides[y.$1], y.$2));
  for (final (s, slot) in opening) {
    sides[s].fire(slot, sides[1 - s], 0, s, events);
  }
  final snapshots = [snap(0)];
  const limit = combatTimeLimit * 10;
  var tick = 0;
  while ((tractorBeam || tick < limit) && sides.every((s) => s.hull > 0)) {
    tick++;
    final firing = [
      for (var s = 0; s < 2; s++)
        for (final slot in sides[s].tick()) (s, slot),
    ];
    // Defences first, so a shield that charges this instant counts.
    firing.sort(
      (x, y) => _order(sides[x.$1], x.$2) - _order(sides[y.$1], y.$2),
    );
    for (final (s, slot) in firing) {
      sides[s].fire(slot, sides[1 - s], tick / 10, s, events);
    }
    // Every second, drones and living hulls patch the hull a little, and
    // regenerating shields recover.
    var mended = false;
    if (tick % 10 == 0) {
      for (final side in sides) {
        if (side.hull <= 0) continue;
        mended = side.mend() || mended;
      }
    }
    if (firing.isNotEmpty || mended) snapshots.add(snap(tick / 10));
    if (sides[0].hull <= 0 || sides[1].hull <= 0) break;
    if (tick > 100000) break;
  }
  final outcome = sides[1].hull <= 0 && sides[0].hull > 0
      ? CombatOutcome.win
      : sides[0].hull <= 0
      ? CombatOutcome.loss
      : CombatOutcome.escape;
  return CombatResult(
    outcome: outcome,
    seconds: tick / 10,
    hull: max(0, sides[0].hull),
    enemyHull: max(0, sides[1].hull),
    events: events,
    snapshots: [...snapshots, snap(tick / 10)],
    shots: [...sides[0].shots],
    tuned: [...sides[0].tuning],
  );
}

int _order(_Side side, int slot) => switch (side.gear[slot]!.action) {
  ChargeShields() || BuildDrone() || JamTeleports() => 0,
  _ => 1,
};

/// A combatant's state during a fight.
class _Side {
  _Side(Combatant c)
    : gear = [
        for (final id in c.loadout.slots) id == null ? null : equipmentById(id),
      ],
      hull = c.hull,
      maxHull = c.maxHull {
    final all = gear.whereType<Equipment>();
    maxShield = all.fold(0, (t, e) => t + e.maxShield);
    maxDrones = all.fold(0, (t, e) => t + e.maxDrones);
    maxJams = all.fold(
      0,
      (t, e) =>
          t +
          (e.action is JamTeleports ? (e.action! as JamTeleports).count : 0),
    );
    // Supplies count from the hold too; everything else only from a slot.
    final held = c.loadout.hold
        .map(equipmentById)
        .where((e) => e.kind == CardKind.supplies);
    for (final e in [...all, ...held]) {
      e.ammo.forEach((k, v) => ammo[k] = (ammo[k] ?? 0) + v);
    }
    // Supplies' perks work from the hold as well as a slot.
    final perks = [
      for (final e in [...all, ...held]) ...e.perks,
    ];
    int total<T extends Perk>(int Function(T) f) =>
        perks.whereType<T>().fold(0, (t, p) => t + f(p));
    armour = total<Armour>((p) => p.amount);
    shieldRegen = total<ShieldRegen>((p) => p.perSecond);
    hullRegen = total<HullRegen>((p) => p.perSecond);
    droneRate = droneRepair + total<DronePatch>((p) => p.extra);
    reflector = [
      for (var i = 0; i < 9; i++)
        if (gear[i]?.perk<Reflect>() != null) i,
    ].firstOrNull;
    if (perks.any((p) => p is StartShielded)) shield = maxShield;
    drones = min(maxDrones, total<StartDrones>((p) => p.count));
    shipBoosts = [
      for (final p in perks)
        if (p is DamageBoost && p.scope == BoostScope.ship) p,
    ];
    ofHell = all.any((e) => e.has(CardTag.hellish));
    for (var i = 0; i < 9; i++) {
      final link = gear[i]?.link;
      for (final t in linkTargets(gear, i)) {
        switch (link) {
          case Echo():
            echoes.add(t);
          case final CountingFrame frame:
            framed[t] = frame;
          case Yoke(:final cut, :final damage):
            yokeCut[t] += cut;
            yokeDamage[t] += damage;
          case Hone():
          // Works between fights: see Loadout.keepGrowth.
          case null:
            tunes[i] = t;
        }
      }
    }
    secondWind = total<SecondWind>((p) => p.percent);
    cooldowns = [for (var i = 0; i < 9; i++) _cooldownTicks(i)];
    boosts = [for (var i = 0; i < 9; i++) _damageBoost(i)];
    timers = [
      for (final (i, c) in cooldowns.indexed)
        c == null ? null : max(1, (c * (1 - _headStart(i))).round()),
    ];
    wardSeconds = all.fold(0.0, (t, e) => max(t, e.ward));
  }

  /// Slots that fire at the very start: every card with a tag that
  /// another slotted card [Equipment.awakens].
  List<int> awakened() => [
    for (var i = 0; i < 9; i++)
      if (gear[i] case final e? when e.action != null)
        if (_awakeners(i).any(e.has)) i,
  ];

  /// Tags woken by every slotted card except the one in [slot].
  Iterable<CardTag> _awakeners(int slot) => [
    for (var j = 0; j < 9; j++)
      if (j != slot) ?gear[j]?.awakens,
  ];

  final List<Equipment?> gear;
  int hull;
  final int maxHull;
  int shield = 0;
  int drones = 0;
  int jams = 0;
  late final int maxJams;

  /// Shots fired from each slot this fight, for lances and every card
  /// that grows with each shot.
  final shots = List.filled(9, 0);
  late final int maxShield;
  late final int maxDrones;
  final ammo = <Ammo, int>{};
  late final List<int?> cooldowns;
  late final List<int?> timers;

  /// Taken off every hit on the hull, down to half. See [Armour].
  late final int armour;
  late final int shieldRegen;
  late final int hullRegen;

  /// Hull each drone out repairs a second.
  late final int droneRate;

  /// The slot of a jammer that sends what it jams back, if any.
  late final int? reflector;

  /// How long this ship's ward stays up after a hit, or 0 without one.
  late final double wardSeconds;

  /// Whether this ship is of Hell: anything Hellish aboard. Flamers light
  /// it up. See [Flame].
  late final bool ofHell;

  /// Slots that fire twice, each second shot due this many ticks after the
  /// first. See [Echo].
  final echoes = <int>{};
  final echoTimers = List<int?>.filled(9, null);
  static const echoDelay = 2;

  /// Slots whose every few shots hit harder. See [CountingFrame].
  final framed = <int, CountingFrame>{};

  /// The slot each tuner works on. See [Tune].
  final tunes = <int, int>{};

  /// How much faster, in percent, a tuner has made each slot charge this
  /// fight, on top of what it was tuned before.
  final tuning = List.filled(9, 0);

  /// What a [Yoke] adds to each slot: charge cut and damage, in percent.
  final yokeCut = List.filled(9, 0);
  final yokeDamage = List.filled(9, 0);

  /// How much of its maximum hull this ship regrows the first time it
  /// falls below a third, in percent, or 0. See [SecondWind].
  late final int secondWind;
  bool _windUsed = false;

  /// Hull a second wind has just regrown, for the log. See [_hurt].
  int windPending = 0;

  /// How much slower, in percent, every card aboard charges for the rest
  /// of the fight. See [Sap].
  int sapped = 0;

  /// The fight time the ward drops again.
  double wardUntil = -1;

  bool _warded(double time) => wardSeconds > 0 && time < wardUntil;

  /// How much harder, in percent, each slot's weapon hits for the cards
  /// around it. See [DamageBoost].
  late final List<int> boosts;

  /// Damage boosts that reach every weapon aboard.
  late final List<DamageBoost> shipBoosts;

  /// Cooldown in ticks after every charge boost that reaches this slot.
  /// Triangle boosts cut the charge time and ship-wide boosts raise the fire
  /// rate: see [ChargeBoost].
  int? _cooldownTicks(int slot) {
    final e = gear[slot];
    final base = e?.cooldown;
    if (e == null || base == null || e.action == null) return null;
    // A flamer's safety interlock won't light it beside Hellish cards.
    if (e.forbids case final tag?
        when gear.any((g) => g != null && g.has(tag))) {
      return null;
    }
    var cut = yokeCut[slot];
    var rate = 0;
    for (var j = 0; j < 9; j++) {
      final boost = gear[j]?.boost;
      if (j == slot || boost == null) continue;
      if (boost.scope == BoostScope.triangle && j ~/ 3 != slot ~/ 3) continue;
      if (boost.only != null && e.action.runtimeType != boost.only) continue;
      if (boost.tag != null && !e.has(boost.tag!)) continue;
      if (boost.maxDamage != null && (e.damage ?? 0) > boost.maxDamage!) {
        continue;
      }
      if (boost.scope == BoostScope.triangle) {
        cut += boost.percent;
      } else {
        rate += boost.percent;
      }
    }
    // Tuning is the card's own: it shortens the charge before any boost.
    final tuned = min(maxTune, e.tuned + tuning[slot]);
    final seconds = max(
      minCooldown,
      base * (100 - tuned) / 100 * max(0, 100 - cut) / 100 * 100 / (100 + rate),
    );
    return (seconds * 10).round();
  }

  /// How far charged the card in [slot] starts the fight: the best head
  /// start aboard that reaches it.
  double _headStart(int slot) => gear.whereType<Equipment>().fold(
    0.0,
    (t, e) => e.headStartTag == null || gear[slot]!.has(e.headStartTag!)
        ? max(t, e.headStart)
        : t,
  );

  /// The damage boost from the other cards in [slot]'s triangle, and from
  /// ship-wide boosts.
  int _damageBoost(int slot) {
    final e = gear[slot];
    if (e == null || e.damage == null) return 0;
    bool fits(DamageBoost p) =>
        p.only == null || e.action.runtimeType == p.only;
    var boost = yokeDamage[slot];
    for (var j = slot ~/ 3 * 3; j < slot ~/ 3 * 3 + 3; j++) {
      if (j == slot) continue;
      for (final p in gear[j]?.perks ?? const <Perk>[]) {
        if (p is DamageBoost && p.scope == BoostScope.triangle && fits(p)) {
          boost += p.percent;
        }
      }
    }
    for (final p in shipBoosts) {
      if (fits(p)) boost += p.percent;
    }
    return boost;
  }

  /// What a shot of [base] from [slot] amounts to, with what the card has
  /// gained this fight and the boosts around it. Counts the shot.
  int _power(int slot, int base) {
    final e = gear[slot]!;
    final ramp =
        e.perks.whereType<Frenzy>().fold(0, (t, p) => t + p.perShot) +
        e.perks.whereType<Veteran>().fold(0, (t, p) => t + p.perShot);
    var hit = (base + ramp * shots[slot]) * (100 + boosts[slot]) ~/ 100;
    shots[slot]++;
    if (framed[slot] case final frame? when shots[slot] % frame.every == 0) {
      hit *= frame.times;
    }
    return hit;
  }

  /// Takes [amount] of hull damage from the enemy, less [armour], and
  /// returns what got through.
  int _hurt(int amount) {
    if (amount <= 0) return 0;
    final taken = max(amount - armour, (amount + 1) ~/ 2);
    hull -= taken;
    if (secondWind > 0 && !_windUsed && hull > 0 && hull < maxHull / 3) {
      _windUsed = true;
      windPending += _patch(maxHull * secondWind ~/ 100);
    }
    return taken;
  }

  /// Patches [amount] hull, up to the maximum, and returns what it patched.
  int _patch(int amount) {
    final patched = max(0, min(amount, maxHull - hull));
    hull += patched;
    return patched;
  }

  /// A second's worth of drone repairs, regrowing hull and regenerating
  /// shields. Returns whether anything changed.
  bool mend() {
    final patched = _patch(drones * droneRate + hullRegen);
    final before = shield;
    shield = min(maxShield, shield + shieldRegen);
    return patched > 0 || shield != before;
  }

  /// Counts every timer down one tick and returns the slots that fire.
  List<int> tick() {
    final fired = <int>[];
    for (var i = 0; i < 9; i++) {
      if (echoTimers[i] case final e?) {
        if (e <= 1) {
          fired.add(i);
          echoTimers[i] = null;
        } else {
          echoTimers[i] = e - 1;
        }
      }
      final t = timers[i];
      if (t == null) continue;
      if (t <= 1) {
        fired.add(i);
        timers[i] = (cooldowns[i]! * (100 + sapped) / 100).round();
        if (echoes.contains(i)) echoTimers[i] = echoDelay;
      } else {
        timers[i] = t - 1;
      }
    }
    return fired;
  }

  bool _use(Ammo kind) {
    final left = ammo[kind] ?? 0;
    if (left <= 0) return false;
    ammo[kind] = left - 1;
    return true;
  }

  /// Fires the card in [slot] at [enemy]. An enemy ward blocks the shot
  /// outright, though it still uses up its ammo; a shot that gets through
  /// to the enemy's hull puts the ward up.
  void fire(
    int slot,
    _Side enemy,
    double time,
    int side,
    List<CombatEvent> log,
  ) {
    final card = gear[slot]!;
    final action = card.action!;
    if (enemy._warded(time) &&
        _blockedByWard(action) &&
        card.perk<IgnoresWard>() == null) {
      final ammo = switch (action) {
        FireMissile() || FissionMissile() => Ammo.missiles,
        TeleportBomb() => Ammo.teleportCharges,
        _ => null,
      };
      final kind = ammo == null || _use(ammo)
          ? CombatEventKind.warded
          : CombatEventKind.outOfAmmo;
      log.add(CombatEvent(time, side, slot, kind));
      return;
    }
    final before = enemy.hull;
    _shoot(slot, enemy, time, side, log);
    final dealt = before - enemy.hull;
    if (dealt > 0) {
      if (card.perk<Lifesteal>() case final steal?) {
        final patched = _patch(dealt * steal.percent ~/ 100);
        if (patched > 0) {
          log.add(
            CombatEvent(time, side, slot, CombatEventKind.repaired, patched),
          );
        }
      }
      if (card.perk<Sap>() case final sap?) {
        enemy.sapped = min(sap.most, enemy.sapped + sap.percent);
      }
    }
    for (final (s, ship) in [(side, this), (1 - side, enemy)]) {
      if (ship.windPending <= 0) continue;
      final heart = ship.gear.indexWhere((e) => e?.perk<SecondWind>() != null);
      log.add(
        CombatEvent(time, s, heart, CombatEventKind.repaired, ship.windPending),
      );
      ship.windPending = 0;
    }
    if (enemy.wardSeconds > 0 && enemy.hull < before) {
      enemy.wardUntil = time + enemy.wardSeconds;
      final ward = enemy.gear.indexWhere((e) => (e?.ward ?? 0) > 0);
      log.add(CombatEvent(time, 1 - side, ward, CombatEventKind.wardUp));
    }
  }

  /// Everything aimed at the enemy, bar a boarder: nothing stops those.
  static bool _blockedByWard(Action action) => switch (action) {
    ChargeShields() ||
    BuildDrone() ||
    JamTeleports() ||
    Repair() ||
    Tune() => false,
    Board() => false,
    _ => true,
  };

  void _shoot(
    int slot,
    _Side enemy,
    double time,
    int side,
    List<CombatEvent> log,
  ) {
    void note(CombatEventKind kind, [int? value]) =>
        log.add(CombatEvent(time, side, slot, kind, value));
    final card = gear[slot]!;
    final pierce = card.perks.whereType<PierceShields>().fold(
      0,
      (t, p) => t + p.percent,
    );

    /// A hit that shields soak up, all but the share that pierces them.
    /// Returns what reached the hull.
    int beam(int hit) {
      final absorbed = min(enemy.shield, hit - hit * min(100, pierce) ~/ 100);
      enemy.shield -= absorbed;
      return enemy._hurt(hit - absorbed);
    }

    /// Teleport bombs and hellfire go through shields and drones, but not
    /// through a jam the enemy has ready: it stops the [hit], all of it, or
    /// half for a card that [ResistsJams]. A reflecting jammer sends what it
    /// stopped home, as a [kind] hit. Returns what got through.
    int jammed(int hit, CombatEventKind kind) {
      if (enemy.jams <= 0) return hit;
      enemy.jams--;
      final through = card.perk<ResistsJams>() == null ? 0 : hit ~/ 2;
      note(CombatEventKind.jammed, hit - through);
      if (enemy.reflector case final back?) {
        log.add(CombatEvent(time, 1 - side, back, kind, _hurt(hit - through)));
      }
      return through;
    }

    switch (card.action!) {
      case FireLaser(:final damage):
        final taken = beam(_power(slot, damage));
        note(
          taken == 0 ? CombatEventKind.laserAbsorbed : CombatEventKind.laserHit,
          taken,
        );
      case FireMissile(:final damage):
        if (!_use(Ammo.missiles)) return note(CombatEventKind.outOfAmmo);
        final hit = _power(slot, damage);
        if (enemy.drones > 0) {
          enemy.drones--;
          if (card.perk<Overpenetrate>() == null) {
            return note(CombatEventKind.missileIntercepted, hit);
          }
          note(CombatEventKind.missileHit, enemy._hurt(hit ~/ 2));
        } else {
          note(CombatEventKind.missileHit, enemy._hurt(hit));
        }
      case FissionMissile(:final damage):
        if (!_use(Ammo.missiles)) return note(CombatEventKind.outOfAmmo);
        enemy.drones = 0;
        note(CombatEventKind.fissionHit, enemy._hurt(_power(slot, damage)));
      case Broadcast(:final damage, :final steal):
        final turned = min(enemy.drones, steal);
        enemy.drones -= turned;
        drones += turned;
        if (turned > 0) note(CombatEventKind.dronesHijacked, turned);
        note(CombatEventKind.broadcastHit, enemy._hurt(_power(slot, damage)));
      case TeleportBomb(:final damage):
        if (!_use(Ammo.teleportCharges)) {
          return note(CombatEventKind.outOfAmmo);
        }
        final hit = _power(slot, damage);
        final through = jammed(hit, CombatEventKind.teleportHit);
        if (through > 0) {
          note(CombatEventKind.teleportHit, enemy._hurt(through));
        }
      case IonBlast(:final damage):
        final hit = _power(slot, damage);
        final stripped = min(enemy.shield, hit);
        enemy.shield -= stripped;
        final leftover = hit - stripped;
        final through = card.perk<Overload>() == null
            ? leftover ~/ 3
            : leftover;
        note(CombatEventKind.ionHit, enemy._hurt(through));
      case Flak(:final count, :final shrapnel):
        final downed = min(enemy.drones, count);
        enemy.drones -= downed;
        if (downed > 0) note(CombatEventKind.flakHit, downed);
        if (downed < count) {
          note(CombatEventKind.flakShrapnel, beam((count - downed) * shrapnel));
        }
      case RailShot(:final damage):
        if (enemy.shield > 0) {
          if (card.perk<ShieldBreaker>() != null) enemy.shield = 0;
          return note(CombatEventKind.railDeflected, damage);
        }
        note(CombatEventKind.railHit, enemy._hurt(_power(slot, damage)));
      case Repair(:final amount):
        final patched = _patch(_power(slot, amount));
        if (patched <= 0) return;
        note(CombatEventKind.repaired, patched);
      case LanceShot(:final damage, :final ramp):
        final taken = beam(_power(slot, damage + ramp * shots[slot]));
        note(
          taken == 0 ? CombatEventKind.laserAbsorbed : CombatEventKind.laserHit,
          taken,
        );
      case Tune(:final percent):
        final t = tunes[slot];
        if (t == null) return;
        final was = min(maxTune, gear[t]!.tuned + tuning[t]);
        if (was >= maxTune) return;
        tuning[t] = min(maxTune - gear[t]!.tuned, tuning[t] + percent);
        final old = cooldowns[t]!;
        cooldowns[t] = _cooldownTicks(t);
        // The charge under way speeds up too.
        if (timers[t] case final left?) {
          timers[t] = max(1, (left * cooldowns[t]! / old).round());
        }
        log.add(
          CombatEvent(
            time,
            side,
            t,
            CombatEventKind.tuned,
            min(maxTune, gear[t]!.tuned + tuning[t]) - was,
          ),
        );
      case JamTeleports():
        if (jams >= maxJams) return;
        jams = maxJams;
        note(CombatEventKind.jamsReady, jams);
      case Hellfire():
        final hellfire = card.action! as Hellfire;
        final hit = _power(slot, hellfire.damage);
        // Lit is lit: the shooter burns whether or not it gets through.
        hull -= hellfire.recoilFor(hit);
        final through = jammed(hit, CombatEventKind.hellfireHit);
        if (through > 0) {
          note(CombatEventKind.hellfireHit, enemy._hurt(through));
        }
      case Board():
        enemy.hull = 0;
        note(CombatEventKind.boarded);
      case Flame(:final damage, :final vsHell):
        if (enemy.ofHell) {
          note(CombatEventKind.flameHit, enemy._hurt(_power(slot, vsHell)));
        } else {
          final taken = beam(_power(slot, damage));
          note(
            taken == 0
                ? CombatEventKind.laserAbsorbed
                : CombatEventKind.flameHit,
            taken,
          );
        }
      case ChargeShields():
        final full = shield >= maxShield;
        shield = maxShield;
        note(CombatEventKind.shieldsCharged, shield);
        // A generator with nothing to refill patches the hull instead.
        final overflow = card.perk<Overflow>();
        if (full && overflow != null) {
          final patched = _patch(overflow.amount);
          if (patched > 0) note(CombatEventKind.repaired, patched);
        }
      case BuildDrone(:final count):
        if (drones >= maxDrones) return;
        var built = 0;
        while (built < count &&
            drones < maxDrones &&
            _use(Ammo.droneFeedstock)) {
          drones++;
          built++;
        }
        if (built == 0) return note(CombatEventKind.outOfAmmo);
        note(CombatEventKind.droneBuilt, drones);
    }
  }
}
