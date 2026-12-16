// ignore_for_file: avoid_print
// The odds at each gambling table, played as well as it can be (see
// tool/gambling_bot.dart): what a credit staked brings back on average,
// and how often the house wins, the captain wins or it's a push. Blackjack
// is dealt from a shoe that lasts, as at a station, for flat bettors and
// for Hi-Lo counters who bet more when the count is high. The guide
// (lib/components/guide/guide_gambling.dart) quotes these numbers.
//
//   dart run tool/gambling_odds.dart [hands per game]
import 'package:blue_bog/game_engine/gambling/blackjack.dart';
import 'package:blue_bog/game_engine/gambling/twenty_seven.dart';
import 'package:blue_bog/game_engine/rng.dart';

import 'gambling_bot.dart';

void report(String game, int n, int staked, int back, int won, int pushed) {
  String pc(num x) => '${(100 * x / n).toStringAsFixed(1)}%';
  print(
    '  ${game.padRight(26)} returns '
    '${(100 * back / staked).toStringAsFixed(2)}% of the stake   '
    'house wins ${pc(n - won - pushed)}, captain ${pc(won)}, push ${pc(pushed)}',
  );
}

void main(List<String> args) {
  final n = args.isEmpty ? 400000 : int.parse(args.first);
  final rng = GameRng(27);
  const stake = 100;

  print('Played as well as they can be, over $n games each:');
  report('Roulette, red', 37, 37 * stake, 18 * stake * 2, 18, 0);

  print(
    '  27, played perfectly: worth '
    '${(100 * valueOf(0, (9, 9, 9))).toStringAsFixed(2)}% of the stake '
    '(exact, if a short deck were reshuffled whole)',
  );
  var back = 0, won = 0, walked = 0;
  for (var i = 0; i < n; i++) {
    var g = TwentySeven.deal(stake, rng);
    while (!g.over) {
      g = g.status == CountStatus.holy
          ? walksAway(g)
                ? g.walk()
                : g.keepCounting(rng)
          : g.take(bestTile(g), rng);
    }
    back += g.payout;
    if (g.payout > 0) won++;
    if (g.status == CountStatus.walked) walked++;
  }
  report('27, played perfectly', n, n * stake, back, won, 0);
  print(
    '    (walked away at 9 in ${(100 * walked / n).toStringAsFixed(1)}%, '
    'reached 27 in ${(100 * (won - walked) / n).toStringAsFixed(1)}%)',
  );

  // Blackjack from a shoe that lasts the visit: flat bettors, and Hi-Lo
  // counters who bet more when the count is high.
  for (final (name, bet) in <(String, int Function(double?))>[
    ('Blackjack, basic, flat 25', (_) => 25),
    ('Hi-Lo: 50 from +2, else 25', (tc) => (tc ?? 0) >= 2 ? 50 : 25),
    ('Hi-Lo: 50 from +1, else 25', (tc) => (tc ?? 0) >= 1 ? 50 : 25),
    ('Hi-Lo: 1000 from +3, else 25', (tc) => (tc ?? 0) >= 3 ? 1000 : 25),
  ]) {
    var back = 0, won = 0, pushed = 0, staked = 0;
    List<PlayingCard>? shoe;
    for (var i = 0; i < n; i++) {
      var h = Blackjack.deal(bet(trueCount(shoe)), rng, shoe: shoe);
      while (!h.over) {
        h = switch (basicStrategy(h, canDouble: true)) {
          Move.hit => h.hit(),
          Move.stand => h.stand(),
          Move.double => h.doubleDown(),
        };
      }
      shoe = h.deck;
      staked += h.stake;
      back += h.payout;
      if (h.payout > h.stake) won++;
      if (h.payout == h.stake) pushed++;
    }
    report(name, n, staked, back, won, pushed);
  }
}
