# Secret gems

> Exported from the design doc as plain text (tables are column-aligned).

```text
There are 26 secret gems, and none of them appear in the normal odds tables. Each one
exists only when its condition is met: the right pickaxe, charm, perk, world event or feat.
Without the condition, the chance is zero, however lucky you are. This turns gear and
perks into keys, not just bonuses.

How secret gems work
    After the normal roll, the server checks every secret whose condition you meet. Each
    passing check rolls at the chance listed; a hit replaces the normal gem.
    Gem Luck does not change secret chances. Only Secret Seeker, the Prospect Echo
    enchant and the Riddle Locket charm do, so secrets stay special.
    A secret sells and gives XP like the tier in its "Value class" column, times 3, in the cave
    where it was found.
    In the collection book, a secret shows only a dark silhouette and a riddle until it is
    found. Then the page shows the real condition.
    Secrets can still roll size, quality and mutations.

The secret gems

Secret gem       Where        Condition                 Chance when   Value       Book riddle
                                                        eligible      class

Dawnstone        Any cave     Your first 10 breaks of   1 in 250      Epic        "The first swing of
                              each real-world day                                 the day."

Midnight Opal    Any cave     From bloom nodes          1 in 2,500    Epic        "A flower that
                              during a Crystal                                    never wilts."
                              Bloom

Patience Pearl   Any cave     Mine 30 minutes           1 in 1,000    Legendary   "Stay. Keep
                              without leaving the                                 digging."
                              cave

Rebirth Stone    Any cave     First 10 breaks after a   1 in 100      Mythic      "Found only by
                              rebirth, Rebirth 10+                                those who start
                                                                                  again."

Secret gem      Where           Condition                Chance when    Value       Book riddle
                                                         eligible       class

Party Prism     Any cave        Full party of 4 in one   1 in 20,000    Mythic      "Four hands, one
                                cave during Gem                                     prism."
                                Rush; every member
                                gets one

Skystone        Any cave        From meteor nodes        1 in 5,000     Legendary   "Metal calls the
Agate                           during a Meteor                                     sky."
                                Shower, with an Iron
                                pickaxe or better

Bloodmoon       Any cave        From blood nodes         1 in 3,000     Mythic      "Red sky, red
Garnet                          during a Blood Moon                                 stone."

Fool's Crown    Cave 2 and      Fool's Eye charm         1 in 500       Legendary   "Only a fool would
                deeper          equipped, after 3                                   keep looking."
                                fakes in a row

Echo Crystal    Crystal         Inside the Prism         1 in 1,000     Mythic      "Sing to the
                Caverns         Chamber with the                                    crystals."
                                Prism Pick

Obsidian Tear   Magma Veins     Magma Fang               1 in 5,000     Mythic      "Born in the
                                equipped with the                                   hottest moment."
                                heat meter full

Snowheart       Frostbite       Yeti Tusk equipped on    1 in 10,000    Mythic      "Deep cold, warm
                Depths          depth layer 5                                       heart."

Aurora Shard    Frostbite       From bloom nodes         1 in 20,000    Mythic      "Look up, then dig
                Depths          during a Crystal                                    down."
                                Bloom

Raindrop        Sunken          At high tide             1 in 10,000    Legendary   "When the water is
Diamond         Grotto                                                              highest."

Siren's Pearl   Sunken          From clam nodes with     1 in 2,000     Mythic      "The arm of the
                Grotto          the Kraken Hook                                     deep opens shells."

Lantern Soul    Abandoned       Ghostlight charm         1 in 3,000     Exotic      "The ghosts are
                Mineshaft       during a haunted                                    guarding
                                lantern event                                       something."

Spore Royal     Fungal Hollow   5 luck mushroom          1 in 8,000     Exotic      "Crowned by the
                                stacks with the                                     mushrooms."
                                Sporecutter

Hoard King's    Dragon's        Opening the dragon       1 in 100 per   Exotic      "Take only what he
Ring            Hoard           vault with the Dragon    vault                      won't miss."
                                Scale charm

Secret gem       Where            Condition                Chance when    Value       Book riddle
                                                           eligible       class

Paradox Gem      Void Rift        Mining upside down       1 in 25,000    Divine      "Down is up."
                                  in a gravity-flip room
                                  with Gravity Boots

Constellation    Skyfall Crater   The weekly               1 in 50        Divine      "Align the stars,
Stone                             observatory roll with                               then ask them."
                                  the Star Compass

Heartbeat        Heartstone       The 50th perfect         1 in 100       Divine      "Keep time with
Ruby             Core             heartbeat hit in a row                              the world."

Shattered Star   Any cave         Second Look perk,        1 in 1,000     Exotic      "A second look
                                  when a Common                                       reveals the sky."
                                  rerolls

Four-Leaf        Any cave         Lucky Streak             1 in 200       Legendary   "Bad luck, then
Emerald                           capstone at the full                                very good luck."
                                  +25% streak

Twinflame        Any cave         Double Strike            1 in 50        Epic        "Strike twice, see
                                  capstone, when both                                 double."
                                  rolls are the same
                                  gem

Glitch in the    Any cave         Glitch Theory perk,      Guaranteed     Divine      "The game made a
Gem                               when a Common rolls                                 mistake."
                                  Glitched

Ascendant        Any cave         Ascension 1+, on         1 in 100,000   Divine      "Only the twice-
Opal                              depth layer 5                                       born see it."

Founder's        Any cave         Launch week only;        1 in 1,000     Legendary   "You were here
Gem                               never returns                                       first."

Secret rewards

 Secrets found                    Reward

 1                                The Secret page in the collection book unlocks

 5                                Riddle Locket charm: +5% secret chance

 10                               Title "Secret Keeper" and a hidden plaza room

 20                               A secret-gem showcase pedestal

 Secrets found              Reward

 All 25 permanent secrets   The "Riddle Solver" aura

The Founder's Gem is excluded from the full set because it can never be earned again.

Adding secrets after launch
Every update should add 2 or 3 secrets tied to its new cave, gear or event. Secrets are
cheap to build, since they are one rule and one model, and they give content creators and
players something to discover and share.
```
