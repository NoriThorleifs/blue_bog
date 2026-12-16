/// Blackjack, the human card game, dealt from a shoe of [shoeDecks] deck
/// that lasts the whole visit to a station: the dealer shuffles only when
/// the cut card comes out ([cutCard] cards left), and the captain who
/// leaves the station leaves the shoe behind. So the cards gone tell a
/// counter what's left, and the count is worth keeping.
///
/// - Get closer to 21 than the dealer without going over. Aces count 1 or
///   11, faces 10.
/// - An ace and a ten-card on the deal is blackjack: 6 to 5, unless the
///   dealer has one too.
/// - Hit for another card, stand, or double down on the first two cards:
///   double the stake, take exactly one more card, and stand.
/// - The dealer draws to 17 and stands on every 17. A win pays 1 to 1, a
///   tie hands the stake back.
library;

import '../rng.dart';

enum Suit { clubs, diamonds, hearts, spades }

/// One card of the deck: 0 to 51, by suit, then rank.
extension type const PlayingCard(int index) {
  Suit get suit => Suit.values[index ~/ 13];

  /// 1 for an ace up to 13 for a king.
  int get rank => index % 13 + 1;

  /// Points before aces go soft: faces are 10, an ace 1.
  int get points => rank > 10 ? 10 : rank;

  String get rankLabel => switch (rank) {
    1 => 'A',
    11 => 'J',
    12 => 'Q',
    13 => 'K',
    final n => '$n',
  };
}

/// The best total for [hand]: one ace counts 11 if that doesn't bust it.
int handTotal(List<PlayingCard> hand) {
  final hard = hand.fold(0, (t, c) => t + c.points);
  return isSoft(hand) ? hard + 10 : hard;
}

/// Whether an ace in [hand] is counting 11.
bool isSoft(List<PlayingCard> hand) =>
    hand.any((c) => c.rank == 1) &&
    hand.fold(0, (t, c) => t + c.points) + 10 <= 21;

bool isBlackjack(List<PlayingCard> hand) =>
    hand.length == 2 && handTotal(hand) == 21;

const blackjackGoal = 21;

/// Decks shuffled together into the shoe.
const shoeDecks = 1;

/// The dealer shuffles a fresh shoe before a hand when this few cards are
/// left: the last quarter is never dealt. One deck dealt three quarters
/// deep is a counter's game: flat bets give back about 98% of the stake,
/// a counter who bets big only when the count is high a little over 100%
/// (tool/gambling_odds.dart).
const cutCard = 13;

/// A fresh shoe of [shoeDecks] decks, shuffled.
List<PlayingCard> freshShoe(GameRng rng) => rng.shuffled([
  for (var d = 0; d < shoeDecks; d++)
    for (var i = 0; i < 52; i++) PlayingCard(i),
]);

/// The dealer stands on this or more, soft or hard.
const dealerStands = 17;

/// Stakes on offer, as at the roulette table. All in is always allowed.
const blackjackStakes = [25, 50];

/// Payouts: 11/5 of the stake for blackjack (6 to 5 and the stake back),
/// double for a win, the stake back for a push. At 3 to 2 basic strategy
/// all but broke even; at 6 to 5 it gives back about 98.4% of what is
/// staked (tool/gambling_odds.dart).
int blackjackPayout(int stake) => stake * 11 ~/ 5;
int winPayout(int stake) => stake * 2;

enum HandStatus {
  /// The captain's turn: hit, stand or double.
  playing,

  /// Blackjack on the deal.
  blackjack,

  /// Beat the dealer, or the dealer bust.
  won,

  /// A tie: the stake comes back.
  push,

  /// The dealer came closer, or had blackjack.
  lost,

  /// Over 21.
  bust,
}

/// A hand of blackjack in progress, or just finished.
class Blackjack {
  const Blackjack({
    required this.stake,
    required this.deck,
    required this.player,
    required this.dealer,
    required this.status,
    this.doubled = false,
    this.shuffled = false,
  });

  /// Everything staked on this hand, doubled if the captain doubled down.
  final int stake;

  /// Cards still to be dealt, top first.
  final List<PlayingCard> deck;
  final List<PlayingCard> player;

  /// The dealer's cards. The second is the hole card, face down until the
  /// captain's turn is over.
  final List<PlayingCard> dealer;
  final HandStatus status;
  final bool doubled;

  /// Whether the dealer shuffled a fresh shoe for this hand.
  final bool shuffled;

  bool get over => status != HandStatus.playing;

  /// Whether the dealer's hole card is still face down.
  bool get holeHidden => !over;

  /// The first two cards, not yet doubled.
  bool get canDouble => !over && player.length == 2;

  /// Credits handed back when the hand ends.
  int get payout => switch (status) {
    HandStatus.blackjack => blackjackPayout(stake),
    HandStatus.won => winPayout(stake),
    HandStatus.push => stake,
    _ => 0,
  };

  /// Two cards each from [shoe], what's left of the shoe after the last
  /// hand, or from a fresh one if there's none or the cut card is out:
  /// the captain, the dealer, the captain, the dealer's hole card. A
  /// blackjack on either side ends the hand at once.
  static Blackjack deal(int stake, GameRng rng, {List<PlayingCard>? shoe}) {
    final shuffled = shoe == null || shoe.length <= cutCard;
    final deck = shuffled ? freshShoe(rng) : shoe;
    final player = [deck[0], deck[2]];
    final dealer = [deck[1], deck[3]];
    final status = switch ((isBlackjack(player), isBlackjack(dealer))) {
      (true, true) => HandStatus.push,
      (true, false) => HandStatus.blackjack,
      (false, true) => HandStatus.lost,
      _ => HandStatus.playing,
    };
    return Blackjack(
      stake: stake,
      deck: deck.sublist(4),
      player: player,
      dealer: dealer,
      status: status,
      shuffled: shuffled,
    );
  }

  /// Another card. Busting ends the hand; reaching 21 stands.
  Blackjack hit() {
    assert(!over);
    final deck = _stocked;
    final player = [...this.player, deck.first];
    final next = _with(player: player, deck: deck.sublist(1));
    final total = handTotal(player);
    if (total > blackjackGoal) return next._end(HandStatus.bust);
    return total == blackjackGoal ? next.stand() : next;
  }

  /// Doubles the stake for exactly one more card, then stands.
  Blackjack doubleDown() {
    assert(canDouble);
    final hit = _with(stake: stake * 2, doubled: true).hit();
    return hit.over ? hit : hit.stand();
  }

  /// Ends the captain's turn. The dealer turns the hole card over and
  /// draws to 17.
  Blackjack stand() {
    assert(!over);
    final dealer = [...this.dealer];
    var deck = _stocked;
    while (handTotal(dealer) < dealerStands) {
      if (deck.isEmpty) deck = _restock(player, dealer);
      dealer.add(deck.first);
      deck = deck.sublist(1);
    }
    final mine = handTotal(player);
    final theirs = handTotal(dealer);
    final status = theirs > blackjackGoal || mine > theirs
        ? HandStatus.won
        : mine == theirs
        ? HandStatus.push
        : HandStatus.lost;
    return _with(dealer: dealer, deck: deck)._end(status);
  }

  /// The cards left, or if a freak hand has used them all, every card not
  /// on the table, shuffled.
  List<PlayingCard> get _stocked =>
      deck.isEmpty ? _restock(player, dealer) : deck;

  static List<PlayingCard> _restock(
    List<PlayingCard> player,
    List<PlayingCard> dealer,
  ) {
    final out = {...player, ...dealer};
    return GameRng(out.fold(17, (h, c) => h * 31 + c.index)).shuffled([
      for (var i = 0; i < 52; i++)
        if (!out.contains(PlayingCard(i))) PlayingCard(i),
    ]);
  }

  Blackjack _end(HandStatus status) => Blackjack(
    stake: stake,
    deck: deck,
    player: player,
    dealer: dealer,
    status: status,
    doubled: doubled,
    shuffled: shuffled,
  );

  Blackjack _with({
    int? stake,
    List<PlayingCard>? deck,
    List<PlayingCard>? player,
    List<PlayingCard>? dealer,
    bool? doubled,
  }) => Blackjack(
    stake: stake ?? this.stake,
    deck: deck ?? this.deck,
    player: player ?? this.player,
    dealer: dealer ?? this.dealer,
    status: status,
    doubled: doubled ?? this.doubled,
    shuffled: shuffled,
  );
}
