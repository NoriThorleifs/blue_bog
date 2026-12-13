// ignore_for_file: avoid_print
// The late game, played by bots that build like a practised captain (see
// tool/builder_bot.dart): when they finish a full build, how much money
// piles up, and what the fights from 15 on are like.
//
//   dart run tool/late_game.dart [runs]
import 'package:blue_bog/game_engine/brawl/brawl.dart';
import 'package:blue_bog/game_engine/brawl/brawl_events.dart';
import 'package:blue_bog/game_engine/captain/species.dart';

import 'builder_bot.dart';

String pct(List<num> xs, int p) {
  if (xs.isEmpty) return '-';
  final s = [...xs]..sort();
  final v = s[(s.length - 1) * p ~/ 100];
  return v is double ? v.toStringAsFixed(1) : '$v';
}

void main(List<String> args) {
  final runs = args.isEmpty ? 100 : int.parse(args.first);
  const engine = BrawlEngine();
  final all = <BotRun>[];
  for (final plan in buildPlans) {
    final runsHere = <BotRun>[];
    for (var seed = 0; seed < runs; seed++) {
      final species = Species.values[seed % Species.values.length];
      runsHere.add(
        playBuilder(engine.start(species, seed: seed), plan, maxFights: 36),
      );
    }
    all.addAll(runsHere);
    final won = [for (final r in runsHere) r.state.fightsWon];
    final full = [for (final r in runsHere) ?r.fullBuildAt];
    final beat = runsHere.where((r) => r.state.flags.contains(wonBrawl)).length;
    print(
      '${plan.name.padRight(20)} fights won p10 ${pct(won, 10)} '
      'median ${pct(won, 50)} p90 ${pct(won, 90)}   '
      'full build ${100 * full.length ~/ runs}% at median fight '
      '${pct(full, 50)} (p10 ${pct(full, 10)}, p90 ${pct(full, 90)})   '
      'won the brawl ${100 * beat ~/ runs}%',
    );
  }

  print('\nCredits in hand on docking, before shopping (all builds):');
  for (final round in [5, 10, 15, 20, 25, 30]) {
    final c = [for (final r in all) ?r.banked[round]];
    print(
      '  fight $round: median ${pct(c, 50)}  p90 ${pct(c, 90)}  '
      '(${c.length} runs got there)',
    );
  }

  print('\nFights by stage (all builds):');
  print('  fights   count  wins  escapes  losses  median s  median hull lost');
  for (final (lo, hi) in [
    (1, 4),
    (5, 9),
    (10, 14),
    (15, 18),
    (19, 22),
    (23, 26),
    (27, 27),
    (28, 32),
    (33, 40),
  ]) {
    final f = [
      for (final r in all)
        for (final x in r.fights)
          if (x.round >= lo && x.round <= hi) x,
    ];
    if (f.isEmpty) continue;
    int n(String o) => f.where((x) => x.outcome == o).length;
    print(
      '  ${'$lo–$hi'.padRight(8)} ${'${f.length}'.padLeft(5)} '
      '${'${100 * n('win') ~/ f.length}%'.padLeft(5)} '
      '${'${100 * n('escape') ~/ f.length}%'.padLeft(8)} '
      '${'${100 * n('loss') ~/ f.length}%'.padLeft(7)} '
      '${pct([for (final x in f) x.seconds], 50).padLeft(9)} '
      '${'${(100 * double.parse(pct([for (final x in f) x.hullLost], 50))).round()}%'.padLeft(17)}',
    );
  }

  print('\nWhat ended the runs (all builds):');
  final killers = <String, int>{};
  for (final r in all) {
    if (!r.state.lost) continue;
    final last = r.fights.isEmpty ? null : r.fights.last;
    final key = last == null || last.outcome != 'loss'
        ? 'other (Hell, events)'
        : '${last.enemy} (fight ${last.round > 27 ? '28+' : last.round})';
    killers[key] = (killers[key] ?? 0) + 1;
  }
  final top = killers.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  for (final e in top.take(12)) {
    print('  ${e.value.toString().padLeft(4)}  ${e.key}');
  }
}
