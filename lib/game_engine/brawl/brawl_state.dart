import '../captain/species.dart';
import '../combat/catalog.dart';
import '../combat/combat.dart';
import '../combat/equipment.dart';
import '../deck/loadout.dart';
import '../gambling/blackjack.dart';
import '../gambling/roulette.dart';
import '../gambling/twenty_seven.dart';
import '../market.dart';
import '../run_state.dart';
import 'brawl.dart';
import 'brawl_enemies.dart';
import 'brawl_events.dart';

/// Stations a brawl can dock at. Commodity prices differ between them.
const brawlStations = {
  'orcha': 'Orcha Station',
  'center': 'The Center',
  'ghor_dum': 'Ghor-Dhum',
  'bhrun_gai': 'Bhrun-Gai',
  'kepler': 'Kepler',
  'ur_gor': 'Ur-Gor',
  'trae_trae_tene': 'Træ Træ Tene',
  'ulaval': 'Úlavan',
  'kyndari': 'Kyndari',
  'narcillia': 'Narcillia',
  'zirmai': 'Zirmai',
  'kyberon': 'Kyberon',
};

/// The games in every station's gambling den.
enum GamblingGame {
  al(
    '27',
    'The Ál counting game. Count up in threes; walk away at 9 or '
        'go for 27.',
  ),
  roulette(
    'Roulette',
    'The humans brought it, and still count in tens. '
        'Red, black or a number.',
  ),
  blackjack(
    'Blackjack',
    'Another human game. Get closer to 21 than the '
        'dealer.',
  );

  const GamblingGame(this.label, this.blurb);
  final String label;
  final String blurb;
}

/// Stations where lots of humans live.
const _humanStations = {'orcha', 'kepler'};

/// Families left out of brawl mode: Hell shielding and fuel tanks do
/// nothing without a map.
const brawlExcludedFamilies = {'barrier', 'tanks'};

final brawlFamilies = [
  for (final f in equipmentFamilies)
    if (!brawlExcludedFamilies.contains(f.id)) f,
];

bool _allowed(String id) =>
    !brawlExcludedFamilies.contains(equipmentById(id).family);

/// The cards a species starts a brawl with: its ship's cards, colony and
/// hold, minus anything left out of brawl mode.
List<String> brawlStartingCards(Species species) => [
  for (final id in [
    ...species.ship.startingCards,
    ...species.ship.startingColony,
    ...species.ship.startingHold,
  ])
    if (_allowed(id)) id,
];

/// A brawl in progress. Like [RunState], the engine works on a [clone] and
/// never mutates a state it was handed.
class BrawlState {
  BrawlState({
    required this.seed,
    required this.species,
    required this.rngState,
    required this.hull,
    required this.loadout,
    required this.credits,
    required this.station,
    required this.market,
    this.round = 1,
    this.fightsWon = 0,
    this.hullUpgrades = 0,
    this.event,
    this.result,
    this.plannedFight,
    this.inHell = false,
    this.hellTurns = 0,
    this.leavingHell = false,
    this.lastCombat,
    this.lastSpin,
    this.twentySeven,
    this.blackjack,
    this.lost = false,
    this.ending,
    this.humans = const HumanResources(count: 0, loyalty: 50, drift: 0),
    this.retired = false,
    this.inTransit = false,
    this.nobodyKit,
    Set<String>? flags,
    Map<String, int>? counters,
    List<String>? log,
    List<String>? wreckage,
  }) : flags = flags ?? {},
       counters = counters ?? {},
       log = log ?? [],
       wreckage = wreckage ?? [];

  /// Fixes commodity prices at each station for the whole brawl.
  final int seed;
  final Species species;
  int rngState;

  /// How far along the difficulty curve the brawl is, from 1. Usually one
  /// more than the fights so far, until Hell's clocks get involved.
  int round;
  int fightsWon;
  int hull;
  int hullUpgrades;
  Loadout loadout;
  int credits;

  /// Key into [brawlStations]: where the ship is docked, or last docked.
  String station;
  Market market;

  /// The event in front of the captain, if any.
  String? event;

  /// What came of the captain's choice, once they've made it.
  String? result;

  /// The fight that follows the current event.
  Fight? plannedFight;
  bool inHell;
  int hellTurns;

  /// Set when an event lets the ship out of Hell, until it docks.
  bool leavingHell;
  FightRecord? lastCombat;

  /// The most recent roulette spin, for the wheel to play back.
  RouletteSpin? lastSpin;

  /// The game of 27 on the table, in progress or just finished.
  TwentySeven? twentySeven;

  /// The hand of blackjack on the table, in progress or just finished.
  Blackjack? blackjack;
  bool lost;

  /// How a [lost] brawl ended, if not with the ship breaking apart.
  BrawlEnding? ending;

  /// The human colony aboard.
  HumanResources humans;
  Set<String> flags;

  /// What happened since the last decision, for the screen.
  List<String> log;

  /// Cards won or found with no room aboard. The captain can jettison
  /// something to take them, until the ship moves on.
  List<String> wreckage;

  /// Set when a captain who beat a final boss retires: the brawl is won and
  /// over.
  bool retired;

  /// Between a fight and the next dock, with an event in front of the
  /// captain.
  bool inTransit;

  /// Nobody's ship, prepared for this captain's when he turned up: see
  /// `prepareNobody`. Kept as it was, so a captain who rearranges after
  /// reading it fights the ship he prepared for a different one.
  EnemyTemplate? nobodyKit;

  /// Story numbers, like the size of the Hellborn cell in the colony.
  Map<String, int> counters;

  int counter(String key) => counters[key] ?? 0;

  /// Hellborn agents hidden in the colony. They never out themselves.
  int get hellbornCell => counter(hellbornCellKey);

  /// The universal draft for Neo Terra is on.
  bool get drafted => flags.contains(draftOn);

  /// Satan is coming: a captain with a full build killed his herald, and
  /// he hasn't been beaten yet.
  bool get satanDue =>
      flags.contains(satanSummoned) && !flags.contains(beatSatan);

  /// The brawl has reached [brawlFinalFight] with nobody beaten yet: Lady
  /// Idun or Shining-head is coming, whichever [secessionDue] says.
  bool get finalDue => round >= brawlFinalFight && !flags.contains(wonBrawl);

  /// At the final fight, the colony still doesn't like its captain, and
  /// votes to leave for the House of the Elephant.
  bool get secessionDue =>
      finalDue && humans.count > 0 && humans.loyalty < secedeBelow;

  /// Every triforce slot holds a Super card, or a unique card that stands
  /// in for one (see [superUniques]). See [fullBuild].
  bool get hasFullBuild => loadout.slots.every(
    (id) =>
        id != null &&
        (superUniques.contains(baseId(id)) ||
            equipmentById(id).tier == Tier.superior),
  );

  /// The final bosses beaten so far, first one first.
  List<String> get bossesBeaten => [
    for (final flag in flags) ?finalBossNames[flag],
  ];

  /// A final boss has just been beaten, and the captain hasn't yet chosen
  /// between retiring and going on.
  bool get awaitingVerdict =>
      flags.contains(wonBrawl) && !flags.contains(wentEndless) && !retired;

  /// Past the brawl's win, fighting on for score.
  bool get endless => flags.contains(wentEndless);

  String get stationName => brawlStations[station]!;

  /// Whether lots of humans live at this station, so more sign on here.
  bool get humansLiveHere => _humanStations.contains(station);
  ShipStats get stats => ShipStats.of(loadout, hullUpgrades: hullUpgrades);
  EnemyTemplate get nextEnemy => satanDue
      ? SpecialEnemy.satan.template
      : secessionDue
      ? SpecialEnemy.idunFlagship.template
      : finalDue
      ? SpecialEnemy.uploadedFlagship.template
      : brawlEnemy(round, seed);
  BrawlEvent? get currentEvent => event == null ? null : brawlEventsById[event];

  /// At a station with nothing pending: free to trade and launch.
  bool get docked =>
      event == null && !inHell && !lost && !retired && !awaitingVerdict;

  BrawlState clone() => BrawlState(
    seed: seed,
    species: species,
    rngState: rngState,
    hull: hull,
    loadout: loadout.copy(),
    credits: credits,
    station: station,
    market: market,
    round: round,
    fightsWon: fightsWon,
    hullUpgrades: hullUpgrades,
    event: event,
    result: result,
    plannedFight: plannedFight,
    inHell: inHell,
    hellTurns: hellTurns,
    leavingHell: leavingHell,
    lastCombat: lastCombat,
    lastSpin: lastSpin,
    twentySeven: twentySeven,
    blackjack: blackjack,
    lost: lost,
    ending: ending,
    humans: humans,
    retired: retired,
    inTransit: inTransit,
    nobodyKit: nobodyKit,
    flags: {...flags},
    counters: {...counters},
    log: [...log],
    wreckage: [...wreckage],
  );
}
