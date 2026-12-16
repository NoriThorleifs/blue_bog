import 'brawl.dart';

/// What an outcome does to a brawl.
sealed class BrawlEffect {
  const BrawlEffect();
}

/// Credits gained, or lost if negative. Never below zero.
class GainCredits extends BrawlEffect {
  const GainCredits(this.amount);
  final int amount;
}

/// Hull repaired, or damage if negative: [amount], plus [ofMax] of the
/// ship's maximum hull. A [lethal] hit can destroy the ship; otherwise it
/// leaves at least 1 hull.
class HullChange extends BrawlEffect {
  const HullChange(this.amount, {this.lethal = true, this.ofMax = 0});
  final int amount;
  final bool lethal;
  final double ofMax;
}

/// Cards for the ship. Without room they're left behind, unless [force]d
/// aboard in exchange for the ship's cheapest card.
class GainCards extends BrawlEffect {
  const GainCards(this.ids, {this.force = false});
  final List<String> ids;
  final bool force;
}

/// [count] cards picked at random from [pool].
class GainRandom extends BrawlEffect {
  const GainRandom(this.pool, {this.count = 1});
  final List<String> pool;
  final int count;
}

/// Another copy of a random card in the triforce, toward a merge.
class GainCopy extends BrawlEffect {
  const GainCopy();
}

/// One of Hell's relics the ship doesn't have yet, at random.
class GainRelic extends BrawlEffect {
  const GainRelic();
}

/// Ammunition for a random launcher in the triforce, at its tier.
class GainAmmo extends BrawlEffect {
  const GainAmmo();
}

/// A permanent hull upgrade, as if bought at a shipyard.
class HullUpgrade extends BrawlEffect {
  const HullUpgrade();
}

/// Notes the current fight under [key] in the brawl's counters.
class MarkRound extends BrawlEffect {
  const MarkRound(this.key);
  final String key;
}

/// Loses a random card from the hold.
class LoseCargo extends BrawlEffect {
  const LoseCargo();
}

/// Replaces the fight that follows. With [demon] set, one of [demons];
/// with [special] set, that ship; otherwise the scheduled enemy,
/// [roundsAhead] fights early.
class Fight extends BrawlEffect {
  const Fight({
    this.demon,
    this.special,
    this.roundsAhead = 0,
    this.tractorBeam = false,
    this.scrap = 1,
    this.winCredits = 0,
    this.winCards = const [],
    this.winEffects = const [],
    this.startHull = 1,
  });
  final int? demon;
  final SpecialEnemy? special;
  final int roundsAhead;

  /// No breaking away at the time limit: it's a fight to the death.
  final bool tractorBeam;

  /// Multiplies the scrap paid for a win.
  final double scrap;

  /// Paid on top of scrap for a win.
  final int winCredits;

  /// Taken for a win, forced aboard in place of the cheapest card if
  /// there's no room.
  final List<String> winCards;

  /// What else a win does, applied after the scrap and salvage: the
  /// repercussions of a fight that should never have been won.
  final List<BrawlEffect> winEffects;

  /// The share of its hull the enemy starts the fight with.
  final double startHull;
}

/// No fight follows.
class NoFight extends BrawlEffect {
  const NoFight();
}

/// Through the barrier into Hell.
class EnterHell extends BrawlEffect {
  const EnterHell();
}

/// Out of Hell to a station. Hell's clocks move the ship's place in the
/// difficulty curve.
class LeaveHell extends BrawlEffect {
  const LeaveHell();
}

class SetFlag extends BrawlEffect {
  const SetFlag(this.flag);
  final String flag;
}

class ClearFlag extends BrawlEffect {
  const ClearFlag(this.flag);
  final String flag;
}

/// The colony grows or shrinks, and its feelings
/// about the captain shift: [loyalty] toward them, [drift] toward human
/// ways if positive.
class ColonyChange extends BrawlEffect {
  const ColonyChange({this.humans = 0, this.loyalty = 0, this.drift = 0});
  final int humans;
  final int loyalty;
  final int drift;
}

/// Hellborn agents join (or leave) the colony's hidden cell.
class CellChange extends BrawlEffect {
  const CellChange(this.amount);
  final int amount;
}

/// The colony votes to leave: every human goes, and takes the colony grid's
/// cards with them. See [colonySeceded].
class Secede extends BrawlEffect {
  const Secede();
}

/// The captain cuts the colony loose: every human goes, and takes the
/// colony grid's cards with them. Unlike [Secede] it was the captain's
/// doing, so Nobody hears of it.
class CastOff extends BrawlEffect {
  const CastOff();
}

/// A [share] of the colony dies.
class ColonyLoss extends BrawlEffect {
  const ColonyLoss(this.share);
  final double share;
}

/// The universal draft for the war on Neo Terra starts: from now on every
/// dock sends some of the colony to the front.
class StartDraft extends BrawlEffect {
  const StartDraft();
}

/// The brawl ends here, on [ending]'s own game-over screen rather than a
/// wrecked ship's.
class EndBrawl extends BrawlEffect {
  const EndBrawl(this.ending);
  final BrawlEnding ending;
}

/// A way for a brawl to end other than the ship breaking apart or the
/// captain retiring.
class BrawlEnding {
  const BrawlEnding({
    required this.title,
    required this.text,
    required this.art,
  });

  /// The game-over screen's heading.
  final String title;
  final String text;

  /// The event whose picture the screen shows.
  final String art;
}

class Outcome {
  const Outcome(this.text, {this.weight = 1, this.effects = const []});
  final String text;
  final double weight;
  final List<BrawlEffect> effects;
}

class Choice {
  const Choice(
    this.label,
    this.outcomes, {
    this.available,
    this.shown,
    this.consequence,
  });
  final String label;
  final List<Outcome> outcomes;

  /// What picking this will do, spelled out under the label, for choices
  /// whose stakes the captain should know before making them.
  final String? consequence;

  /// Whether the captain can pick this. Shown greyed out when not.
  final bool Function(BrawlState)? available;

  /// Whether the captain sees this at all. For semi-hidden options that
  /// only turn up when something about the ship allows them, so the
  /// captain finds them by chance rather than as a greyed-out hint.
  final bool Function(BrawlState)? shown;
}

class BrawlEvent {
  const BrawlEvent({
    required this.id,
    required this.title,
    required this.text,
    required this.choices,
    this.hell = false,
    this.aftermath = false,
    this.always = false,
    this.weight,
    this.condition,
    this.details,
    this.onMeet,
  });

  final String id;
  final String title;
  final String text;

  /// More text, written for the ship in front of it, after [text].
  final String Function(BrawlState)? details;

  /// Runs once when the event comes up, before the captain sees it.
  final void Function(BrawlState)? onMeet;

  /// The event's text as the captain of [s] reads it.
  String textFor(BrawlState s) =>
      details == null ? text : '$text\n\n${details!(s)}';
  final List<Choice> choices;

  /// Met in Hell rather than on the way out of a station.
  final bool hell;

  /// Comes up in transit, after a fight and before the next dock, rather
  /// than on the way out of a station. Only sometimes: see
  /// [BrawlEngine.aftermathChance].
  final bool aftermath;

  /// Comes up ahead of anything else in its phase whenever its [condition]
  /// holds.
  final bool always;
  final double Function(BrawlState)? weight;
  final bool Function(BrawlState)? condition;
}
