// The best a captain can do at the gambling tables, for the tools: perfect
// play at 27 (worked out exactly from the tiles still unseen) and basic
// strategy at blackjack. See tool/gambling_odds.dart.
import 'dart:math';

import 'package:blue_bog/game_engine/gambling/blackjack.dart';
import 'package:blue_bog/game_engine/gambling/twenty_seven.dart';

// 27 -------------------------------------------------------------------------

/// What a game of 27 pays per credit staked, at its payouts: walking away
/// at 9, and reaching 27.
/// Overridable, to try other payouts.
double _walk = walkPayout(1000) / 1000;
double _goal = goalPayout(1000) / 1000;

/// Works out 27 afresh as if it paid [walk] and [goal] per credit.
void tryPayouts(double walk, double goal) {
  _walk = walk;
  _goal = goal;
  _values.clear();
}

final _values = <int, double>{};

/// Tiles still unseen, by value: Singles, Couples, Threes.
typedef Unseen = (int, int, int);

Unseen unseenOf(Iterable<int> tiles) {
  var (a, b, c) = (0, 0, 0);
  for (final t in tiles) {
    switch (t) {
      case 1:
        a++;
      case 2:
        b++;
      default:
        c++;
    }
  }
  return (a, b, c);
}

int _of(Unseen u, int tile) => switch (tile) {
  1 => u.$1,
  2 => u.$2,
  _ => u.$3,
};

Unseen _less(Unseen u, int tile) => switch (tile) {
  1 => (u.$1 - 1, u.$2, u.$3),
  2 => (u.$1, u.$2 - 1, u.$3),
  _ => (u.$1, u.$2, u.$3 - 1),
};

int _total(Unseen u) => u.$1 + u.$2 + u.$3;

/// Expected payout per credit with the count at [count] and the next triad
/// about to be dealt from [unseen], played perfectly. A deck too small for
/// a triad is treated as shuffled into a fresh one.
double valueOf(int count, Unseen unseen) {
  var u = unseen;
  if (_total(u) < 3) u = (u.$1 + 9, u.$2 + 9, u.$3 + 9);
  final key = count * 10000 + u.$1 * 400 + u.$2 * 20 + u.$3;
  final known = _values[key];
  if (known != null) return known;
  var v = 0.0;
  for (final face in tileValues) {
    final pf = _of(u, face) / _total(u);
    if (pf == 0) continue;
    final (takeFace, takeHidden) = _choices(count, _less(u, face), face);
    v += pf * max(takeFace, takeHidden);
  }
  return _values[key] = v;
}

/// What taking the face-up tile [face] and what taking a face-down one
/// are worth, with the face-down two drawn from [rest].
(double, double) _choices(int count, Unseen rest, int face) {
  var takeFace = 0.0;
  var takeHidden = 0.0;
  for (final a in tileValues) {
    final pa = _of(rest, a) / _total(rest);
    if (pa == 0) continue;
    final afterA = _less(rest, a);
    for (final b in tileValues) {
      final pb = _of(afterA, b) / _total(afterA);
      if (pb == 0) continue;
      final next = _less(afterA, b);
      takeFace += pa * pb * _after(count + face, next);
      takeHidden += pa * pb * _after(count + a, next);
    }
  }
  return (takeFace, takeHidden);
}

/// The worth of reaching [count] with [unseen] tiles left.
double _after(int count, Unseen unseen) {
  if (busts(count)) return 0;
  if (count == holyGoal) return _goal;
  if (count == holyStop) return max(_walk, valueOf(count, unseen));
  return valueOf(count, unseen);
}

/// Which tile of the triad a perfect player takes: the face-up one (0) or
/// a face-down one (1).
int bestTile(TwentySeven g) {
  final unseen = unseenOf([...g.deck, ...g.triad.skip(1)]);
  final (takeFace, takeHidden) = _choices(g.count, unseen, g.triad.first);
  return takeFace >= takeHidden ? 0 : 1;
}

/// Whether a perfect player walks away on 9.
bool walksAway(TwentySeven g) => _walk >= valueOf(g.count, unseenOf(g.deck));

// Blackjack -----------------------------------------------------------------

enum Move { hit, stand, double }

/// Basic strategy for one deck, dealer standing on soft 17, doubling on
/// any two cards, no splitting: what to do with [hand], [canDouble] if the
/// captain can afford it.
Move basicStrategy(Blackjack hand, {required bool canDouble}) {
  final up = hand.dealer.first.rank == 1 ? 11 : hand.dealer.first.points;
  final total = handTotal(hand.player);
  final two = hand.player.length == 2 && canDouble;
  Move dbl(bool want, Move otherwise) => want && two ? Move.double : otherwise;
  if (isSoft(hand.player)) {
    return switch (total) {
      <= 16 => dbl(up >= 4 && up <= 6, Move.hit),
      17 => dbl(up >= 2 && up <= 6, Move.hit),
      18 =>
        up >= 3 && up <= 6
            ? dbl(true, Move.stand)
            : up >= 9
            ? Move.hit
            : Move.stand,
      19 => dbl(up == 6, Move.stand),
      _ => Move.stand,
    };
  }
  return switch (total) {
    <= 7 => Move.hit,
    8 => dbl(up == 5 || up == 6, Move.hit),
    9 => dbl(up >= 2 && up <= 6, Move.hit),
    10 => dbl(up <= 9, Move.hit),
    11 => dbl(true, Move.hit),
    12 => up >= 4 && up <= 6 ? Move.stand : Move.hit,
    <= 16 => up <= 6 ? Move.stand : Move.hit,
    _ => Move.stand,
  };
}

/// A card's Hi-Lo value: low cards gone are good for the captain (+1),
/// tens and aces gone are bad (-1), 7 to 9 don't count.
int hiLo(PlayingCard c) => switch (c.points) {
  >= 2 && <= 6 => 1,
  >= 7 && <= 9 => 0,
  _ => -1,
};

/// The true count before a hand dealt from [left]: the running count of
/// every card seen since the shuffle, per deck still in the shoe. A full
/// shoe counts zero, so the cards seen count the opposite of those left.
/// Null when the dealer is about to shuffle, and the count starts over.
double? trueCount(List<PlayingCard>? left) {
  if (left == null || left.length <= cutCard) return null;
  final running = -left.fold(0, (t, c) => t + hiLo(c));
  return running / (left.length / 52);
}
