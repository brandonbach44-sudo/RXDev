# Guardians

> Exported from the design doc as plain text (tables are column-aligned).

```text
A Guardian is a giant living rock creature made of ore and gems, and you defeat it by
mining it. There are no swords and no player deaths. Guardians are rare and earned: a
cave's Guardian wakes roughly once an hour or less, when enough mining has shaken the
cave. Each one is as tough as the cave it lives in, so a Cave 1 Guardian suits a new player
and a Cave 12 Guardian needs several geared endgame players.

Guardians are optional. They never block a cave, a pickaxe or a rebirth. They are the
source of relic pickaxes, Guardian Shards, trophies and some companions, so players
who enjoy them get unique rewards.

When Guardians appear
    Tremor meter. Every node broken in a cave adds to that cave's shared tremor meter
    on the server, shown on the HUD as cracks spreading across the screen edge.
    Wake-up. When the meter fills, the Guardian wakes on the cave's deepest layer that
    someone is mining. At 90% the HUD warns "The ground trembles", so players can
    head down and get ready.
    How often. The meter is tuned so a busy cave (6 or more players) wakes its Guardian
    about once an hour, and a quiet cave every 1.5 to 2 hours. There is always at least 45
    minutes between Guardians in the same cave.
    Who can meet one. Only players who have unlocked a cave can be in it, so players
    naturally meet Guardians that match their progress. Low-level players never see
    endgame Guardians.
    Summon totems. 5 shards craft a totem that calls any Guardian you have defeated. Each
    player can use one totem a day, and a summoned Guardian only rewards the
    summoner's party, so totems cannot be farmed.
    The Deep Colossus. The weekly server-wide Guardian in Gem Plaza (below).

How a Guardian fight works
 1. Warning. The cave rumbles and a banner appears: "The Moss Golem stirs in the
    Tunnels layer!" A 2-minute countdown and a waypoint show where it will rise.
    Everyone in that cave can walk over.
 2. Rise. The Guardian bursts out of the floor in an arena ringed with crystals. Its body is
    covered in glowing ore plates.

 3. Phase 1, break the armour. Each plate is a mining node on the Guardian's body. Hold to
    mine it as usual. Every plate you break pays out an instant normal gem roll for you, so
    the fight is rewarding from the first swing.
 4. Dodge its moves. Every few seconds the Guardian winds up an attack; deeper
    Guardians attack more often and with less warning. A red marker shows on the floor
    for 2 seconds first. If you are inside the marker when it lands, you are stunned for 2
    seconds and cannot mine. That is the only penalty: you never lose gems or cash.
 5. Phase 2, the core. When all plates are gone, the Guardian collapses and its core gem
    opens for 20 seconds. All damage to the core is tripled.
 6. Repeat. The Guardian stands back up and regrows half its plates. Break them, hit the
    core again, and continue until its total health is gone.
 7. Time limit. Each Guardian stays for its cave's time limit, from 3 to 5 minutes. If it is not
    broken in time, it burrows away and everyone who helped still gets a smaller reward.
 8. Shatter. When it breaks, it explodes into gems and loot rains on everyone who helped.

Difficulty by cave
Guardians get harder in four steps that match the cave's place in the game. Their plates
have the same hardness as the cave's Legendary gems, so a pickaxe below that does only
25% damage to plates. Under-geared players can still help, but cannot carry a fight.

Caves    Difficulty Attacks                    Warning        Stun if   Time      Built for
                                               before a hit   hit       limit

1 to 3   Easy      1                           2.5 seconds    1.5       5         One new player
                                                              seconds   minutes

4 to 6   Medium    2                           2 seconds      2         4         One player with on-
                                                              seconds   minutes   level gear, or two

7 to 9   Hard      3; plates regrow faster     1.5 seconds    3         4         2 to 4 geared
                                                              seconds   minutes   players

10 to    Brutal    4, plus arena hazards and   1 second       4         3         4 or more players
12                 an enrage with 60                          seconds   minutes   with endgame gear
                   seconds left

    Health = cave base x (1 + 0.6 x (players - 1)). Hard and Brutal Guardians always have at
    least 3 players' worth of health, so they are never easy solo.
    Rewards grow with difficulty: rolls use the cave's own odds, so deeper Guardians pay
    far more.

    A failed fight still gives every helper 1 Guardian roll and 1 shard.
    Damage uses pickaxe power, crits and the Guardian Breaker perk, so gear and builds
    matter.
    Anyone who breaks 1 plate or deals 2% of total damage counts as a helper.
    On mobile the controls are the same: hold to mine, and step out of the red markers.

Rewards

 Reward                                              Who gets it

 A gem roll for every plate you break                The player who breaks it

 3 Guardian rolls with x2 Gem Luck, from the         Every helper
 cave's table

 2 extra Guardian rolls                              Top 3 damage dealers

 Guardian Shards: 1 to 5, by damage share            Every helper


 The Guardian's relic pickaxe                        0.5% direct drop for the top damage
                                                     dealer

 The Guardian's exclusive cosmetic or companion      1% chance per helper

 A guaranteed gem of the cave's top tier             The top damage dealer

Guardian Shards fix bad luck. Every Guardian pays the same shards. 40 craft a Guardian's
relic pickaxe at its altar in that cave, once you have defeated it; 10 craft its trophy for
the plaza; 5 craft a summon totem, useful for solo players and private servers. Shards
also pay for Infuse at the Gemcutter's Bench (Numbers and Balance).

The twelve Guardians
Each Guardian has one twist that makes it play differently, so a fight in Cave 3 does not
feel like a fight in Cave 9. The attack listed is each Guardian's signature move; harder
Guardians add more moves, as in the difficulty table.

Guardian       Cave              Plates Attack to dodge       Twist                    Exclusive drops

Rock Crab      1 Sunlit Quarry   6      Claw slam: a small    Flips onto its back      Crab Claw relic, crab
                                        circle                when exposed; the        hat
                                                              core is its belly

Moss Golem     2 Mossy           8      Root snare: a line    Unbroken plates          Mossy pickaxe skin
               Tunnels                  that roots you        regrow moss after
                                                              30 seconds, so
                                                              focus one side

Crystal        3 Crystal         8      Web patches slow      Egg sacs on her          Crystal spiderling
Spider         Caverns                  you; crystal spit     back are geodes          companion
Queen                                                         worth 3 rolls each

Magma          4 Magma           10     Erupts where the      Only mineable while      Magma Fang relic
Worm           Veins                    ground glows          surfaced; it dives
                                                              every 20 seconds

Frost Yeti     5 Frostbite       10     Snowball roll and a   Players near a           Yeti Tusk relic, fur hat
               Depths                   freezing breath       campfire deal
                                        cone                  double damage

Kraken Arm     6 Sunken          10     Tentacle sweep and    Break 4 arms first,      Kraken Hook relic
               Grotto                   a tide pull           then the eye
                                                              surfaces as the core

Ghost          7 Abandoned       10     Ghost minecarts       Only visible in          Foreman's Pick relic,
Foreman        Mineshaft                charge down the       lantern light; good      Ghost Lantern
                                        rails                 helmets matter           companion

Spore          8 Fungal          12     Spore clouds that     Luck mushroom            Sporecutter relic
Mother         Hollow                   slow you              stacks also boost
                                                              your damage to her

Ancient        9 Dragon's        12     Fire-breath lanes     Starts when the          Dragon's Talon relic,
Dragon         Hoard                    and a wing gust       wake meter fills; its    Baby Dragon
Guardian                                                      hoard piles become       companion (0.2%)
                                                              plates full of gold

Void           10 Void Rift      12     Eye beam and          Half its plates sit on   Void Splinter relic,
Watcher                                 gravity flips         the ceiling side; flip   Void Cat companion
                                                              to reach them

Meteor Titan   11 Skyfall        12     Calls meteors onto    Each meteor that         Starbreaker relic
               Crater                   marked circles        lands leaves a free
                                                              meteor node

Heart          12 Heartstone     14     A shockwave on        Hits in time with the    Heart Pick relic,
Warden         Core                     every heartbeat;      beat deal double         Heartstone Sprite
                                        jump to avoid it      damage                   companion

The Deep Colossus
Once a week, on Saturday evening, the Deep Colossus rises from the crater in Gem Plaza.
It is a server-wide Guardian for every player at once, with a 10-minute timer and plates
from every cave. Every helper gets rolls from their best unlocked cave. If the server
breaks it, the whole server gets Gem Luck x2 for 1 hour, and the top 10 earn a weekly
Colossus title.
```
