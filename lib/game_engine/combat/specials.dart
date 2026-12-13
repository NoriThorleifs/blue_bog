import 'equipment.dart';

/// Late specials: one-of-a-kind cards that turn up in station shops only
/// from fight [specialsFrom] of a brawl, and rarely (see [specialOdds]), so
/// a captain with a finished build has something to spend rerolls on. Most
/// work on the cards beside them in their triangle, and only when it's
/// arranged the way they need (see [Link]). Each stands in for a Super
/// card, frame and all.
const lateSpecials = [
  Equipment(
    id: 'special_mirror_process',
    name: 'Mirror Process',
    family: 'special_mirror_process',
    tier: Tier.unique,
    link: Echo(),
    hull: superFrameHull,
    price: 450,
    text:
        'An Uploaded subroutine that runs a copy of whatever sits beside it. '
        'The Uploaded insist the copy doesn\'t mind.',
  ),
  Equipment(
    id: 'special_gor_whetstone',
    name: 'Gor Whetstone',
    family: 'special_gor_whetstone',
    tier: Tier.unique,
    link: Hone(8),
    hull: superFrameHull,
    price: 300,
    text:
        'A champion\'s whetstone, handed down. Every fight leaves the blade '
        'beside it sharper than the last.',
  ),
  Equipment(
    id: 'special_counting_frame',
    name: 'Ál Counting Frame',
    family: 'special_counting_frame',
    tier: Tier.unique,
    link: CountingFrame(times: 4),
    hull: superFrameHull,
    price: 350,
    text:
        'Three rows of three beads. Count in threes, and on the third, '
        'strike.',
  ),
  Equipment(
    id: 'special_bhrun_yoke',
    name: 'Bhrun Yoke',
    family: 'special_bhrun_yoke',
    tier: Tier.unique,
    link: Yoke(cut: 40, damage: 25),
    hull: superFrameHull,
    price: 350,
    text:
        'Bhrun grazers pull in pairs, and so, it turns out, do guns. It does '
        'nothing for a mismatched pair.',
  ),
  Equipment(
    id: 'special_rat_flamer',
    name: 'Fuel Rat Flamer',
    family: 'special_rat_flamer',
    tier: Tier.unique,
    cooldown: 3,
    action: Flame(60, 700),
    forbids: CardTag.hellish,
    hull: superFrameHull,
    price: 300,
    text:
        'The Fuel Rats pump a self-oxidising fuel that burns in vacuum. '
        'Demons are mostly brandy. The Rats found this out the hard way, '
        'and have been selling the hoses ever since.',
  ),
];

/// The first fight whose station shops can stock a late special.
const specialsFrom = 13;

/// The chance that each of a shop's card offers is a late special instead,
/// once they can turn up: about one roll in five shows one.
const specialOdds = 0.012;

/// Hell's relics: one-of-a-kind, Hellish, and found only in Hell, on the
/// demons that carry them (see [demonRelics]) or in a demon lord's hoard.
/// Each one changes how a ship fights, enough to earn a place in a
/// finished build, and the Hell Clock makes them better still.
const hellRelics = [
  Equipment(
    id: 'relic_soul_furnace',
    name: 'Soul Furnace',
    family: 'relic_soul_furnace',
    tier: Tier.unique,
    cooldown: 4,
    action: Hellfire(700, insulation: 100),
    hull: superFrameHull,
    perks: [Lifesteal(25)],
    tags: {CardTag.hellish},
    price: 600,
    text:
        'It burns what it is fed, and what it burns feeds the ship. Nobody '
        'aboard likes to ask where the warmth comes from.',
  ),
  Equipment(
    id: 'relic_behemoth_heart',
    name: 'Behemoth Heart',
    family: 'relic_behemoth_heart',
    tier: Tier.unique,
    hull: 1500 + superFrameHull,
    perks: [HullRegen(20), SecondWind(50)],
    tags: {CardTag.hellish},
    price: 600,
    text:
        'Still beating. Wire it into the hull and the hull starts to heal '
        'like flesh, and to refuse to die like flesh.',
  ),
  Equipment(
    id: 'relic_devourers_jaw',
    name: 'Devourer\'s Jaw',
    family: 'relic_devourers_jaw',
    tier: Tier.unique,
    cooldown: 3,
    action: FireLaser(400),
    hull: superFrameHull,
    perks: [PierceShields(100), Sap(5, most: 50)],
    tags: {CardTag.hellish},
    price: 600,
    text:
        'Every bite takes a little of the enemy\'s strength with it, and it '
        'is always hungry.',
  ),
  Equipment(
    id: 'relic_chewers_tooth',
    name: 'Chewer\'s Tooth',
    family: 'relic_chewers_tooth',
    tier: Tier.unique,
    cooldown: 8,
    action: Hellfire(1600, insulation: 100),
    hull: superFrameHull,
    perks: [IgnoresWard()],
    tags: {CardTag.hellish},
    price: 600,
    text:
        'One tooth of the thing that chews through gateway barriers. Nothing '
        'it bites stays whole: not shields, not drones, not a Gor\'s honour.',
  ),
];

/// The relic each of [demons] can carry, by index, and the chance it's
/// aboard a demon that's killed. The herald always carries one.
const demonRelics = {
  0: 'relic_chewers_tooth',
  1: 'relic_soul_furnace',
  2: 'relic_behemoth_heart',
  3: 'relic_devourers_jaw',
};
const relicOdds = 0.4;
