import 'dart:math';

import '../combat/catalog.dart';
import '../combat/equipment.dart';
import '../rng.dart';

/// The ships a brawl can meet, by stage of the difficulty curve.
///
/// Each stage has a pool of ships of about the same strength, built to
/// trouble different builds: shields stop lasers, drones stop missiles,
/// and teleport bombs go through everything. The first ship in each pool
/// is the one from [act1Enemies] that used to hold that stage alone.
final brawlPools = <List<EnemyTemplate>>[
  // Stage 0: fight 1.
  [
    act1Enemies[0],
    EnemyTemplate(
      'Fuel Rat tow-tug',
      200,
      CombatLoadout.of(['laser_1', 'fabricator_1'], hold: ['feedstock_1']),
    ),
  ],
  // Stage 1: fight 2.
  [
    act1Enemies[1],
    EnemyTemplate(
      'Ál survey boat',
      250,
      CombatLoadout.of(
        ['laser_1', 'shield_1', 'fabricator_1'],
        hold: ['feedstock_1'],
      ),
    ),
    EnemyTemplate(
      'Bhrun ore hauler',
      350,
      CombatLoadout.of(['laser_1', 'plating_1']),
      cargo: ['goods_ore', 'goods_ore'],
    ),
  ],
  // Stage 2: fights 3 and 4.
  [
    act1Enemies[2],
    EnemyTemplate(
      'Pirate picket boat',
      300,
      CombatLoadout.of(['missiles_1', 'missiles_1'], hold: ['missile_crate_1']),
    ),
    EnemyTemplate(
      'Republic customs cutter',
      300,
      CombatLoadout.of([
        'laser_1',
        'shield_1',
        'shield_1',
        'shield_capacitor_1',
      ]),
    ),
  ],
  // Stage 3: fights 5 and 6.
  [
    act1Enemies[3],
    EnemyTemplate(
      'Tern swarm node',
      400,
      CombatLoadout.of(
        ['laser_1', 'fabricator_1', 'fabricator_1', 'capacitors_1'],
        hold: ['feedstock_1', 'feedstock_1'],
      ),
    ),
    EnemyTemplate(
      'Bhrun grain barge',
      550,
      CombatLoadout.of(
        ['laser_1', 'missiles_1', 'plating_1', 'shield_1'],
        hold: ['missile_crate_1'],
      ),
      cargo: ['goods_grain', 'goods_grain', 'goods_chitin'],
    ),
  ],
  // Stage 4: fights 7 and 8.
  [
    act1Enemies[4],
    EnemyTemplate(
      'Gor boarding ram',
      650,
      CombatLoadout.of(
        ['missiles_1', 'missiles_1', 'quick_fuzes_1', 'flak_1', 'plating_1'],
        hold: ['missile_crate_1', 'missile_crate_1'],
      ),
    ),
    EnemyTemplate(
      'Unfortunate gate-wright',
      600,
      CombatLoadout.of(
        ['teleporter_1', 'laser_1', 'jammer_1', 'shield_1'],
        hold: ['teleport_charges_1'],
      ),
    ),
    EnemyTemplate(
      'Elephant galleon',
      800,
      CombatLoadout.of(['laser_1', 'laser_1', 'shield_1', 'plating_1']),
      cargo: ['goods_medicine', 'goods_relics'],
    ),
  ],
  // Stage 5: fights 9 and 10, and every fight after, scaled by act.
  [
    act1Enemies[5],
    EnemyTemplate(
      'Republic bastion',
      1200,
      CombatLoadout.of([
        'laser_2',
        'ion_1',
        'shield_2',
        'shield_1',
        'shield_capacitor_1',
        'shield_capacitor_1',
      ]),
    ),
    EnemyTemplate(
      'Tern hive ark',
      1200,
      CombatLoadout.of(
        ['laser_2', 'laser_1', 'fabricator_2', 'fabricator_1', 'repair_1'],
        hold: ['feedstock_2'],
      ),
    ),
    EnemyTemplate(
      'Gor siege ship',
      1100,
      CombatLoadout.of(
        [
          'missiles_2',
          'missiles_1',
          'quick_fuzes_1',
          'laser_1',
          'plating_1',
          'plating_1',
        ],
        hold: ['missile_crate_2'],
      ),
    ),
    // Teleport bombs through everything but a jam: the late game's reason
    // to carry a jammer, alongside Hell's fire.
    EnemyTemplate(
      'Unfortunate pipe-runner',
      1000,
      CombatLoadout.of(
        [
          'teleporter_1',
          'teleporter_1',
          'fire_control_1',
          'shield_2',
          'jammer_1',
        ],
        hold: ['teleport_charges_1', 'teleport_charges_1'],
      ),
    ),
    EnemyTemplate(
      'Uploaded interceptor',
      900,
      CombatLoadout.of([
        'laser_2',
        'lance_1',
        'fire_control_2',
        'capacitors_1',
        'shield_1',
        'shield_1',
      ]),
    ),
  ],
];

/// Ships that join the last pool from act [lateArrivalAct] on, when
/// captains have had time to build engines that win on fire rate alone.
final lateArrivals = <EnemyTemplate>[
  // A Gor honour guard: its ward lets one blow through at a time, so a ship
  // that fires everything it has spends most of it on the ward, while a
  // few big guns get through it.
  EnemyTemplate(
    'Gor honour guard',
    400,
    CombatLoadout.of(
      [
        'gor_duelling_ward',
        'missiles_1',
        'quick_fuzes_1',
        'laser_1',
        'plating_1',
        'flak_1',
      ],
      hold: ['missile_crate_1'],
    ),
  ),
];

/// The act from which [lateArrivals] can turn up.
const lateArrivalAct = 3;

/// The fight at which Satan comes for the captain. Beating him wins the
/// brawl; after it, the fights go on for score and get steeply harder.
const brawlFinalFight = 27;

/// How much tougher every fight past [brawlFinalFight] gets than the one
/// before, on top of the usual scaling.
const endlessGrowth = 1.3;

/// Which pool each of the first fights draws from. After these, every
/// fight draws from the last pool, and the enemies grow fight by fight
/// (see [brawlScaled]).
const _schedule = [0, 1, 2, 2, 3, 3, 4, 4, 5, 5];

/// The fights drawn from [_schedule], before the enemies start growing.
final openingFights = _schedule.length;

/// The share of its base hull a late enemy gains with every fight after
/// the opening: three times its hull by fight 16, six times by 25.
const lateHullPerFight = 1 / 3;

/// Card tiers late enemies climb with every fight after the opening. Each
/// step moves the lowest-tier card up a tier, so by the final fight the
/// last pool's ships carry mostly Super cards. A ship's threat keeps pace
/// with the captain's merges rather than jumping a tier all at once.
const lateTierStepsPerFight = 0.75;

/// The act a fight at [round] counts as, for the events and ships that
/// only turn up later in a brawl: a new act every four fights after the
/// opening.
int brawlAct(int round) {
  final i = round - 1;
  return i < _schedule.length ? 1 : 2 + (i - _schedule.length) ~/ 4;
}

/// How many times its base hull a late enemy has at fight [round].
double brawlHullScale(int round) =>
    round <= openingFights ? 1 : 1 + (round - openingFights) * lateHullPerFight;

/// How many card tiers a late enemy has climbed by fight [round].
int brawlTierSteps(int round) => round <= openingFights
    ? 0
    : ((round - openingFights) * lateTierStepsPerFight).floor();

/// [enemy] as it is at fight [round]: unchanged through the opening, then
/// tougher with every fight, its hull by [lateHullPerFight] and its cards
/// by [lateTierStepsPerFight].
EnemyTemplate brawlScaled(EnemyTemplate enemy, int round) {
  if (round <= openingFights) return enemy;
  final slots = [...enemy.loadout.slots];
  final hold = <String?>[...enemy.loadout.hold];
  final cards = [
    for (var i = 0; i < slots.length; i++)
      if (slots[i] case final id? when equipmentById(id).merges) (slots, i),
    for (var i = 0; i < hold.length; i++)
      if (equipmentById(hold[i]!).merges) (hold, i),
  ];
  // Each step upgrades the lowest-tier card, earliest slot first, so a
  // ship fills out before its best guns go Super.
  for (var steps = brawlTierSteps(round); steps > 0; steps--) {
    (List<String?>, int)? pick;
    var lowest = Tier.superior.index;
    for (final (list, i) in cards) {
      final tier = equipmentById(list[i]!).tier.index;
      if (tier < lowest) {
        pick = (list, i);
        lowest = tier;
      }
    }
    if (pick == null) break;
    final (list, i) = pick;
    final card = equipmentById(list[i]!);
    list[i] = '${card.family}_${card.tier.next!.index + 1}';
  }
  return EnemyTemplate(
    enemy.name,
    (enemy.hull * brawlHullScale(round)).round(),
    CombatLoadout(slots, hold: [for (final id in hold) id!]),
    cargo: enemy.cargo,
  );
}

/// Scrap for destroying a ship of [maxHull] at fight [round]: a tenth of
/// its hull, but late ships' growth pays only half its share, so the
/// money doesn't outrun the cards it's for.
int brawlScrap(int maxHull, int round) =>
    (maxHull / 10 / pow(brawlHullScale(round), lateScrapDamping)).round();

/// How much of a late enemy's growth in hull its scrap leaves out: 0 pays
/// for all of it, 1 for none.
const lateScrapDamping = 1.0;

List<EnemyTemplate> _poolFor(int round) {
  final i = round - 1;
  if (i < _schedule.length) return brawlPools[_schedule[i]];
  return [
    ...brawlPools.last,
    if (brawlAct(round) >= lateArrivalAct) ...lateArrivals,
  ];
}

/// The enemy waiting at the end of fight [round] in the brawl with [seed].
///
/// Picked from the round's pool by the seed alone, so the next enemy can
/// be shown before launch, and never the same ship twice in a row.
EnemyTemplate brawlEnemy(int round, int seed) {
  EnemyTemplate? last;
  for (var r = 1; r <= round; r++) {
    final pool = [
      for (final e in _poolFor(r))
        if (e.name != last?.name) e,
    ];
    last = GameRng(seed ^ (r * 0x9E3779B1)).pick(pool);
  }
  final enemy = brawlScaled(last!, round);
  if (round <= brawlFinalFight) return enemy;
  final growth = pow(endlessGrowth, round - brawlFinalFight);
  return EnemyTemplate(
    enemy.name,
    (enemy.hull * growth).round(),
    enemy.loadout,
    cargo: enemy.cargo,
  );
}

/// Ships met only when an event sends the captain to them.
enum SpecialEnemy {
  /// The Neo Terran defence network, guarding the exclusion zone. Strong
  /// for its stage on purpose: the warnings were clear.
  neoTerranPlatform(
    EnemyTemplate(
      'Neo Terran defence platform',
      1100,
      CombatLoadout(
        [
          'teleporter_1',
          'teleporter_1',
          'laser_1',
          'plating_2',
          'plating_1',
          null,
          'laser_1',
          'shield_1',
          null,
        ],
        hold: ['teleport_charges_1', 'teleport_charges_1'],
      ),
    ),
    fightsAhead: 5,
  ),

  /// Early elite: the pirate flagship behind the shakedown, named for how
  /// its captain got the job. Lasers boosted on top, fast missiles bottom
  /// left, shields bottom right.
  lastVote(
    EnemyTemplate(
      'The Last Vote',
      400,
      CombatLoadout(
        [
          'laser_1',
          'laser_1',
          'fire_control_1',
          'missiles_1',
          'missiles_1',
          'quick_fuzes_1',
          'shield_1',
          'shield_1',
          'plating_1',
        ],
        hold: ['missile_crate_1', 'missile_crate_1'],
      ),
    ),
  ),

  /// Mid elite: a Gor champion who has come looking for a duel. Missiles
  /// everywhere, thick plating and one drone to cover it.
  gorChampion(
    EnemyTemplate(
      'Gor champion',
      750,
      CombatLoadout(
        [
          'missiles_2',
          'laser_1',
          'fire_control_1',
          'missiles_1',
          'missiles_1',
          'quick_fuzes_1',
          'plating_2',
          'shield_1',
          'fabricator_1',
        ],
        hold: ['missile_crate_2', 'feedstock_1'],
      ),
    ),
  ),

  /// Late elite: a Tern foundry ship that lost touch with the hivemind and
  /// kept building itself bigger out of wrecks. Drones stop missiles and
  /// repair it; shields stop lasers. Teleport bombs and hellfire get in.
  unmergedFoundry(
    EnemyTemplate(
      'Unmerged foundry',
      2000,
      CombatLoadout(
        [
          'laser_2',
          'laser_2',
          'fire_control_2',
          'fabricator_2',
          'fabricator_2',
          'capacitors_1',
          'shield_2',
          'shield_capacitor_1',
          'plating_1',
        ],
        hold: ['feedstock_2', 'feedstock_2'],
      ),
    ),
  ),

  /// Nobody: the one human specially trained to kill the species of the
  /// galactic republic, and his one weapon: forty seconds after the fight
  /// starts he boards, and the captain is dead. In a brawl he prepares his
  /// defences for the captain's ship (see `prepareNobody`); this fit is
  /// only the sample the combat preview shows.
  nobody(
    EnemyTemplate(
      'Nobody',
      900,
      CombatLoadout(
        [
          'nobody_boarding_teleporter',
          null,
          null,
          'fabricator_3',
          null,
          null,
          'shield_3',
          null,
          null,
        ],
        hold: ['feedstock_3'],
      ),
    ),
  ),

  /// A final boss: Lady Idun the Giantess, in the House of the Elephant's
  /// flagship, come for a colony that voted to leave its captain at fight
  /// [brawlFinalFight]. A human ship: missiles, and her fission missiles,
  /// which no drone stops and which take every drone out with them. Not
  /// scaled: tuned with `tool/boss_balance.dart` so a full build of any
  /// style wins and a ship still short of one doesn't.
  idunFlagship(
    EnemyTemplate(
      'The Matriarch',
      12500,
      CombatLoadout(
        [
          'idun_fission',
          'missiles_3',
          'quick_fuzes_2',
          'plating_3',
          'missiles_2',
          'fire_control_2',
          'shield_3',
          'plating_3',
          null,
        ],
        hold: ['missile_crate_3'],
      ),
    ),
    scaled: false,
  ),

  /// A final boss: Shining-head's flagship, crewed by Uploaded zealots,
  /// come for a captain whose colony still likes them at fight
  /// [brawlFinalFight]. Its broadcast talks its way through shields and
  /// drones and turns the enemy's drones to its side. It has fought its
  /// way through the Republic to get here, so it starts the fight badly
  /// holed (see [uploadedFlagshipHull]). Not scaled.
  uploadedFlagship(
    EnemyTemplate(
      'The Ascension',
      12000,
      CombatLoadout([
        'shining_broadcast',
        'lance_3',
        'fire_control_2',
        'repair_2',
        'ion_3',
        'plating_3',
        'shield_3',
        'plating_2',
        'shield_capacitor_2',
      ]),
    ),
    scaled: false,
  ),

  /// The hardest of a brawl's final bosses: the demon lord himself, who
  /// comes up out of Hell for a captain with a full build (every slot Super,
  /// or the Hell Clock) who kills his herald. Hell's own weapons and what
  /// he scavenged from our dimension during the gatecrash. Not scaled:
  /// tuned with `tool/boss_balance.dart` so a full build of any style wins,
  /// though not by much.
  satan(
    EnemyTemplate(
      'Satan',
      14000,
      CombatLoadout(
        [
          'teleporter_2',
          'brimstone_3',
          'teeth_2',
          'jammer_1',
          'ion_3',
          'flak_3',
          'brimstone_2',
          'metal_flesh_3',
          'metal_flesh_3',
        ],
        hold: ['teleport_charges_2'],
      ),
    ),
    scaled: false,
  );

  const SpecialEnemy(this.template, {this.fightsAhead = 0, this.scaled = true});

  /// The share of its hull the Uploaded flagship has left when it reaches
  /// the captain.
  static const uploadedFlagshipHull = 0.55;
  final EnemyTemplate template;

  /// How many fights ahead of the usual enemy this ship is scaled.
  final int fightsAhead;

  /// Whether this ship grows with the brawl at all.
  final bool scaled;

  /// This ship at fight [round].
  EnemyTemplate at(int round) =>
      scaled ? brawlScaled(template, round + fightsAhead) : template;
}
