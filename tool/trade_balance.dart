// ignore_for_file: avoid_print
// Raising money early in a brawl: trading commodities in the Bhrun's big
// hold against gambling the starting credits. Builder bots
// (tool/builder_bot.dart) fly Bhrun ships, the same seeds for every
// strategy, and something else runs at every dock before they shop:
//
// - a shortage hunter buys grain and ice cheap (rerolling a shop in a glut
//   or bumper harvest for more) and sells only into a famine or drought;
// - a trader buys any commodity well under the usual price and sells any
//   well over it;
// - gamblers stake their starting credits at the first dock, played as
//   well as the tables allow (tool/gambling_bot.dart).
//
// Prints the money each made by fights 3, 6 and 10 (sales less purchases;
// cargo still aboard counted at the usual price), the odds of a big haul,
// and what it did for the brawl.
//
//   dart run tool/trade_balance.dart [seeds]
import 'dart:math';

import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/brawl/brawl_events.dart';
import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/equipment.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';
import 'package:blue_bog/game_engine/engine.dart' show IllegalMove;
import 'package:blue_bog/game_engine/gambling/roulette.dart';
import 'package:blue_bog/game_engine/gambling/twenty_seven.dart';

import 'builder_bot.dart';
import 'gambling_bot.dart';

const _engine = BrawlEngine();

/// Hold slots a trader leaves free for the build's own cards.
const reserve = 8;

/// The share of the credits in hand a trader puts into cargo at a dock.
const cargoShare = 0.5;

/// Gets [s] past an illegal move by staying put.
BrawlState attempt(BrawlState s, BrawlState Function() f) {
  try {
    return f();
  } on IllegalMove {
    return s;
  }
}

/// One brawl's money, as the strategy made it.
class Ledger {
  int made = 0;

  /// [made], plus cargo aboard at the usual price, at each dock by round.
  final byRound = <int, int>{};
  int biggestSale = 0;
  bool gambled = false;
}

int cargoWorth(BrawlState s) => s.loadout.hold
    .where((id) => equipmentById(id).kind == CardKind.commodity)
    .fold(0, (t, id) => t + _engine.median(s, id));

typedef Strategy = ({
  String name,
  bool sellGoods,
  BrawlState Function(BrawlState, Ledger) atDock,
});

// Trading -------------------------------------------------------------------

const staples = {'goods_grain', 'goods_ice'};

/// Whether this station is short of [id]: a famine or a drought.
bool shortHere(BrawlState s, String id) {
  final shock = _engine.supply(s);
  return shock != null && shock.shortage && shock.goodId == baseId(id);
}

/// Whether this station is swimming in grain or ice.
bool glutHere(BrawlState s) {
  final shock = _engine.supply(s);
  return shock != null && !shock.shortage;
}

BrawlState trade(
  BrawlState s,
  Ledger ledger, {
  required bool Function(BrawlState, String) sells,
  required bool Function(BrawlState, String, int) buys,
  required bool reroll,
}) {
  var sale = 0;
  for (var i = s.loadout.hold.length - 1; i >= 0; i--) {
    final id = s.loadout.hold[i];
    if (equipmentById(id).kind != CardKind.commodity || !sells(s, id)) {
      continue;
    }
    final before = s.credits;
    s = attempt(s, () => _engine.sell(s, HoldSpot(i)));
    sale += s.credits - before;
  }
  ledger
    ..made += sale
    ..biggestSale = max(ledger.biggestSale, sale);
  var budget = (s.credits * cargoShare).round();
  for (var rolls = 0; ; rolls++) {
    for (final (i, offer) in s.market.offers.indexed) {
      final room = s.loadout.holdCapacity - s.loadout.hold.length - reserve;
      if (room <= 0) break;
      if (offer.sold || offer.price > budget) continue;
      if (!buys(s, offer.cardId, offer.price)) continue;
      final next = attempt(s, () => _engine.buy(s, i));
      if (identical(next, s)) continue;
      s = next;
      budget -= offer.price;
      ledger.made -= offer.price;
    }
    final price = s.market.rerollPrice;
    final room = s.loadout.holdCapacity - s.loadout.hold.length - reserve;
    if (!reroll || rolls >= 3 || room <= 0 || price > 10) break;
    if (price > budget) break;
    s = attempt(s, () => _engine.reroll(s));
    budget -= price;
    ledger.made -= price;
  }
  return s;
}

final hunter = (
  name: 'shortage hunter',
  sellGoods: false,
  atDock: (BrawlState s, Ledger l) => trade(
    s,
    l,
    sells: shortHere,
    buys: (s, id, price) =>
        staples.contains(id) && price <= equipmentById(id).price,
    reroll: glutHere(s),
  ),
);

final trader = (
  name: 'trader',
  sellGoods: false,
  atDock: (BrawlState s, Ledger l) => trade(
    s,
    l,
    sells: (s, id) =>
        shortHere(s, id) ||
        _engine.sellValue(s, id) >= _engine.median(s, id) * 1.25,
    buys: (s, id, price) =>
        equipmentById(id).kind == CardKind.commodity &&
        price <= _engine.median(s, id) * 0.8,
    reroll: false,
  ),
);

// Gambling ------------------------------------------------------------------

/// Stakes at the first dock with [play], once.
Strategy gambler(String name, BrawlState Function(BrawlState) play) => (
  name: name,
  sellGoods: true,
  atDock: (BrawlState s, Ledger l) {
    if (l.gambled) return s;
    l.gambled = true;
    final before = s.credits;
    s = play(s);
    l
      ..made += s.credits - before
      ..biggestSale = max(0, s.credits - before);
    return s;
  },
);

BrawlState redAllIn(BrawlState s) =>
    _engine.spinRoulette(s, RouletteBet(BetKind.red, s.credits));

BrawlState blackjackHand(BrawlState s, int stake) {
  s = _engine.dealBlackjack(s, stake);
  while (!s.blackjack!.over) {
    final h = s.blackjack!;
    s = switch (basicStrategy(h, canDouble: s.credits >= h.stake)) {
      Move.hit => _engine.hit(s),
      Move.stand => _engine.stand(s),
      Move.double => _engine.doubleDown(s),
    };
  }
  return s;
}

BrawlState countAllIn(BrawlState s) {
  s = _engine.dealTwentySeven(s, s.credits);
  while (!s.twentySeven!.over) {
    final g = s.twentySeven!;
    s = g.status == CountStatus.holy
        ? walksAway(g)
              ? _engine.walkAway(s)
              : _engine.keepCounting(s)
        : _engine.takeTile(s, bestTile(g));
  }
  return s;
}

/// Hands at the table stake until the credits double or run out.
BrawlState blackjackGrind(BrawlState s) {
  final goal = s.credits * 2;
  const stake = 25;
  while (s.credits >= stake && s.credits < goal) {
    s = blackjackHand(s, stake);
  }
  return s;
}

// The report -----------------------------------------------------------------

String pct(List<num> xs, int p) {
  if (xs.isEmpty) return '-';
  final s = [...xs]..sort();
  return '${s[(s.length - 1) * p ~/ 100]}';
}

String share(Iterable<bool> xs) =>
    '${(100 * xs.where((x) => x).length / max(1, xs.length)).round()}%';

void main(List<String> args) {
  final seeds = args.isEmpty ? 200 : int.parse(args.first);
  final strategies = <Strategy>[
    (name: 'builder only', sellGoods: true, atDock: (s, _) => s),
    hunter,
    trader,
    gambler('roulette: all in on red', redAllIn),
    gambler('blackjack: all in', (s) => blackjackHand(s, s.credits)),
    gambler('27: all in', countAllIn),
    gambler('blackjack: 25s to double', blackjackGrind),
  ];
  final start = _engine.start(Species.bhrun, seed: 0).credits;
  print(
    'Bhrun captains, $seeds brawls each, starting with $start cr. Money '
    'made by the strategy (cargo aboard at the usual price):',
  );
  print(
    '  ${'strategy'.padRight(26)}'
    '${'by fight 3'.padRight(17)}${'by fight 6'.padRight(17)}'
    '${'by fight 10'.padRight(17)}'
    '+100 by 6  +300 by 6  +600 by 10   best sale   fights won  '
    'lost by 6  won the brawl',
  );
  for (final strategy in strategies) {
    final money = {3: <int>[], 6: <int>[], 10: <int>[]};
    final best = <int>[];
    final won = <int>[];
    final early = <bool>[];
    var brawls = 0;
    for (var seed = 0; seed < seeds; seed++) {
      final ledger = Ledger();
      final run = playBuilder(
        _engine.start(Species.bhrun, seed: seed),
        buildPlans[seed % buildPlans.length],
        maxFights: 30,
        sellGoods: strategy.sellGoods,
        atDock: (s) {
          final next = strategy.atDock(s, ledger);
          ledger.byRound[next.round] = ledger.made + cargoWorth(next);
          return next;
        },
      );
      for (final f in money.keys) {
        // A ship lost before then keeps what it had made.
        final rounds = ledger.byRound.keys.where((r) => r <= f);
        money[f]!.add(rounds.isEmpty ? 0 : ledger.byRound[rounds.reduce(max)]!);
      }
      best.add(ledger.biggestSale);
      won.add(run.state.fightsWon);
      early.add(run.state.lost && run.state.fightsWon < 6);
      if (run.state.flags.contains(wonBrawl)) brawls++;
    }
    String spread(List<int> xs) =>
        '${pct(xs, 10)}/${pct(xs, 50)}/${pct(xs, 90)}'.padRight(17);
    print(
      '  ${strategy.name.padRight(26)}'
      '${spread(money[3]!)}${spread(money[6]!)}${spread(money[10]!)}'
      '${share(money[6]!.map((m) => m >= 100)).padRight(11)}'
      '${share(money[6]!.map((m) => m >= 300)).padRight(11)}'
      '${share(money[10]!.map((m) => m >= 600)).padRight(12)}'
      '${pct(best, 50).padLeft(4)}/${pct(best, 90).padLeft(4)}/'
      '${best.reduce(max).toString().padLeft(4)}  '
      '${pct(won, 50).padLeft(6)}       ${share(early).padLeft(4)}    '
      '${(100 * brawls ~/ seeds).toString().padLeft(4)}%',
    );
  }
  print(
    '\nMoney is p10/median/p90 in credits; best sale is the biggest single '
    'dock\'s takings (a gambler\'s win), median/p90/max.',
  );
}
