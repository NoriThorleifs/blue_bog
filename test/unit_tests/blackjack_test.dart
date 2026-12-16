import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/engine.dart' show IllegalMove;
import 'package:blue_bog/game_engine/gambling/blackjack.dart';
import 'package:blue_bog/game_engine/rng.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/gambling_bot.dart';

const engine = BrawlEngine();

BrawlState at(String station) => engine.start(Species.tern, seed: 1).clone()
  ..station = station
  ..credits = 500;

/// A card of [rank] (1 ace to 13 king), in spades.
PlayingCard c(int rank) => PlayingCard(39 + rank - 1);

Blackjack table(
  List<int> player,
  List<int> dealer, {
  List<int> deck = const [],
  int stake = 25,
}) => Blackjack(
  stake: stake,
  deck: [for (final r in deck) c(r)],
  player: [for (final r in player) c(r)],
  dealer: [for (final r in dealer) c(r)],
  status: HandStatus.playing,
);

void main() {
  test('cards know their suit, rank and points', () {
    expect(const PlayingCard(0).suit, Suit.clubs);
    expect(const PlayingCard(0).rankLabel, 'A');
    expect(const PlayingCard(51).suit, Suit.spades);
    expect(const PlayingCard(51).rankLabel, 'K');
    expect(const PlayingCard(51).points, 10);
    expect(c(7).points, 7);
  });

  test('one ace counts 11 when it can', () {
    expect(handTotal([c(1), c(6)]), 17);
    expect(isSoft([c(1), c(6)]), isTrue);
    expect(handTotal([c(1), c(6), c(9)]), 16);
    expect(isSoft([c(1), c(6), c(9)]), isFalse);
    expect(handTotal([c(1), c(1), c(9)]), 21);
    expect(isBlackjack([c(1), c(12)]), isTrue);
    expect(isBlackjack([c(7), c(7), c(7)]), isFalse);
  });

  test('a fresh shoe is one full deck, two cards each', () {
    final hand = Blackjack.deal(25, GameRng(3));
    expect(hand.player, hasLength(2));
    expect(hand.dealer, hasLength(2));
    final all = [...hand.player, ...hand.dealer, ...hand.deck];
    expect(all, hasLength(52 * shoeDecks));
    expect(all.toSet(), hasLength(52));
  });

  test('naturals settle on the deal', () {
    for (var seed = 0; seed < 400; seed++) {
      final hand = Blackjack.deal(20, GameRng(seed));
      final mine = isBlackjack(hand.player);
      final theirs = isBlackjack(hand.dealer);
      expect(hand.over, mine || theirs);
      if (mine && !theirs) expect(hand.payout, 44, reason: '6 to 5');
      if (mine && theirs) expect(hand.status, HandStatus.push);
      if (theirs && !mine) expect(hand.status, HandStatus.lost);
    }
  });

  test('hitting past 21 busts; hitting to 21 stands', () {
    final bust = table([10, 6], [10, 7], deck: [9]).hit();
    expect(bust.status, HandStatus.bust);
    expect(bust.payout, 0);
    final hit21 = table([10, 6], [10, 7], deck: [5]).hit();
    expect(hit21.status, HandStatus.won);
    expect(hit21.payout, 50);
  });

  test('the dealer draws to 17 and stands', () {
    final busts = table([10, 8], [10, 6], deck: [9]).stand();
    expect(busts.dealer, hasLength(3));
    expect(busts.status, HandStatus.won);
    final soft = table([10, 7], [1, 6], deck: [9]).stand();
    expect(soft.dealer, hasLength(2), reason: 'stands on soft 17');
    expect(soft.status, HandStatus.push);
    expect(soft.payout, 25);
    final beaten = table([10, 7], [10, 2], deck: [6]).stand();
    expect(beaten.status, HandStatus.lost);
  });

  test('doubling down doubles the stake for exactly one card', () {
    final hand = table([5, 6], [10, 7], deck: [10, 4]).doubleDown();
    expect(hand.player, hasLength(3));
    expect(hand.stake, 50);
    expect(hand.status, HandStatus.won);
    expect(hand.payout, 100);
  });

  test('the engine takes the stake up front, and the double too', () {
    final s = engine.dealBlackjack(at('orcha'), 50);
    final hand = s.blackjack!;
    expect(s.credits, 450 + hand.payout);
    if (!hand.over) {
      expect(
        () => engine.dealBlackjack(s, 25),
        throwsA(isA<IllegalMove>()),
        reason: 'one hand at a time',
      );
    }
    final rigged = at('orcha')
      ..credits = 475
      ..blackjack = table([5, 6], [10, 7], deck: [10, 4]);
    final doubled = engine.doubleDown(rigged);
    expect(doubled.credits, 475 - 25 + 100);
    final broke = rigged.clone()..credits = 10;
    expect(() => engine.doubleDown(broke), throwsA(isA<IllegalMove>()));
    expect(
      () => engine.dealBlackjack(at('orcha'), 30),
      throwsA(isA<IllegalMove>()),
      reason: 'not a table stake and not all in',
    );
  });

  test('leaving the station forfeits a hand on the table', () {
    final s = at('orcha')..blackjack = table([10, 6], [10, 7], deck: [9]);
    expect(engine.launch(s).blackjack, isNull);
  });

  group('the shoe', () {
    test('lasts from hand to hand at a station', () {
      var s = engine.dealBlackjack(at('orcha'), 25);
      expect(s.blackjack!.shuffled, isTrue);
      while (!s.blackjack!.over) {
        s = engine.stand(s);
      }
      final left = s.blackjack!.deck;
      s = engine.dealBlackjack(s, 25);
      final next = s.blackjack!;
      expect(next.shuffled, isFalse);
      expect(
        [next.player[0], next.dealer[0], next.player[1], next.dealer[1]],
        [...left.take(4)],
      );
    });

    test('is shuffled afresh once the cut card is out', () {
      final rng = GameRng(4);
      var h = Blackjack.deal(25, rng);
      var hands = 1;
      while (!h.shuffled || hands == 1) {
        while (!h.over) {
          h = h.stand();
        }
        final before = h.deck.length;
        h = Blackjack.deal(25, rng, shoe: h.deck);
        hands++;
        if (h.shuffled) expect(before, lessThanOrEqualTo(cutCard));
        if (!h.shuffled) expect(before, greaterThan(cutCard));
      }
      expect(hands, greaterThan(3));
    });

    test('is left behind with the station', () {
      final s = engine.dealBlackjack(at('orcha'), 25);
      expect(engine.launch(s).blackjack, isNull);
    });

    test('a freak hand that empties it still finishes', () {
      // Nothing left to draw: the dealer shuffles what isn't on the table.
      final h = table([2, 3], [2, 3]).hit().stand();
      expect(h.over, isTrue);
      expect(h.player, hasLength(3));
      expect(h.dealer.length, greaterThan(2));
    });
  });

  test('flat bets with basic strategy leave the house a little ahead', () {
    final rng = GameRng(21);
    var staked = 0, back = 0;
    List<PlayingCard>? shoe;
    for (var i = 0; i < 200000; i++) {
      var h = Blackjack.deal(100, rng, shoe: shoe);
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
    }
    expect(back / staked, inInclusiveRange(0.97, 0.99));
  });
}
