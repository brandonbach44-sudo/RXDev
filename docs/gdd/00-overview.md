# Gem Depths: Game Design Document

Working title · 2026-12-07 · Brandon

## Vision and pillars

Gem Depths is a mining game where every rock you break is a roll on a rarity table, and every system in the game exists to push your odds toward rarer gems. Players dig, get paid off in seconds, and always have a bigger find, a deeper cave or a higher rebirth in sight.

- **Every break can be a jackpot.** One roll per rock, with a reveal that gets louder as the gem gets rarer.
- **Always one more thing to chase.** The collection book, next pickaxe, next cave, next rebirth and the leaderboards all point forward at once.
- **Odds are the progression.** Gear, skills, rebirth and boosts raise luck, so power feels like better rolls and not just bigger numbers.
- **Fast early, long late.** The first rare gem lands inside 3 minutes; a full collection takes weeks.
- **Fair and honest.** Odds are visible in the game, paid items speed things up, and nothing locks a player out of content.
- **The hub is the stage.** Players spawn in a shared plaza where leaderboards, the shop and big finds are visible to everyone.

Design target: it must play as well on a phone (tap to mine) as on a PC.

Decided: gems use a shiny cartoon style, and everything else uses standard low-poly Roblox visuals. On mobile, players hold to keep mining. Full reference lists live in the other tabs: Gems, Variants and Mutations, Secret Gems, Caves, Guardians, Equipment, Skill Tree and Endgame.

Start with Mining Gameplay for how mining plays minute to minute: node tells, player choices and the path to automation.

### How the systems fit together

1. **Every** **break** **is a set of** **rolls:** its tier, which gem, its size, its quality and maybe a mutation, all rolled the moment the rock breaks. Rocks all look alike, so finds are pure luck.
2. **Where and when decide what is possible.** Each cave, depth layer and world event (such as a Blood Moon) turns certain mutations and secret gems on.
3. **Gear decides what you can keep.** A gem harder than your pickaxe shatters. Enchantments and relic pickaxes unlock mutations in more places.
4. **Perks shape your build.** Stat perks raise the odds; key perks unlock things that are otherwise impossible, like Glitched gems outside Void Rift.
5. **Guardians are giant shared nodes.** They pay out Guardian Shards for relic pickaxes, trophies and infusing mutations.
6. **Rebirth and Ascension multiply luck** and send you back through the caves faster each time.
7. **Nothing is junk.** Spare gems become Gem Dust, drone fuel, forge materials, companion food and mastery stars.

## Core loop

The loop is break a rock, see the roll, sell or keep the gem, and spend on a better chance next time. Each time scale has its own reward so there is never a dead stretch.

| Time scale | What the player does | Reward hook |
| --- | --- | --- |
| 10 to 30 seconds | Hold (or tap) on a rock node until it breaks, the server rolls, the gem pops out | Reveal animation and sound scale with rarity; XP and cash on every break |
| 5 minutes | Fill the backpack, walk to the sell point, buy an upgrade, go back down | A visible power jump: faster breaks, bigger bag, higher luck |
| One session (20 to 40 minutes) | Finish daily quests, unlock the next tool or cave, chase a rarity not yet in the collection book | A new book entry, a cave unlock, a quest chest |
| Days to weeks | Rebirth, climb leaderboards, fill the collection book, spend skill points, finish the battle pass | Permanent luck, titles, cosmetics, a name on the plaza boards |

One rock node is one roll, made when it breaks. Rocks all look alike, apart from rare sparkle rocks with better odds. A node has HP that scales with the cave; pickaxe power and swing speed decide how fast it breaks. This keeps rolls countable for pity and for odds displays.

## Mining and odds system

Every broken node runs four server-side steps. The player only ever sends "I hit this node"; the server owns every roll.

1. **Tier roll.** When a node breaks, pick its rarity tier from the cave's weight table with luck applied.
2. **Gem roll.** Pick one gem from that tier's list for the cave.
3. **Variant roll.** Pick a variant (Flawed to Glitched) that multiplies the sale value.
4. **Pity check.** If a bad-luck counter has run out, upgrade the result to the guaranteed tier.

### How luck works

Each tier has a base chance per break in each cave, written as "1 in X". Gem Luck makes those chances bigger, and rarer tiers benefit most. The game checks tiers from the rarest down, and the first one that succeeds is the gem's tier; if none do, it is Common or a Fool's gem.

```latex
p_{tier} = \min\left(1,\ \frac{1}{X_{tier}} \cdot L^{\,e_{tier}}\right), \qquad L = \min\big((1+G+S+B)\cdot R,\ 250\big)\cdot E \cdot C
```

The exponent e runs from 0.5 for Uncommon to 1.0 for Celestial. G is gear, S is perks, B is boosts, R is rebirth luck, E is events and C is the spot (depth layer, vein, pocket, sparkle rock or glimmer). Every odds table, luck source and time-to-find figure is on Numbers and Balance.

### Size, quality and mutations

Each gem also rolls a size (Tiny x0.5 to Colossal x25), a quality (Cracked x0.3 to Glitched x100) and sometimes a mutation (x2 to x50). Each roll has its own luck stat: Size Luck, Quality Luck and Mutation Chance, kept separate from Gem Luck so builds can specialise. Many mutations, the Glitched quality and every secret gem only become possible with a specific cave, weather, pickaxe, enchant, charm or perk. Full tables are on Variants and Mutations.

### Pity protection

Hidden counters track breaks since the last gem of each tier or better. When a counter hits its limit, the next roll is upgraded to that tier. Pity covers Rare through Mythic only; Exotic and above stay a true lottery.

| Tier | Guaranteed within |
| --- | --- |
| Rare | 20 breaks |
| Epic | 400 breaks |
| Legendary | 3,000 breaks |
| Mythic | 25,000 breaks |

A skill-tree node (Gem Whisperer) lets players see their counters.

### Fake gems

About 8% of breaks in Cave 2 and deeper give a Fool's gem. The reveal plays as if it were a real high-tier gem, then the gem cracks and turns out to be glass, pyrite or paste. Fakes sell for very little but fill their own collection set, and the Appraiser can recut three of them into one real gem. The full list is in the gem catalog.

## Gem catalog

The launch catalog has 98 gems across nine tiers, plus 13 fakes. Real gems fill the lower tiers; rarer tiers mix the world's rarest real stones with fantasy gems so there is always a surprise name. Odds are Cave 12's base odds at luck x1; early caves cut off the top tiers (see Caves). Sale values are Standard-variant placeholders to tune.

| Tier | Base odds | Sale value | Sample gems |
| --- | --- | --- | --- |
| Common | The rest | 5 | Quartz, Agate, Jasper, Obsidian, Hematite, Tiger's Eye, Fluorite |
| Uncommon | 1 in 4 | 25 | Amethyst, Citrine, Garnet, Peridot, Turquoise, Lapis Lazuli, Carnelian |
| Rare | 1 in 7 | 150 | Topaz, Aquamarine, Moonstone, Tourmaline, Opal, Iolite, Zircon |
| Epic | 1 in 20 | 900 | Sapphire, Ruby, Emerald, Alexandrite, Spinel, Tanzanite |
| Legendary | 1 in 200 | 6,000 | Diamond, Black Opal, Paraiba Tourmaline, Imperial Jade, Padparadscha, Demantoid |
| Mythic | 1 in 1,200 | 50,000 | Painite, Red Beryl, Musgravite, Benitoite, Taaffeite, Grandidierite |
| Exotic | 1 in 25,000 | 600,000 | Dragon's Eye, Starfall Shard, Emberheart, Frostmoon Pearl, Stormglass, Voidglass |
| Divine | 1 in 500,000 | 10,000,000 | Sunstone Crown, Aurora Prism, Phoenix Tear, Leviathan Pearl, Titan's Core |
| Celestial | 1 in 10,000,000 | 500,000,000 | Heartstone of the Deep, Genesis Crystal, The Last Star |

### Fool's gems (fakes)

Twelve fakes drop from Cave 2 on. They sell for a flat 10 cash, but they are their own collection set with a trophy and a permanent reward for finishing it.

| Fool's gem | Reveal disguise |
| --- | --- |
| Glass Ruby | Looks like an Epic |
| Pyrite (Fool's Gold) | Looks like a Rare |
| Cubic Zirconia | Looks like a Legendary diamond |
| Dyed Quartz | Looks like an Uncommon |
| Painted Pebble | Looks like a Common |
| Paste Diamond | Looks like a Legendary |
| Sugar Crystal | Looks like a Rare |
| Resin Amber | Looks like an Epic |
| Bottle-Glass Emerald | Looks like an Epic |
| Mica Flake | Looks like an Uncommon |
| Rock Candy | Looks like a Mythic (cruelest of them) |
| Rusty Bolt | Looks like a Divine, then clanks |

A thirteenth fake, the Perfect Forgery (1 in 1,000,000), looks real even after inspection and is worth 1,000,000. It is the joke that pays out.

### Collection book

- Every gem has a page. First find gives a one-time reward; the page also tracks how many were found and the best variant.
- Finishing a cave's set gives a permanent sale-value bonus (about 2% per cave).
- Finishing a full tier gives a small permanent luck bonus (0.5% to 2%) and a title.
- The endgame set is the Variant Book: every gem in every variant, ending in Glitched. Each gem finished in all 8 qualities pays Prisms, and row milestones add Quality Luck (Numbers and Balance).

## Tools, gear and upgrades

The pickaxe is the main progression item. Ten pickaxe tiers each raise power (damage per hit), swing speed and luck, and each has 10 upgrade levels (+10% power per level) so progress is smooth between tiers. All numbers are starting placeholders.

| Pickaxe | Cost (cash) | Power | Luck (G) | Sockets |
| --- | --- | --- | --- | --- |
| Wooden | Free | 1 | +0 | 0 |
| Stone | 2,000 | 3 | +0.05 | 0 |
| Copper | 32K | 8 | +0.10 | 1 |
| Iron | 240K | 20 | +0.20 | 1 |
| Steel | 1.3M | 50 | +0.35 | 2 |
| Cobalt | 130M | 125 | +0.60 | 2 |
| Mythril | 6.3B | 300 | +1.0 | 3 |
| Dragonbone | 86B | 750 | +1.75 | 3 |
| Voidsteel | 900B | 2,000 | +3.0 | 4 |
| Starforged | 4.3T | 5,000 | +5.0 | 4 |

From Steel onward, a pickaxe also needs gems to forge (for example 25 Garnet and 10 Topaz), so players have to collect a spread of gems and not only sell them.

### Gem sockets

Sockets give gems a second purpose beyond selling. A socketed gem is locked in until swapped out, and a higher-tier gem gives a bigger bonus.

| Gem family | Socket bonus |
| --- | --- |
| Ruby | Higher sale value |
| Sapphire | Faster swing speed |
| Emerald | More luck |
| Diamond | Chance to roll twice on one break |
| Amethyst | More XP per break |
| Topaz | Larger backpack |

### Gear slots

| Slot | Stat | Notes |
| --- | --- | --- |
| Helmet (lamp) | Light radius, small luck | Deep caves are dark; the lamp is also a status item |
| Backpack | Capacity, from 20 to 50,000 gems | Full bag means a trip to the sell point |
| Gloves | Swing speed | Cheap, stackable early upgrade |
| Boots | Walk speed | Also speeds up the trip back to sell |
| Charm (1 slot) | One special passive | Lucky Coin (luck), Magnet (auto-collect), Vault (sell value) |

Cosmetics (pickaxe skins, trails, hats) come from the shop and battle pass and never change stats.

## Caves and world progression

Twelve caves, each with its own look, loot table and one mechanic that changes how you mine. Players buy each cave with cash; a better pickaxe is recommended, since a weak one breaks rocks slowly and shatters the cave's harder gems. Nobody has to clear a cave to move on, and opened caves stay open forever. Each new tier of gem first appears in a specific cave, so going deeper is the same thing as chasing rarer gems.

| # | Cave | Needs | Top tier | Mechanic |
| --- | --- | --- | --- | --- |
| 1 | Sunlit Quarry | Wooden | Rare | Tutorial, no hazards |
| 2 | Mossy Tunnels | Stone | Rare | Fool's gems and the Appraiser appear |
| 3 | Crystal Caverns | Copper | Epic | Geode nodes give 3 rolls in one break |
| 4 | Magma Veins | Iron | Legendary | Heat meter slows you; cool pools reset it |
| 5 | Frostbite Depths | Steel | Legendary | Cold slows swings; campfires warm you |
| 6 | Sunken Grotto | Steel | Legendary | Tides open and close ore veins on a timer |
| 7 | Abandoned Mineshaft | Cobalt | Mythic | Minecart rides, treasure chests, haunted lantern events |
| 8 | Fungal Hollow | Cobalt | Mythic | Luck mushrooms stack a temporary luck boost |
| 9 | Dragon's Hoard | Mythril | Exotic | Guardian boss event with shared loot |
| 10 | Void Rift | Dragonbone | Exotic | Glitched variants three times as likely; gravity-flip rooms |
| 11 | Skyfall Crater | Voidsteel | Divine | Meteor showers drop free gem nodes |
| 12 | Heartstone Core | Starforged and Rebirth 10 | Celestial | Endgame cave, tiny node count, huge rolls |

Example weight table for Cave 1 (luck x1): Common 70%, Uncommon 24%, Rare 6%. With pity at 20 breaks, a new player always lands a Rare inside 3 minutes.

### Depth layers

Every cave has five depth layers. Going deeper adds +10% luck per layer and doubles node HP, and each layer is bought with cash. This gives each cave replay value when a player outgrows it.

### Cave events

- **Gem Rush:** server-wide x2 luck for 3 minutes, announced to everyone.
- **Geode Surge:** a cave fills with geode nodes for 5 minutes.
- **Traveling Merchant:** appears in a random cave and sells potions and charms for a short window.
- **Cave bosses****:** each cave has a Guardian that wakes roughly once an hour when the cave's shared tremor meter fills; everyone can hit it, and loot is ranked by damage dealt.
- **Cave-in:** a path closes temporarily, forcing a detour to a different vein cluster.

## Auto-mining and automation

Automation arrives in stages, and each stage removes a chore without removing the decisions. Players start by choosing nodes and mining by hand. Auto-Swing (about 30 minutes in) keeps swinging at the node you stand by. The Auto-Miner (Cave 3, about 1.5 hours in) walks to nodes and mines them using a targeting mode you choose. Drones roll the cave's table on their own, even offline. Auto-Crack and Auto-Sell handle geodes and selling with filters you set.

| Stage | Unlock | What the player still decides |
| --- | --- | --- |
| Hand mining | Start | Every node |
| Auto-Swing | 25K cash | Which node and where to stand |
| Auto-Miner | Cave 3 and 250K cash | Targeting mode, area, when to take over |
| Drones | Cave 3 and up | Which caves, fuel, when to collect |
| Auto-Crack and Auto-Sell | Perks and passes | Filters for what to keep |

Full details, including targeting modes, are on Mining Gameplay.

### Drones

- Each cave has a few drone plots. A drone rolls on that cave's table but is capped one tier below the cave's top tier.
- Drones burn fuel made from Common gems, which gives low-tier gems a long-term use.
- The vault holds a limited number of gems, so players must come back and collect.

### Offline earnings

Every player earns offline: 5% of their recent active income per hour away, for up to 2 hours, plus drone rolls at 50% efficiency. The Night Shift perk raises the rate to 15%, Long Nap and the Bedroll token upgrade raise the cap to about 11 hours, and the Auto Mine Pro pass adds +2.5% and a 12-hour cap (Mining Gameplay tab). A welcome-back screen shows what the drones found.

### Keeping active play better

- Hand mining gets Focus (+10% Quality and Size Luck for 5 seconds after a manual hit), plus glimmers, hidden pockets and Guardian plates, which the Auto-Miner skips.
- The Auto-Miner swings at 70% speed (100% with Auto Mine Pro).
- The platform's idle kick still applies to a character that stands still, so true away-from-keyboard income comes from drones and offline earnings.

## Skill tree

Players earn 1 perk point per level (cap 200), plus up to 60 from gem mastery and up to 100 from Ascension, for 360 in total. The tree has 5 branches: Prospector (Gem Luck), Gemcutter (quality, size and mutations), Miner (speed and power), Merchant (money) and Explorer (utility and drones). Its 68 perks cost 498 points, so a full tree is impossible and every build is a choice.

Key perks unlock things that cannot happen without them, such as Glitched gems outside Void Rift, the Cursed mutation, keeping gems one hardness above your pickaxe, or seeing your live odds. Gem Luck from the tree is capped at +1.5. Every perk, cost and sample build is on Skill Tree.

## Rebirth and prestige

Rebirth is the long-term engine: a player trades their current run for a permanent luck multiplier and Rebirth Tokens, then re-buys pickaxes from a Head Start tier while every opened cave stays open. Three layers keep the chase going for months.

| Layer | Requirement | Resets | Keeps | Permanent reward |
| --- | --- | --- | --- | --- |
| Rebirth | Cave 5 owned and a cash cost that rises with each rebirth (28M for the first; full table on the Numbers and Balance tab) | Cash, pickaxe (back to the Head Start tier), gear and upgrades | Opened caves and depth layers, drones, collection book, skill tree, cosmetics, battle pass, tokens, titles | Rebirth Tokens and a luck multiplier |
| Ascension | Rebirth 25 for Ascension 1; Rebirth 10 for each later one | Rebirth count, tokens and everything Rebirth resets | Everything Rebirth keeps | +75% rebirth luck per Ascension, +4 skill points, an aura cosmetic |
| Transcendence (post-launch) | Ascension 10 | Ascension count | Titles and cosmetics | Unlocks the Mirror Realm, a hard-mode set of caves with x50 gem values |

### Rebirth luck

With n rebirths since the last Ascension and A Ascensions, the rebirth multiplier R in the luck formula is:

```latex
R = \left(1 + 0.25 \cdot n^{0.85}\right) \cdot (1 + 0.75\,A)
```

| Rebirths (n) | R with no Ascension | R at Ascension 5 | R at Ascension 10 |
| --- | --- | --- | --- |
| 1 | x1.25 | x5.9 | x10.6 |
| 5 | x1.98 | x9.4 | x16.8 |
| 10 | x2.77 | x13.2 | x23.5 |
| 25 | x4.85 | Not reached | Not reached |

Ascension 1 needs Rebirth 25; every later Ascension needs Rebirth 10, so later Ascensions come about every 40 to 50 hours. The exponent below 1 makes each rebirth worth a little less than the last, and each Ascension adds a flat +75%, so every Ascension stays worthwhile up to the luck cap.

### Rebirth Tokens and shop

Tokens earned equal the tier number of the best gem found this run (Common 1 through Celestial 9) plus 1 per cave opened (about 10 at Rebirth 1, 20 at Rebirth 25). Tokens buy leveled upgrades that make the next run faster:

- Head Start (begin with a better pickaxe)
- Swift Climb (pickaxes cost less to re-buy after a rebirth)
- Early Automation (Auto-Collect and Auto-Swing from minute one)
- Bedroll (+1 offline hour per level) and Bigger Drone Vault
- Gem Memory (keep one gem of your best tier through the reset)
- Pity Memory (keep part of your pity counters)

The Rebirth screen shows the exact luck gain before the player confirms, because the choice to reset should feel good and informed.

## Hub zone: Gem Plaza

Every player spawns in Gem Plaza, a lit-up surface town built around the mine entrance. It is kept simple: five counters and a few landmarks, each counter with one clear job. The full plan is on the Gem Plaza tab. Each counter has a silent shopkeeper, a cave creature behind the counter with idle animations that waves when you walk up but has no dialogue.

| Counter | Shopkeeper | What you do there |
| --- | --- | --- |
| Shop | A mole in a hard hat | Gamepasses, boosts, cash packs, the battle pass |
| Forge | A stone golem blacksmith | Pickaxes, gear, enchanting, sockets and charms |
| Appraiser | A crystal crab with a monocle | Sell gems, recut fakes, the Gemcutter's Bench and the Grinder; small sell carts also stand at every cave entrance |
| Hatchery | A sleepy cave bat | Companion rolls, levelling, fusing, the index and expeditions |
| Board wall | None | Quests, the Requests board, codes, the event board and countdowns |

**Landmarks:** the mine entrance (the way down into the caves), leaderboards including the Vault leaderboard, the Hall of Fame museum, the row of Vault doors, the rebirth altar and skill statue, the Wheel Pavilion with five Lucky Wheels, and the Colossus crater.

**The Requests board** lists 3 daily requests, such as "Bring 5 Radiant Rubies" or "Bring a Frozen gem from Cave 5". Handing the gems in pays big cash, Prisms or companion rolls, and gives a reason to keep certain gems instead of selling everything.

### Social features

- **Rare find announcements:** Exotic and better finds are shown to the whole server; Divine and Celestial finds are announced globally, with the odds ("1 in 10,000").
- **One shared world:** every server has the same linear mine, and players see each other everywhere, whatever caves they have opened. Gates are per player: a friend at Cave 8 walks through gates that stay sealed for you, with the price shown. The server checks positions, so nobody can slip past a gate they have not bought.
- **Invite and join:** an Invite Friends button uses Roblox's built-in invite. Joining a friend puts you in their server at Gem Plaza.
- **Friends in your server:** +3% luck for each Roblox friend playing in your server, in any cave, up to 3 friends (+9%). A friend counts only if they broke a rock in the last 2 minutes, so idle alt accounts give nothing. The Good Company perk (Explorer tier 1) raises it to +6% per friend (+18%).
- **Mining parties:** up to 4 friends in a party get +5% luck per member, added to the boost portion of luck.
- **Private servers:** supported for friend groups and creators.
- **Trading:** not at launch. It brings scam and moderation risk, so revisit after launch once the economy is understood.

## Economy and currencies

Cash is the main loop currency. Gems have a second life as inventory, which keeps rare finds meaningful even after cash stops mattering.

| Currency | Earned from | Spent on |
| --- | --- | --- |
| Cash | Selling gems | Pickaxes, upgrades, cave fees, respecs, rebirth cost |
| Gems (inventory) | Mining, drones | Collection book, forging, sockets, drone fuel, recutting fakes |
| Prisms | Quests, requests, the streak, wheels, achievements, battle pass | Cosmetics, the Magnet charm, speed and XP potions, a companion of the week, streak shields |
| Gem Dust | The Grinder, shattered gems, wheels | Enchanting, polishing, Awakening |
| Guardian Shards | Guardian fights, higher wheels | Relic pickaxes, trophies, summon totems, infusing mutations |
| Rebirth Tokens | Rebirth | Rebirth shop (shown only on the rebirth screen) |
| Robux | Real money | Shop items and passes only |

Sale price is deterministic so the economy is easy to tune:

```latex
\text{price} = \text{baseValue} \cdot \text{variantMult} \cdot (1 + \text{sellBonuses}) \cdot \text{eventMult}
```

### Pacing targets

These are targets for a new player who plays actively, to be tuned with playtest data.

| Milestone | Simulated time | Day at 3 hours a day |
| --- | --- | --- |
| First Rare gem | About 1 minute | 1 |
| Cave 2 | 12 minutes | 1 |
| Cave 5 | 2.75 hours | 1 |
| First rebirth | About 5 hours | 2 |
| Rebirth 10 | About 25 hours | 8 |
| Cave 12 | About 84 hours | 28 |
| First Ascension | About 100 hours | 34 |
| Ascension 10 | About 490 hours | About 164 |

### Keeping the economy healthy

- Sinks grow as fast as income: each pickaxe costs 5 to 100 times the last, and rebirth costs climb by about 1.2x to 1.4x per rebirth with a big jump whenever a new cave opens (full tables on Numbers and Balance).
- Gems have non-cash uses (forge, sockets, fuel, book) so players keep some.
- Timed cosmetics and the battle pass absorb Prisms.
- Every cash-giving product scales with the player's income (for example 30 minutes of current income) so it never trivializes progress.

## Monetization and item shop

Paid items sell speed, convenience and cosmetics. Nothing gates content, and every paid item has a deterministic outcome. The shop has three sections: Gamepasses, Boosts and Cash, with a Best Value tag on the mid-tier packs and a countdown on limited offers. Prices below are Robux placeholders to tune after playtests.

| Product | Type | What it does | Price |
| --- | --- | --- | --- |
| 2x Cash | Gamepass | Doubles sale income | R$ 399 |
| Auto Mine Pro | Gamepass | Full-speed Auto-Miner, Auto-Crack for geodes, 100% Auto-Sell, a 12-hour offline cap and +2.5% offline rate | R$ 599 |
| Lucky Pass | Gamepass | +0.25 permanent luck in the boost portion | R$ 499 |
| VIP | Gamepass | Chat tag, +10% sale value, plaza perks, exclusive trail | R$ 299 |
| Extra Drone Slots | Gamepass | +2 drone slots per cave | R$ 249 |
| Backpack Plus | Gamepass | +50% backpack capacity | R$ 149 |
| Cash packs (small, medium, large) | Repeatable | 15 minutes, 1 hour or 6 hours of the player's current income | R$ 25 / 99 / 249 |
| Luck potion | Repeatable | +1.0 luck for 15 minutes | R$ 49 |
| Mega luck potion | Repeatable | +1.0 luck for 1 hour | R$ 149 |
| Starter pack | One-time | Copper pickaxe, 2 luck potions, 1 hour of 2x cash, an exclusive pickaxe skin | R$ 99 |
| Timer offer | Limited time | Weekly rotating pickaxe skin or bundle with a countdown and a struck-through price | R$ 149 to 799 |

### Offer timing

- The starter pack appears after 20 minutes of play and stays for 48 hours of play time.
- One timer offer is live at a time and rotates weekly. It is placed on the shop booth and on the main HUD.
- Cash packs and potions are always available and scale with the player so they stay useful at every stage.

### Guardrails

- No paid random items at launch. Free spins (daily wheel) and in-game rolls are random; anything bought with Robux has a fixed result.
- Roblox requires odds disclosure for paid random items, so any future paid-random product must show its odds. This policy should be re-checked before launch.
- Luck from passes and potions sits in the boost portion of the luck formula and counts against the overall luck cap.
- Cosmetics never change stats.

## Battle pass

Each season runs 8 weeks with 60 tiers on a free track and a premium track (R$ 499 placeholder). Season 1 is themed Crystal Awakening. Each tier needs 1,000 pass XP, so the full pass is 60,000 XP.

- Daily quests give 150 XP each (3 a day), weekly quests give 1,000 XP each (3 a week), and play gives about 10 XP per minute.
- A player who plays about 30 minutes a day earns roughly 1,180 XP a day and finishes in about 51 days, inside the 56-day season.
- Buying the premium pass later unlocks every premium reward for tiers already reached.
- Tier skips are sold as repeatable purchases (R$ 25 each, placeholder). The last 2 weeks give +25% pass XP as a catch-up.

| Tiers | Free track | Premium track |
| --- | --- | --- |
| 1 to 10 | Cash, Prisms, a luck potion | First pickaxe skin, a mining trail |
| 11 to 20 | A basic companion, Prisms | A season companion, a hat |
| 21 to 30 | A mega luck potion | Second pickaxe skin, plaza emote |
| 31 to 40 | 1 hour of 2x cash | Companion variant, showcase pedestal skin |
| 41 to 50 | Cash, Prisms | Backpack skin, a title |
| 51 to 59 | Prism bundle | Rare cosmetics |
| 60 | Season badge | Legendary season pickaxe skin, Season Gem trophy, an aura |

The Season Gem is a trophy for the showcase and has no stats, so the pass never adds power to the Variant Book or the odds. All pass rewards are cosmetics, boosts or companions with small bonuses.

## Live-ops and retention

The game gives players a reason to return daily, weekly and seasonally, and gives the team a steady stream of content to ship.

| Feature | Cadence | Details |
| --- | --- | --- |
| Daily login streak | Daily | Days in a row give Hot Streak luck (up to +20%), a 7-day reward calendar ending in a Streak Chest, better wheel jackpots and streak-only rewards; a weekly shield covers a missed day, and otherwise the streak halves instead of resetting (Lucky Wheels tab) |
| Daily quests | Daily | 3 quests such as break 200 nodes, find 5 Uncommon or better, sell 50,000 cash; one free reroll |
| Weekly quests | Weekly | 3 larger goals such as find a Rare in Cave 4 or deal damage to a cave boss |
| Daily wheel | Daily | Five Lucky Wheels unlocked by days played, spinning from every 15 minutes (Copper) to once a day (Celestial); see the Lucky Wheels tab |
| Achievements | Ongoing | 200+ achievements across mining, collection, wealth and exploration, each with Prisms and some with titles |
| Codes | Launch and milestones | Single-use per player codes for launch, update days and community milestones |
| Server events | A new x2 event every 15 minutes | Rotating Meteor Shower, Miner's Frenzy, Crystal Bloom and Blood Moon, each with a Spotlight gem; surprise Gem Rush; Guardians when tremor meters fill |
| Community goal | Per server and per season | Players mine a shared number of gems to unlock a server-wide luck boost or a global reward |
| Limited cave | Monthly | A seasonal cave (for example a Halloween catacomb) with exclusive cosmetic gem skins |
| Content update | Every 2 to 3 weeks | A new cave, new gems, a new pickaxe tier or a new system |
| Battle pass season | Every 8 weeks | New theme, rewards and a new limited cave tie-in |

In the first month after launch, ship a balance patch every week based on where players stall or quit, using funnel data from the pacing milestones.

## Technical architecture

The game is server-authoritative Luau, stored as files in the RXDev repo and synced into Studio with Rojo. Every design number lives in data modules, and Claude Code builds and tests in Studio through the MCP server. The full technical plan (repo layout, data modules, services, save data, network calls, formulas and tests) is on Build Plan.

## Build roadmap

The game is built in 13 milestones, from project setup to soft launch, each ending playable with a "done when" checklist. Milestones 0 to 3 make the first fun version (mining, selling and Caves 1 to 3). The full list is on Build Plan.

### Open questions

- Art production: who makes the shiny cartoon gem models, icons and UI art. Everything starts with placeholder visuals.
- Final name: Gem Depths stays the working title until launch.
- Hold-to-mine feel on mobile: how fast swings ramp up and how far auto-targeting reaches.
- Target age range, which affects chat, shop design and policy checks.
- Robux prices and gem values are placeholders to tune after playtests.
- Roblox policy check before launch: odds disclosure for paid random items and any rules on timed offers.
