Plan for the card combat system, the ship loadout rules and the economy around them. Nothing here is built yet. The numbers come from a quick tick-based simulation of the rules below. They are a starting point to tune with a proper balance harness once combat is implemented, not final values.

## The rules being balanced

- **The ship.** Every captain flies the same hull: nine slots in a triforce (three triangles of three) and a minimum of **500 hull**. Species differ only in which cards they start with.
- **Timers.** Every equipped card with an effect has a cooldown that starts counting down when combat begins. When it reaches zero the card fires and the timer restarts.
- **Fight length.** Combat ends when a ship reaches 0 hull. At **60 seconds** both ships disengage and nobody wins.
- **Weapons:**
  - **Lasers** need no ammo but are blocked by shields.
  - **Missiles** pass through shields but need ammo, and each drone stops one missile, however big.
  - **Teleported bombs** pass through shields and drones, but they are expensive, use up materials and charge slowly.
- **Shields.** When a shield generator fires, shields refill to the ship's maximum, which is the sum of all generators plus any capacity cards. Shields absorb laser damage before the hull does.
- **Drones.** A fabricator builds one drone each time it fires, up to a maximum, and each drone uses up material. Each drone intercepts one missile.
- **Synergy.** Some cards affect the other cards in their own small triangle. Others affect every card on the ship, either constantly or when they fire.
- **Cargo.** Hold capacity starts at **0** and only cargo cards raise it. Commodities, mission cargo and ammo are all cards. Without hold space, cargo can be put in a slot, where it does nothing but take up the slot.
- **Humans.** The humans live in a colony grid of their own, outside the triforce (see "The human colony" in `Game design - map and story.md`). Selling its housing sends the homeless humans away. The colony grows into free housing over time, faster the better your humans think of you.
- **Shops** exist only at trading hubs. Each one rolls **27** cards every round. Equipment sells for **50%** of its buy value. Commodity prices vary from port to port within a range.
- **Hull upgrades** at ports add maximum hull permanently, at an exponentially rising price.

## Balance principles

1. **Measure everything in DPS and effective hull.**
   - Time to kill (TTK) = effective hull ÷ the damage per second (DPS) that actually gets through.
   - Every card gets a power budget measured in DPS, or hull and damage prevented per second, so different card types can be compared.
2. **One unit of power = one basic card, and merging adds power.**
   - Shops sell only basic cards. An upgraded card costs three basics and a super card nine, but is worth far more: ×4 and ×16 numbers, plus perks (see "Merging and perks" below).
   - So rerolling to find the third copy is the main skill of shopping, and a merged ship outgrows a ship of loose basics. (Until the author changed it, merging was power-neutral: ×3 and ×9, and the growth came only from freed slots.)
3. **The player's edge is hull.**
   - A starter has 500 hull, while early enemies have 200–500.
   - Enemies of a similar stage carry *fewer* damage cards than the player. That way a fair fight costs the player 10–50% of their hull, not all of it.
4. **Target fight lengths:**

   | Fight | Target time |
   | --- | --- |
   | Trash fight | 10–25 s |
   | Real fight | 25–45 s |
   | Hard fight, unprepared | hits the 60 s escape |

   Reaching the escape is a soft loss: no loot, and the mission fails. It is not a game over.
5. **Every defence has a counter, and every weapon type has a reason to exist:**

   | Defence | Beaten by |
   | --- | --- |
   | Shields | missiles, teleports |
   | Drones | lasers, teleports, or many small missiles fired first |
   | Hull stacking | everything, slowly |
   | Wards (enemy only) | a few big hits: every hit after the one that gets through is blocked for a while |
6. **Timers stay readable.**
   - Cooldowns come from a small set: 3, 4, 5, 6, 8, 12, 18 and 24 s.
   - Speed buffs stack with no percentage cap; the only floor is 1 s (the author lifted the old 50% cap so spam builds, like teleport bombs every second, are possible).
   - Triangle boosts cut the charge time and add up (two 45% cuts leave 10%). Ship-wide boosts are fire rates that add up (+15% and +30% fire 45% more often), applied after the triangle's cut. Cuts that add up are worth more with every percent, so when the Hell Clock's ship-wide 30% cut stacked with everything else it decided most late fights: alone it fired a card 1.4× as often, on top of a 60% triangle 4× (December 2026, after playtesting).
   - The Hell Clock now reaches Hellish cards alone (+50% fire rate, half charged at the start, and they fire at the start of a fight), so it is the engine of a Hell build rather than every build's best card. Against the last pool at fight 27 it takes the Hell cards archetype from 1 win in 5 to 4, and does nothing for the others.
   - A full minute is roughly 6–20 activations per card, enough for setups to matter without becoming noise.

## Starting numbers (basic tier)

| Card | Cooldown | Effect | Notes |
| --- | --- | --- | --- |
| Laser | 5 s | 30 damage (6 DPS) | No ammo. Blocked by shields. |
| Missile rack | 6 s | 45 damage (7.5 DPS) | 1 missile per shot. Each drone stops one. |
| Teleport bomb | 24 s | 240 damage (10 DPS, first hit at 24 s) | 1 material per shot. Nothing stops it. Expensive. |
| Shield generator | 6 s | +30 maximum shield, refills to maximum | Absorbs up to 5 laser DPS. |
| Drone fabricator | 8 s | +1 maximum drone, builds 1 drone | 1 material per drone. |
| Hull plating | — | +100 hull | Passive. |
| Cargo pod | — | +3 hold capacity | Passive. Upgraded +9, super +27. Only works in the cargo bay, its own slot outside the triforce; spare pods wait in the hold or a slot until they merge. |

- **Upgraded and super cards** have 4× or 16× the effect (colony cards, cargo pods, teleporters, supplies, barriers and tanks only 3× or 9×), and the perks of their family.
- **Ammo and materials** are commodity cards. One crate holds 9 shots, used up in combat from the hold or a slot, and restocked at shops.
- **Synergy budget:**

  | Synergy | Budget |
  | --- | --- |
  | Triangle card (affects the 2 other cards in its triangle) | ≈ one extra card's worth, e.g. +50% to each neighbour, or −33% cooldown |
  | Ship-wide card (affects the other 8) | ≈ one extra card's worth, e.g. +12% each, or "when this fires, every other card's timer drops by 1 s" |
  | Triangle set bonus (3 cards of the same type in a triangle) | +25% to that triangle |

## Merging and perks

Each family gains its own bonuses when it merges, on top of bigger numbers. The super card's list replaces the upgraded card's. Card details show them as gold starred lines, and preview the next tier's.

| Family | Upgraded | Super |
| --- | --- | --- |
| Laser | charges 20% faster | 40% faster; +3 damage for good per shot (Veteran) |
| Missile rack | brings 6 missiles | brings 24; a missile a drone stops still hits for half |
| Teleport bomb (×3/×9) | brings 1 charge | brings 3; jammed bombs still hit for half |
| Shield generator (30/140/600) | charges 20% faster | 35% faster; charging full shields patches 40 hull |
| Drone fabricator | drones repair +1 hull/s | +2 hull/s; brings 16 feedstock |
| Hull plating | armour 4 (every hull hit 4 weaker, down to half) | armour 12 |
| Shield capacitor | shields start the fight full | and regenerate 6 a second |
| Ion cannon | charges 25% faster | and leftover hits the hull in full |
| Flak battery | charges 25% faster | and shrapnel passes shields |
| Repair bay | patches 10 more each time this fight | 40 more; charges 25% faster |
| Plasma lance | +2 damage for good per shot | +6; a quarter of each shot passes shields |
| Rail cannon | charges 20% faster | and a deflected slug knocks the shields out |
| Teleport jammer | charges 30% faster | and jammed bombs and hellfire go off aboard the sender |
| Fire control | weapons in the triangle hit 15% harder | 40% harder |
| Capacitor bank | every card starts 15% charged | 35% |
| Quick-arm fuzes | missiles in the triangle hit 20% harder | 50% harder |
| Field tuner (8%/16%/24% a charge, ×1/×2/×3) | charges 25% faster (15 s) | 50% faster (10 s) |
| Habitat (×3/×9) | +10% of free housing signs on at stations | +25% |
| Clinic (×3/×9) | +1 loyalty a dock | +3 |
| Crawlspace crews (×3/×9) | humans patch to 85% | to 100% |
| Corner shop (×3/×9) | +15 cr a dock, flat | +60 |
| Card room (×3/×9) | +5% sign-ons | +10%, and +25 cr a dock |
| Two-sided brothel (×3/×9) | +1 loyalty a dock | +2, and +10% sign-ons |
| Brandy Burner | burns its user half as much | not at all |
| Loose Teeth | +2 damage per shot this fight (Frenzy) | +6, and +1 for good |
| Brandy Mist (50/230/1000) | shields regenerate 4 a second | 15 |
| Metal Flesh Graft | regrows 3 hull a second | 10 |

| Missile crate (×3/×9) | missiles you fire hit 15% harder, from the hold too | 40% harder |
| Teleport charges (×3/×9) | teleport bombs you fire hit 10% harder | 25% harder |
| Drone feedstock (×3/×9) | 3 drones are out when a fight starts | 9, and every drone repairs +1 hull/s |

Supplies only grow ×3 and ×9, so merging never loses ammo, but no fight can use more than a few dozen missiles or feedstock: at ×16 a Feedstock Silo carried 144, which was worth nothing. Their merge bonus is the perk, which works from the hold as well as a slot. Cargo pods, barriers and drop tanks grow ×3 and ×9 with no perk.

Veteran growth is written into the card id after every fight (`lance_2+30`), and merging adds the three cards' growth together.

**What the simulations showed.** `tool/brawl_sim.dart` bots that buy whatever is on offer do as before (median 6 fights won). Bots that buy copies of cards they own and use the cheap rerolls to find them win a median of 7–10, and the best runs reach the 20s. `tool/enemy_balance.dart` at the old budgets shows the same: the player wins 5–35 points more often from stage 5 on, and the elites got easier (the Last Vote 3% to 15% at fight 4, the Unmerged foundry 42% to 62%). The enemy pools were left as they were.

## The late brawl (December 2026)

The author got a full build (every slot Super) around fight 20, and everything after it was dull. `tool/late_game.dart` plays builder bots (`tool/builder_bot.dart`: commit to an archetype, buy copies, reroll, sell filler, slot the best copy of each card, buy hull upgrades) far enough to see it. Before the changes below, bots that got through fight 15 won fights 19–27 in 7–9 s for no hull, the fight-27 boss never won, and money piled up: a median 1,500 cr in hand at fight 20 and 3,200 at 25. Three causes:

- **Enemies stopped growing.** Act 3 (fight 15) moved every enemy card up a tier at once, a wall where 21% of fights were lost, and after that enemies only gained hull.
- **Scrap grew with enemy hull**, ×5 by fight 23, while card prices stayed put.
- **Super fights were over in a volley or two.** Damage grows ×16 by Super and hull barely did: even two equal full builds finished in 7–15 s.

What changed:

- **Late enemies grow every fight** (`brawlScaled` in `brawl_enemies.dart`, brawl only): from fight 11, +⅓ of base hull a fight, and their lowest-tier card moves up a tier every fight and a third, so by fight 27 they carry mostly Super cards. Losses are now spread over fights 15–26 (11–19% each) instead of a wall at 15 and nothing after.
- **Scrap leaves out the growth** (`brawlScrap`): a late ship pays what its unscaled hull would. Median credits in hand: 290 at fight 20, 455 at 25.
- **Salvage comes out a tier lower** (`BrawlEngine.battered`), or late ships' Super cards would hand out full builds.
- **Frame hull** (`frameHull` in `equipment.dart`): every merged equipment card adds hull to its ship, 100 Upgraded and 500 Super, enemies' included. Two equal full builds now take 15–29 s; Super fights still run shorter than the targets above, because a full build's alpha strike is huge.
- **The final bosses are tuned against full builds**, which is what reaches fight 27: Lady Idun 12000 base hull, mostly Super; the Ascension 12000 (from 55%), mostly Super, its broadcast 450; Satan 14000. Every style's full build wins against `tool/boss_balance.dart`, except the Hell-cards build without the Clock against Idun and the Ascension; late builds (mostly Upgraded) lose all three. Builder bots that reach fight 27 win 93% and lose about a fifth of their hull. The Voice Below went up to 900 so the trophy stays stronger than the boss's version.

Still open:

- ~~**After a full build there is nothing left to buy.**~~ Late specials and Hell's relics, below.
- **Veteran growth snowballs.** Bots' Super lasers reach fight 27 at +150 to +450 damage per shot for good, nearly double their base 480, which is most of why laser builds beat the bosses so easily.
- **The archetypes aren't even at Super.** Against the bosses, teleport-bomb, lance-and-rail and Hell-card full builds keep far less hull than laser or missile ones, and the "with the Hell Clock" build in `boss_balance.dart` has no Hellish cards, so the Clock does nothing for it since the Clock change.
- **Builder bots are weaker than a human in fights 8–17**, so few reach the late game (about 1 in 5 laser runs): its numbers come from the survivors.

## Late specials and Hell's relics (December 2026)

The author's brief: rare late cards that only turn up in the shop from a certain point, so late money goes on rerolling to fish for them; cards that affect the card clockwise from them in their triangle, or need the triangle arranged a certain way; Hell more dangerous and its items game changers, worth breaking up a full build for, with the dive still a gamble that kills an early build and might pay a mid one; and a flamethrower that burns demons and can't be used beside Hellish cards.

**Late specials** (`lateSpecials` in `lib/game_engine/combat/specials.dart`, all unique, with Super frame hull). From fight 13 (`specialsFrom`) each of a shop's 18 card offers has a 1.2% chance (`specialOdds`) of being one the ship doesn't have: about one roll in five shows a special, about one in 25 a given one. Rerolls get dearer within a visit, so fishing for a particular one is spread over several stations.

- **Mirror Process** (450 cr, `Echo`): the card clockwise from it fires twice, the second 0.2 s after.
- **Gor Whetstone** (300 cr, `Hone(8)`): the weapon clockwise from it keeps 8% of its base damage for good after every fight it fires in. Worth more the longer the run.
- **Ál Counting Frame** (350 cr, `CountingFrame(times: 4)`): only at a triangle's top, with a weapon in both slots below: their every third shot hits ×4.
- **Bhrun Yoke** (350 cr, `Yoke`): the other two cards in its triangle, if they're the same family, charge 40% faster and hit 25% harder.
- **Fuel Rats' flamer** (300 cr, `Flame(60, 700)`, cooldown 3 s): 700 through shields, drones and wards into any ship of Hell (anything Hellish aboard), a weak 60-damage laser into anything else. Its safety interlock won't light it while anything Hellish is in the triforce (`Equipment.forbids`), and it can't be made Hellish. Disabling it rather than burning its own ship keeps the rule readable: the triforce dims it.

In each small triangle, clockwise runs top → bottom right → bottom left (`clockwise` in `links.dart`). The triforce draws gold arrows from a link to its targets and dims a link with none.

**What they're worth** (`tool/special_value.dart`: each full build from `boss_balance.dart` against every late ship at fight 24, the three bosses and Hell's demons; each card takes the best slot with one rearranging swap). Full builds already win nearly every fight there, so the measure is hull left. The Mirror Process helps every style (+230 to +2,700 mean hull left, +1 to +4 wins for teleport, lance and Hell cards). The Yoke pays off on matched pairs (Hell cards +5 wins). The Counting Frame helps big-hit builds (Hell cards, lance) and does nothing for lasers and missiles, whose shots shields and drones blunt, so it doesn't beat the Fire Control it replaces there. The flamer at 1,500 let a late laser build beat every demon and Satan in 27 s; at 700, late builds that aren't Hellish beat most demons, and Satan still beats every late build.

**Hell's relics** (`hellRelics`, unique, Hellish, 600 cr to sell, Super frame hull). Each demon can carry one (`demonRelics`, `relicOdds` 40%); the herald always carries one still missing; the hoard (`hell_hoard`, turn 2+) gives one, two times in three waking a tractor-beam behemoth.

- **Soul Furnace**: Hellfire 700 every 4 s (insulated), heals a quarter of the damage dealt (`Lifesteal`).
- **Behemoth Heart**: 1,500 hull, regrows 20 a second, and once a fight below a third of its hull gets half its hull back (`SecondWind`).
- **Devourer's Jaw**: a 400 laser every 3 s that ignores shields, each hit slowing the enemy's cards 5% (up to 50%, `Sap`).
- **Chewer's Tooth**: Hellfire 1,600 every 8 s (insulated) that bites through wards (`IgnoresWard`).

In `special_value.dart` each relic is worth +1,300 to +3,200 mean hull left in place of a Super card, and turns every weaker style's 8–11 wins out of 13 into 12–13. That's the "game changer" the brief asked for. With the Hell Clock they're stronger still, since they're Hellish.

**Hell** (`brawl.dart`, `hell_events.dart`):

- The sea eats 4% of max hull for every Hell turn so far, at least 100 a turn (`hellCorrosionPercent`, `hellCorrosionMin`; was a flat 25).
- Demons scale like late fights (`brawlScaled`) to `demonLevel` = the ship's fight, at least 12 (`hellFloor`), + 2 per Hell turn. Their scrap is 1.5× and their salvage comes out whole, not battered.
- No way out on the first turn: the barrier and the clocks' current need turn 2.
- New `hell_ambush` event, likelier every turn: fight a demon with a tractor beam, or run for 150 hull (one time in three it catches you anyway).
- The herald turns up from turn 2 (was 3); a full build still draws it from turn 1, far more often.
- The dive choice now spells out its stakes.

What the bots get (`tool/hell_dive.dart 120`, builder bots diving at fight N, leaving at the first chance / staying three turns):

| Dive at | Died | Survivors bring home |
|---|---|---|
| fight 4 | 61% / 74% | almost nothing |
| fights 8–16 | 44–54% / 53–67% | 0.2–0.7 relics, 0.4–1.9 Hell cards |
| fights 20–24 | 9–14% / 9–22% | about 1 relic and 3 Hell cards |

The bots are weak in mid-game fights, so a human's mid-game dive should go better than this. Early dives die mostly by being caught in fights they can't win; survivors are the ones who avoided every fight and come home with nothing.

Still open:

- An early dive kills two in three, not "almost always". More forced fights would push it up, at the cost of mid builds too.
- The bots don't buy specials or fish for relics; nothing yet measures how a run with them plays out.
- The flamer only matters to a captain who dives. Whether players will buy it over a Super card at 300 cr is unknown.

## Enemies

Act 1 tiers, with 500 hull for the player:

| Enemy | Hull | Cards | Role |
| --- | --- | --- | --- |
| Scout | 200 | laser | trash, ~20 s |
| Raider | 300 | laser, shield | teaches that shields stop lasers |
| Pirate | 350 | laser, missile rack | |
| Gunship | 500 | 2 lasers, shield | mid-act test |
| Elite | 700–800 | 2 missile racks, laser, drones, shield | act 1 gate. Needs upgrades or the right counter. |

**Scaling.** Each act multiplies enemy hull and damage by **×3**: the act 2 scout has ~600 hull. Player power is meant to grow the same way:

| Point in the run | Target power |
| --- | --- |
| Start | ~3 units |
| End of act 1 | ~9 units (a full board of basics, or three upgraded cards) |
| End of act 2 | ~27 units |
| End of act 3 | ~81 units (a board of super cards) |

Hull upgrades and hull cards scale the player's 500 alongside.

## What the simulation showed

- **A fresh starter** beats scouts, raiders and pirates in 18–40 s, keeping 50–95% of its hull. The gunship is a coin flip or an escape, depending on the kit. The elite beats every starter.
- **Plus three basic cards,** everything up to the gunship falls in 10–40 s. Of five kits, only the drone build beats the elite, because drones eat its missiles. That is exactly the counter-play we want.
- **A hull-heavy kit with a single laser** can't break a shielded raider within 60 s. **Every starter kit needs at least two damage cards.**

## Starter kits

Same ship for everyone. Every kit has a cargo pod in the cargo bay, a Habitat Tower in the colony grid, 2 damage cards and 1 support card.

| Species | Kit | Plays as |
| --- | --- | --- |
| Tern | 2 lasers, shield generator | laser and shield, steady |
| Gor | 2 missile racks + ammo crate, hull plating | burst through shields |
| Bhrun | laser, missile rack + ammo, 2× hull plating (the second takes a free slot) | tank. The cargo pod still counts. |
| Ál | 2 lasers, drone fabricator + materials | anti-missile |
| Unfortunate | laser, teleport bomb + materials, shield generator | slow, unstoppable finisher |

## Economy

- **Equipment prices.**
  - Base value: basic 30, upgraded 90, super 270. Buying three basics costs the same as one upgraded card.
  - Each shop multiplies prices by a random 0.8–1.2 per card.
  - Selling returns 50% of the base value.
- **Shops.** Only trading-hub systems have one, a new tag on the map. Each rolls **27 cards per round**. I'm reading "round" as each turn you arrive or stay there. Every card is basic, plus commodities; upgraded and super cards come from merging, wrecks and events.
- **Commodities.**
  - Each has a base price and a per-hub multiplier between 0.6 and 1.6, set per run and drifting a little each turn.
  - They are not halved when sold.
  - Trade missions name a commodity and a destination that pays 2–3× its usual price, which leads to "buy every unit you can carry" runs.
- **Hull upgrades.** +100 maximum hull per purchase at any port with a shipyard. The price doubles each time: 50, 100, 200, 400, 800, and so on.
- **Repairs.** If hull damage carries over between fights, repairs cost about 1 credit per 5 hull.
- **Income targets.**
  - A typical act 1 turn should net enough for one basic card every 2–3 turns.
  - Trade runs and missions should be clearly better than odd jobs.
- **Humans.**
  - 1% of the colony is born each turn. At stations, a share of the free housing fills too:
    - 5% + 25% × (loyalty ÷ 100) where humans live.
    - A third of that at other stations.
  - Removing housing asks for confirmation, then every human without a home leaves.

## How it gets built

Status: steps 1, 2, 4 (markets and shipyards), 6 (combat screen) and 7 (rescaling) are built and in the game.
- **Combat:** story fights are real fights against enemy templates chosen by the event's strength rating. Each choice that leads to a fight shows the enemy first.
  - **Win:** you scrap the enemy for credits, with a 25% chance to salvage each of its cards.
  - **Escape:** no loot, and the enemy remembers you.
  - **Loss:** the ship is destroyed.
- **Interim act scaling:** enemies get 2× hull in act 2, and 3× hull plus one tier of better equipment in act 3. This stays until missions and trading give the player the income the ×3-per-act plan assumes.
- **Shops come in two sizes:**
  - **Markets:** 27 offers of equipment and commodities, plus a shipyard for repairs and hull upgrades. Orcha Station, the Center and Elephant Rock always have one, and so do about a quarter of the other stations.
  - **Trading posts:** 9 offers. They only buy and sell supplies (ammunition and materials) and commodities, and have no shipyard. About half of the other stations have one.

First balance findings:
- **Teleport bombs are too strong** at 240 damage. They're in 65% of winning random loadouts, and the Unfortunate starter plus any three cards always beats the Gunship.
- **12% of fair fights reach the 60 s escape** (target 10%). Shielded Gunships stall laser-only builds.

1. **Combat model in pure Dart.**
   - Deterministic ticks of 0.1 s, cards as data (cooldown, effect, target rules).
   - It replaces today's dice-roll `Combat` effect with real fights against enemy templates.
2. **Balance harness** like `tool/simulate.dart`.
   - Runs thousands of fights between starter kits, enemy tiers and random loadouts built from the shop.
   - Reports TTK, hull lost, the share of fights reaching 60 s, and win rates by archetype.
   - **Acceptance targets:**
     - Every starter beats scouts and raiders with over 50% hull left.
     - No more than 10% of fair fights reach the 60 s escape.
     - No single basic card is in more than 30% of winning random loadouts.
3. **Loadout rules.** Triangle and ship-wide synergy, the hold starting at 0, cargo in slots, the accommodation rule, and berths filling over time.
4. **Shops and trading hubs.** The 27-card roll, sell at 50%, per-hub commodity prices, and hull upgrades.
5. **Missions.** Cargo delivery, trade runs, and bounties that start fights.
6. **Combat screen.** Card timers filling up, shield and drone counters, missiles and intercepts, the 60 s clock.
7. **Rescaling.** Story events that change hull (today's ±2 to ±15 on a ~30 scale) move to the 500 scale, or turn into repair bills.

## Decisions made

- **Hull damage carries over between fights.**
  - Humans patch the ship between turns (story) or fights (brawl), but never completely: 1 hull per 12 humans, plus crawlspace crews, up to 75% of maximum hull.
  - Full repairs need a berth at a port with a shipyard, at about 1 credit per 5 hull.
- **Players can't set timers directly.** Equipment changes them instead:
  - triangle cards that make weapons charge a percentage faster
  - ship-wide capacitors
  - quick-arm fuzes that make smaller missiles arm faster, so they fire first and soak up drones
- **Escaping at 60 seconds:** no loot, and the hostile faction remembers you.
- **Winning lets you scrap the enemy ship:** credits, plus a chance to salvage each of its cards.
- **Boss fights** that matter to the story have a **tractor beam**. There's no 60-second limit, so you win or you die.
- **A shop rolls its 27 cards on every visit.** A small fee rerolls it: the first three rerolls of a visit cost 5 credits each, then each costs 5 more than the last (10, 15, 20…). The delay is there because shops only sell basic cards, so hunting for copies to merge takes a few rerolls.

## The end of a brawl

- **Satan at fight 27.** He comes wherever the captain is, Hell included, with a tractor beam, so there's no escaping at the time limit. His ship is fixed rather than scaled: Hell's own upgraded cards (Teleport Barrage, two Brimstone Projectors, Tooth Lattice, a Behemoth Hide and a Living Hull) and what he scavenged from our dimension (Ion Cannon, Flak Battery, one Teleport Jammer), on 3500 base hull (7100 in all).
- **The baseline is a good build, not a god build.** The Hell Clock is rare even in a 27-fight brawl, so Satan is tuned without it, using `tool/boss_balance.dart`: five hand-built late archetypes (lasers and shields, missiles and drones, teleport bombs, lance and rail, Hell cards; upgraded cards with a super or two, +400 hull) all win, mostly with 300–650 hull left; random builds win 4% at 1500 credits, 38% at 2500 and 69% at 4000. At 2500 base hull two of the five archetypes lose. A first version, tuned so the author's Hell Clock god run barely won, beat every realistic build.
- **Retuned for merge perks.** Stronger merged cards made the old Satan easy (every archetype won with 1300–4500 hull left). His hull hardly mattered, since late builds out-heal him; his damage did. He swapped his Brandy Mist for a second Brimstone Projector and went to 3500 base hull: every archetype still wins, the weakest (lance and rail) with about 400 hull left, the strongest with far more; random builds win 9% at 1500 credits, 60% at 2500 and 84% at 4000. Random builds buy merged cards outright, which players can't, so they overstate a real captain.
- **Winning.** Beating Satan pays The Broken Seal (unique, Hellish: 240 hellfire every 3 s, +300 hull) and wins the brawl. The captain retires on a victory screen, or keeps going for score: every fight past 27 has 1.3× the hull of the one before, on top of the usual scaling, so endless runs always end.
- **Wreckage and jettisoning.** Salvage, plunder and event cards that don't fit wait in the wreckage until the ship moves on. Any card can be jettisoned for nothing to make room.
- **Colony dividends** keep scaling with population and tier; the author chose to leave them (a late god run made 672 credits a dock), since the ending now caps the run.

