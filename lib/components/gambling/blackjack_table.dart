import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../functions/sound.dart';
import '../../game_engine/brawl/brawl.dart';
import '../../game_engine/gambling/blackjack.dart';
import '../../providers/brawl_provider.dart';
import '../dialogs.dart';
import '../theme.dart';
import '../ui_clicks.dart';
import 'blackjack_cards.dart';

/// One beat of the dealing: a card to the captain, a card to the dealer,
/// the hole card turning over, or the hand settling.
enum _Beat { player, dealer, hole, settle }

/// A blackjack table. See `lib/game_engine/gambling/blackjack.dart` for
/// the rules.
///
/// The engine plays each move out at once; the table then deals it card
/// by card, and holds back the credits and the verdict until the last card
/// is down.
class BlackjackTable extends ConsumerStatefulWidget {
  const BlackjackTable({super.key});

  @override
  ConsumerState<BlackjackTable> createState() => _BlackjackTableState();
}

class _BlackjackTableState extends ConsumerState<BlackjackTable> {
  static const _beatGap = Duration(milliseconds: 380);

  int _stake = blackjackStakes.first;

  /// Counts the hands dealt at this sitting.
  int _serial = 0;

  /// Cards on screen so far, and whether the hole card is face up.
  int _player = 0;
  int _dealer = 0;
  bool _holeUp = false;

  /// Credits as shown: held back while the cards are still coming.
  int? _heldCredits;
  final _beats = <_Beat>[];
  Timer? _timer;

  bool get _dealing => _beats.isNotEmpty;

  @override
  void initState() {
    super.initState();
    SoundBoard.instance.play(Sfx.cardShuffle);
    // Back at a hand left on the table: show it as it stands.
    if (ref.read(brawlProvider)?.blackjack case final hand?) {
      _player = hand.player.length;
      _dealer = hand.dealer.length;
      _holeUp = !hand.holeHidden;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _act(String? Function() move, {bool deal = false}) {
    final error = move();
    if (error != null) return showError(context, error);
    final brawl = ref.read(brawlProvider)!;
    final hand = brawl.blackjack!;
    if (deal) {
      _serial++;
      _player = 0;
      _dealer = 0;
      _holeUp = false;
    }
    // Two cards each on the deal, one at a time, then whatever followed.
    var player = _player, dealer = _dealer;
    final beats = <_Beat>[];
    void give(_Beat beat) {
      beats.add(beat);
      beat == _Beat.player ? player++ : dealer++;
    }

    if (deal) {
      for (var i = 0; i < 2; i++) {
        give(_Beat.player);
        give(_Beat.dealer);
      }
    }
    while (player < hand.player.length) {
      give(_Beat.player);
    }
    if (hand.over) {
      beats.add(_Beat.hole);
      while (dealer < hand.dealer.length) {
        give(_Beat.dealer);
      }
      beats.add(_Beat.settle);
    }
    setState(() {
      _heldCredits = brawl.credits - hand.payout;
      _beats.addAll(beats);
    });
    _timer?.cancel();
    _timer = Timer.periodic(_beatGap, (_) => _nextBeat());
    _nextBeat();
  }

  void _nextBeat() {
    if (!mounted) return;
    if (_beats.isEmpty) {
      _timer?.cancel();
      setState(() => _heldCredits = null);
      return;
    }
    final beat = _beats.removeAt(0);
    final hand = ref.read(brawlProvider)?.blackjack;
    setState(() {
      switch (beat) {
        case _Beat.player:
          _player++;
          SoundBoard.instance.play(Sfx.cardSlide);
        case _Beat.dealer:
          _dealer++;
          SoundBoard.instance.play(Sfx.cardSlide);
        case _Beat.hole:
          _holeUp = true;
          SoundBoard.instance.play(Sfx.cardPlace);
        case _Beat.settle:
          _heldCredits = null;
          if (hand != null) _settleSound(hand);
      }
    });
  }

  void _settleSound(Blackjack hand) =>
      SoundBoard.instance.play(switch (hand.status) {
        HandStatus.blackjack => Sfx.chipsHandle,
        HandStatus.won => Sfx.chipsCollide,
        HandStatus.push => Sfx.chipLay,
        _ => Sfx.cardShove,
      });

  @override
  Widget build(BuildContext context) {
    final brawl = ref.watch(brawlProvider);
    if (brawl == null) return const Scaffold();
    final controller = ref.read(brawlProvider.notifier);
    final text = Theme.of(context).textTheme;
    final hand = brawl.blackjack;
    final credits = _heldCredits ?? brawl.credits;
    final settled = hand != null && hand.over && !_dealing;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: FeltPainter.dark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('${brawl.stationName} · Blackjack'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: a, child: child),
                child: Text(
                  '$credits cr',
                  key: ValueKey(credits),
                  style: text.titleMedium,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: FeltPainter())),
          ),
          SafeArea(
            child: Column(
              children: [
                Expanded(child: _table(hand, settled)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: hand != null && !hand.over
                      ? _moves(hand, brawl, controller)
                      : _betting(brawl, controller),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The felt: the dealer's side at the top with the deck in the corner,
  /// the captain's side below, the house rules printed between.
  Widget _table(Blackjack? hand, bool settled) => LayoutBuilder(
    builder: (context, box) {
      final cardWidth = min(box.maxHeight / 5.2 * cardAspect, 84.0);
      final cardHeight = cardWidth / cardAspect;
      final deckFrom = Offset(box.maxWidth - cardWidth, 0);
      // The shoe lasts the visit: what's left of it, less the cards the
      // table hasn't shown being dealt yet.
      final left = hand == null
          ? shoeDecks * 52
          : hand.deck.length +
                hand.player.length -
                _player +
                hand.dealer.length -
                _dealer;
      return Stack(
        children: [
          Positioned(
            top: 16,
            right: 22,
            child: DeckStack(cards: left, cardWidth: cardWidth * 0.7),
          ),
          Column(
            children: [
              const SizedBox(height: 8),
              _Side(
                label: 'DEALER',
                total: hand == null
                    ? null
                    : _total(hand.dealer.take(_dealer).toList(), !_holeUp),
                child: hand == null
                    ? SizedBox(height: cardHeight)
                    : HandRow(
                        hand: hand.dealer,
                        shown: _dealer,
                        cardWidth: cardWidth,
                        serial: _serial,
                        hole: _holeUp,
                        dealtFrom: Offset(deckFrom.dx, -cardHeight * 0.3),
                      ),
              ),
              Expanded(
                child: Center(
                  child: settled ? _Verdict(hand: hand!) : const _HouseRules(),
                ),
              ),
              _Side(
                label: 'YOU',
                total: hand == null
                    ? null
                    : _total(hand.player.take(_player).toList(), false),
                child: hand == null
                    ? SizedBox(height: cardHeight)
                    : HandRow(
                        hand: hand.player,
                        shown: _player,
                        cardWidth: cardWidth,
                        serial: _serial,
                        dealtFrom: Offset(deckFrom.dx, -box.maxHeight * 0.6),
                      ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ],
      );
    },
  );

  /// A hand's total as far as the table can see: just the up card while
  /// the hole card is face down.
  String? _total(List<PlayingCard> cards, bool holeDown) {
    final seen = holeDown && cards.length > 1 ? [cards.first] : cards;
    if (seen.isEmpty) return null;
    final total = handTotal(seen);
    final soft = isSoft(seen) && total < blackjackGoal ? 'soft ' : '';
    return holeDown && cards.length > 1 ? '$soft$total + ?' : '$soft$total';
  }

  Widget _moves(Blackjack hand, BrawlState brawl, BrawlController controller) {
    final busy = _dealing;
    final canDouble = hand.canDouble && brawl.credits >= hand.stake;
    return QuietTap(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: _gold,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: busy ? null : () => _act(controller.hit),
                  icon: const Icon(Icons.add),
                  label: const Text(
                    'Hit',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: busy ? null : () => _act(controller.stand),
                  icon: const Icon(Icons.front_hand_outlined),
                  label: const Text(
                    'Stand',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54),
              backgroundColor: Colors.black26,
            ),
            onPressed: busy || !canDouble
                ? null
                : () {
                    SoundBoard.instance.play(Sfx.chipLay);
                    _act(controller.doubleDown);
                  },
            icon: const Icon(Icons.exposure_plus_2),
            label: Text(
              hand.canDouble
                  ? 'Double down: ${hand.stake} cr more, one card'
                  : 'Double down on the first two cards only',
            ),
          ),
        ],
      ),
    );
  }

  Widget _betting(BrawlState brawl, BrawlController controller) {
    final busy = _dealing;
    void deal(int stake) {
      SoundBoard.instance.play(Sfx.chipLay);
      _act(() => controller.dealBlackjack(stake), deal: true);
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Stake',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final s in blackjackStakes) ...[
                ChoiceChip(
                  label: Text('$s cr'),
                  selected: _stake == s,
                  onSelected: s > brawl.credits
                      ? null
                      : (_) => setState(() => _stake = s),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: QuietTap(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Palette.hell,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: busy || brawl.credits <= 0
                        ? null
                        : () => deal(brawl.credits),
                    child: const Text(
                      'Bet it all!',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          QuietTap(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: _gold,
                foregroundColor: Colors.black,
              ),
              onPressed: busy || _stake > brawl.credits
                  ? null
                  : () => deal(_stake),
              icon: const Icon(Icons.style),
              label: Text(
                'Deal: $_stake cr',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _gold = Color(0xFFE8C15A);

/// One side of the table, marked out on the felt.
class _Side extends StatelessWidget {
  const _Side({required this.label, required this.total, required this.child});

  final String label;
  final String? total;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 12),
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white24, width: 1.5),
    ),
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white54,
                letterSpacing: 4,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (total case final total?) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black38,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  total,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

/// Printed on the felt between the two sides, like any casino's.
class _HouseRules extends StatelessWidget {
  const _HouseRules();

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'BLACKJACK PAYS 6 TO 5',
        style: TextStyle(
          color: Color(0x99E8C15A),
          letterSpacing: 3,
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
      ),
      SizedBox(height: 4),
      Text(
        'Dealer stands on 17',
        style: TextStyle(color: Colors.white38, letterSpacing: 2),
      ),
      SizedBox(height: 2),
      Text(
        'One deck · shuffled at $cutCard cards',
        style: TextStyle(color: Colors.white38, letterSpacing: 2),
      ),
    ],
  );
}

/// How the hand came out, once the last card is down.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.hand});
  final Blackjack hand;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final net = hand.payout - hand.stake;
    final dealerBust = handTotal(hand.dealer) > blackjackGoal;
    final (headline, line) = switch (hand.status) {
      HandStatus.blackjack => ('Blackjack!', 'You win $net cr.'),
      HandStatus.won when dealerBust => ('Dealer busts', 'You win $net cr.'),
      HandStatus.won => ('You win', 'You win $net cr.'),
      HandStatus.push => ('Push', 'Your ${hand.stake} cr come back.'),
      HandStatus.bust => ('Bust', 'You lose ${hand.stake} cr.'),
      HandStatus.lost when isBlackjack(hand.dealer) => (
        'Dealer has blackjack',
        'You lose ${hand.stake} cr.',
      ),
      _ => ('Dealer wins', 'You lose ${hand.stake} cr.'),
    };
    final good = net > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            headline,
            style: text.headlineSmall?.copyWith(
              color: hand.status == HandStatus.blackjack ? _gold : Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            line,
            style: text.titleMedium?.copyWith(
              color: good
                  ? Palette.codeGreen
                  : net == 0
                  ? Colors.white70
                  : Palette.hell,
            ),
          ),
        ],
      ),
    );
  }
}
