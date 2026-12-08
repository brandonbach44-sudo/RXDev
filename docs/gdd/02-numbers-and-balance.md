# Numbers and balance

Every number in this tab comes from a simulation of a player's whole journey, run until an automated test suite found no errors. It models perks, gear, enchants, charms, booster and worker companions, drones, offline earnings, luck potions, the 15-minute event loop, Gem Rush, the Lucky Wheels and hardness together. Where these numbers differ from other tabs, **this tab wins**.

Assumptions: an active player breaks about 1,600 rocks an hour and plays about 3 hours a day. The first month after launch should re-tune with live data.

## Results at a glance

| Milestone | Target | Model | Simulated players: median (10% to 90%) | Day (3 h a day) |
| --- | --- | --- | --- | --- |
| First Rare gem | Under 3 minutes | About 1 minute | Under 1 minute | 1 |
| Cave 2 | About 12 minutes | 12 minutes | 12 minutes (9 to 17) | 1 |
| Cave 5 | About 2.75 hours | 2.75 hours | 2.75 hours (2.6 to 3.3) | 1 |
| First rebirth | 3 to 5 hours | 4.8 hours | 4.7 hours (4.0 to 5.3) | 2 |
| Rebirth 10 | 25 to 35 hours | 24 hours | 24.5 hours (23 to 26) | 8 |
| Cave 12 | About 80 hours | 79 hours | 84 hours (81 to 87) | 28 |
| Ascension 1 | About 100 hours | 95 hours | 100 hours (96 to 103) | 34 |
| Ascension 5 |  | 280 hours | 284 hours (280 to 290) | 95 |
| Ascension 10 (max build) | Months | 491 hours | 493 hours (486 to 500) | 164 |

- Each run lasts 2 to 6 hours: a climb back of up to 3 hours, then 2 to 3.6 hours pushing toward the next cave or rebirth.
- Caves never lock again after they are bought, so a rebirth only resets cash, pickaxe (to the Head Start tier), gear and upgrades.

### How the numbers were checked

Three layers of simulation, all in `tools/balance/`:

1. **Economy model** (`journey3.py`): expected income for every run, with every system, used to set prices from target times.
2. **Rock-by-rock player** (`player_sim.py`): a simulated player in run 1 who breaks every rock with real random rolls, sells when the bag is full, spins the Copper wheel and buys things the moment they can afford them. First-run prices are tuned (`calibrate_run1.py`) until the **median** of 300 such players hits every minute target.
3. **Whole-game players** (`full_player_sim.py`): 60 players from day 1 to Ascension 10, with income drawn every 15 minutes from the real roll distribution of their cave and gear. They land within about 5% of the model (table above).

Prices are set for the typical (median) player, not the average: a few huge lucky finds pull the average up, so a typical player earns about 95% of the average over a run (`median_check.py`).

**Fixed in this pass:** the model used to count offline earnings and streak cash during a new player's very first session (they do not exist yet); it paid cash for Silver and Gold wheel jackpots that actually pay rolls and items; and in runs that open a new cave it had players saving 60% for the cave and 50% for the rebirth at the same time (110%). It is now 40% and 50%, and pacing was re-tuned.

### Where income comes from

| Stage | Mining | Workers | Drones | Lucky Wheels | Offline cash | Offline drones |
| --- | --- | --- | --- | --- | --- | --- |
| Run 1 | 88% | 5% | 0% | 4% | 3% | 0% |
| Rebirth 5 | 65% | 7% | 8% | 6% | 10% | 4% |
| Rebirth 10 | 46% | 8% | 10% | 9% | 20% | 7% |
| Cave 12 | 38% | 13% | 9% | 11% | 24% | 5% |
| After Ascension 2 | 38% | 13% | 8% | 12% | 24% | 5% |

Offline earnings: everyone earns 5% of their recent active income per hour away, for up to 2 hours. Night Shift raises the rate to 15% and Long Nap plus Bedroll raise the cap to about 11 hours. These shares assume 3 hours of play a day.

Active mining always stays the biggest share, so playing is always better than idling.

## How luck is calculated

```latex
L = \min\big((1 + G + S + B)\cdot R,\ 250\big)\cdot H \cdot E \cdot C
```

```latex
R = \left(1 + 0.25\, n^{0.85}\right)\cdot(1 + 0.75\,A)
```

n is rebirths since the last Ascension and A is Ascensions. Ascension 1 needs Rebirth 25; every later Ascension needs Rebirth 10. The cap of 250 applies before events and spot bonuses, so events and lucky spots always matter.

| Letter | Group | Sources | Range |
| --- | --- | --- | --- |
| G | Gear | Pickaxe (+0 to +5.0), helmet (+0 to +0.35), Fortune enchant (up to +0.20), Lucky Coin charm (+0.10) | 0 to about 5.7 |
| S | Perks | Prospector branch | 0 to 1.5 (cap) |
| B | Boosts | Booster companions (up to about +0.9), luck potions from wheels (about +0.1 to +0.5 on average), Lucky Pass (+0.25), party luck (+5% per member), friends in your server (+3% per friend, up to +9%; +18% with Good Company) and celebration luck | 0 to about 2 |
| R | Rebirth | Formula above | x1 to about x23 at Ascension 10 |
| E | Events | Meteor Shower x2, Gem Rush x2 (stacks) | x1 to x4 |
| C | Spot | Depth layer (+10% each), vein x1.25, pocket x1.5, sparkle rock x2, glimmer x3 | x1 to about x6 |
| H | Hot Streak | +2% per day played in a row, up to +20% at 10 days (Lucky Wheels tab) | x1 to x1.2 |

### Gem Luck through the journey (before spot and event bonuses)

| Stage | Gem Luck (daily player, with Hot Streak) |
| --- | --- |
| Day 1 | 1.0 |
| End of run 1 | 1.6 |
| Rebirth 5 | 5.5 |
| Rebirth 10 | 11.8 |
| Cave 12 arrival (Rebirth 21) | 47 |
| Start of Ascension 1 | 19 |
| Ascension 5 | 52 at its start, 137 by its Rebirth 9 |
| Ascension 10 | 94 at its start, 170 by Rebirth 4 (238 on layer 5, about 480 in a Meteor Shower) |

## Gem tier odds

### The rarity ladder

Each tier has a base chance per break, written as "1 in X". Luck raises it, and rarer tiers benefit more. Each tier also has a **maximum chance**, so every tier, including Commons, always stays findable however lucky a player is.

```latex
p_{tier} = \min\left(\text{cap}_{tier},\ \frac{1}{X_{tier}} \cdot L^{\,e_{tier}}\right)
```

| Tier | e (how strongly luck helps) | Maximum chance |
| --- | --- | --- |
| Uncommon | 0.50 | 40% |
| Rare | 0.60 | 35% |
| Epic | 0.70 | 30% |
| Legendary | 0.80 | 30% |
| Mythic | 0.85 | 25% |
| Exotic | 0.90 | 20% |
| Divine | 0.95 | 15% |
| Celestial | 1.00 | 10% |

The game checks Celestial first, then Divine, down to Uncommon; the first success wins. If none succeed, the gem is a Fool's gem (1 in 12, from Cave 2) or a Common. Fool's gems sell for a flat 10 in every cave; the Perfect Forgery is the one exception (1 in 1,000,000, worth 1,000,000). Commons never fall below about 8% of breaks (the floor in Cave 12, where every tier sits at its maximum chance), which keeps drone fuel, requests and early collection pages possible forever. (Without the maximums, very high luck made Commons impossible; the test suite caught this.)

### Base odds by cave ("1 in X" at luck x1)

| Cave | Uncommon | Rare | Epic | Legendary | Mythic | Exotic | Divine | Celestial |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 4 | 15 |  |  |  |  |  |  |
| 2 | 4 | 12 |  |  |  |  |  |  |
| 3 | 4 | 10 | 150 |  |  |  |  |  |
| 4 | 4 | 10 | 80 | 2,000 |  |  |  |  |
| 5 | 4 | 9 | 60 | 1,500 |  |  |  |  |
| 6 | 4 | 9 | 50 | 1,000 |  |  |  |  |
| 7 | 4 | 9 | 40 | 600 | 10,000 |  |  |  |
| 8 | 4 | 8 | 35 | 500 | 6,000 |  |  |  |
| 9 | 4 | 8 | 30 | 400 | 3,000 | 100,000 |  |  |
| 10 | 4 | 8 | 25 | 300 | 2,000 | 60,000 |  |  |
| 11 | 4 | 8 | 25 | 250 | 1,500 | 40,000 | 1,000,000 |  |
| 12 | 4 | 7 | 20 | 200 | 1,200 | 25,000 | 500,000 | 10,000,000 |

These top-tier odds were made rarer for Caves 3 to 12 so a cave's best gems feel like real finds and mid-game caves take real time to complete. Prices were re-derived from the new income, so pacing did not change.

### Prized gems

Within a tier, gems are normally equally likely. From Cave 3 down, 15 gems are **Prized**: each is 5 times rarer than the other gems of its tier in that cave. They are Prism Quartz, Spinel, Zircon, Glacier Pearl, Abyss Pearl, Paraiba Tourmaline, Imperial Topaz, Ghostlight, Benitoite, Emberheart, Grandidierite, Stormglass, Frostmoon Pearl, Aurora Prism and Leviathan Pearl. A prized gem sells for 5 times its tier-mate, so on average it is worth the same per drop but is a jackpot when it lands. Prices include the extra income. The three Celestials are not Prized; they are already the rarest gems in the game.

### How long to find each tier

| Stage (Gem Luck) | Legendary | Mythic | Exotic | Divine | Any Celestial |
| --- | --- | --- | --- | --- | --- |
| End of run 1, Cave 5 (1.6) | Every 39 minutes |  |  |  |  |
| Cave 7 arrival (4.1) | Every 7 minutes | Every 1.9 hours |  |  |  |
| Cave 9 arrival (10.7) | Every 2 minutes | Every 15 minutes | Every 7.4 hours |  |  |
| Cave 12 arrival (47) | Every 21 seconds | Every 2 minutes | Every 29 minutes | Every 8 hours | About 133 hours |
| Ascension 5, layer 5 (133) | Constantly | Every 42 seconds | Every 11 minutes | Every 3 hours | About 47 hours |
| Ascension 10, layer 5 (238) | Constantly | Every 26 seconds | Every 7 minutes | Every 1.7 hours | About 26 hours |
| Same, in a Meteor Shower (476) | Constantly | Constantly | Every 4 minutes | Every 54 minutes | About 13 hours |

### Pity limits

Rare 20 breaks, Epic 400, Legendary 3,000 and Mythic 25,000 (Pity Pact shortens them by up to 15%). Pity only applies in caves where that tier drops, never above Mythic, and never picks a specific gem, so Prized gems stay rare.

## Size, quality and mutation odds

Quality base chances: Cracked 10%, Flawed 15%, Standard 55.48%, Polished 13%, Radiant 4.5%, Flawless 1.5%, Prismatic 0.5%, Glitched 0.02% (only where unlocked; x3 in Void Rift).

| Quality Luck | Radiant or better | Prismatic | Glitched (unlocked) | Glitched in Void Rift | Average value boost |
| --- | --- | --- | --- | --- | --- |
| x1 | 1 in 15 | 1 in 200 | 1 in 5,000 | 1 in 1,667 | x1.44 |
| x1.5 | 1 in 12 | 1 in 141 | 1 in 3,529 | 1 in 1,177 | x1.62 |
| x2 (Crystal Bloom) | 1 in 10 | 1 in 112 | 1 in 2,794 | 1 in 932 | x1.78 |
| x3 (full Gemcutter) | 1 in 7 | 1 in 82 | 1 in 2,058 | 1 in 687 | x2.07 |
| x4 (full build in a Bloom) | 1 in 6 | 1 in 68 | 1 in 1,690 | 1 in 564 | x2.30 |

| Size Luck | Huge or bigger | Giant or bigger | Colossal | Average value boost |
| --- | --- | --- | --- | --- |
| x1 | 1 in 20 | 1 in 100 | 1 in 1,000 | x1.09 |
| x1.5 | 1 in 15 | 1 in 70 | 1 in 677 | x1.17 |
| x2 (Crystal Bloom) | 1 in 12 | 1 in 57 | 1 in 545 | x1.24 |
| x2.5 (full build) | 1 in 10 | 1 in 48 | 1 in 453 | x1.30 |

| Mutation Chance bonus | Normal nodes | Blood Moon |
| --- | --- | --- |
| None | 1 in 100 | 1 in 50 |
| +25% | 1 in 80 | 1 in 40 |
| +65% | 1 in 61 | 1 in 30 |
| +80% (full build) | 1 in 56 | 1 in 28 |

## Rocks and mining speed

- One swing every 0.5 seconds, faster with gloves and Miner perks; Miner's Frenzy doubles it.
- A layer 1 rock has 4 times the power of the cave's recommended pickaxe: 4 hits (2 seconds) at level 0, 3 hits at level 5, 2 hits (1 second) at level 10. Deeper layers double rock health per layer.
- One pickaxe tier too weak takes about 2.5 times as many hits, so it is possible but slow.
- Pickaxe upgrades: +10% power per level; level n costs 2% of the pickaxe's price times n. The free Wooden pickaxe cannot be upgraded, so upgrading starts with Stone.

| Cave | Rock health | Recommended pickaxe (power) |
| --- | --- | --- |
| 1 | 4 | Wooden (1) |
| 2 | 12 | Stone (3) |
| 3 | 32 | Copper (8) |
| 4 | 80 | Iron (20) |
| 5 and 6 | 200 | Steel (50) |
| 7 and 8 | 500 | Cobalt (125) |
| 9 | 1,200 | Mythril (300) |
| 10 | 3,000 | Dragonbone (750) |
| 11 | 8,000 | Voidsteel (2,000) |
| 12 | 20,000 | Starforged (5,000) |

## Economy

### Prices

Caves are bought once and stay open forever. Pickaxes are re-bought after each rebirth, starting from the Head Start tier. About 60% of income goes to these purchases and 40% to upgrades, gear and extras.

| Pickaxe | Price | Cave | Price |
| --- | --- | --- | --- |
| Stone | 2,000 | Cave 2 | 7,400 |
| Copper | 32K | Cave 3 | 73K |
| Iron | 240K | Cave 4 | 680K |
| Steel | 1.3M | Cave 5 | 4.1M |
|  |  | Cave 6 | 39M |
| Cobalt | 130M | Cave 7 | 220M |
|  |  | Cave 8 | 2.4B |
| Mythril | 6.3B | Cave 9 | 10B |
| Dragonbone | 86B | Cave 10 | 170B |
| Voidsteel | 900B | Cave 11 | 1.6T |
| Starforged | 4.3T | Cave 12 | 11T |

- **Depth layers:** 10%, 25%, 50% and 100% of the cave's price for layers 2 to 5; they stay open forever too.
- **Gear** for a cave costs about 20% to 40% of that cave's price per piece.
- **Head Start:** after a rebirth, players restart 3 pickaxe tiers below their best with Head Start 1 from the token shop, 2 below with Head Start 2, and 1 below after any Ascension. Without it (before Ascension 1) they restart at the Wooden pickaxe.

### Rebirth costs

| Rebirths done | Cost of the next rebirth |
| --- | --- |
| 0 to 3 | 28M, 49M, 250M, 320M |
| 4 to 6 | 1.9B, 2.4B, 3.0B |
| 7 to 9 | 10B, 14B, 16B |
| 10 to 12 | 150B, 170B, 210B |
| 13 to 16 | 1.6T, 1.8T, 2.0T, 2.2T |
| 17 to 21 | 8.5T, 9.1T, 9.8T, 10T, 11T |
| 22 to 24 | 50T, 52T, 54T |
| After Ascension 1 | Starts at 28T and rises about 4% to 18% per rebirth (the first step is the largest) |
| Ascension 10 | Starts at about 86T |

The Ascension replaces the last reset of its run (the 25th in Ascension 0, the 10th after that) and costs what that reset would. After Ascension, costs come from `tools/balance/rebirth_costs.py` (the journey simulation, floored to 2 significant figures but never coarser than 1T):

| Ascensions done | Costs of rebirths 1 to 10 |
| --- | --- |
| 1 | 28T, 33T, 37T, 40T, 43T, 45T, 48T, 50T, 53T, 55T |
| 2 | 36T, 42T, 47T, 51T, 55T, 58T, 62T, 65T, 68T, 72T |
| 3 | 43T, 51T, 56T, 61T, 66T, 71T, 75T, 79T, 83T, 87T |
| 4 | 50T, 59T, 65T, 72T, 77T, 82T, 87T, 92T, 96T, 101T |
| 5 | 57T, 67T, 74T, 81T, 87T, 93T, 99T, 104T, 109T, 114T |
| 6 | 63T, 74T, 83T, 90T, 97T, 104T, 110T, 116T, 122T, 128T |
| 7 | 69T, 81T, 91T, 99T, 107T, 114T, 121T, 128T, 133T, 139T |
| 8 | 75T, 88T, 98T, 107T, 116T, 124T, 131T, 138T, 144T, 150T |
| 9 | 81T, 95T, 106T, 116T, 125T, 133T, 140T, 147T, 154T, 160T |
| 10 | 86T, 102T, 113T, 124T, 133T, 142T, 149T, 157T, 164T, 171T |
| Past 10 | Each Ascension's costs are 1.086 times the one before |

### Perk respec

The first respec is free. Each later one costs 500 x level² cash (12,500 at level 5, 1.25M at level 50, 20M at level 200). Swapping saved loadouts at the skill statue is free.

## Other rates

| System | Rate |
| --- | --- |
| Companion rolls | Stone every 25 breaks, Iron 100, Gold 250, Diamond 1,000, Mythic 5,000, Celestial 25,000 |
| Worker companions | Each mines alongside you at 8% (Common) to 30% (Mythic) of your own mining speed, at half luck, so two workers add up to 60% |
| Drones | 360 rolls an hour each, at half luck, capped one tier below the cave's top; offline at 50% |
| Lucky Wheel cash prizes | Copper 1 minute of income, Silver 3, Gold 8, Diamond 15, Celestial 30; the Copper jackpot adds 15 minutes, higher jackpots pay rolls and items. The streak calendar adds 10, 15 and 30 minutes on days 3, 5 and 7 |
| Guardians | About once an hour in a busy cave |
| Mimics | 1 in 500 rocks |
| Gem Rush | x2 Gem Luck for 3 minutes, about once an hour (30 to 90 minutes apart, 60 on average) in each server |
| Event nodes | 3 of each layer's 40 rocks during Meteor Shower, Crystal Bloom and Blood Moon; the only source of that event's mutation and secrets |

Wheel cash prizes were cut in half after the simulation showed the wheels supplying a quarter of late-game income.

## Companions, automation, geodes and expeditions

The design tabs leave these numbers open; milestone 6 set them in `tools/balance/companions.py`, modelled geodes and expeditions as income in `sim3.py` and `player_sim.py`, and checked them in `tests.py`. Config: `src/shared/Config/Companions.luau`, `Expeditions.luau`, `Drones.luau` and `Economy.luau` (`autoMiner`, `geodes`, `offline`).

### Companion rolls

| Roll | Common | Uncommon | Rare | Epic | Legendary | Mythic | Secret |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Stone | 70% | 25% | 4.5% | 0.45% | 0.05% | | |
| Iron | 45% | 35% | 15% | 4.5% | 0.45% | 0.05% | |
| Gold | 25% | 35% | 25% | 12% | 2.8% | 0.2% | |
| Diamond | | 20% | 35% | 30% | 13% | 2% | |
| Mythic | | | 15% | 40% | 35% | 9.9% | 0.1% |
| Celestial | | | | 20% | 50% | 28% | 2% |

- A rarity's share splits evenly across its companions (3 Common, 4 Uncommon, 4 Rare, 3 Epic, 3 Legendary, 3 Mythic, 2 Secret; Earl is never rolled). So a Stone Roll gives each Common at 23.3%, and a Diamond Roll gives each Mythic at 1 in 150.
- Gem Luck never changes companion odds.
- Pity: every 10th Diamond Roll without a Legendary or better gets one.
- A worker's break counts half toward the roll bar.
- Geode and expedition gems never count.
- The first find of each mutation also pays a Gold Roll (besides its 50 Prisms): at most 16 per player, under 5% of the Gold Rolls earned from breaks by the time Cave 12 opens.

### Companion levels and forms

| Rule | Value |
| --- | --- |
| Levels | 1 to 25; each level above 1 adds 4% of the level-1 bonus (x1.96 at 25) |
| XP to next level | 40 x level squared; a duplicate adds one whole level; a fed gem gives the XP its break gives you |
| Shiny | 1 in 50 on any hatch, x1.25 |
| Rainbow | A level-25 companion plus 4 spare level-25 copies, x1.5 |
| Golden Duck | Every other equipped companion +10% |
| Family Bond | Olly and Earl equipped together: both +25% |
| Slots | 3, and 4 from Ascension 5; at most 2 Workers |
| Caps | Companion Gem Luck at most +0.9 in total; one Worker at most 30% of your mining speed (two at most 60%) |
| Workers | Mine rocks within 15 studs of you at half luck; the Ancient Golem's hits crit 10% of the time for double damage |

### Automation

| System | Value |
| --- | --- |
| Auto-Miner | $250K at the Forge once Cave 3 is open; swings at 70% speed. Modes: Nearest, Sparkle First, Stay Here (20 studs), and with Smart Targeting Value per Second and Collector |
| Drone fuel | 1 Common gem runs 5 rolls; the tank holds as many Commons as the vault holds gems |
| Drone rolls | Stop when the fuel or vault runs out, with no backlog |
| Drone gems | Recorded in the collection book when collected, like any find: counts, first-find Prisms, Seen pages and first mutations |
| Offline earnings | Nothing under 5 minutes away; then 5% of recent active cash per hour, up to 2 hours. "Recent" blends each minute's rate at half weight. Drones keep rolling at 50% |

### Geodes

| Rule | Value |
| --- | --- |
| Geode nodes | 1 rock in 120; 1 in 75 in Cave 3 (Crystal Caverns) |
| Kinds | Stone Geode (Caves 1 to 4), Crystal Geode (5 to 8: 25% chance of +1 size step), Star Geode (9 to 12: 25% chance of +1 quality step, never into Glitched) |
| Cracking | At a Geode Station, up to 10 at once: 3 rolls each (4 with the Crystal Spiderling) at x1.25 Gem Luck; Gem Rush counts |

### Expeditions

| Length | Gem rolls | Gem Dust | Geodes | Roll | Decor find |
| --- | --- | --- | --- | --- | --- |
| 1 hour | 8 | 20 | | | |
| 4 hours | 25 | 60 | 1 | Iron Roll 25% | |
| 8 hours | 45 | 100 | 2 | Gold Roll 70% | 2% |

- Gem rolls go up with the companion's rarity (x1 Common up to x2.5 Unique) and level, and roll in the chosen cave at half Gem Luck.
- There are 2 slots, plus 1 at Rebirth 5 and 1 at Ascension 1.
- A companion on an expedition can't be equipped.

Geodes add under 7% to a cave's active income, and expeditions under 8%, so derived prices moved at most 2.97% and the config prices stand. Cave 12 still opens at about 79 hours. `player_sim.py 300` medians: Cave 2 at 12 minutes, Cave 3 at 45, Cave 5 at 165, and the first rebirth at 284.

## Caves and exploration

The Mining and Caves tabs name these systems but leave most numbers open; milestone 8 set them in `tools/balance/exploration.py`, which checks them in `tests.py`. Config: `src/shared/Config/Exploration.luau` and `Journal.luau`.

### Places worth choosing

| Feature | Value |
| --- | --- |
| Vein | 1 per layer: a crack along 5 to 8 wall spawn points (the nearest within 14 studs), x1.25 Gem Luck; it moves every 20 minutes |
| Glimmer | About every 15 minutes you mine (Rock Reader +10% a rank), one of your rocks within 40 studs glimmers for 10 seconds, x3 Gem Luck |
| Hidden pocket | 1 per layer; the cracked wall has 15 rocks' worth of its layer's health; 10 rocks at x1.5 Gem Luck that do not respawn; it closes and refills an hour after it opened |
| Spots stack | A sparkle rock on a vein that glimmers rolls with x2 x1.25 x3 |
| Mimic | 1 rock in 500; 15 seconds to catch; it hops up to 10 studs every 1.5 s, 0.5 s slower per hit; Epic or better (or the cave's top tier); on layers 4 and 5, 1 Mimic in 20 is Golden (Legendary or better); 1 Mimic Shard (2 for Golden); 25 shards make the Mimic companion |
| Prospector's Ping | 30 s cooldown, 60 studs, 10 seconds; Ping Master -5 s and +20 studs a rank (15 s and 120 studs at 3 ranks) |

Veins, glimmers and pockets together add 1.0% to 1.7% to a break's value across the journey, so derived prices move under 2% and the config prices stand. Mimics add 0.2% to 6% (the most in Caves 3 and 4, where an Epic is a jackpot); they are a reward for playing actively, not income.

### Special nodes

| Cave | Node | 1 rock in | Effect |
| --- | --- | --- | --- |
| 1 | Shiny | 50 | Uncommon or better |
| 2 | Mossy | 40 | Double XP |
| 3 | Geode | 75 | Drops a closed geode (Companions, automation, geodes and expeditions) |
| 4 | Lava | 40 | Pays its find's value again in cash (x2 value); a hit adds 10% heat |
| 5 | Frozen | 50 | 3 hits thaw it first; the tier steps up once at 30% |
| 6 | Clam | 80 | 5% chance the find is the Abyss Pearl |
| 7 | Treasure chest | 250 | 5 rolls |
| 8 | Spore | 80 | Bursts into 4 small rocks at a quarter health |
| 9 | Gold pile | 40 | Pays its find's value again in cash |
| 10 | Rift | 40 | A Common rerolls once |
| 11 | Meteor | 100 | The tier steps up to twice, each at 10% |
| 12 | Heart | 500 | 10 rolls; 4 times a rock's health |

Geologist makes every special node 10% more common a rank; Treasure Nose makes chests, clams and gold piles 15% more common a rank. Each node adds under 4% to its cave's income, for a player who has just opened the cave and for a late player.

### Cave mechanics

| Cave | Mechanic | Value |
| --- | --- | --- |
| 4 | Heat | Fills in 90 s in the cave; slows walking and swings by up to 30% (Hazard Ward 20% less a rank); a cool pool empties it in 2 s; Ember Heart: no heat |
| 5 | Cold | Fills in 120 s; slows by up to 30%; a campfire empties it in 2 s; Snowglobe: no cold |
| 6 | Tides | High and low tide swap every 2 minutes (shared clock); veins are open at low tide |
| 7 | Minecarts, haunted lanterns | A ride takes 4 s; lanterns haunt for 1 minute in every 10 (every 5 with Ghostlight) |
| 8 | Luck mushrooms | +10% Gem Luck (B) for 60 s a stack, up to 5 (6 with Mushroom Cap); each regrows for you in 45 s. Keeping 3 stacks adds about 4.5% income in the cave |
| 9 | Wake meter | Server-wide: +0.15% per hit in the cave, -0.4% a second; full, the dragon roars (its Guardian is milestone 9). Dragon Scale halves your share. A full meter needs a busy cave |
| 10 | Gravity flips | Gravity-flip rooms at 35% gravity; Glitched x3 in the cave (Variants tab) |
| 11 | Meteor showers | Every 10 minutes (7 with Star Compass), 5 extra rocks fall in your layer and fade after 2 minutes |
| 12 | Heartbeat | A beat every 1.2 s; a hit within 0.18 s before or 0.25 s after it deals double damage and counts toward perfect beats in a row. 20 rocks a layer, drawn 1.8 times as big |

### Explorer's Journal

| Discovery | Per cave | Reward |
| --- | --- | --- |
| Zones | 15 (3 a layer) | 25 Prisms and a teleport shrine (Waystone with Fast Travel) |
| Hidden areas | 2 (layer 1 and layer 3) | A chest: 3 rolls at x1.25 Gem Luck; the first hidden area of Caves 4 to 11 also holds the cave's charm |
| Lost Miner's Notes | 5 (one a layer) | 10 Prisms; all 60: the Lore Keeper title and the Miner's Lantern |
| Golden Duck | 1 | A duck trophy; all 12: the Duck Hunter title and the Golden Duck companion |
| Easter egg | 1 | An achievement |
| Challenge | 1 | A title; 90 seconds to finish; the best time is kept |

25 discoveries a cave; fully discovering one gives +1% Gem Luck (G), permanently.

### Drone vaults

A drone stops rolling when its vault is full, so offline drone income is capped by the vault, not only by the offline hours. Hours away until full, offline at 50%:

| Drone | Vault | Full after | With 3 Bigger Drone Vault levels |
| --- | --- | --- | --- |
| Rusty | 100 | 0.6 h | 1.4 h |
| Drill | 300 | 1.3 h | 3.3 h |
| Crystal | 1,000 | 3.3 h | 8.3 h |
| Dragon | 3,000 | 8.3 h | 20.8 h |
| Void | 10,000 | 22.2 h | 55.6 h |

The economy model now caps offline drone rolls at the vault (`sim3.offline_parts`). Offline earnings stay 12% of income in run 5 and 27% to 33% late, as before; derived rebirth costs moved at most 2.4%, so the config prices and vault sizes stand.

## Test suite

The balance scripts include a test suite that runs before any number changes. It currently passes every check:

- 98 gems, no duplicates, and every tier a cave can roll has at least one gem from that cave.
- Tier probabilities always add up to 100%, never go negative, and the rarest tier never gets less likely as luck rises.
- A million simulated rolls per case match the exact formula within 5%.
- Every tier, including Common, stays possible at any luck.
- Size, quality, companion roll and wheel tables each add up to 100%.
- Every pickaxe and cave price is higher than the one before, and rebirth costs never drop.
- Every run is 1.5 to 7 hours long, every climb back is under 3.5 hours, and Rebirth 10, Cave 12 and Ascension 1 land inside their target windows.
- The luck cap applies, and the recommended pickaxe never shatters Common to Epic gems in its cave.
- Veins, glimmers and pockets add under 2% to a break, Mimics under 7%, each special node under 4% of its cave's income, mushrooms under 20%, heat and cold under 10%; Ping Master reaches 15 s and 120 studs; every drone vault fills in 0.5 to 24 hours away, later ones slower; offline earnings stay under 34% of income; 25 Journal discoveries a cave.
- Companion roll tables match the per-companion shares above, the worker and companion-luck caps match the income model, geodes add under 7% and expeditions under 8% of active income, drone fuel use is sane, and the first-mutation Gold Rolls are a real roll kind worth under 5% of the Gold Rolls from breaks.

## Tuning knobs

| Problem | First knob |
| --- | --- |
| Players stall at a cave | That cave's price, or the previous cave's value multiplier |
| Rare finds feel too common or too rare | That tier's "1 in X" in the cave table |
| Late-game luck feels pointless | The tier exponents e, the maximum chances or the 250 cap |
| Rebirth feels bad | Rebirth costs or the Head Start gap |
| Economy inflates | Wheel prizes, worker shares, quality and size odds |

The scripts belong in the repo under `tools/balance/` so every change is re-simulated and re-tested before it ships: the odds model, the economy journey, the rock-by-rock and whole-game player simulations, the first-run calibration, the completion simulation, the celebration-level table and the test suite.

## Other currencies

Coins drive progress; four more currencies each have one job, and every amount below comes from `tools/balance/currencies.py`, which runs on the same simulated journey as the coin model and is checked by `tests.py`. The HUD always shows coins, Prisms and Gem Dust. Guardian Shards show at the Forge and the Guardian altars, and Rebirth Tokens only on the rebirth screen.

| Currency | What it is for | Earned per day (3 h player) | Never |
| --- | --- | --- | --- |
| Prisms | Cosmetics, the Magnet charm, convenience | About 690 to 760, nearly the same for a 1 h player | Sold for Robux or spent on luck |
| Gem Dust | Enchanting and polishing | About 700 to 1,900 an hour of play, about 4,500 a day late | Bought; it only comes from gems and wheels |
| Guardian Shards | Relic pickaxes, trophies, summon totems, infusing mutations | About 5 a day at first, 13 a day from day 30 | Split by Guardian: every Guardian pays the same shards |
| Rebirth Tokens | The token shop (faster runs), shown only on the rebirth screen | 10 to 20 per rebirth | Kept through Ascension |

### Prisms

Prisms are earned only, so the Prism shop holds nothing that changes the odds. Most come from things a player does every day, which is why a 1-hour player earns about as many as a 3-hour player.

| Source | Amount |
| --- | --- |
| Daily quests | 25 each, 3 a day |
| Weekly quests | 150 each, 3 a week |
| Requests board | 100 when a request pays Prisms (about 1 in 3) |
| Daily Streak | 100 on day 6; the day-7 Streak Chest pays 300 |
| Lucky Wheels | Silver 50, Gold 150, Diamond 400, Celestial 1,000 (each a 10 to 12% slice) |
| Battle pass, free track | 3,000 a season |
| Achievements | 200 achievements paying 10, 25, 60 or 150 (6,750 in all, most in the first two weeks) |
| One-time finds | 50 per first mutation, 25 per zone, 10 per Lost Miner's Note |
| First find of each gem | Common 5, Uncommon 10, Rare 15, Epic 25, Legendary 40, Mythic 75, Exotic 150, Divine 300, Celestial 600 (6,290 for all 98 gems, about 5% of a player's first 180 days of Prisms) |
| Vault likes | 2 per like, up to 40 a day |

| Prism shop item | Price |
| --- | --- |
| Magnet charm | 1,500 (affordable on day 3) |
| Speed Potion / XP Potion | 150 / 200, 2 of each a day |
| Extra Daily Request | 250 |
| Streak Shield (beyond the free weekly one; hold 2) | 1,000 |
| Vault decorations | 300 to 3,000 |
| Cosmetics | 800 common, 2,500 rare, 6,000 epic, 15,000 legendary (weekly rotation) |
| Companion of the week (a fixed companion, not a roll) | 5,000 |

Wheels give about 38% of Prisms late in the game; the rest comes from quests, requests and the streak.

### Gem Dust

Dust comes from Fool's gems (3 each), shattered gems (per-gem amounts on Variants and Mutations), the Copper Wheel (150), the Silver Wheel (1,500), streak day 2 (500), and Commons, which the Grinder takes by default from Rebirth 2 on. Any gem can be ground at the Grinder or with an Auto-Grind filter; these numbers assume players sell everything else. Grinding Commons gives up under 3% of coin income from then on, so the coin model is unchanged. Exotic and rarer shatters are windfalls on top and are not counted.

| Enchant slot (pickaxe) | Roll or reroll | Level II / III / IV / V | Full plan (V with 2 rerolls) | Done at |
| --- | --- | --- | --- | --- |
| 1 (Iron) | 600 | 600 / 1,200 / 2,400 / 4,800 | 10,800 | About 11 h (day 4); first roll at minute 109 |
| 2 (Cobalt) | 4,000 | 4,000 / 8,000 / 16,000 / 32,000 | 72,000 | About 59 h (day 20) |
| 3 (Voidsteel) | 6,000 | 6,000 / 12,000 / 24,000 / 48,000 | 108,000 | About 126 h (day 42) |
| 4 (Awakened Starforged) | 10,000 | 10,000 / 20,000 / 40,000 / 80,000 | 180,000 | About 277 h, before Ascension 5 |

Locking one slot doubles a reroll. Enchants stay on their slots through rebirth and move to every new pickaxe for free. Awakening costs 50,000 Dust plus one of every Divine gem, which a typical player has about 55 hours after Ascension 1.

Polishing tries to raise a gem one quality step. Each attempt costs the tier's base times the step's multiplier, and a failure keeps the gem.

| Step | Success | Cost multiplier |
| --- | --- | --- |
| Cracked to Flawed | 90% | 1 |
| Flawed to Standard | 80% | 1 |
| Standard to Polished | 60% | 2 |
| Polished to Radiant | 40% | 3 |
| Radiant to Flawless | 20% | 5 |
| Flawless to Prismatic | 8% | 8 |
| Prismatic to Glitched | 2% | 15 |

Base per attempt: Common 1, Uncommon 2, Rare 5, Epic 15, Legendary 60, Mythic 200, Exotic 600, Divine 2,000, Celestial 8,000. Expected cost from Standard to Prismatic: Legendary about 8,150 (2 days of late Dust), Mythic about 27,000, Exotic about 81,500, Divine about 270,000. A polished or infused gem keeps the sale value of the quality it was found at, so the Bench feeds the Variant Book, the Vault and the Signature Gem, never coins.

### Rebirth Tokens

Each rebirth pays the tier number of the best gem found that run (Common 1 to Celestial 9) plus 1 per cave opened: about 10 at Rebirth 1, 13 at Rebirth 5, 16 at Rebirth 13 and 20 at Rebirth 25. Ascension resets tokens and the shop.

| Upgrade | Levels and costs | Effect |
| --- | --- | --- |
| Head Start | 10, 40 | Start 3 pickaxe tiers below your best, then 2 (from Ascension 1, 1 below without buying) |
| Early Automation | 15 | Auto-Swing and Auto-Collect from minute one |
| Bedroll | 10, 15, 20, 25 | +1 offline hour per level |
| Swift Climb | 8, 12, 16, 20, 24 | Pickaxes below your best cost 2% less per level |
| Bigger Drone Vault | 10, 15, 20 | +50% drone vault per level |
| Pity Memory | 15, 25 | Keep 25% / 50% of pity counters |
| Gem Memory | 30 | Keep one gem of your best tier |

The shop costs 330 tokens. A typical player buys Head Start 1 right after Rebirth 1 and Head Start 2 at Rebirth 5 (the coin model assumes both) and owns all 18 levels by Rebirth 23. A later Ascension has only 10 rebirths, enough for about 11 levels, so players choose. Swift Climb is not in the coin model; the check shows it brings Ascension 1 about 1.5% sooner.

### Guardian Shards

Every Guardian pays the same shards, so one currency covers relics, trophies, totems and infusing mutations.

| Source | Amount |
| --- | --- |
| Guardian fight | 1 to 5 by damage share (a failed fight still gives 1); about 2 fights a day for a 3 h player |
| Gold Wheel jackpot | 10, with a Mythic Roll |
| Diamond Wheel | 10 (12% slice) |
| Celestial Wheel | 30 (12% slice) |

| Spend | Shards |
| --- | --- |
| Relic pickaxe, crafted at its Guardian's altar after defeating it once | 40 |
| Guardian trophy for the plaza | 10 |
| Summon totem (calls any Guardian you have defeated; 1 a day) | 5 |
| Infuse a x2 to x3 mutation | 10 |
| Infuse a x5 to x10 mutation | 30 |
| Infuse a x25 to x50 mutation | 100 |

A typical player earns about 5 shards a day at first, 9 by day 14 and 13 from day 30. Buying each relic as soon as its Guardian is reachable, the first (Crab Claw) comes on day 8 and all ten Guardian relics by day 43; every trophy is done by day 52. After that, about 13 shards a day go to Infuse, roughly one small infusion a day or a x25 to x50 every 8 days.

### Variant Book rows

A row is one gem found in all 8 qualities, and polishing is how rare rows get finished. Each finished row pays Prisms once (Common 50, Uncommon 75, Rare 100, Epic 200, Legendary 400, Mythic 800, Exotic 1,500, Divine 3,000, Celestial 5,000) and gives the gem a gold frame in the book and the Vault.

| Rows finished | Reward |
| --- | --- |
| 25 | +1% Quality Luck |
| 100 | +1% Quality Luck, title Gem Polisher |
| 250 | +1% Quality Luck |
| 500 | +1% Quality Luck, title Master Cutter |
| 784 (all) | +1% Quality Luck, Glitched pickaxe skin, title Flawless |

Dust to take one gem from Standard to Glitched: Common about 900, Rare 4,400, Epic 13,000, Legendary 53,000, Mythic 177,000, Exotic 530,000. With Dust left after enchanting, a typical player finishes the first rows in week 1, about 25 rows (the first milestone) by day 12 and about 50 by day 60; the rare rows come from Exotic and Divine shatters and months of play. Rows pay Prisms and Quality Luck rather than coins because a 25% coin bonus per row added up to 14% more income in the simulation, enough to throw off the pacing.
