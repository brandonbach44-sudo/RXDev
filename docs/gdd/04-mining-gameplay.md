# Mining gameplay

> Exported from the design doc as plain text (tables are column-aligned).

```text
Mining is luck first. Every rock in a cave looks like an ordinary rock, and what is inside is
rolled only when it breaks, so nobody can tell where the best gem is. Players never have to clear a
cave: rocks respawn endlessly, and progress comes from earning cash and buying the
next cave. The player's choices are about improving their chances: finding lucky spots,
picking gear and perks, and playing the right events.

Every rock is a roll
    Rolled on break. The moment a rock breaks, the server rolls its tier, gem, size, quality
    and mutation with your luck. A Common and a Celestial come out of rocks that look
    exactly the same.
    No way to read a rock. Break time depends on the cave and your pickaxe, not on what
    is inside.
    Fast reveals. There is no roll animation on breaks. The gem just pops out with its tier
    colour, so mining stays fast. Only Epic and better finds get a short glow and sound,
    bigger for rarer tiers.
    Sparkle rocks. About 1 rock in 20 has a faint sparkle. It is a better bet, not a promise: it
    rolls with x2 Gem Luck, and most sparkle rocks still give Common or Uncommon
    gems.
    Fool's gems play a high-tier reveal, then crack into glass.

You never have to clear a cave
Broken rocks respawn after 5 to 10 seconds, so a cave never runs out. To move on, players
earn cash by selling gems and buy the next cave, and deeper layers inside a cave, at the
gate at the end of each cave (Caves tab). Opened caves stay open forever, so players can
always walk back to earlier ones. A better pickaxe is recommended for each new cave,
because a weak one breaks rocks slowly and shatters the cave's harder gems.

Personal nodes
Every player has their own nodes in a shared cave. You see other players, their mining and
their beams, but nobody can take your Legendary. Your rocks are drawn only on your
screen, so you never see anyone else's rocks, only their swings and finds. A layer holds about 40 of your nodes,
and each broken node respawns somewhere in the layer after 5 to 10 seconds, rolling a
new tier with your current luck.
    A rock never regrows within 6 studs of any player's character in the layer.
    It prefers a spot at least 20 studs from the player who broke it, when the layer
    has one free, so players move along the walls instead of mining one spot.
    If no spot is clear, it waits a second and tries again rather than growing on top
    of someone.
Players at any depth share the mine, so a new player and a friend deep in Cave 8 can
mine near each other; each gate is open or sealed per player. Each Roblox friend playing
in your server, in any cave, adds +3% luck (up to 3 friends).

Mining the cave walls
Players mine the cave itself, not boulders sitting in the open. Every node is set into a
rock surface: an outcrop bulging out of the rock face with crystals growing out of it,
so walking along a wall is the natural way to mine.
    About 90% of node spawn points are on walls, pillars and tunnel sides, between 1
    and 6 studs above the floor so they are always in reach. Each node faces out along
    the wall's surface normal and is sunk at least half its depth into the rock, so it
    bulges out of the wall instead of sitting on it; no node floats, pokes through to
    the other side of a wall or stands out in the open.
    Floor nodes are rare (about 10%): small crystal clusters against a wall or in a
    corner, never in open floor space.
    Where a layer is an open bowl with too little wall, it gets rock pillars, wall
    alcoves or short side tunnels, so every layer keeps its full node count on walls.
    Every cave works the same way. Each layer's map marks spawn points on its wall and
    floor surfaces, and each cave names its own rock bases and crystal pieces (stone,
    ice, magma and so on). A new cave needs only its map and its node art; the mining
    rules never change.
    Each node is put together from parts, so no two look alike: one of the cave's
    several rock bases, plus 2 to 6 crystal pieces placed, angled and sized at random
    and tinted in one colour from the cave's own palette (Cave 1: pale quartz and warm
    amber). The whole node gets a random turn, a size of
    80 to 120%, a random depth into the surface and a slight colour shift.
    The model is only a look. The shape and the crystal colour are picked from the
    node's id, the palette has nothing to do with gem tiers, and the gem is rolled when
    the node breaks, so nobody can read what a node holds from how it looks. Sparkle
    rocks are the only visual hint.
    When a node breaks, it crumbles out of the surface in chunks with a puff
    of dust and leaves a dark hollow. Its replacement regrows out of the surface
    somewhere else in the layer 5 to 10 seconds later, and the old hollow fades as it
    does.
    You stand in front of a wall node, or beside a floor node, to mine it. Holding on a
    node walks you there; holding on the ground near nodes mines the nearest one.
    Other players see your swings, chips and finds, never your nodes.

Places worth choosing

 Feature           What you see                           Why go for it

 Vein              A glowing crack in the wall with 5     Vein nodes roll with +25% Gem
                   to 8 nodes along it                    Luck

 Glimmer           One of your nodes flashes gold for     Break it before it fades and it rolls
                   10 seconds, a few times an hour        with x3 Gem Luck

 Hidden pocket     A cracked wall that takes a while to   Opens a small room of 10 nodes
                   break                                  with +50% Gem Luck; 1 or 2 per
                                                          layer, refilled hourly

 Geode node        A round, lumpy rock                    Drops a closed geode to crack later
                                                          (below)

 Deeper layers     Stairs or a shaft down                 +10% luck per layer, but nodes are
                                                          harder

 Event nodes       Special glowing nodes during a         The only source of that event's
                   world event                            mutations and secret gems

 Cave special      Clams, frozen nodes, treasure          Each cave's own reward (Caves
 nodes             chests and others                      tab)

Mimic rocks
About 1 rock in 500 is a Mimic. It looks like any other rock, so finding one is pure luck.
When you hit it, it sprouts little legs, squeaks and runs.

    You have 15 seconds to catch it. Each hit slows it down; if it escapes, it dives into a wall
    and is gone.
    Breaking a Mimic gives a guaranteed Epic-or-better gem from that cave, rolled with
    your luck, plus a Mimic Shard.
    25 Mimic Shards make a Mimic companion, a Finder that marks Mimics nearby.
    On deep layers, 1 Mimic in 20 is a Golden Mimic: faster, worth a guaranteed Legendary
    or better, and announced to the server when caught.
    The Auto-Miner and worker companions cannot chase Mimics, so it is a reward for
    playing actively.

Prospector's Ping
Ping is an active ability on its own button, with a 30-second cooldown. A sonar pulse
reveals sparkle rocks, veins and hidden pockets within 60 studs, through walls, for 10
seconds. It never shows what is inside a rock. It helps players find the luckiest spots in a
dark or busy cave, and it is a skill to time well: ping on arrival, after a glimmer, or when a
new layer opens. The Ping Master perk shortens the cooldown and widens the range.

Geodes: the roll moment
Geode nodes drop a closed geode into your backpack instead of a gem. Cracking one
plays a spinning roll reel, slot-machine style, and gives 3 rolls on the cave's odds with
+25% Gem Luck.

 Geode             Drops in        Rolls

 Stone Geode       Caves 1 to 4    3

 Crystal Geode     Caves 5 to 8    3, with +1 size step chance

 Star Geode        Caves 9 to 12   3, with +1 quality step chance

Geodes create a real decision: crack them now, or save them for a Gem Rush when Gem
Luck is doubled. Players crack them at the Geode Station in Gem Plaza or anywhere with
the Pocket Cracker item. Auto-Crack (the Auto Mine Pro pass or the Auto-Crack perk)
opens them automatically as they drop.

From hand mining to full automation
Automation comes in stages. Each one removes a chore without removing the decisions.

 Stage             Unlock                  How it works                What you still decide

 1 Hand mining     Start                   Tap a node to walk to it,   Every node
                                           hold to mine it

 2 Auto-Swing      25K cash, about 30      You keep swinging at        Which node and where
                   minutes in              the node you stand by       to stand
                                           without holding

 Stage            Unlock                 How it works                  What you still decide

 3 Auto-Miner     Cave 3 and 250K        Your character walks to       The mode, the area,
                  cash, about 1.5        nodes and mines them          when to take over for
                  hours in               by itself, using a            glimmers and pockets
                                         targeting mode you
                                         choose

 4 Drones         Cave 3 and up          Machines on plots roll        Which caves to fill, fuel,
                                         the cave's table every        when to collect
                                         few seconds, even
                                         offline

 5 Auto-Crack     Perks and passes       Geodes open and the           Filters for what to keep
 and Auto-Sell                           bag sells on its own

Auto-Miner targeting modes

 Mode                Behaviour                                             Unlocked by

 Nearest             Always mines the closest node                         Auto-Miner

 Sparkle First       Goes for sparkle rocks and veins before plain         Auto-Miner
                     rocks

 Stay Here           Only mines within 20 studs of where you set it,       Auto-Miner
                     good for veins and pockets

 Value per           Weighs travel time against sparkle, vein and          Smart Targeting
 Second              glimmer bonuses                                       perk

 Collector           Mines where the current Spotlight gem or your         Smart Targeting
                     missing book gems are most likely                     perk

Offline earnings
When a player logs off, their miner keeps working. Everyone earns offline from day one,
and perks make it better. On return, a welcome-back screen shows the cash, drone gems
and (with Dream Miner) XP and rolls earned.

Offline cash = offline rate x the player's recent active income per hour x hours away, up to
the offline cap. Drones also keep rolling offline at 50% efficiency.

 Source                              Offline rate                  Offline cap

 Everyone (base)                     5%                            2 hours

 Night Shift perk (Merchant, 4       +2.5% per rank, up to +10%
 ranks)

 Long Nap perk (Explorer, 4 ranks)                                 +2 hours per rank, up to
                                                                   +8 hours

 Bedroll token upgrade (rebirth                                    +1 hour per level
 shop, 3 levels)

 Auto Mine Pro pass                  +2.5%                         Cap raised to at least 12
                                                                   hours

 Dream Miner perk (Explorer, key)    Also earns XP and roll
                                     progress at 25%

A fully upgraded free player earns 15% of their active rate for up to 10 to 11 hours. The
simulation shows offline earnings make up about 3% of income on day 1 and about 25% to
30% late in the game for a player who plays 3 hours a day, while active mining stays the
largest single source. Players who can only play a little each day get a proportionally
bigger boost, which is the point.

Why hand mining stays worth it
Auto-mining should feel like a reward, while playing by hand stays the best way to find
great gems.

    The Auto-Miner swings at 70% speed (100% with the Auto Mine Pro pass).
    Focus: a manual hit gives +10% Quality and Size Luck for 5 seconds.
    The Auto-Miner ignores glimmers (unless you have the Glimmer Chaser perk), does
    not open hidden pockets and does not fight Guardians.
    Ping only works when you press it.

The result: leaving the game running is steady income, and playing actively is where the
jackpots come from.

Decisions a player makes in one session
  Keep mining around you, or walk over to that sparkle rock?
  Ping now, or save it for the next layer?
  Chase the glimmer, or keep working this vein?
  Break the cracked wall, or keep mining?
  Crack geodes now, or save them for a Gem Rush?
  Save cash for the next cave, or spend it on a pickaxe upgrade or a deeper layer?
  Sell, keep, socket, feed a companion or grind into dust?
  Join the Guardian, or keep mining while others fight it?
  Rebirth now, or push one more cave first?
```
