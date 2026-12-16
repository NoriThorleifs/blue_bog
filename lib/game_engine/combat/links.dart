import 'equipment.dart';

/// What a late special does to the cards beside it in its small triangle.
///
/// The triforce's small triangles have their slots in the order top,
/// bottom left, bottom right. Going clockwise around one, as on screen,
/// the top is followed by the bottom right, then the bottom left. Some
/// links reach only the card clockwise from them; others work only when
/// the triangle is arranged just so.
sealed class Link {
  const Link();

  /// What it does, for the card's details.
  String describe();
}

/// The card clockwise from it fires twice every time it fires, the second
/// shot right behind the first. A second shot uses ammo like any other.
class Echo extends Link {
  const Echo();

  @override
  String describe() =>
      'The card clockwise from this one in its triangle fires twice every '
      'time, the second shot right behind the first';
}

/// After every fight the weapon clockwise from it fires in, that weapon
/// gains [percent] of its base damage for good, kept like a veteran's (see
/// [Veteran]).
class Hone extends Link {
  const Hone(this.percent);
  final int percent;

  @override
  String describe() =>
      'After every fight it fires in, the weapon clockwise from this one in '
      'its triangle hits $percent% of its base damage harder, for good';
}

/// Only in the top corner of a triangle with a weapon in each bottom
/// corner: every [every]th shot of each of them hits [times] times as hard.
class CountingFrame extends Link {
  const CountingFrame({this.every = 3, this.times = 3});
  final int every;
  final int times;

  @override
  String describe() =>
      'Only in the top corner of a triangle, with a weapon in both bottom '
      'corners: every ${_nth(every)} shot of each hits $times times as hard';

  static String _nth(int n) => switch (n) {
    2 => 'second',
    3 => 'third',
    _ => '${n}th',
  };
}

/// Only when the other two cards in its triangle are the same kind of
/// card: both charge [cut] percent faster and, if they're weapons, hit
/// [damage] percent harder.
class Yoke extends Link {
  const Yoke({required this.cut, required this.damage});
  final int cut;
  final int damage;

  @override
  String describe() =>
      'Only when the other two cards in its triangle are the same kind of '
      'card: both charge $cut% faster, and weapons hit $damage% harder';
}

/// The slot clockwise from [slot] in its small triangle: top to bottom
/// right, bottom right to bottom left, bottom left to top.
int clockwise(int slot) => slot ~/ 3 * 3 + const [2, 0, 1][slot % 3];

/// The other two slots in [slot]'s small triangle.
List<int> triangleMates(int slot) => [
  for (var j = slot ~/ 3 * 3; j < slot ~/ 3 * 3 + 3; j++)
    if (j != slot) j,
];

/// The slots the link card in [slot] reaches as [gear] is arranged: empty
/// if it has no link, nothing to reach, or its triangle isn't arranged the
/// way it needs. A tuner (see [Tune]) reaches the card clockwise from it,
/// if that card charges and isn't tuned all the way yet.
List<int> linkTargets(List<Equipment?> gear, int slot) {
  if (gear[slot]?.action is Tune) {
    final t = clockwise(slot);
    final target = gear[t];
    return target == null ||
            target.action == null ||
            target.cooldown == null ||
            target.tuned >= maxTune
        ? const []
        : [t];
  }
  final link = gear[slot]?.link;
  if (link == null) return const [];
  final mates = triangleMates(slot);
  switch (link) {
    case Echo():
      final t = clockwise(slot);
      return gear[t]?.action == null ? const [] : [t];
    case Hone():
      final t = clockwise(slot);
      return gear[t]?.damage == null ? const [] : [t];
    case CountingFrame():
      if (slot % 3 != 0) return const [];
      return mates.every((j) => gear[j]?.damage != null) ? mates : const [];
    case Yoke():
      final [a, b] = [for (final j in mates) gear[j]];
      return a != null && b != null && a.family == b.family ? mates : const [];
  }
}
