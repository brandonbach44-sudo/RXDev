# Caves

The game has 12 caves. Each one adds a look, a mechanic, a secret, a Guardian and a fresh gem pool, and each one is about ten times as valuable as the last. The caves form one continuous descent below Gem Plaza, and each one ends at a gate that opens the next.

## Unlocks

| # | Cave | Recommended pickaxe | Price (cash) | Value multiplier | Top tier |
| --- | --- | --- | --- | --- | --- |
| 1 | Sunlit Quarry | Wooden | Free | x1 | Rare |
| 2 | Mossy Tunnels | Stone | 7,400 | x3 | Rare |
| 3 | Crystal Caverns | Copper | 73K | x10 | Epic |
| 4 | Magma Veins | Iron | 680K | x30 | Legendary |
| 5 | Frostbite Depths | Steel | 4.1M | x100 | Legendary |
| 6 | Sunken Grotto | Steel | 39M | x300 | Legendary |
| 7 | Abandoned Mineshaft | Cobalt | 220M | x1K | Mythic |
| 8 | Fungal Hollow | Cobalt | 2.4B | x3K | Mythic |
| 9 | Dragon's Hoard | Mythril | 10B | x10K | Exotic |
| 10 | Void Rift | Dragonbone | 170B | x30K | Exotic |
| 11 | Skyfall Crater | Voidsteel | 1.6T | x100K | Divine |
| 12 | Heartstone Core | Starforged, Rebirth 10 | 11T | x300K | Celestial |

Players move to a new cave by buying it with cash, nothing else. A weaker pickaxe can still enter, but it breaks rocks slowly and shatters the cave's harder gems, so upgrading still matters. Cave 12 also needs Rebirth 10. Bought caves and depth layers stay open forever, even after a rebirth or Ascension.

## World layout and travel

Every cave is mined at its walls: rock faces, ledges, pillars and tunnels, with nodes set into the walls and floor rather than standing in the open. Each layer's map carries spawn points on its wall and floor surfaces, and each cave has its own node models (Mining tab).

The mine is one linear journey downward, and from the sky it is one straight line. The mine entrance in Gem Plaza leads into Cave 1. At the back of every cave a ramp slopes down to the next cave, which sits directly ahead and lower. Halfway down each ramp stands the **cave gate**: a blocker with the next cave's name and price, low enough that players can see the cave below over it. Each blocker has a theme that matches the cave behind it (cave-in rubble, a crystal wall, a chained boulder, a broken track and so on; `gateTheme` in the cave config). Paying the price breaks the blocker open, and it stays open forever. Players can always walk back up through every cave they have opened.

```
Gem Plaza -> mine entrance -> Cave 1 -> gate -> Cave 2 -> gate -> ... -> Cave 12 -> The Endless Deep
```

- **Miner's camps:** every cave's entrance has a small camp with a sell cart, a lantern and a map board, so players never walk back to the plaza just to sell. Upgrades, enchanting and the other stands stay in Gem Plaza.
- **Depth layers** are stacked under their cave, reached by a stairwell beside the hall near its entrance (Cave 1's is off the junction behind the quarry). Each layer's gate is at the top of its flight down. Each layer has its own sell cart at the top.
- **Fast travel into a layer** (Waystone, Fast Travel perk) lands on the layer's Area marked `FastTravel`, a flat open spot, or on its first Area if none is marked. Cave 2 marks one per layer, since its layers are long winding halls.
- **Walking back:** early caves are short to walk through, so returning to the plaza is quick for the first few caves. From about Cave 4, the walk gets long, which is when the Waystone perk becomes worth buying.
- **Waystone (perk):** an Explorer tier 1 perk costing 3 points. It adds a teleport button that sends the player to Gem Plaza or to the camp of any cave they have opened. Most players can afford it around Cave 3 or 4. The later Fast Travel perk adds depth layers and Journal teleport shrines to the list.
- **Before Waystone:** each camp also has a one-way "lift to the surface" rope that takes the player back to Gem Plaza, so going up is never a chore; going back down means walking until Waystone.
- **Gates are per player:** everyone shares one mine, so players at different depths meet and mine side by side. Each gate is open or sealed for each player on its own: a friend who owns Cave 8 walks through, while the same gate shows you its price and blocks you. The server also checks positions and returns anyone past an unbought gate to that cave's camp.

## Odds by cave

Each tier has a base chance per break, shown as "1 in X" at luck x1. Luck shrinks X, more strongly for rarer tiers, and the rarest tier is checked first (the rarity ladder on the Numbers and Balance tab). Anything that misses every tier is Common, or a Fool's gem (1 in 12) from Cave 2 on.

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

## What makes each cave different

| Cave | Look | Mechanic | Special node | Secret | Guardian |
| --- | --- | --- | --- | --- | --- |
| 1 Sunlit Quarry | Sunlit quarry face cut in stepped ledges, rock pillars, shallow timbered tunnels, scaffolding | Tutorial; arrows guide the first sell and upgrade | Shiny node: guaranteed Uncommon or better | Room behind the waterfall with a free daily chest | Rock Crab, a slow tutorial boss |
| 2 Mossy Tunnels | Green moss, roots, dripping water | Fool's gems start; the Appraiser opens a stall at the entrance | Mossy node: double XP | Talking mushroom asks riddles; right answers give luck potions | Moss Golem |
| 3 Crystal Caverns | Glowing crystals, echoing chimes | Geode nodes give 3 rolls in one break | Geode | Hit five singing crystals in the right note order to open the Prism Chamber | Crystal Spider Queen |
| 4 Magma Veins | Lava rivers, red light, ash | Heat meter slows you; cool pools reset it | Lava node: x2 value, burns gloves without heat gear | Minecart track over the lava to a hidden obsidian altar | Magma Worm |
| 5 Frostbite Depths | Ice caves, snow, blue light | Cold slows swings; campfires warm you | Frozen node: must be thawed with a torch first, then +1 tier chance | A miner frozen in ice; thaw him with 10 Ember Shards for a skin quest | Frost Yeti |
| 6 Sunken Grotto | Underwater caves, bubbles, coral | Tides open and close veins every 2 minutes | Clam node: chance at a pearl | Shipwreck chest that opens with 5 map pieces found around the cave | Kraken Arm |
| 7 Abandoned Mineshaft | Old timber, rails, lanterns | Minecart rides between vein clusters; haunted lantern events | Treasure chest: 5 rolls | Ghost miner's lost pickaxe quest gives the Ghostlight charm | Ghost Foreman |
| 8 Fungal Hollow | Giant glowing mushrooms, spores | Luck mushrooms stack +10% luck for 60 seconds, up to 5 stacks | Spore node: bursts into 4 small nodes | Bounce pads lead to a hidden canopy vein | Spore Mother |
| 9 Dragon's Hoard | Gold piles, bones, a sleeping dragon | Mining too loudly fills a wake meter; a full meter starts the boss | Gold pile: cash bonus | Sneak behind the dragon to a vault that opens once a day | Ancient Dragon Guardian |
| 10 Void Rift | Floating rock, purple sky, glitching edges | Gravity-flip rooms; Glitched variants three times as likely | Rift node: rerolls once if the result is Common | Mirror door to the Glitch Room, with x10 Glitched odds for 30 seconds once a day | Void Watcher |
| 11 Skyfall Crater | Night sky, craters, falling stars | Meteor showers drop free nodes every 10 minutes | Meteor node: +2 tier chance | Align the observatory's constellations for a Divine-only roll once a week | Meteor Titan |
| 12 Heartstone Core | Pulsing red-gold chamber, the world's heart | Few huge nodes; hitting in time with the heartbeat doubles damage | Heart node: rolls 10 times | The innermost chamber, opened at Ascension 1, shows every Celestial found server-wide | Heart Warden |

## Size and exploration

Caves are big, hand-built places that take hours to know well, but players never need to clear them. Nodes are set into the walls and floors of every tunnel (Mining tab, "Mining the cave walls") and respawn endlessly, and the odds are the same everywhere apart from veins, sparkle rocks and pockets. So the reason to explore is not better rocks: it is discoveries, secrets, story and rewards.

### Size targets

- **Each layer:** about 3 to 4 minutes to walk end to end, split into 3 named zones with their own look and landmarks.
- **Each cave:** 5 layers, so about 15 zones, connected by a main path plus side tunnels, ladders, vertical shafts, ziplines, minecarts and water channels.
- **Getting around:** a map that fills in as you explore, teleport shrines you unlock on discovery, and the Fast Travel perk.
- **Performance:** each layer streams in separately so big caves still run well on phones.

### The Explorer's Journal

Every cave has 25 discoveries (15 zones, 2 hidden areas, 5 notes, a duck, an egg and a challenge) listed in the Explorer's Journal as blank entries until found. Filling the journal is its own long-term goal with its own leaderboard.

| Discovery type | Per cave | What it is | Reward |
| --- | --- | --- | --- |
| Zones | 15 | Walking into each named zone for the first time | Small Prism reward; teleport shrine |
| Hidden areas | 2 | Rooms behind cracked walls, waterfalls, false floors or puzzles | Chests, extra rolls, secret gem chances |
| Lost Miner's Notes | 5 | Torn journal pages telling the story of the First Miner, who dug all the way to the Heartstone | Lore, Prisms; all 60 unlock a title and a lantern cosmetic |
| Golden Duck | 1 | A tiny rubber duck hidden somewhere odd | A duck trophy; all 12 unlock the "Duck Hunter" title and a duck companion |
| Easter egg | 1 | A funny or surprising interaction | An achievement and a badge |
| Challenge | 1 | A parkour route, timed run or puzzle | A cosmetic and a weekly best-time board |

Fully discovering a cave gives +1% Gem Luck permanently, so 12 caves give +12%. Discoveries survive rebirth.

### What to find in each cave

| Cave | Zones (layer 1) | Hidden area | Easter egg | Challenge |
| --- | --- | --- | --- | --- |
| 1 Sunlit Quarry | Crane Yard, First Cut, Sandstone Steps | The old crane cab; the room behind the waterfall | A duck on the crane hook (the Golden Duck sits on the scaffolding) | Climb the scaffolding tower to the top |
| 2 Mossy Tunnels | Root Maze, Dripping Hall, Glowworm Grotto | A passage behind a curtain of roots | A frog choir that sings if you stand still for 10 seconds | Escape the Root Maze against the clock |
| 3 Crystal Caverns | Echo Hall, Shard Bridge, Prism Chamber | The Prism Chamber, opened by playing the singing crystals in order | A crystal that reflects you wearing a crown | Cross the Shard Bridge without touching the glowing tiles |
| 4 Magma Veins | Lava Falls, Forge Ruins, Obsidian Altar | The obsidian altar, reached by a minecart over the lava | A marshmallow stick by a lava pool you can toast | Lava-rock hopping course |
| 5 Frostbite Depths | Ice Slide, Frozen Lake, Yeti Den | The frozen miner's cave under the lake | A snowman whose outfit changes every week | Timed ice slide race |
| 6 Sunken Grotto | Coral Reef, Shipwreck, Siren's Cove | The captain's cabin, opened with 5 map pieces | A message in a bottle with a new note each update | Swim the reef rings without surfacing |
| 7 Abandoned Mineshaft | Rail Junction, Foreman's Office, Collapsed Shaft | The ghost miner's sealed tunnel | A punch clock you can clock in on for a daily bonus | Minecart time trial |
| 8 Fungal Hollow | Canopy, Spore Marsh, Glow Garden | The canopy vein, reached by bounce pads | Mushrooms that dance when you emote | Bounce-pad climb to the canopy |
| 9 Dragon's Hoard | Gold Hall, Bone Bridge, Dragon's Bed | The dragon's vault | An achievement for petting the sleeping dragon (it might wake) | Sneak across the hoard without raising the wake meter |
| 10 Void Rift | Floating Isles, Mirror Hall, Gravity Well | The Glitch Room behind the mirror door | A grey "unfinished" room with a sign from the developers | Gravity-flip parkour |
| 11 Skyfall Crater | Impact Basin, Observatory, Star Garden | The observatory dome, opened by aligning constellations | A crashed satellite that beeps if you stand near it | Meteor-dodge run across the basin |
| 12 Heartstone Core | Vein Arteries, Pulse Chamber, The Heart | The innermost chamber (Ascension 1) | The First Miner's statue and final note, ending the story | Reach the Heart moving only on the heartbeat |

Layers 2 to 5 of each cave add their own zones and at least one more hidden area, so a cave keeps revealing new places as players buy deeper layers.

### Keeping caves fresh after launch

- New Lost Miner's Notes, eggs and hidden areas arrive with updates, so returning players have something new to hunt even in old caves.
- The Gem Plaza notice board posts a weekly riddle pointing to a hidden spot, with a reward for the first players to find it.

## Depth layers

Every cave has five layers. Deeper layers are bought with cash, like small caves inside the cave. Each layer down adds +10% Gem Luck and makes rocks take twice as long to break.

| Layer | Price | Luck bonus |
| --- | --- | --- |
| 1 Entrance | Cave unlock | +0% |
| 2 Shallows | 10% of the cave's price | +10% |
| 3 Tunnels | 25% of the cave's price | +20% |
| 4 Deeps | 50% of the cave's price | +30% |
| 5 Bedrock | 100% of the cave's price | +40% |

## Guardians

Each cave has a Guardian: a giant ore creature that players mine together. It wakes roughly once an hour when enough mining shakes the cave, and it is as tough as its cave. How a fight works, the rewards and all twelve Guardians are on the Guardians tab.

## World events in caves

A world event is always running in every cave, and a new one starts every 15 minutes: Meteor Shower (x2 rare nodes), Miner's Frenzy (x2 speed and XP), Crystal Bloom (x2 quality and size luck) and Blood Moon (x2 mutation chance). Three of them spawn their own glowing event nodes, the only source of their event mutations and secrets. Each event also doubles one Spotlight gem per cave. The full list is on the Variants and Mutations tab.

## Cave rework

Caves are being rebuilt one at a time, starting with Cave 1. Odds, rock counts, prices, rebirth and the economy do not change; only the place itself does. Caves 3–12 keep their current maps until their turn. To make room for Cave 2, Caves 3–12 were moved as one block by (0, −94, +96) studs; their layouts are unchanged. To make room for Cave 3, Caves 4–12 were moved again as one block by (0, −100, +220). To make room for Cave 4, Caves 5–12 were moved again as one block by (+22, −56, +376).

### Cave 1: Sunlit Quarry, the open pit

- **Shape:** a big terraced quarry under open sky, about 300 × 190 studs at the rim and 90 deep (rim cliff +24 down to the Quarry Floor at -72). It sits between Gem Plaza and Cave 2. Players arrive on the rim from the plaza and work down a spiral haul road: 14 studs wide (room for two players), sloping about 14°, winding clockwise around the pit one terrace at a time.
- **Layers are levels of the pit:** Layer 1 is the rim (free with the cave). Layers 2–4 are three terraces, each 18 studs lower than the last and 16–40 studs wide; they are wider on the long sides of the pit. Layer 5 is the Quarry Floor. A themed blocker on the haul road opens when its layer is bought: a rockslide (2), a wooden barricade (3), a fallen crane arm (4) and a collapsed scaffold (5).
- **Crane Yard** (zone, on the rim): cranes, scaffolding and a small site office.
- **Blasting galleries:** two short tunnels cut into the back wall of each terrace. Each is 30–50 studs long with one bend and ends in a small room. They are darker, lit by lanterns, with rocks in their walls.
- **Waterfall Ledge** (zone, terrace 3): a waterfall pours from the rim down a sheer notch into a pool on the Quarry Floor. A narrow wet ledge at terrace 3's height leads to the hidden room behind the falls.
- **Quarry Floor** (zone, layer 5): rubble and the pool. On the far side, a dark tunnel runs level to Cave 2's gate, then climbs to Cave 2's hall.
- **Easter-egg spot:** one awkward cranny high on terrace 2's west wall, left empty for now. It is marked with the `EasterEggSpot` attribute (Cave1.QuarryMarks).
- **Shape details:** terrace edges wobble by about 15% except near the haul road; each terrace's back wall rises and falls a few studs. There are three rock spurs, two rim overhangs, and a slumped stretch of terrace 3's west side, crossed by a plank bridge. The Quarry Floor has four boulders and a rock pillar.
- **Haul-road stretches stay level:** the flat stretches between ramps keep their terrace's height, so no lower level can open a hole beside the road.
- **Journal, in pit order** (zone n is on layer ⌈n/3⌉):
  - Rim: Crane Yard, First Cut, Sandstone Steps.
  - Terrace 2: Pulley Hall, Dusty Store, Timber Run.
  - Terrace 3: Waterfall Ledge, Lamp Gallery, Amber Seam.
  - Terrace 4: Old Sump, Echo Pit, Foreman's Ledge.
  - Floor: Quarry Floor, Bedrock Shelf, Root Cellar.
- **Hidden areas, notes and extras:**
  - Hidden area 1 is the crane cab on the rim, reached up the scaffolding challenge and across a plank walkway. Hidden area 2 is the room behind the waterfall, with its chest.
  - Notes: note 5 is in the site office, notes 1–3 are in the west galleries' end rooms on terraces 2–4, and note 4 is by the pool.
  - The Golden Duck sits on a scaffold plank and the easter egg hangs on the crane hook.
- **Pockets:** one per layer, behind a cracked wall:
  - the rim, in the north cliff;
  - terraces 2–4, in the end rooms of the east galleries;
  - the floor, in its east wall.
- **Areas:** one height band per layer across the whole pit, so standing on a terrace puts you in its layer. Cave 2's Area starts at its gate at the end of the floor tunnel.
- **Camp:** on the rim beside the mine entrance.
- **Walls:** uneven, layered Terrain rock (Slate and Rock with Sandstone bands). Terraces vary in width and have rockfall heaps and ledges.
- **Lighting:** bright sun in the pit; the galleries and the hidden room are darker, with warm lantern light.
- **Props:** stylised low-poly models from ModelLibrary or the free Creator Store (docs/assets.md). These include cranes, scaffolding, plank walkways and stairs, mine carts and rails along the haul road, dynamite crates, barrels, wheelbarrows, a drill rig, gallery supports and lanterns, safety fences on terrace edges, signposts, rubble, and bushes and small trees on the rim. No prop may block the haul road, the rocks in the walls or the spawn points.
- **Props** are built from parts in the low-poly style (docs/assets.md). The style-matching free models are generator-script ProceduralModels and were rejected.
- Built by `tools/studio/build_cave1_quarry.luau` (terrain), `build_cave1_world.luau` (Areas, gates, camp, waterfall, props), then `build_exploration.luau` and `place_nodes.luau` (both set to Cave 1 only). Rocks: about 145–285 wall spawns per layer, about 10% floor, and 12 in each pocket.

### Cave 2: Mossy Tunnels, the root maze

- **Shape:** a drowned, overgrown mine inside the mountain. It spans about 320 × 260 studs and descends 60 studs, from the Root Gate (−72) to Green Bedrock (−132). It is not a grid: mossy halls 30–60 studs across, joined by root tunnels at least 10 wide and 14 high. It sits beyond Cave 1's floor tunnel; Caves 3–12 were moved back to make room (see above).
- **The stream** is the backbone: 8 studs wide and about 1 deep, so it is walkable everywhere. It runs from the camp spring through every layer, drops over mossy steps, and widens into the Spring Pool, Still Water and the Old Well. The walking route follows one bank.
- **Entrance, the Root Gate:** Cave 1's tunnel turns green near the end, with roots, drips and green light. The gate is a timber door in a stone arch, sealed by roots, with a weathered "MOSSY TUNNELS" sign and a glowing crack above. Bought, the roots pull back against the pillars, the door swings open and the sign drops aside. Behind it, steps spiral down inside a giant hollow root, lit through bark gaps, to the camp.
- **Layers are halls at stepped floors** (one Area per hall group; the stream and steps join them):
  - **1 Root Maze (−84):** the camp and the Appraiser's stall in the root cradle; the Root Maze (4 × 3 lanes with forks, dead ends holding rocks, and a glowworm trail along the way out); Dripping Hall (stalactites, moss pillars, a broken cart); Glowworm Grotto.
  - **2 Fern Hollow (−96):** ferns and a light shaft through the roots; Puddle Walk (the duck's puddle); Lichen Wall, with a root curtain hiding a passage.
  - **3 Moss Stair (−104 to −112):** a stepped stream hall with two rope bridges; Tangle Bend (root arches); the Spring Pool.
  - **4 Rootknot Deep (−120):** house-thick root arches; Fungus Bank; Still Water (a deep pool to swim or skirt).
  - **5 Green Bedrock (−132):** hanging roots; Dark Loam; the Old Well chamber, 64 across, where the glowing Mother Root drinks from the well. The exit tunnel leaves it for a high ledge over Cave 3's gate.
- **Layer blockers:** a root curtain (2, the roots retract upward), a log jam (3), a fallen stone arch (4) and a rusted grate with roots (5, it swings open).
- **Journal:** zones as in the list above (zone n is on layer ⌈n/3⌉). Hidden area 1 is the room behind the root curtain east of the Lichen Wall, with a chest. Hidden area 2 is the frog's flooded cellar off the Old Well, reached along a ledge, with frogs and a chest. Notes: Glowworm Grotto (1), the Spring Pool bank (2), the talking mushroom's nook in Fern Hollow (3), Rootknot Deep (4), the exit ledge (5). The duck floats in a Puddle Walk puddle. "Escape the Root Maze" runs from the maze mouth by the camp to its far exit. The frog choir egg is not built: its spot is `EasterEggSpot` in `Cave2.CaveMarks`, a flooded alcove at Still Water.
- **Pockets:** one per layer, each a small room behind a cracked wall off the main route.
- **Lighting:** greener and darker with depth. Layer 1 has bark-gap and lantern light, layer 2 a sunbeam, the deeper layers glowing fungus and glowworms, and layer 5 the Mother Root's neon veins.
- **Props** are built from parts in the low-poly style (docs/assets.md): roots, ferns, mushrooms (one talking), fungus, boulders, root-eaten supports, lanterns, a broken cart, bridges, lily pads, frogs and the Appraiser's stall.
- Built by `tools/studio/build_cave2_tunnels.luau` (terrain and `Cave2.CaveMarks`) and `build_cave2_world.luau` (Areas, gates, camp, props), then `build_exploration.luau` (`mossContent`) and `place_nodes.luau` (both set to Cave 2 only). Rocks: 60–180 wall spawns per layer, about 10% floor, and 12 in each pocket; per-layer rock counts are unchanged. `tools/studio/check_cave2_route.luau` is the pathfinding and passage-size self-check.

### Cave 3: Crystal Caverns, the sleeping king's caverns

- **Shape:** a descending chain of natural caverns carved from noise-shaped terrain round the **Great Cavern** (about 220 by 150 studs and 145 high, centred on (−10, 690)). A 100-stud **Sleeping Dwarf King** (a blocky placeholder, `KingStatue`) sits on a throne carved into its north wall, facing south. The route visits the Great Cavern three times: across its upper rim at the start, along a shelf at his lap, and on its floor at his boots. No rings, no stairs, no straight walls; floors slope and undulate, ceilings vary and are hung with stalactites and crystal clusters.
- **The King is scenery.** He collides with nothing; a rock rim 14 tall round his throne keeps everyone off him, so the model can be swapped by its pivot.
- **Entrance, the Chime Gate:** Cave 2's exit tunnel turns pale and quartz-threaded and opens on a rim ledge (−130) with the King's face across the void. A crack splits the ledge from Echo Hall's mouth; seven tuned crystals stand across it with the "CRYSTAL CAVERNS" sign. Bought, the crystals ring a rising scale and lift away, and a faceted crystal bridge grows across the crack row by row.
- **Layers** (about 22 studs apart; each layer's blocker sits on the passage out of it):
  - **1 Echo Hall (−130, north-east):** a long, high gallery with selenite wands and the camp at its north end. The **Shard Bridge** (a ribbon of shards, some glowing) crosses a chasm to a rock spur over the Great Cavern at his shoulder. The **Prism Chamber**, a grotto in the east wall, holds the hanging prism, its beams and five singing crystals; played in order they open the vault behind it.
  - **2 Chime Gallery (−152, west):** reached by the **Glass Narrows**, a twisting crack lined with mirror crystal. A steep gallery of crystal flowstone hung with chimes, with the gem cutter's workshop. **Violet Hollow** (fluorite and iolite) has a glinting seam that leads to the split-open geode heart.
  - **3 Mirror Pool (−174):** a natural rock shelf halfway up the Great Cavern's south side, level with his lap: the still blue **Mirror Pool**, the **Quartz Forest** (the frozen duck) and the **Singing Ledge** with the view across the cavern.
  - **4 Refraction Deep (−196, east):** a tall, narrow cavern of leaning crystal columns where light beams tint the room. The **Halo Cave** has a ring of glowing crystal round its mouth; the **Crystal Throat** slopes down as a narrowing funnel with pale web patches.
  - **5 Prism Bedrock (−218):** the Great Cavern's floor among the throne's crystal roots and garnet seams. Two ramps round the throne drop to the **Hum Chamber** (−228, about 64 across) under the throne's rock.
- **Exit:** a warm, red-lit tunnel leaves the Hum Chamber and winds down to Cave 4's tube (−256).
- **Layer blockers:** a crystal lattice that rises into the roof (2), a selenite wall that cracks and slides apart (3), a fallen crystal that bursts (4), and a red-veined door in a ring of lit crystals that sinks (5).
- **Never fall past a layer:** every drop of 16 studs or more (every drop to another layer) has an invisible wall 28 tall; smaller drops inside a layer stay open. No layer can be reached except through its blocker.
- **Journal:**
  - Zones follow the list above.
  - Hidden area 1 is the Prism Chamber vault (singing crystals, a chest). It is the Echo Crystal place, `3.hidden.1`.
  - Hidden area 2 is the geode heart off Violet Hollow (a cracked wall, a chest); it is also layer 2's pocket.
  - There are five notes, and the duck is frozen in a crystal in the Quartz Forest.
  - "Cross the Shard Bridge clean" fails on a glowing tile.
  - The crown-reflection egg is not built: its spot is `EasterEggSpot` at the Mirror Pool's edge.
- **Pockets:** one per layer, each a short alcove behind a cracked wall.
- Built by `tools/studio/build_cave3_caverns.luau` (terrain, decks, invisible walls, Areas, gates and `Cave3.CaveMarks`) and `build_cave3_world.luau` (the King, the gate set pieces, the camp, crystals, stalactites and lights), then `build_exploration.luau` (`crystalContent`) and `place_nodes.luau` (both set to Cave 3 only). Per-layer rock counts are unchanged. `tools/studio/check_cave3_route.luau` is the self-check: the route, gates closed, passage size and slope, holes, the King and the layers.

### Cave 4: Magma Veins, the molten delta

- **Shape:** a dark cavern about 350 studs wide, five stages stepping down 20 studs each from Lava Falls (surface −254) to Burning Bedrock (−334), lit almost only by lava. The **Mother Vein** pours in over the dam and, from layer 2 on, splits into West, Middle and East veins that run down the stages side by side and fall over every cliff, then rejoin in a lava basin. Players walk the basalt ridges between the veins.
- **Entrance, the Slag Sluice:** Cave 3's exit tunnel becomes a ribbed lava tube whose cracks brighten toward an iron sluice in a dam of cooled lava. Bought, the sluice rises on its chains, the winch wheels turn, a surge of lava races down the Mother Vein from the grating, and the tube's cracks flare in a wave from the gate outward.
- **Main route, the Ridge Road:** the camp and Forge Ruins on the middle ridge, then down four stairs (14 wide, each blocker at its head). It crosses the middle vein on bridges in layers 2 and 3 and the Magma Deep lake on an iron causeway, and ends at the **Crucible**, a bowl 80 across with a rim of basalt teeth and a glowing core. A frosting exit tunnel leads on to Cave 5's gate.
- **Layers:**
  - **1 Lava Falls:** the falls, the camp, the Forge Ruins (anvils, furnaces, chimneys, bellows, the duck's fireproof bucket), and the rail causeway with its minecart over the Altar Pool to the obsidian altar on its island.
  - **2 Ash Run:** grey ash and drifting cinders in the west, cinder cones in Cinder Hall, and the Basalt Teeth hopping course over a lava pit.
  - **3 Ember Tunnels:** rock pillars and capillary lava under glass in the west, slag mounds in the Slag Pits, and smoke and glowing chimneys in the Smoke Gallery, at whose end is the sealed forge.
  - **4 Magma Deep:** the lava lake and its causeway, the black glass of Glass Shore (with the ruined cart track), and the yellow sulfur crystals and vents of Brimstone Hall.
  - **5 Burning Bedrock:** white-hot floor veins and ruby clusters, the **Core Vent**'s plume with its pink glow, and the Crucible.
- **Layer blockers:** an obsidian slab that shatters (2), a slag dam that crumbles (3), an iron portcullis that lifts in a basalt arch (4), and a fallen basalt column that splits apart (5).
- **Lava is scenery.** Every lava edge and cliff has a basalt curb with a glowing top and an invisible wall 20 studs tall; bridges and causeways have both on each side. Nothing damages.
- **Heat:** 18 green cooling pools (the camp's and 2 to 4 per stage), so no walkable spot is more than 141 studs from one. A warm, dim colour mood (client) covers the tube and the cavern.
- **Journal:**
  - Zones follow the list above.
  - Hidden area 1 is the obsidian altar chamber on the island (the Ember Heart, `4.hidden.1`).
  - Hidden area 2 is the sealed forge, layer 3's pocket behind a cooled-lava wall.
  - There is one note per stage; the duck is in the fireproof bucket.
  - "Lava-rock hopping course": touching the catch grating ends a run.
  - The marshmallow-stick egg is not built: its spot is `EasterEggSpot` by the small lava puddle off Cinder Hall.
- **Pockets:** one per stage, through the side walls.
- Built by `tools/studio/build_cave4_veins.luau` (terrain, every walkable part, curbs, lava and `Cave4.MagmaMarks`) and `build_cave4_world.luau` (Areas, the gates, the camp and props), then `build_exploration.luau` (`magmaContent`) and `place_nodes.luau` (both set to Cave 4 only). Per-layer rock counts are unchanged. `tools/studio/check_cave4_route.luau` is the self-check: the route, gates closed, lava, heat coverage and the layers.
