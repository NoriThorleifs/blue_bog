import '../../combat/catalog.dart';
import '../../combat/equipment.dart';
import '../brawl.dart';
import '../brawl_events.dart';

/// The elites, each once per brawl and only during its stage, and Nobody,
/// once per brawl any time from fight 9.
final eliteEvents = <BrawlEvent>[
  BrawlEvent(
    id: _shakedown,
    title: 'Human pirates',
    condition: (s) => _elite(s, _shakedown, 4, 5),
    text:
        'Three ships with no transponders box you in, and a fourth, much '
        'bigger, settles in behind them. The Last Vote, by its paint. '
        'You are not human, so nobody over there feels they have to be '
        'polite, but they would still rather be paid than shoot. This '
        'is a shakedown, their captain explains, and you are the one being '
        'shaken.',
    choices: [
      Choice('Pay them 60 credits', const [
        Outcome(
          'They count it twice and wave you off. Whatever was waiting '
          'down the lane has heard who works it, and has gone elsewhere.',
          effects: [GainCredits(-60), NoFight(), SetFlag(_shakedown)],
        ),
      ], available: (s) => s.credits >= 60),
      Choice('Let them take some cargo', const [
        Outcome(
          'They board you, help themselves to two crates and leave a '
          'receipt. Nobody else bothers you on the way.',
          effects: [LoseCargo(), LoseCargo(), NoFight(), SetFlag(_shakedown)],
        ),
      ], available: (s) => s.loadout.hold.isNotEmpty),
      // Semi-hidden: only a ship with a hospital in its colony thinks of it.
      Choice('Show them the hospital', const [
        Outcome(
          'You patch their captain through to the colony\'s hospital '
          'instead of the bridge. On the screen, a nurse is weighing a '
          'newborn. The channel goes quiet for a long time. Half the crew of '
          'the Last Vote were born in a ward like that one.\n\n'
          'They wave you off without taking a thing. Whatever was waiting '
          'down the lane has heard who works it, and has gone elsewhere. '
          'Your humans heard all of it.',
          effects: [NoFight(), SetFlag(_shakedown), ColonyChange(loyalty: 4)],
        ),
      ], shown: (s) => s.stats.hospital > 0 && s.humans.count > 0),
      const Choice('Refuse', [
        Outcome(
          'The little ships scatter to watch. The Last Vote comes about '
          'and runs out its guns. Its captain will have to win this to '
          'win the next vote.',
          effects: [
            Fight(
              special: SpecialEnemy.lastVote,
              scrap: 1.5,
              winCredits: 50,
              winCards: ['trophy_last_vote'],
            ),
            SetFlag(_shakedown),
          ],
        ),
      ]),
    ],
  ),
  BrawlEvent(
    id: _duel,
    title: 'A challenge',
    condition: (s) => _elite(s, _duel, 8, 10),
    text:
        'A Gor warship hangs across the pipe exit, broadcasting on every '
        'channel. Its champion has come a long way to find an opponent '
        'worth the trip, and has decided, on no evidence at all, that you '
        'are one.\n\n'
        'A duel, then: the two of you, to the end. Gor duels have no '
        'breaking away. The winner takes the loser\'s shield.',
    choices: const [
      Choice('Accept', [
        Outcome(
          'A tractor beam locks your two ships together. Nobody leaves '
          'this early.',
          effects: [
            Fight(
              special: SpecialEnemy.gorChampion,
              tractorBeam: true,
              scrap: 1.5,
              winCredits: 100,
              winCards: ['trophy_champions_bulwark'],
            ),
            SetFlag(_duel),
          ],
        ),
      ]),
      Choice('Decline', [
        Outcome(
          'The champion tells every channel what you are, at length, then '
          'goes looking for someone braver. The usual trouble is waiting '
          'further down the lane.',
          effects: [SetFlag(_duel)],
        ),
      ]),
    ],
  ),
  BrawlEvent(
    id: _foundry,
    title: 'Unmerged',
    condition: (s) => _elite(s, _foundry, 11, 14),
    text:
        'A Tern relay hails you with a bounty. One of their foundry ships '
        'has drifted out of radio range of every other Tern and stopped '
        'answering. The Tern call that unmerged, the way other species say '
        'dead. It is still working, though: eating wrecks in the lane and '
        'building itself bigger out of them.\n\n'
        'They will pay 200 credits to have it stopped, and they don\'t '
        'want back whatever is left.',
    choices: const [
      Choice('Take the bounty', [
        Outcome(
          'You find it by the wrecks it hasn\'t finished eating. A cloud '
          'of drones turns toward you as one.',
          effects: [
            Fight(
              special: SpecialEnemy.unmergedFoundry,
              scrap: 1.5,
              winCredits: 200,
              winCards: ['trophy_nanoforge'],
            ),
            SetFlag(_foundry),
          ],
        ),
      ]),
      Choice('Leave it to the Tern', [
        Outcome(
          'The relay logs your refusal and goes looking for someone else. '
          'The usual trouble is waiting down the lane.',
          effects: [SetFlag(_foundry)],
        ),
      ]),
    ],
  ),
  BrawlEvent(
    id: _nobody,
    title: 'Nobody',
    // The humans don't send him after a ship that cares for its humans: a
    // Human Hospital or a Hospital Deck in the colony keeps him away.
    condition: (s) =>
        !s.flags.contains(_nobody) && s.round >= 9 && !_caresForHumans(s),
    weight: (_) => 0.5,
    text:
        'A small human ship with no markings matches your course out of '
        'the pipe and hails you. A pleasant voice asks what species you '
        'are, and where you are headed.\n\n'
        'Something about it makes you ask, half joking, whether the humans '
        'keep anyone specially trained to kill your kind.\n\n'
        '"Nobody," says the voice.',
    details: _sensors,
    onMeet: _prepare,
    choices: _nobodyChoices,
  ),
  // A captain who puts every last human off their ship hears from him at
  // once. The colony voting to leave doesn't count: that was its choice.
  BrawlEvent(
    id: 'nobody_abandoned',
    title: 'Nobody',
    always: true,
    condition: (s) =>
        !s.flags.contains(_nobody) &&
        s.humans.count == 0 &&
        !s.flags.contains(colonySeceded),
    text:
        'Word travels fast among humans, and the word is that you put every '
        'last one of yours off your ship. A small human ship with no '
        'markings matches your course out of the pipe and hails you. A '
        'pleasant voice asks how many humans you have aboard now.\n\n'
        'You ask who wants to know.\n\n'
        '"Nobody," says the voice.',
    details: _sensors,
    onMeet: _prepare,
    choices: _huntChoices,
  ),
];

const _shakedown = 'shakedown';

const _duel = 'gor_duel';

const _foundry = 'unmerged_foundry';

const _nobody = 'nobody';

/// A merged hospital in the colony grid: a Human Hospital or better.
bool _caresForHumans(BrawlState s) => s.loadout.colony.any(
  (id) =>
      id != null &&
      equipmentById(id).family == 'hospital' &&
      equipmentById(id).tier != Tier.basic,
);

/// Nobody prepares his ship for the captain's as it leaves the dock.
void _prepare(BrawlState s) => s.nobodyKit = prepareNobody(s);

/// What the sensors find on Nobody's ship.
String _sensors(BrawlState s) =>
    nobodyReport(s, s.nobodyKit ?? prepareNobody(s));

const _killHim = Choice('Kill him before it charges', [
  Outcome(
    'You have forty seconds. When the teleporter charges, Nobody comes '
    'aboard, and that is the end of you.',
    effects: [
      Fight(special: SpecialEnemy.nobody, scrap: 2, winCredits: 300),
      SetFlag(_nobody),
    ],
  ),
]);

/// When he's hunting a captain who put their humans off the ship, running
/// is a gamble: he has read the flight plan too.
const _huntChoices = [
  Choice(
    'Run for it',
    [
      Outcome(
        'You burn for the nearest lane with everything you have. His drones '
        'chew on your hull the whole way, but the teleporter never finishes '
        'charging, and the little ship falls behind. He will not come again. '
        'He doesn\'t need to: every human in the Republic knows what you did.',
        weight: 1,
        effects: [
          HullChange(0, lethal: false, ofMax: -nobodyRunCost),
          NoFight(),
          SetFlag(_nobody),
        ],
      ),
      Outcome(
        'You burn for the nearest lane. The little ship is already there, '
        'waiting for you at the far end. He read your flight plan too. You '
        'have forty seconds.',
        weight: 1,
        effects: [
          Fight(special: SpecialEnemy.nobody, scrap: 2, winCredits: 300),
          SetFlag(_nobody),
        ],
      ),
    ],
    consequence:
        'He has studied your engines too. He may be waiting at the end of '
        'the lane.',
  ),
  _killHim,
];

/// Run, or kill him before he boards. Either way, he comes once a brawl.
const _nobodyChoices = [
  Choice('Run for it', [
    Outcome(
      'You burn for the nearest lane with everything you have. The '
      'drones chew on your hull the whole way, but the teleporter never '
      'finishes charging. Behind you, the little ship turns back. It '
      'was only asking.',
      effects: [HullChange(-100, lethal: false), NoFight(), SetFlag(_nobody)],
    ),
  ]),
  _killHim,
];

/// Elite events come up once per brawl, and only between fights [from]
/// and [to]. Miss the window and the elite is gone.
bool _elite(BrawlState s, String flag, int from, int to) =>
    !s.flags.contains(flag) && s.round >= from && s.round <= to;
