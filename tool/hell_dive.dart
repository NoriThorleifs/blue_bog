// ignore_for_file: avoid_print
import 'dart:io';

// What a dive into Hell does to ships at each stage of a brawl. Builder
// bots (tool/builder_bot.dart) play to a fight, take the chewer's bite,
// stay a few turns and then take the first way out, fighting what comes.
// Reports how often each stage dies down there and what it brings home.
//
//   dart run tool/hell_dive.dart [runs] [turns to stay]
import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/brawl/brawl_event_model.dart';
import 'package:blue_bog/game_engine/captain/species.dart';
import 'package:blue_bog/game_engine/combat/catalog.dart';
import 'package:blue_bog/game_engine/combat/equipment.dart';
import 'package:blue_bog/game_engine/deck/loadout.dart';
import 'package:blue_bog/game_engine/engine.dart' show IllegalMove;

import 'builder_bot.dart';
import 'late_game.dart' show pct;

const _engine = BrawlEngine();

bool _leaves(Choice c) =>
    c.outcomes.any((o) => o.effects.any((e) => e is LeaveHell));

typedef Dive = ({
  bool died,
  int turns,
  int relics,
  int hellCards,
  int hull,
  int fights,
  List<String> events,
});

bool _prize(String id) =>
    baseId(id).startsWith('relic_') ||
    hellFamilies.any((f) => equipmentById(id).family == f.id);

/// Takes Hell's prizes out of the wreckage, jettisoning the cheapest
/// ordinary card aboard to make room.
BrawlState _grab(BrawlState s) {
  for (var i = s.wreckage.length - 1; i >= 0; i--) {
    if (!_prize(s.wreckage[i])) continue;
    try {
      s = _engine.salvage(s, i);
      continue;
    } on IllegalMove {
      // No room: make some.
    }
    CardSpot? worst;
    var price = 1 << 30;
    for (final spot in s.loadout.occupiedSpots) {
      if (spot is ColonySpot || spot is CargoSpot) continue;
      final card = equipmentById(s.loadout.at(spot)!);
      if (_prize(card.id) || card.tier == Tier.unique) continue;
      if (card.price * (card.tier.index + 1) < price) {
        worst = spot;
        price = card.price * (card.tier.index + 1);
      }
    }
    if (worst == null) continue;
    try {
      s = _engine.salvage(_engine.jettison(s, worst), i);
    } on IllegalMove {
      // Still no room.
    }
  }
  return s;
}

/// Dives with [s] and plays Hell until the ship leaves or is lost.
Dive dive(BrawlState s, BuildPlan plan, int stay) {
  final before = {...s.loadout.all, ...s.wreckage};
  s = s.clone()..event = 'chewer';
  s = _engine.choose(s, 1);
  var steps = 0;
  var fights = 0;
  final events = <String>[];
  while (s.inHell && !s.lost && steps++ < 200) {
    if (s.result != null) {
      final last = s.lastCombat;
      s = _engine.proceed(s);
      if (!identical(last, s.lastCombat)) fights++;
      continue;
    }
    // Nothing to answer: a boss beaten, awaiting the captain's verdict.
    if (s.event == null) break;
    s = arrange(_grab(s), plan);
    final event = s.currentEvent!;
    final options = [
      for (var i = 0; i < event.choices.length; i++)
        if (_engine.canChoose(s, i)) i,
    ];
    final out = s.hellTurns >= stay || s.hull < s.stats.maxHull * 0.4;
    final exits = [
      for (final i in options)
        if (_leaves(event.choices[i])) i,
    ];
    final stays = [
      for (final i in options)
        if (!_leaves(event.choices[i])) i,
    ];
    final int choice;
    if (event.id == 'hell_mourner') {
      choice = out || !_engine.canChoose(s, 1) ? 0 : 1;
    } else if (event.id == 'hell_hoard') {
      choice = 0;
    } else if (out && exits.isNotEmpty) {
      choice = exits.first;
    } else if (!out && stays.isNotEmpty && exits.isNotEmpty) {
      choice = bestChoice(s, stays);
    } else {
      choice = bestChoice(s, options);
    }
    events.add('${event.id}:$choice');
    s = _engine.choose(s, choice);
  }
  final gained = [
    for (final id in [...s.loadout.all, ...s.wreckage])
      if (!before.contains(id)) baseId(id),
  ];
  return (
    died: s.lost,
    turns: s.hellTurns,
    relics: gained.where((id) => id.startsWith('relic_')).length,
    hellCards: gained
        .where(
          (id) => hellFamilies.any((f) => equipmentById(id).family == f.id),
        )
        .length,
    hull: 100 * s.hull ~/ s.stats.maxHull,
    fights: fights,
    events: events,
  );
}

void main(List<String> args) {
  final runs = args.isEmpty ? 40 : int.parse(args[0]);
  final stay = args.length < 2 ? 3 : int.parse(args[1]);
  print('Diving at fight N, staying $stay turns, $runs runs per plan.\n');
  for (final at in [4, 8, 12, 16, 20, 24]) {
    final dives = <Dive>[];
    for (final plan in buildPlans) {
      for (var seed = 0; seed < runs; seed++) {
        final species = Species.values[seed % Species.values.length];
        final run = playBuilder(
          _engine.start(species, seed: seed),
          plan,
          maxFights: at,
        );
        if (run.state.lost) continue;
        var s = run.state;
        // Dive from the next station, after shopping.
        var guard = 0;
        while (!s.docked && !s.lost && guard++ < 50) {
          if (s.awaitingVerdict) {
            s = _engine.goEndless(s);
          } else if (s.result != null || s.event == null) {
            s = _engine.proceed(s);
          } else {
            s = _engine.choose(s, bestChoice(s, [0]));
          }
        }
        if (s.lost) continue;
        s = _engine.launch(shopFor(s, plan));
        dives.add(dive(s, plan, stay));
      }
    }
    final alive = [
      for (final d in dives)
        if (!d.died) d,
    ];
    print(
      'fight ${'$at'.padLeft(2)}: died ${100 * (dives.length - alive.length) ~/ dives.length}%'
      '   survivors: turns median ${pct([for (final d in alive) d.turns], 50)}'
      ', relics ${(alive.fold(0, (t, d) => t + d.relics) / alive.length).toStringAsFixed(2)}'
      ', Hell cards ${(alive.fold(0, (t, d) => t + d.hellCards) / alive.length).toStringAsFixed(2)}'
      ', hull left median ${pct([for (final d in alive) d.hull], 50)}%'
      ', fights ${(alive.fold(0, (t, d) => t + d.fights) / alive.length).toStringAsFixed(1)}'
      '   (${dives.length} dives)',
    );
    if (Platform.environment['PATHS'] != null) {
      final paths = <String, int>{};
      for (final d in alive) {
        paths.update(d.events.join(' '), (n) => n + 1, ifAbsent: () => 1);
      }
      final top = paths.entries.toList()..sort((a, b) => b.value - a.value);
      for (final e in top.take(6)) {
        print('    ${e.value}× ${e.key}');
      }
    }
  }
}
