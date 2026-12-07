# Variants and mutations

Every gem is built from four separate rolls: which gem, how big, what quality and whether it mutated. So two Rubies can be worth anything from 9 cash to millions. A full name reads like **Huge Radiant Frozen Sapphire**, and the four parts multiply together.

## In plain words

Think of every gem like a trading card. Two people can pull the same card, but one is bigger, one is in better condition, and one has a rare holographic shine. Gems work the same way:

| Part | Trading-card version | Gem version | Always has one? |
| --- | --- | --- | --- |
| Gem | Which card it is | Ruby, Diamond, Painite and so on | Yes |
| Size | A small or jumbo card | Tiny to Colossal | Yes |
| Quality | The card's condition | Cracked to Glitched | Yes |
| Mutation | A rare special finish, like a holo | Frozen, Molten, Starlit and others | No; most gems have none |

Each part multiplies the gem's value. A plain Ruby is a normal find; a Huge Radiant Molten Ruby is the same gem with three lucky extras, and it is worth about 37 times more.

| Example from Magma Veins | Size | Quality | Mutation | Value |
| --- | --- | --- | --- | --- |
| Small Cracked Ruby | x0.8 | x0.3 | None | 6,480 |
| Ruby | x1 | x1 | None | 27,000 |
| Huge Radiant Ruby | x3 | x5 | None | 405,000 |
| Huge Radiant Molten Ruby | x3 | x5 | x2.5 | 1,012,500 |

All four parts are decided the instant the rock breaks; the player just sees the finished gem pop out.

```latex
\text{value} = \text{base} \times \text{size} \times \text{quality} \times \text{mutation} \times (1 + \text{sell bonuses})
```

## What happens on every break

1. **Tier roll.** Common to Celestial, using Gem Luck and pity. Rocks all look alike, so this is pure luck.
2. **Gem roll.** Which gem of that tier, from the cave's pool.
3. **Size roll.** Tiny to Colossal, using Size Luck.
4. **Quality roll.** Cracked to Glitched, using Quality Luck.
5. **Mutation roll.** Usually none; sometimes one mutation, using Mutation Chance. Only mutations whose condition is met can roll.
6. **Secret check.** If a secret gem's condition is met, it can replace the result (Secret Gems tab).
7. **Hardness check.** If the gem is harder than your pickaxe, it shatters into Gem Dust (Gems tab).

All of this is decided instantly when the rock breaks; there is no roll animation. Most gems simply pop out. Epic and better finds get a short reveal (tier colour, then size, quality shine and mutation effect), so big finds feel big without slowing normal mining.

## The four luck stats

Luck is split into four stats so that different builds chase different things. Each one raises the chance of the better outcomes in its own roll, and rarer outcomes react more strongly.

| Stat | Changes | Main sources |
| --- | --- | --- |
| Gem Luck | Which tier you roll | Pickaxe, helmet, Prospector branch, rebirth, potions, Lucky Pass |
| Quality Luck | Polished and better | Gemcutter branch, Lustre enchant, Prism Pick, Variant Polish potion, Crystal Bloom event |
| Size Luck | Large and bigger | Gemcutter branch, Heft enchant, depth layer 5, heavy pickaxes from Dragonbone up |
| Mutation Chance | How often a mutation rolls | Gemcutter branch, Catalyst enchant, Blood Moon nodes, companions |

The HUD shows all four on one panel, and the Odds Lens perk shows the exact live odds for every outcome.

## Size

| Size | Chance | Value | Notes |
| --- | --- | --- | --- |
| Tiny | 15% | x0.5 |  |
| Small | 25% | x0.8 |  |
| Normal | 45% | x1 |  |
| Large | 10% | x1.5 |  |
| Huge | 4% | x3 | Bigger model in the backpack and showcase |
| Giant | 0.9% | x8 | Takes 5 backpack slots; carried overhead |
| Colossal | 0.1% | x25 | Takes 20 slots; server announcement; its own leaderboard |

## Quality

| Quality | Chance | Value | Possible where |
| --- | --- | --- | --- |
| Cracked | 10% | x0.3 | Anywhere |
| Flawed | 15% | x0.6 | Anywhere |
| Standard | 55.48% | x1 | Anywhere |
| Polished | 13% | x2 | Anywhere |
| Radiant | 4.5% | x5 | Anywhere |
| Flawless | 1.5% | x10 | Anywhere |
| Prismatic | 0.5% | x25 | Anywhere |
| Glitched | 0.02% | x100 | Void Rift only, unless you have the Glitch Theory perk, Void Splinter relic or Glitch Chip charm |

In Void Rift, Glitched is three times as likely. Glitched gems flicker, show corrupted text in their name and leave pixel trails.

## Mutations

A mutation is a rare special finish on a gem, like a holographic trading card. Most gems have no mutation. About 1 rock in 100 gives a mutated gem, and players can raise that chance.

### How mutations work, step by step

1. **Where you are decides what is possible.** Each mutation has a condition: a certain cave, a world event, a piece of gear or a perk. Only mutations whose condition you meet right now can appear. For example, Frozen can only appear in Frostbite Depths, unless your pickaxe has the Frostbite enchant.
2. **The HUD tells you.** A small mutation panel lists every mutation possible where you are right now, so nobody has to memorise the rules. It updates when you change cave, an event starts or you equip new gear.
3. **Each break has a chance to mutate.** The base chance is 1%, raised by Mutation Chance from perks, enchants, companions and Blood Moon nodes.
4. **If it mutates, the game picks which one.** It chooses from the mutations possible right now. Common mutations are picked more often than rare ones.
5. **One mutation per gem,** or two with the Gemcutter capstone, Double Mutation.

### How likely each mutation is

When a gem mutates, each possible mutation has a weight. Rarer mutations have smaller weights, so they show up less often even when they are possible.

| Mutation rarity | Weight | Mutations |
| --- | --- | --- |
| Common | 40 | Gilded, Frozen, Molten, Tidal |
| Uncommon | 20 | Bloomed, Starlit, Sporebloom, Haunted |
| Rare | 8 | Fossil, Draconic, Voidtouched, Twin, Cursed |
| Very rare | 2 | Rainbow, Ascended |
| Legendary | 1 | Heartbound |

Example: in Magma Veins with no special gear, only Gilded (always possible) and Molten (the cave's own) can appear. Each mutated gem has an even chance of being either. Equip the Voidcall enchant and Voidtouched joins them, but it is rarer than the other two.

### Raising your mutation chance

| Source | Mutation Chance |
| --- | --- |
| Base | 1% of breaks |
| Mutation Sense perk (Gemcutter) | Up to +40% |
| Catalyst enchant | Up to +25% |
| Companions | Up to about +15% |
| Blood Moon nodes | x2 |

A dedicated mutation hunter mining Blood Moon nodes reaches roughly 1 mutation every 30 breaks instead of 1 in 100.

### Every mutation

Each mutation multiplies value, looks and sounds different, and gives a bonus when the gem is socketed into a pickaxe, so mutated gems are useful as well as valuable.

| Mutation | Value | Possible when | Look and sound | Socket bonus |
| --- | --- | --- | --- | --- |
| Gilded | x3 | Always; three times as likely in Dragon's Hoard | Gold flecks, a coin chime | +5% sale value |
| Frozen | x2 | In Frostbite Depths, or with the Frostbite enchant | Ice shell, a crackle | +10% swing speed in cold caves |
| Molten | x2.5 | In Magma Veins or Heartstone Core, or with the Ember enchant | Glowing lava cracks, a sizzle | +10% damage in hot caves |
| Tidal | x2 | In Sunken Grotto at high tide, or with the Tidecaller enchant | Water swirling inside, a splash | +15% swim speed |
| Bloomed | x3 | From bloom nodes during a Crystal Bloom | Crystal petals, a soft chime | +5% Quality Luck |
| Starlit | x4 | From meteor nodes during a Meteor Shower; always possible in Skyfall Crater | Twinkling stars, a twinkle | Glimmers 10% more common |
| Sporebloom | x2.5 | In Fungal Hollow with 3 or more luck mushroom stacks | Glowing spores, a puff | Luck mushrooms last 20% longer |
| Haunted | x3 | In the Mineshaft during a haunted lantern event, or with the Ghostlight charm | Ghost wisps, a whisper | Ping range +20 studs |
| Fossil | x4 | On depth layer 5, or layer 3 and deeper with the Archaeologist perk | A fossil imprint, a stone tap | +10% XP |
| Draconic | x5 | In Dragon's Hoard while the wake meter is above 75% | A scale pattern, a low growl | +10% cash from breaks |
| Voidtouched | x5 | In Void Rift, or with the Voidcall enchant | Purple static, a hum | Glitched quality 10% more likely |
| Twin | x2.2 | Only with the Double Strike capstone | Two crystals joined | +1% chance to roll twice |
| Cursed | x0.5 sale | From blood nodes during a Blood Moon, with the Dark Arts perk | Dark red, whispers | Triples the gem's normal socket bonus |
| Rainbow | x10 | Only on Prismatic gems mined with the Prism Pick | Cycling colours, a rising arpeggio | +5% to all your socket bonuses |
| Ascended | x20 | Only for players at Ascension 1 or higher | A white-gold halo, a choir note | +2% Gem Luck |
| Heartbound | x50 | In Heartstone Core after 10 perfect heartbeat hits in a row | A pulsing heart glow, a heartbeat | +5% Gem Luck |

### The Mutation Book

Mutations have their own page in the collection book, so players have a reason to chase every one.

- **First find of each mutation:** Prisms and a companion roll.
- **Spread goals:** find a mutation on 10, 50 and then every gem it can appear on, for titles such as "Frostbitten" or "Child of the Void".
- **Outfits:** finding a gem with a mutation unlocks the recoloured version of that gem's outfit (Vault and Style tab).
- **All 16 mutations:** the "Mutant Collector" title and a Vault display case that shows one of each.

## World events

There is no weather system to learn. Instead, one world event is always running, and a new one starts every 15 minutes in a fixed loop of four. Each event is one simple, clearly labelled **x2 bonus**, shown on a banner with a countdown, so players always know what is boosted right now and what comes next. Every event is good; they just reward different things.

| Event | The x2 bonus | Special nodes | Only possible during it |
| --- | --- | --- | --- |
| Meteor Shower | x2 chance to roll Rare or better | Meteor nodes crash down from the ceiling | Starlit mutation, Skystone Agate secret |
| Miner's Frenzy | x2 mining speed and x2 XP | None; every node breaks faster | Nothing extra: pure speed for grinding, Guardian plates and levelling |
| Crystal Bloom | x2 Quality Luck and x2 Size Luck | Crystal flower nodes sprout from the floor | Bloomed mutation, Midnight Opal and Aurora Shard secrets |
| Blood Moon | x2 Mutation Chance | Red blood nodes | Cursed mutation (with the Dark Arts perk), Bloodmoon Garnet secret |

The loop runs Meteor Shower, Miner's Frenzy, Crystal Bloom, Blood Moon, then repeats every hour. Players can plan around it: save geodes for a Meteor Shower, push for levels during Miner's Frenzy, or chase a Colossal Prismatic during Crystal Bloom.

### Spotlight gem

Each event also picks one **Spotlight gem** per cave, shown on the banner. That gem is twice as likely within its tier for those 15 minutes. It helps players fill gaps in the collection book, and every quarter hour gives a fresh small goal.

### Gem Rush

On top of the loop, Gem Rush is a rare surprise: about once an hour, for 3 minutes, Gem Luck doubles again on top of whatever event is running. It is the moment the whole server rushes to mine.

The event board in Gem Plaza shows the current event, its Spotlight gems and a countdown to the next one. Cave mechanics such as the Grotto's tides and the Mineshaft's haunted lanterns stay part of each cave.

## Gem mastery

Every gem has its own mastery track that fills as you mine more of it. Mastery rewards players for sticking with a cave and keeps old gems worth collecting.

| Star | Found | Reward for that gem |
| --- | --- | --- |
| Bronze | 10 | +5% value |
| Silver | 100 | +10% value |
| Gold | 1,000 | +20% value, +5% Size Luck |
| Diamond | 10,000 | +35% value, +10% Quality Luck |
| Master | 100,000 | +50% value, a nameplate badge for that gem |

Every 25 stars across all gems gives 1 skill point, up to 60 points.

## Gem Dust and the Gemcutter's Bench

Unwanted gems are never useless. The Grinder in Gem Plaza shatters them into Gem Dust, and shattered (too-hard) gems drop Dust too. Dust per gem: Common 1, Uncommon 3, Rare 10, Epic 40, Legendary 200, Mythic 1K, Exotic 8K, Divine 60K, Celestial 1M, times size and quality.

| Bench action | Cost | What it does |
| --- | --- | --- |
| Polish | Dust: the tier's base (Common 1 to Celestial 8,000) times the step's multiplier (1 to 15) | Try to raise a gem's quality one step. Success runs from 90% (Cracked to Flawed) down to 2% (Prismatic to Glitched); a failure keeps the gem but spends the Dust |
| Infuse | 1, 3 or 10 Mutation Essence for an x2 to x3, x5 to x10 or x25 to x50 mutation | Adds a chosen mutation the player has already found once; Essence drops from Guardians |
| Enchant | Dust: 600 to 10,000 a roll by slot | Adds or rerolls pickaxe enchantments (Equipment tab) |

A polished or infused gem keeps the sale value of the quality it was found at, so the Bench feeds the Variant Book, the Vault and the Signature Gem, never coins. All Bench prices are on Numbers and Balance.
| Fuse (month 3 update) | 5 identical gems | Makes one gem a quality step higher, guaranteed |

## Quality-of-life rules

- **Lock** any gem so it can never be sold, ground or fused by accident.
- **Auto-sell filters:** keep everything at or above a chosen tier, quality, size or any mutation; sell the rest.
- **Backpack sorting** by value, rarity, newest or cave.
- **Find log:** the last 50 notable finds with time and odds, so players can share them.
