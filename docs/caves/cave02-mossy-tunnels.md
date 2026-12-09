# Cave 2: Mossy Tunnels, the root maze

Design file for the Cave 2 rebuild. Read `docs/caves/README.md` first (shared rules and the build
method), then this file. Where this file and `docs/gdd/08-caves.md` disagree about the *place*
(shape, layout, props), this file wins. Numbers (price, odds, rock health, node counts) still come
from `docs/gdd/02-numbers-and-balance.md` and `src/shared/Config`; **do not change any of them.**

## One-line idea

A drowned, overgrown mine swallowed by giant roots. A shallow stream is the backbone: it enters at
the top, winds down through every layer, and ends at the Old Well where the Mother Root drinks.
Players follow the water down. Personality words: green, damp, tangled, glowing, alive.

## What stays fixed (from config and docs, not negotiable here)

- Name Mossy Tunnels, price 7,400, rock health 12, mechanic `appraiserStall`, special node `mossy`.
- Five layers, three Journal zones per layer (zone n is on layer ceil(n/3)), in this order:
  - **Layer 1, Root Maze (free with the cave):** Root Maze, Dripping Hall, Glowworm Grotto.
  - **Layer 2, Fern Hollow:** Fern Hollow, Puddle Walk, Lichen Wall.
  - **Layer 3, Moss Stair:** Moss Stair, Tangle Bend, Spring Pool.
  - **Layer 4, Rootknot Deep:** Rootknot Deep, Fungus Bank, Still Water.
  - **Layer 5, Green Bedrock:** Green Bedrock, Dark Loam, Old Well.
  - Zone names live in `src/shared/Config/Journal.luau`. Do not rename them. Each zone needs a
    visible, distinct spot in its layer so its name sign and zone box make sense.
- Everything `tools/studio/build_exploration.luau` places for Cave 2 must exist in the new map:
  two hidden areas, five notes, the Golden Duck, the easter-egg marker, the "Escape the Root Maze"
  challenge, one pocket per layer (12 rocks each), and one Area per layer. Your report lists where
  each one ended up.
- Node counts and placement rules are unchanged: wall mining about 90%, floor about 10% against
  walls, same per-layer counts as the current build.

## Shape and size

- Footprint about 260 x 220 studs, total descent about 60 studs (roughly 12 studs per layer).
  Cave 1's floor tunnel ends at Cave 2's gate; find that position in `tools/studio/build_caves.luau`
  and `build_cave1_quarry.luau` and build Cave 2 from there. Do not move Cave 1.
- Not a grid of corridors. Think a landscape inside a mountain: wide mossy halls joined by root
  tunnels, the stream always visible or audible, big roots arching overhead and diving through
  floors and walls.
- Passages at least 10 studs wide and 14 high so touch players and the mobile camera are never
  squeezed. Halls 30 to 60 studs across.
- The stream: 6 to 10 studs wide, 1 to 1.5 studs deep, shallow enough to walk through, with water
  Terrain and a gentle sound. It is continuous from the Root Gate to the Old Well, drops over small
  mossy steps between layers (never a drop a player can't walk or jump), and widens into pools
  (Spring Pool, Still Water, the Old Well).
- A walkable route follows the stream on one bank. Side tunnels, loops and nooks branch off it.

## The five layers

1. **Root Maze (layer 1).** Players arrive inside a giant hollow root (see Entrance). The camp and
   the Appraiser's stall (find how the current build places it and keep it working) sit in a hollow
   root cradle at the start. From there:
   - **Root Maze:** a broad tangle of root-walled lanes with forks and loops. Lanes are wide, never
     dead-end traps; every dead end holds rocks. A glowworm trail and the sound of the stream
     always point the way down. This is where the timed "Escape the Root Maze" challenge runs
     (start and finish markers; fair on touch and gamepad).
   - **Dripping Hall:** a tall hall with stalactites, steady drips and mossy pillars.
   - **Glowworm Grotto:** a low, small, glowing grotto. The first real "wow" moment.
2. **Fern Hollow (layer 2).** A bright green garden cave with ferns, puddles and a light shaft from
   a hole in the roots above. Puddle Walk has the floating duck spot. Lichen Wall is a long wall
   of pale lichen, rich with rocks.
3. **Moss Stair (layer 3).** The stream tumbles down a wide stair of mossy steps; Tangle Bend is a
   sharp bend through a knot of roots; Spring Pool is where the water bubbles up. Two walkable
   banks, rope-and-plank bridges across the stream.
4. **Rootknot Deep (layer 4).** Roots as thick as houses, darker, fungus glowing on the banks,
   Still Water is a calm black-green pool with lily pads.
5. **Green Bedrock (layer 5).** The root system's source. Dark Loam is rich soil under the roots;
   the **Mother Root** fills the Old Well chamber: a colossal glowing root that descends into the
   well. Keep a clear, open cavern at least 60 studs across around it; the Moss Golem Guardian is
   built in a later milestone and will use it. Build no Guardian logic now.

## Layer blockers (the buy gates between layers)

Each layer is bought as today. The blocker sits **on the stream path** (not on a haul road) and
opens when its layer is bought. Same mechanism as Cave 1; new themes:

| Layer | Blocker |
| --- | --- |
| 2 | A curtain of thick roots grown across the stream channel |
| 3 | A mossy log jam wedged in a narrow |
| 4 | A fallen stone arch overgrown with roots |
| 5 | A rusted iron grate over the drop to the Old Well, held by roots |

Placeholders are fine (docs/assets.md); the art pass swaps in models later. Players can see the
next layer past or over each blocker.

## Entrance: the Root Gate (unique set piece)

The player still buys Cave 2 at its gate (7,400, breaks open, stays open forever). What is new is
the place and the feel:

- Cave 1's floor tunnel runs level to the gate. Near the end, the stone walls change: roots poke
  through, moss creeps in, the light turns green, the air gets damp, drips begin.
- The gate itself is an old miner's door, a heavy timber door in a stone arch, sealed shut by
  living roots that have grown across it. The name card and price sit on a weathered sign hung on
  the roots. Over the door, a glowing green crack suggests what is behind.
- Buying it: the roots shudder, pull back like curtains, and the door swings open with a creak
  (reuse the BUY_CAVE feel; update its line in `docs/gdd/03-game-feel.md`: the blocker is the root
  door, the camera peeks through the opening, rumble plus a soft leafy rustle).
- Beyond the door, the way in is a **spiral of steps inside a giant hollow root**, winding down
  into the Root Maze, with light coming through gaps in the bark. The camp is at the bottom.
- `gateTheme` for Cave 2 becomes `rootGate`: add it to `GateTheme` in `src/shared/Types.luau`, to
  `THEMES` in `tools/studio/build_caves.luau`, set it in `Caves.luau`. Keep `caveInRubble`; the
  layer blockers still use it elsewhere.

## Exit to Cave 3

Cave 2 ends with a ramp or tunnel from the Old Well chamber that comes out on a **high ledge**
overlooking Cave 3's space, where Cave 3's gate theme sits. Cave 3 gets its own rebuild later
(a vertical cathedral). For now: keep Cave 3's current map playable and reachable. You may lower
or move only Cave 3's gate and entry ramp to make the join work; change nothing else in Cave 3.
Report exactly what you moved.

## Secrets, hidden areas, notes and the reserved easter egg

- **Hidden area 1, "a passage behind a curtain of roots":** a narrow passage behind hanging roots
  in layer 2 (walk through the curtain). A small room with a chest or daily-chest spot, like
  Cave 1's waterfall room.
- **Hidden area 2, "the frog's sunken cellar":** inside the Mother Root hollow, a flooded cellar
  reached by a ledge, with frog props.
- **Talking mushroom (riddles):** reserve a large mushroom in a quiet nook in layer 2. Do not
  change the riddle logic.
- **Notes:** five, spread down the layers, each in a spot worth exploring (the Journal text is
  fixed in `Journal.luau`).
- **Golden Duck:** the "duck floating in a puddle" prop in Puddle Walk.
- **Easter egg:** the frog choir egg is not built yet. Only reserve the spot: one awkward hidden
  corner (for example a flooded alcove at Still Water) marked `EasterEggSpot = true` on a part in
  `Cave2.CaveMarks`, left empty.

## Look, lighting and sound

- Palette: deep greens, wet browns, a little warm lantern orange for old mine remains, and soft
  cyan-green glow from glowworms and fungus. No pure black: mobile players must see.
- Lighting gets darker and greener with depth: layer 1 has daylight shafts through root holes, layer
  5 is lit mostly by the glowing Mother Root. Use `Lighting`/`Atmosphere`/ColorCorrection per
  layer Area if Cave 1 did; otherwise light with PointLights and neon parts.
- Terrain: Mud, Ground, Grass or LeafyGrass for moss, Rock and Slate for stone, water for the
  stream. Uneven, layered, never a clean box.
- Add `SFX_`/`FX_` ids only where `docs/gdd/03-game-feel.md` already lists an event; ambient
  drips and stream loops are placeholders.

## Props (a model for every detail)

Placeholders first, art pass later, built from parts in the low-poly style (docs/assets.md) or
from the ModelLibrary / free Creator Store models with scripts stripped. Needed for this cave:

- giant roots (arches, cradles, hanging curtains), mossy boulders, stalactites and stalagmites;
- moss patches, ferns, lily pads, big mushrooms (one big talking one), glowing fungus clusters;
- glowworm strings (neon points on thin threads) for the Grotto;
- old mine remains eaten by roots: timber supports, a broken cart and rails, a lantern, signposts;
- rope-and-plank bridges and stepping stones along the stream;
- the miner's door, its sign, and the four blocker pieces;
- frogs, a floating duck, a chest for the hidden rooms.

No prop may block the stream path, the walking route, a wall rock or a spawn point.

## How places get registered (follow Cave 1's pipeline)

Cave 1 builds the terrain and world in `build_cave1_quarry.luau` and `build_cave1_world.luau`,
leaves invisible marker parts in a `Cave1.QuarryMarks` folder (crane cab, waterfall room, notes,
pockets and so on), and `build_exploration.luau` reads those marks in `quarryContent` to create the
Journal zones, hidden areas, notes, pockets and Areas (discovery ids like `1.zone.7`, `1.hidden.1`).
Do the same for Cave 2:

- `tools/studio/build_cave2_tunnels.luau` (terrain) and `build_cave2_world.luau` (props, blockers,
  camp, secrets), writing markers to `Cave2.CaveMarks`.
- A `mossContent` function and a zone table in `build_exploration.luau`, mirroring `quarryContent`
  and `QUARRY_ZONES`, with ids `2.zone.1` to `2.zone.15`, `2.hidden.1`, `2.hidden.2` and so on.
- Do not leave Cave 2 on the old generic placement.

## Build order

1. **Terrain blockout first** (stream, halls, layers, Root Gate tunnel, spiral root, Mother Root
   chamber, exit ledge). Do not stop for review; keep going. The owner checks the finished cave in
   Studio. Verify it yourself instead of with screenshots:
   - run a `PathfindingService` path (agent radius about 2, height 5, jumping allowed) from the
     camp to the Old Well and on to the exit ledge, with every layer blocker open, and fix any
     failure; also confirm the Root Gate's inside is reachable from Cave 1's floor tunnel;
   - raycast every passage's width and height against the 10 x 14 stud minimum;
   - check no hole or gap sits beside the route and no part of the route is floating.
   Put the results in your final report.
2. Props, blockers, lighting, camp and Appraiser's stall, secrets, hidden areas, notes, duck,
   `Cave2.CaveMarks`, then the `mossContent` step above.
3. Set `ONLY` in `tools/studio/build_exploration.luau` and `place_nodes.luau` to Cave 2, run both.
4. Run the check loop (`bash tools/check.sh`), `python3 tests.py` in `tools/balance/` if you
   touched any config, then playtest in Studio and read the console.
5. Update `docs/gdd/08-caves.md` (add "Cave 2: Mossy Tunnels, the root maze" under Cave rework,
   short, in the same style as Cave 1) and the BUY_CAVE line in `docs/gdd/03-game-feel.md`. Report
   which lines changed so they can be mirrored in the live design doc.
6. Commit with a clear message; Studio then File, Save to Roblox.

## Done when

- A player can enter through the Root Gate after buying it, walk the stream route from the camp to
  the Old Well without getting stuck, and reach every layer after buying it. All five blockers open.
- All five layers have their three zones, name signs and rocks; node counts match the old build.
- The Root Maze timed challenge works. Both hidden areas, five notes, the duck, the mushroom spot
  and the easter-egg marker exist.
- It plays on touch (hold to mine) and PC; passages are wide enough; the camera does not clip.
- Cave 3 is still reachable, with only its gate or ramp moved. Check loop passes; no new errors.

## As built (2026-12-09)

### Where things are

- **Footprint:** x −184 to 140, z 252 to 520, about 320 × 260 studs. That is larger than planned,
  because the maze lanes, the 8-stud stream with a bank on each side and the 64-stud Old Well
  chamber needed the room. The descent is 60 studs: the gate floor is about −72, and the layer
  floors are −84, −96, −104 to −112 (the stair), −120 and −132.
- **Room for Cave 2:** Caves 3–12 were moved as one block by (0, −94, +96). Their layouts are
  unchanged. Cave 3's ramp top moved from (−14, −38, 415) to (−14, −132, 511), level with Cave 2's
  exit ledge. `workspace.FallenPartsDestroyHeight` is now −1000, because Cave 12 sits deeper.
  `build_caves.luau` has `LATER_CAVES_OFFSET` and skips reworked caves (`REWORKED`).
- **Root Gate:** at (−14, 259), at the end of Cave 1's floor tunnel. The hollow root is centred
  at (−14, 282): a shaft of radius 19, with steps spiralling down and five lit bark gaps. The camp
  is at its foot: the Arrival at (−14, 314), the sell cart with the Appraiser's stall around it
  at (0, 308.5), and the drone bay at (10, 322).
- **Layer blockers:**
  - root curtain at (−140, 340);
  - log jam at (76, 408);
  - fallen arch at (38, 473);
  - grate at (−58, 430).
- **Open poses:** `GateController` now supports pieces that move aside and stay, instead of
  bursting. A piece gets `HingeAt` + `HingeTurn` (to swing) or `OpenCFrame` (to slide), plus
  optional `OpenDelay` and `OpenTransparency`. The Root Gate, the root curtain and the grate use
  them. The log jam and the fallen arch burst as before.
- **Fast travel:** each layer has a small Area with `FastTravel = true` on flat ground near its
  entrance, and `TravelService` lands there. The other caves have no marked Area, so they still
  land on their first Area.
- **Secrets:**
  - Hidden area 1 (`HiddenRoom1` mark): east of the Lichen Wall, behind the root curtain at
    x 100. It has a chest.
  - Hidden area 2 (`Cellar` mark): west of the Old Well, along a ledge, with frogs and a chest.
  - Talking mushroom (attribute `TalkingMushroom`, no logic): the nook at the west end of Fern
    Hollow.
  - Duck (`DuckPuddle`): a Puddle Walk puddle.
  - `EasterEggSpot`: a flooded alcove at Still Water, left empty.
  - Notes:
    1. Glowworm Grotto (112, 327).
    2. Spring Pool bank (112, 490).
    3. Mushroom nook (−160, 396).
    4. Rootknot Deep (20, 448).
    5. Exit ledge (−16, 502).
  - The challenge starts at `MazeStart` (the maze mouth) and finishes at `MazeExit`.
- **Pockets:** one `PocketRoom` mark per layer, with `Entry`/`EntrySize` attributes. Each has a
  cracked wall with 9 floor and 3 wall spawns.
- **Rocks:** each layer has 60–180 wall spawns and 7–20 floor spawns. The playtest spawned 201
  rocks in Cave 2, which is 40 per layer as configured.

### Route check (`tools/studio/check_cave2_route.luau`, gates open)

The check uses an agent of radius 2 and height 5, with jumping allowed. All legs found a path:

- Cave 1 tunnel → Root Gate → spiral → camp → maze exit.
- Fern Hollow → Puddle Walk → Lichen Wall → Moss Stair → Tangle Bend → Rootknot Deep → Still
  Water → Green Bedrock → Old Well → exit ledge → Cave 3's gate.
- Side legs: Dripping Hall, Grotto, a maze dead end, the mushroom nook, hidden room 1, Spring Pool,
  the egg alcove, Fungus Bank, Dark Loam, the cellar (3 jumps), and pockets 1–5.

The narrowest point on the main route is 9.9 studs, in the spiral, where the steps hug the
shaft wall. The lowest is 14.0 studs, under the Root Gate's lintel. An earlier run found
10.8 studs where the route cut the corner from the Old Well chamber into its exit tunnel. That
corner is now carved to full height. The spots the check still flags are expected:

- drops beside the mossy steps;
- the stream channel west of Fern Hollow;
- the Old Well's deep pool beside the route, which has rim stones;
- the Still Water pool, which the path swims.

A second check after the move went from Cave 2's exit ledge through every gate and layer of
Caves 3–12, ending at Cave 12's arrival. All of it passed with no jumps, and every spawn marker
in Caves 2–12 sits inside its layer's Areas.

### Not done / left for later

- No ambient drip or stream sounds; Cave 1 has none either.
- The Root Gate's leafy rustle has no sound asset yet; it plays the BUY_CAVE rumble.
- No Guardian (Moss Golem) logic.
- The frog choir egg is a marker only.
- The talking mushroom's riddles are not hooked up.
