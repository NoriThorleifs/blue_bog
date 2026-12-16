import 'package:flutter/material.dart';

import '../../game_engine/gambling/blackjack.dart';
import '../gambling/blackjack_cards.dart';
import '../gambling/twenty_seven_tile.dart';
import 'guide_widgets.dart';

/// The guide's gambling lessons: how to play 27 well, how to count cards
/// at blackjack, and the odds at roulette. The numbers come from
/// tool/gambling_odds.dart; update them when a rule or payout changes.
List<Widget> guideGambling() => [
  const GuideSection(
    icon: Icons.change_history,
    title: '27: counting like the Ál',
    children: [
      GuideText(
        'Every table keeps a little of what is staked, but at 27 how you '
        'play decides how much. A typical captain gets back about 85 '
        'credits of every 100 staked. One who plays like an Ál gets back 98.',
      ),
      _Tiles(),
      GuideText(
        'The rule everything rests on: only one kind of tile can bust you '
        'at any count, and it is never a Three.',
      ),
      GuideTable([
        ['Your count', 'Single (1)', 'Couple (2)', 'Three (3)'],
        ['0, 3, 6 … 24', 'busts', 'safe', 'safe'],
        ['2, 5, 8 … 23', 'safe', 'busts', 'safe'],
        ['26', 'wins', 'busts', 'busts'],
      ]),
      GuideText(
        'Lesson 1: don\'t walk away at 9. Walking pays 1.2 times your '
        'stake, but counting on is worth more on average. Walk only when '
        'few Threes are left, three or fewer: Threes are the safe tiles that '
        'carry you to 27.',
      ),
      GuideText(
        'Lesson 2: count the tiles. The game uses nine Singles, nine '
        'Couples and nine Threes. After every pick the whole triad turns '
        'over, and the two you didn\'t take are thrown out, so you can '
        'always know what is left. The chance a face-down tile busts you is '
        'the number of the dangerous kind left, divided by all the tiles '
        'left. When the dangerous kind is nearly gone, a face-down tile is '
        'almost safe. When the deck runs out, a fresh one is shuffled in and '
        'the count starts over.',
      ),
      GuideText(
        'Lesson 3: look one step ahead. A safe face-up tile can still be a '
        'bad one. From 26 only a Single wins, so 26 is a trap: at 24, a '
        'face-up Couple walks you into it, while a face-down tile might be a '
        'Three and an instant 27. If plenty of Threes are left, take your '
        'chances face down. The same goes in the late teens.',
      ),
      GuideTable([
        ['How you play', 'Back per 100'],
        ['Face-up unless it busts; walk at 9', '85'],
        ['Refuse tiles that jump past 9', '75'],
        ['Face-up unless it busts; never walk', '95'],
        ['All three lessons', '98'],
      ]),
    ],
  ),
  const GuideSection(
    icon: Icons.style,
    title: 'Blackjack: counting cards',
    children: [
      GuideText(
        'The human dealers play with one deck, and they don\'t shuffle '
        'after every hand: the deck lasts your visit, and is shuffled '
        'only when 13 cards are left (the pile shows how many). Leave the '
        'station and you leave the deck behind. So the cards already played '
        'tell you what is still to come, and you can count them.',
      ),
      GuideText(
        'First, play every hand right. Basic strategy is how a hand should '
        'be played from your cards and the dealer\'s face-up card. Played '
        'this way, flat bets get back about 98 of every 100 staked.',
      ),
      GuideBullets([
        'Hard 17 or more: stand. Hard 13 to 16: stand if the dealer shows '
            '2 to 6, hit otherwise. Hard 12: stand against 4 to 6.',
        'Double down on 11 always, on 10 against 2 to 9, on 9 against 2 '
            'to 6, on 8 against 5 or 6.',
        'Soft hands (an ace counting 11): hit soft 17 or less, but '
            'double soft 13 to 16 against 4 to 6, and soft 17 against 2 to '
            '6. Soft 18: stand against 2, 7 or 8, double '
            'against 3 to 6, hit against 9, ten or ace. Soft 19 or more: '
            'stand, but double soft 19 against 6.',
      ]),
      GuideText(
        'Then count. The Hi-Lo count gives every card a value. Start at 0 '
        'when the deck is shuffled, and add up every card you see: yours, '
        'the dealer\'s, and the hole card when it turns over.',
      ),
      _HiLo(),
      GuideText(
        'A high count means the low cards are gone and the tens and aces '
        'are still in the deck. That is good for you: more blackjacks, '
        'more dealer busts, and doubles that land. A low count is good for '
        'the house.',
      ),
      GuideText(
        'Turn the running count into the true count: divide it by how much '
        'of the deck is left. With 26 cards left, half a deck, a running '
        'count of +2 is a true count of +4.',
      ),
      GuideTable([
        ['True count', 'Back per 100 staked'],
        ['−3 or lower', '96'],
        ['Around 0', '98'],
        ['+2', '99.7'],
        ['+4 or higher', '100.6, in your favour'],
      ]),
      GuideBullets([
        'Bet the table minimum while the count is low.',
        'Raise to the top stake from a true count of +2.',
        'At +4 or more the game is in your favour. That is the only time '
            'going all in makes sense, and a counter who bets big only then '
            'comes out a little ahead over many hands.',
        'Counting changes the odds, not the luck. All in is still one hand.',
      ]),
    ],
  ),
  const GuideSection(
    icon: Icons.casino_outlined,
    title: 'Roulette: the odds',
    children: [
      GuideText(
        'The wheel has 37 pockets: 1 to 36, half red and half black, and '
        'a green zero that is neither. The zero is the house\'s edge.',
      ),
      GuideTable([
        ['Bet', 'Wins', 'Pays', 'Back per 100'],
        ['Red or black', '18 in 37 (48.6%)', '1 to 1', '97.3'],
        ['One number', '1 in 37 (2.7%)', '35 to 1', '97.3'],
      ]),
      GuideText(
        'Every bet gets back the same 97.3 of every 100 staked on average. '
        'Red or black wins about half the time for small sums; a number '
        'wins about once in 37 spins, for a lot. Pick the swing you want, '
        'not better odds: there are none.',
      ),
      GuideBullets([
        'The wheel has no memory. Five reds in a row make black no more '
            'likely.',
        'No system beats it. Doubling the stake after every loss runs into '
            'the table stakes, or your credits, long before the wheel runs '
            'out of losses.',
        'All in on red is one spin, 48.6% to double your credits and 51.4% '
            'to lose them all.',
        'Roulette needs no skill and rewards none. 27 and blackjack give '
            'more back to a captain who plays them well.',
      ]),
    ],
  ),
];

/// A Single, a Couple and a Three, as they lie in the pool.
class _Tiles extends StatelessWidget {
  const _Tiles();

  @override
  Widget build(BuildContext context) => GuideFigure(
    maxWidth: 260,
    caption: 'A Single, a Couple and a Three',
    child: Row(
      children: [
        for (final v in [1, 2, 3])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: CountTile(
                value: v,
                water: const AlwaysStoppedAnimation(0),
                small: true,
              ),
            ),
          ),
      ],
    ),
  );
}

/// The Hi-Lo values, with a card for each group.
class _HiLo extends StatelessWidget {
  const _HiLo();

  /// Spades: rank 1 (ace) to 13 (king).
  static PlayingCard _card(int rank) => PlayingCard(39 + rank - 1);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget group(List<int> ranks, String value, String label) => Expanded(
      child: Column(
        children: [
          SizedBox(
            height: 64,
            width: 40 + 14.0 * (ranks.length - 1),
            child: Stack(
              children: [
                for (final (i, r) in ranks.indexed)
                  Positioned(
                    left: i * 14.0,
                    child: PlayingCardImage(card: _card(r), width: 40),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(value, style: text.titleMedium),
          Text(label, style: text.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        group([2, 4, 6], '+1', '2 to 6'),
        group([7, 8, 9], '0', '7 to 9'),
        group([10, 13, 1], '−1', 'tens, faces, aces'),
      ],
    );
  }
}
