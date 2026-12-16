import 'dart:math';

import '../captain/species.dart';
import '../combat/catalog.dart';
import '../combat/combat.dart';
import '../combat/equipment.dart';
import '../deck/loadout.dart';
import 'brawl_state.dart';

/// Nobody does his homework before he hunts (see `lore/AI notes/Nobody.md`).
///
/// His only weapon is the boarding teleporter: forty seconds after the
/// fight starts he boards, and the captain is dead. He never shoots back,
/// so all that matters is whether the captain's guns get through his
/// defences in time, and he chooses those defences for the ship in front
/// of him:
///
/// - His training: he was made to kill the species of the Republic, so
///   the first card he brings is his standard answer to the captain's
///   species, whatever the ship carries ([nobodyTraining]). A captain who
///   plays against type wastes it.
/// - His homework: he rehearses the fight against the captain's ship as
///   it left the dock, its triforce and the supplies in its hold, and adds
///   one card at a time from [nobodyFamilies], each time the one that lets
///   the least damage through in forty seconds. Rehearsing in the real
///   combat simulator sees everything a rule of thumb would miss: ammo
///   running out, charge boosts and links, ion stripping shields, flak
///   downing drones, teleporters a jammer can't stop.
///
/// His cards come at the tier of the captain's best weapon, and he brings
/// hull for [nobodyHullShare] of what the captain's guns could do to an
/// undefended ship in forty seconds, so a ship beats him by getting enough
/// past his defences, early or late. He can't see what's
/// sitting unslotted in the hold: a captain who reads his kit and swaps a
/// different weapon in before the fight beats his homework.
EnemyTemplate prepareNobody(BrawlState s) {
  final ship = s.loadout.forCombat;
  final best = _bestWeaponTier(ship);
  final tier = Tier.values[max(0, best.index - nobodyTierBelow)];
  final player = Combatant(
    name: 'you',
    loadout: ship,
    baseHull: baseHull + s.hullUpgrades * ShipStats.hullPerUpgrade,
    hull: s.hull,
  );
  final hull = max(nobodyHull, (firepower(player) * nobodyHullShare).round());
  final kit = [nobodyTraining[s.species]!];
  while (kit.length < nobodyDefences) {
    String? best;
    var bestScore = double.negativeInfinity;
    for (final family in nobodyFamilies) {
      final score = _rehearse(player, nobodyShip([...kit, family], tier, hull));
      if (score > bestScore) {
        best = family;
        bestScore = score;
      }
    }
    kit.add(best!);
  }
  return nobodyShip(kit, tier, hull);
}

/// The share of maximum hull a captain he's hunting loses getting away,
/// when he isn't waiting at the end of the lane.
const nobodyRunCost = 0.3;

/// How many tiers below the captain's best weapon Nobody's cards come:
/// tailored, not overwhelming. He flies a small ship.
const nobodyTierBelow = 0;

/// How many defence cards Nobody brings, his training included.
const nobodyDefences = 3;

/// Nobody's hull before his cards, at the least.
const nobodyHull = 300;

/// The share of the captain's [firepower] Nobody brings hull for, before
/// his cards' own.
const nobodyHullShare = 0.25;

/// What [player]'s guns do in forty seconds to a ship with nothing to stop
/// them: Nobody's measure of a captain.
int firepower(Combatant player) {
  const tough = 1 << 30;
  final r = fight(
    player,
    Combatant(
      name: 'target',
      loadout: CombatLoadout.of([boardingTeleporter.id]),
      baseHull: tough,
    ),
    tractorBeam: true,
  );
  return tough - r.enemyHull;
}

/// What Nobody always brings against each species: the answer to the
/// ship its captains usually fly. Tern and Ál ships shoot lasers (Tern
/// from behind shields, Ál from behind drones), Gor ships fire missiles,
/// Unfortunate ships teleport bombs, and Bhrun haulers carry a bit of
/// everything under thick plating.
const nobodyTraining = {
  Species.tern: 'shield',
  Species.al: 'shield',
  Species.bhrun: 'plating',
  Species.gor: 'fabricator',
  Species.unfortunate: 'jammer',
};

/// The defences Nobody can bring: human gear, nothing from Hell, and
/// nothing that would charge his teleporter faster. In order of
/// preference when two do equally well: armour is never wasted.
const nobodyFamilies = [
  'plating',
  'shield',
  'fabricator',
  'jammer',
  'shield_capacitor',
  'repair',
];

/// Nobody's ship with [kit] at [tier]. The boarding teleporter sits alone
/// at the top; his defences fill the bottom triangles first, shields
/// together so a capacitor speeds up the generators beside it.
EnemyTemplate nobodyShip(List<String> kit, Tier tier, int hull) {
  final slots = List<String?>.filled(Loadout.slotCount, null);
  slots[0] = boardingTeleporter.id;
  final placed = [...kit]
    ..sort((a, b) => _placing.indexOf(a) - _placing.indexOf(b));
  for (final (i, family) in placed.indexed) {
    slots[_fillOrder[i]] = '${family}_${tier.index + 1}';
  }
  return EnemyTemplate(
    'Nobody',
    hull,
    CombatLoadout(
      slots,
      hold: [
        for (final family in kit)
          if (family == 'fabricator') 'feedstock_${tier.index + 1}',
      ],
    ),
  );
}

/// Where Nobody's defences go, in order: the bottom left triangle, the
/// bottom right, then beside the teleporter.
const _fillOrder = [3, 4, 5, 6, 7, 8, 1, 2];

/// The order Nobody lays his defences out in.
const _placing = [
  'shield',
  'shield_capacitor',
  'fabricator',
  'jammer',
  'plating',
  'repair',
];

/// How well [nobody] holds out against [player]: more than a million if
/// he lasts until he boards (the more hull he has left, the better),
/// otherwise the seconds he lasted.
double _rehearse(Combatant player, EnemyTemplate nobody) {
  final result = fight(
    player,
    Combatant(
      name: nobody.name,
      loadout: nobody.loadout,
      baseHull: nobody.hull,
    ),
    tractorBeam: true,
  );
  return result.enemyHull > 0 ? 1e6 + result.enemyHull : result.seconds;
}

/// Whether [card] hurts the enemy: anything that fires at it.
bool isWeapon(Equipment card) => switch (card.action) {
  null ||
  ChargeShields() ||
  BuildDrone() ||
  JamTeleports() ||
  Repair() ||
  Board() => false,
  _ => true,
};

/// The tier of the best weapon in [ship]'s triforce, unique cards counting
/// as Super: the tier Nobody brings his cards at.
Tier _bestWeaponTier(CombatLoadout ship) {
  var best = Tier.basic;
  for (final id in ship.slots.whereType<String>()) {
    final card = equipmentById(id);
    if (!isWeapon(card)) continue;
    final tier = card.tier == Tier.unique ? Tier.superior : card.tier;
    if (tier.index > best.index) best = tier;
  }
  return best;
}

/// What the captain's sensors make of Nobody's ship [nobody], and which of
/// the cards in [s]'s triforce each of his defences is for.
String nobodyReport(BrawlState s, EnemyTemplate nobody) {
  final weapons = [
    for (final id in s.loadout.slots.whereType<String>())
      if (equipmentById(id) case final card when isWeapon(card)) card,
  ];
  final training = nobodyTraining[s.species]!;
  var trainingShown = false;
  // Each line: what his cards are for, and the cards, in order.
  final lines = <String, List<String>>{};
  for (final id in nobody.loadout.slots.whereType<String>()) {
    final card = equipmentById(id);
    if (card.id == boardingTeleporter.id) continue;
    final String purpose;
    if (card.family == training && !trainingShown) {
      trainingShown = true;
      purpose = 'what he always brings against ${s.species.name} ships';
    } else {
      final targets = [
        for (final w in weapons)
          if (_answers(card.family, w)) w.name,
      ];
      purpose = targets.isEmpty
          ? 'whatever gets through'
          : 'your ${_and(_counted(targets).split(', '))}';
    }
    (lines[purpose] ??= []).add(card.name);
  }
  final kit = [
    for (final MapEntry(key: purpose, value: cards) in lines.entries)
      '• ${_counted(cards)}: $purpose',
  ];
  return 'Your sensors find far more on that little ship than it should '
      'carry. He has done his homework on you:\n${kit.join('\n')}\n\n'
      'And one more thing, charging slowly: a boarding teleporter, sized '
      'for one man.';
}

/// Whether a card of Nobody's [family] is there to stop [weapon].
bool _answers(String family, Equipment weapon) => switch (family) {
  'shield' || 'shield_capacitor' => switch (weapon.action) {
    FireLaser() || LanceShot() || RailShot() || Flame() => true,
    _ => false,
  },
  'fabricator' => weapon.action is FireMissile,
  'jammer' => weapon.action is TeleportBomb || weapon.action is Hellfire,
  _ => false,
};

/// Card names with repeats counted: "Shield Array ×2, Capacitor Ring".
String _counted(List<String> names) {
  final counts = <String, int>{};
  for (final n in names) {
    counts[n] = (counts[n] ?? 0) + 1;
  }
  return [
    for (final MapEntry(key: name, value: n) in counts.entries)
      n == 1 ? name : '$name ×$n',
  ].join(', ');
}

/// "a", "a and b", "a, b and c".
String _and(List<String> items) => items.length == 1
    ? items.single
    : '${items.take(items.length - 1).join(', ')} and ${items.last}';
