import 'dart:math';

import 'package:flutter/material.dart';

import '../../game_engine/gambling/blackjack.dart';

/// Kenney's pixel playing cards: 64 × 64 images, the card itself 42 × 60
/// in the middle.
const _cards = 'assets/cards/kenney_playing-cards-pack/PNG/Cards (large)';
const cardAspect = 42 / 60;

String cardAsset(PlayingCard card) {
  final rank = card.rank > 1 && card.rank < 11
      ? card.rankLabel.padLeft(2, '0')
      : card.rankLabel;
  return '$_cards/card_${card.suit.name}_$rank.png';
}

const cardBackAsset = '$_cards/card_back.png';

/// The baize: plain green felt with a little grain.
class FeltPainter extends CustomPainter {
  const FeltPainter();

  static const green = Color(0xFF0E6B35);
  static const dark = Color(0xFF07401F);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.1),
          radius: 1.1,
          colors: [green, dark],
        ).createShader(rect),
    );
    // Fibres: short light and dark flecks, the same every time.
    final rng = Random(27);
    final light = Paint()..color = Colors.white.withValues(alpha: 0.035);
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.06);
    for (var i = 0; i < size.width * size.height / 90; i++) {
      final at = Offset(
        rng.nextDouble() * size.width,
        rng.nextDouble() * size.height,
      );
      final angle = rng.nextDouble() * pi;
      final d = Offset(cos(angle), sin(angle)) * (0.6 + rng.nextDouble());
      canvas.drawLine(
        at,
        at + d,
        (rng.nextBool() ? light : shade)..strokeWidth = 0.8,
      );
    }
  }

  @override
  bool shouldRepaint(FeltPainter oldDelegate) => false;
}

/// One card, [width] wide. Pixel art, so it's scaled without smoothing.
class PlayingCardImage extends StatelessWidget {
  const PlayingCardImage({
    super.key,
    required this.card,
    required this.width,
    this.faceDown = false,
  });

  final PlayingCard? card;
  final double width;
  final bool faceDown;

  @override
  Widget build(BuildContext context) {
    final height = width / cardAspect;
    final frame = width * 64 / 42;
    final card = this.card;
    return SizedBox(
      width: width,
      height: height,
      child: OverflowBox(
        maxWidth: frame,
        maxHeight: frame,
        child: Image.asset(
          faceDown || card == null ? cardBackAsset : cardAsset(card),
          width: frame,
          height: frame,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.none,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}

/// The dealer's hole card, turning over when [up].
class HoleCard extends StatelessWidget {
  const HoleCard({
    super.key,
    required this.card,
    required this.width,
    required this.up,
  });

  final PlayingCard card;
  final double width;
  final bool up;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: up ? 1 : 0),
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeInOut,
    builder: (context, t, _) => Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.002)
        ..rotateY(pi * t),
      child: t < 0.5
          ? PlayingCardImage(card: card, width: width, faceDown: true)
          : Transform.flip(
              flipX: true,
              child: PlayingCardImage(card: card, width: width),
            ),
    ),
  );
}

/// A hand laid out in a fanned row, centred, overlapping when it runs
/// short of room. Each card slides in from [dealtFrom] (relative to where
/// it lands) the first time it shows.
class HandRow extends StatelessWidget {
  const HandRow({
    super.key,
    required this.hand,
    required this.shown,
    required this.cardWidth,
    required this.dealtFrom,
    required this.serial,
    this.hole,
  });

  final List<PlayingCard> hand;

  /// How many of [hand] have been dealt so far, on screen.
  final int shown;
  final double cardWidth;
  final Offset dealtFrom;

  /// Tells one hand from the next, so the same card dealt again slides in.
  final int serial;

  /// For the dealer: whether the hole card (the second) is face up.
  final bool? hole;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final n = max(1, shown);
      final gap = cardWidth * 0.18;
      final step = min(
        cardWidth + gap,
        (constraints.maxWidth - cardWidth) / max(1, n - 1),
      );
      final width = cardWidth + step * (n - 1);
      final left = (constraints.maxWidth - width) / 2;
      return SizedBox(
        height: cardWidth / cardAspect,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < shown; i++)
              Positioned(
                key: ValueKey('$serial/${hand[i].index}'),
                left: left + step * i,
                top: 0,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  builder: (context, t, child) => Transform.translate(
                    offset: Offset(
                      (dealtFrom.dx - left - step * i) * (1 - t),
                      dealtFrom.dy * (1 - t),
                    ),
                    child: Transform.rotate(angle: 0.6 * (1 - t), child: child),
                  ),
                  child: i == 1 && hole != null
                      ? HoleCard(card: hand[i], width: cardWidth, up: hole!)
                      : PlayingCardImage(card: hand[i], width: cardWidth),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// The dealer's deck, face down, a little lower with every card dealt.
class DeckStack extends StatelessWidget {
  const DeckStack({super.key, required this.cards, required this.cardWidth});

  final int cards;
  final double cardWidth;

  @override
  Widget build(BuildContext context) {
    final layers = (cards / 4).ceil().clamp(1, 13);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: cardWidth + 6,
          height: cardWidth / cardAspect + 6,
          child: Stack(
            children: [
              for (var i = 0; i < layers; i++)
                Positioned(
                  right: 6 - i / 2,
                  bottom: 6 - i / 2,
                  child: PlayingCardImage(
                    card: null,
                    width: cardWidth,
                    faceDown: true,
                  ),
                ),
            ],
          ),
        ),
        Text(
          '$cards cards',
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}
