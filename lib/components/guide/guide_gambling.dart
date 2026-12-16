import 'package:flutter/material.dart';

import '../../functions/three_thirds/ternary_number_translator.dart';

import '../../game_engine/gambling/blackjack.dart';
import '../gambling/blackjack_cards.dart';
import '../gambling/twenty_seven_tile.dart';
import 'guide_widgets.dart';

/// The guide's gambling lessons: counting in Tern, how to play 27 well,
/// how to count cards at blackjack, and the odds at roulette. Only
/// roulette's odds are given: at 27 and blackjack, finding out how much
/// good play is worth is part of the game.
List<Widget> guideGambling() => [
  const GuideSection(
    icon: Icons.change_history,
    title: 'Counting in Tern',
    children: [
      GuideText(
        'The Tern count everything in threes, and the 27 table speaks its '
        'count in their words. One is a Single, two a Couple, three a '
        'Three. Every power of three is holy: 9 is Holy 2 (three threes) '
        'and 27 is Holy 3 (three nines). One past a holy number is unholy, '
        'and two past it is sickly. Everything else is built from the '
        'powers and Threes it holds, with a Single or a Couple left over.',
      ),
      _TernNumbers(),
      GuideText(
        'At 27 you lose the moment your count is one past a multiple of '
        'three. In Tern words: a lone Single, anything Unholy, or anything '
        'that ends in "and a Single". Land on a holy number and you win: '
        'Holy 2 lets you walk away with a little, Holy 3 pays the most.',
      ),
    ],
  ),
  const GuideSection(
    icon: Icons.change_history,
    title: '27: counting like the Ál',
    children: [
      GuideText(
        'Every table keeps a little of what is staked, but at 27 how you '
        'play decides how much. Most captains play it by feel. The Ál '
        'play it by counting.',
      ),
      _Tiles(),
      GuideText(
        'The rule everything rests on: only one kind of tile can bust you '
        'at any count, and until the very end it is never a Three.',
      ),
      GuideTable([
        ['Your count ends in', 'Single', 'Couple', 'Three'],
        ['a Three, a Power, or is Holy', 'busts', 'safe', 'safe'],
        ['a Couple, or is Sickly', 'safe', 'busts', 'safe'],
        ['26, the very end', 'wins', 'busts', 'busts'],
      ]),
      GuideText(
        'Lesson 1: don\'t be quick to walk away at Holy 2. Walking pays '
        'only a little, and counting on toward Holy 3 is usually the better '
        'bet. Walk when few Threes are left, three or fewer: Threes are the '
        'safe tiles that carry you there.',
      ),
      GuideText(
        'Lesson 2: count the tiles. The game uses nine Singles, nine '
        'Couples and nine Threes. After every pick the whole triad turns '
        'over, and the two you didn\'t take are thrown out, so you can '
        'always know what is left. Weigh a face-down tile by how many of the '
        'dangerous kind are still out there against how many tiles are left '
        'in all. When the dangerous kind is nearly gone, a face-down tile is '
        'almost safe. When the deck runs out, a fresh one is shuffled in and '
        'your tally of tiles starts over.',
      ),
      GuideText(
        'Lesson 3: look one step ahead. A safe face-up tile can still be a '
        'bad one. From 26 only a Single wins, so 26 is a trap: at 24, a '
        'face-up Couple walks you into it, while a face-down tile might be a '
        'Three and an instant Holy 3. If plenty of Threes are left, take '
        'your chances face down. The same goes in the late teens.',
      ),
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
        'be played from your cards and the dealer\'s face-up card. Counting '
        'is worth nothing to a captain who plays the hands badly.',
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
      GuideBullets([
        'Bet the table minimum while the count is low.',
        'Raise to the top stake from a true count of +2.',
        'Save going all in, if you must, for a true count of +4 or more, '
            'when the deck is richest in tens and aces.',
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

/// The counts a game of 27 can reach, in Tern words, from the same
/// translator the table uses.
class _TernNumbers extends StatelessWidget {
  const _TernNumbers();

  static const _shown = [1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 13, 18, 26, 27];

  @override
  Widget build(BuildContext context) => GuideTable([
    const ['Count', 'In Tern'],
    for (final n in _shown) ['$n', intToTernaryString(n)],
  ]);
}
