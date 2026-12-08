# Companions and rolls

> Exported from the design doc as plain text (tables are column-aligned).

```text
Companions are the game's roll system. Mining earns companion rolls at break
milestones: small rolls come quickly, and bigger roll tiers come at bigger milestones. Each
roll hatches a companion that follows you and either boosts your stats, finds lucky spots
or mines rocks for you.

Earning rolls
A roll bar on the HUD fills with every rock you break, in any cave. Each milestone grants a
roll automatically.

 Roll             Earned every     Speed

 Stone Roll       25 breaks        Instant: the companion pops out

 Iron Roll        100 breaks       Instant

 Gold Roll        250 breaks       Short hatch, about 1 second

 Diamond Roll     1,000 breaks     Hatch animation

 Mythic Roll      5,000 breaks     Big hatch animation and a server message for good
                                   results

 Celestial Roll   25,000 breaks    Full hatch scene; global message for a Secret

    Extra rolls also come from quests, Guardians, the battle pass and the collection book.
    Rolls are never sold for Robux, so nothing random is paid for.
    Breaks by worker companions count at half speed toward milestones, and drone rolls
    do not count, so active mining earns rolls fastest.
    Auto-hatch opens rolls as they arrive; players can set it to keep big rolls for later, for
    example to open during a Meteor Shower.
    Pity: every 10th Diamond Roll without a Legendary or better is guaranteed one.

Odds by roll
The chance of each companion rarity, in percent. Gem Luck does not affect companion
rolls; each roll tier has its own fixed odds.

Rarity      Stone Iron     Gold   Diamond Mythic Celestial

Common      70     45      25     0        0        0

Uncommon 25        35      35     20       0        0

Rare        4.5    15      25     35       15       0

Epic        0.45   4.5     12     30       40       20

Legendary   0.05   0.45    2.8    13       35       50

Mythic      0      0.05    0.2    2        9.9      28

Secret      0      0       0      0        0.1      2

Every roll opens on a reel showing every companion it can give, each with its own odds (a
rarity's chance split evenly among its companions, for example 23.3% for each Common
on a Stone Roll and 1 in 150 for each Mythic on a Diamond Roll), plus the 1-in-50 shiny
chance. The odds panel can also be opened from the Hatchery any time. The reel spins
and lands on the result; quick rolls (Stone, Iron) spin for under a second and can be
skipped, bigger rolls spin longer, and the reveal uses the Celebration level of what you
got.

Three kinds of companion

 Type       What it does                                         Limit

 Booster    Gives a stat bonus, such as luck, sale value or XP   Any of your 3 slots

 Finder     Points out sparkle rocks, glimmers or hidden         Any slot
            pockets near you

 Worker     Breaks rocks within 15 studs of you on its own, at   2 workers at a time
            8% to 30% of your own mining speed; its finds roll
            at half your luck

Workers are a small first taste of automation: weaker than the Auto-Miner, but they help
from the very first hour. Players equip 3 companions, or 4 from Ascension 5.

Companion list

Companion       Rarity      Type      Bonus at level 1

Rock Buddy      Common      Booster   +5% collect radius

Mole            Common      Worker    Mines nearby rocks at 8% of your
                                      speed

Cave Bat        Common      Finder    +5 light; marks sparkle rocks within 10
                                      studs

Crystal Snail   Uncommon    Booster   +5% sale value

Firefly         Uncommon    Booster   +5% XP and +5 light

Pick Beetle     Uncommon    Worker    Mines at 12% of your speed

Olly            Uncommon    Booster   +8% backpack capacity and +0.01
                                      Gem Luck

Lava            Rare        Booster   +5% damage in Magma Veins and
Salamander                            Heartstone Core

Frost Fox       Rare        Booster   +0.02 Gem Luck

Burrow Badger   Rare        Worker    Mines at 16% of your speed

Gem Ferret      Rare        Finder    Points to glimmers as they start

Gem Golem Jr.   Epic        Worker    Mines at 20% of your speed; +3%
                                      damage

Ghost Lantern   Epic        Finder    Reveals hidden pockets within 40
                                      studs

Crystal         Epic        Booster   Geodes give 4 rolls instead of 3
Spiderling

Baby Dragon     Legendary   Booster   +0.10 Gem Luck, +10% cash

Void Cat        Legendary   Booster   +10% Glitched chance

Drill Bot       Legendary   Worker    Mines at 25% of your speed

Star Owl        Mythic      Finder    +0.20 Gem Luck; marks every sparkle
                                      rock on the layer

Heartstone      Mythic      Booster   +0.15 Gem Luck; +1 roll on heart nodes
Sprite

 Companion         Rarity         Type              Bonus at level 1

 Ancient Golem     Mythic         Worker            Mines at 30% of your speed, with crits

 Golden Duck       Secret         Booster           All other companion bonuses +10%

 Prism Phoenix     Secret         Worker and        Mines at 25% of your speed; +0.25
                                  Booster           Quality Luck

 Earl              Unique         Booster           +0.20 Gem Luck and +10% cash

Some companions also drop from Guardians (Crystal Spiderling, Ghost Lantern, Baby
Dragon, Void Cat, Heartstone Sprite), and finishing the Golden Duck hunt in the Explorer's
Journal gives a Golden Duck.

Olly and Earl
   Two cats from the same family, built from the same face and markings so players can
   tell they are related. Olly is short and round, blondish orange and white. Earl is his
   bigger brother: orange with a white chest, taller, and just as fat.
   Olly is an Uncommon Booster, so most players meet him in their first 15 minutes from
   a Stone or Iron Roll. He is cheap to level and stays useful as a backpack booster.
   Earl is the only Unique companion and the best one in the game. He never comes from
   a roll: he joins when a player has found every other companion in the list, as the
   last page of the companion index. He levels only by eating gems (there are no
   duplicates of him) and has no shiny or Rainbow form.
   Family Bond: with Olly and Earl both equipped, both of their bonuses are 25% stronger.
   Simulated, a maxed Earl with the Family Bond adds under 2% to late-game income, so
   the best companion is a trophy and a boost, not a requirement.

Levelling, shinies and fusing
   Duplicates level you up. A duplicate merges into the one you have, and feeding it
   gems adds XP too. Companions level from 1 to 25, and each level adds about 4% to its
   bonus or work speed.
   Shiny: 1 in 50 rolls hatches a shiny, a gold-tinted version with +25% to its bonus.
   Rainbow: fuse 5 copies of the same maxed companion into a Rainbow form with +50%
   to its bonus.
   The companion index tracks every companion and its shiny and Rainbow forms, which
   is another collection to finish.

Expeditions
Companions you are not using can be sent on expeditions into any cave you have
unlocked, so every companion you own is useful, not just your best three. Players send
them from the expedition board in their Vault.

 Length     Rewards

 1 hour     A handful of gems from that cave and some Gem
            Dust

 4 hours    More gems, a geode and a chance at a companion
            roll

 8 hours    The most gems, 2 geodes, a likely companion roll
            and a chance at an expedition-only find

    Rarer and higher-level companions bring back more, and their finds roll with a share of
    your luck.
    Expedition-only finds are Vault decorations (old lanterns, maps, fossils) and the
    occasional secret gem clue.
    Players start with 2 expedition slots, gaining a third at Rebirth 5 and a fourth at
    Ascension 1.
    A companion on an expedition cannot be equipped until it returns. There is no risk:
    expeditions always come back.
    Players can collect from anywhere when an expedition returns, and a notification tells
    them it is home.

Auras
Auras are not rolled and give no stats. They are trophies you wear: a visual effect around
your character that tells everyone what you have achieved. You equip one at a time, and
every aura you own shows in the aura gallery in your Vault. Some auras level up as you
keep going.

 Aura                  How to earn it                   Look

 Spark                 Find your first Epic gem         Small sparks when you swing

 Mythic Mist           Find your first Mythic gem       Coloured mist at your feet

 Prospector's          Rebirth 1                        Warm lantern light around you
 Glow

 Ember Ring I, II,     Rebirth 10, 25 and 50            Orbiting embers, more of them each
 III                                                    level

Aura                How to earn it                    Look

Ascendant Halo      Ascension 1                       White-gold halo

Starborn            Ascension 10                      Small stars orbiting you

Glitch Field        Find a Glitched gem               Pixel static that flickers around you

Colossus Steps      Find a Colossal gem               The ground cracks and glows where
                                                      you walk

Blood Moon          Find a Cursed gem                 Drifting red smoke
Shroud

Heartbeat           Find a Celestial gem              Pulsing red-gold rings

Collector's Prism   Complete 6 cave sets in the       Rainbow shards
                    collection book

Curator             Find every real gem in the        Tiny copies of your best three gems
                    collection book                   float around you

Master Miner        Reach Master star on 10 gems      Gem-shaped sparks

Riddle Solver       Find all 25 permanent secret      Floating question-mark runes
                    gems

Wanderer            Complete the Explorer's Journal   Glowing map lines trail behind you

Duck Lord           Find all 12 Golden Ducks          Tiny rubber ducks orbit you

Guardian's Bane     Top damage on all 12 Guardians    Orbiting rock shards
                    at least once

Companion           Complete the companion index      Ghostly silhouettes of your
Keeper                                                companions

Season aura         Tier 60 of a battle pass season   Changes every season

Weekly              Top 10 on a weekly leaderboard    A crown of light; lasts for the next
Champion                                              week only

Colossus Slayer     Top 10 damage on the weekly       Lasts for the next week only
                    Deep Colossus

Founder             Play during launch week           Gold dust; never available again

Collecting every permanent aura is its own endgame goal, and new auras arrive with each
update.
```
