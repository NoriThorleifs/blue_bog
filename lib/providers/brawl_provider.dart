import 'dart:math' show Random;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game_engine/brawl/brawl.dart';
import '../game_engine/captain/species.dart';
import '../game_engine/deck/loadout.dart';
import '../game_engine/engine.dart' show IllegalMove;
import '../game_engine/gambling/roulette.dart';

final brawlEngineProvider = Provider((ref) => const BrawlEngine());

/// The brawl in progress, or null when not brawling.
final brawlProvider = NotifierProvider<BrawlController, BrawlState?>(
  BrawlController.new,
);

class BrawlController extends Notifier<BrawlState?> {
  @override
  BrawlState? build() => null;

  BrawlEngine get _engine => ref.read(brawlEngineProvider);

  void start(Species species, {int? seed}) =>
      state = _engine.start(species, seed: seed ?? Random().nextInt(1 << 30));

  void abandon() => state = null;

  String? buy(int offer) => _attempt((s) => _engine.buy(s, offer));
  String? sell(CardSpot spot) => _attempt((s) => _engine.sell(s, spot));
  String? arrange(CardSpot from, CardSpot to) =>
      _attempt((s) => _engine.arrange(s, from, to));
  String? reroll() => _attempt(_engine.reroll);
  String? repair() => _attempt(_engine.repair);
  String? upgradeHull() => _attempt(_engine.upgradeHull);
  String? launch() => _attempt(_engine.launch);
  String? dealTwentySeven(int stake) =>
      _attempt((s) => _engine.dealTwentySeven(s, stake));
  String? takeTile(int index) => _attempt((s) => _engine.takeTile(s, index));
  String? keepCounting() => _attempt(_engine.keepCounting);
  String? walkAway() => _attempt(_engine.walkAway);
  String? dealBlackjack(int stake) =>
      _attempt((s) => _engine.dealBlackjack(s, stake));
  String? hit() => _attempt(_engine.hit);
  String? stand() => _attempt(_engine.stand);
  String? doubleDown() => _attempt(_engine.doubleDown);
  String? spinRoulette(RouletteBet bet) =>
      _attempt((s) => _engine.spinRoulette(s, bet));
  String? choose(int index) => _attempt((s) => _engine.choose(s, index));
  String? proceed() => _attempt(_engine.proceed);
  String? use(CardSpot from, CardSpot to) =>
      _attempt((s) => _engine.use(s, from, to));
  String? jettison(CardSpot spot) => _attempt((s) => _engine.jettison(s, spot));
  String? salvage(int index) => _attempt((s) => _engine.salvage(s, index));
  String? retire() => _attempt(_engine.retire);
  String? clearLog() => _attempt(_engine.clearLog);
  String? goEndless() => _attempt(_engine.goEndless);

  /// Runs an action the player chose, returning why not if it's refused.
  String? _attempt(BrawlState Function(BrawlState) action) {
    final current = state;
    if (current == null) return null;
    try {
      state = action(current);
      return null;
    } on IllegalMove catch (e) {
      return e.message;
    }
  }
}
