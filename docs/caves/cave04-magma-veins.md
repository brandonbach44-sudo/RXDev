# Cave 4: Magma Veins, the molten delta

Design file for the Cave 4 rebuild. Read `docs/caves/README.md` first (shared rules and the build
method), then this file, then `docs/caves/cave03-crystal-caverns.md` (its "As built" section says
where the exit tunnel and Cave 4's gate are now). Where this file and `docs/gdd/08-caves.md`
disagree about the *place*, this file wins. Numbers (price, odds, rock health, node counts, heat
numbers) still come from `docs/gdd/02-numbers-and-balance.md` and `src/shared/Config`; **do not change
any of them.** Do not change the gem list either: a gem overhaul is being designed separately.

## One-line idea

A **dark** volcanic cave where the only light is lava. A great river of molten rock, the **Mother
Vein**, pours in at the top and splits into glowing veins that spread down through five stages like a
river delta in reverse, then rejoin in a bowl of white-hot rock called the Crucible. Players walk
cooled-basalt ridges and iron causeways between the veins, mining black rock cracked with orange,
and race from one green cooling pool to the next as the heat builds. Personality words: dark,
molten, ashen, roaring, dangerous-looking but fair.

Where the other caves differ: Cave 1 is an open pit under the sky, Cave 2 is a green stream maze,
Cave 3 is a sealed glowing dome with a sleeping king. Cave 4 is **wide, low and dark, a branching
network lit from below**: from the air it looks like the veins of a leaf, glowing red on black.

## What stays fixed (config and docs)

- Name Magma Veins, price 680,000, rock health 80, recommended pickaxe Iron, value multiplier x30,
  top tier Legendary, mechanic `heat`, special node `lava`, `gateTheme` `cooledLava`.
- **Heat** (`Config/Exploration.luau` and `MechanicService.luau`): heat fills over 90 seconds in the
  cave and slows walking and swings 30%; a part tagged `CoolPool` empties it in about 2 seconds
  (the pools are green); lava nodes add heat when hit; the Ember Heart charm removes heat. Read how
  `MechanicService` finds a `CoolPool` (reach, tag) and how `build_exploration.luau` places them
  now, and keep all of it working. Do not change any heat numbers.
- Gems: Obsidian, Basalt Glass (Common), Carnelian, Fire Agate (Uncommon), Sunstone (Rare), Ruby,
  Spinel (Epic, Spinel is Prized), Magmaheart (Legendary). Colours and looks are in
  `src/shared/Config/Gems.luau`; the cave is built around them (see Gems and the look).
- Five layers, three Journal zones per layer (zone n is on layer ceil(n/3)), names fixed in
  `src/shared/Config/Journal.luau`:
  - **Layer 1, Lava Falls (free with the cave):** Lava Falls, Forge Ruins, Obsidian Altar.
  - **Layer 2, Ash Run:** Ash Run, Cinder Hall, Basalt Teeth.
  - **Layer 3, Ember Tunnels:** Ember Tunnels, Slag Pits, Smoke Gallery.
  - **Layer 4, Magma Deep:** Magma Deep, Glass Shore, Brimstone Hall.
  - **Layer 5, Burning Bedrock:** Burning Bedrock, Core Vent, The Crucible.
  - Do not rename zones. Each needs a visible, distinct spot in its layer.
- Everything the Journal and `build_exploration.luau` expect for Cave 4 must exist: hidden areas
  "The obsidian altar" and "The sealed forge", five notes, the duck in a fireproof bucket, the
  marshmallow-stick easter-egg marker, the "Lava-rock hopping course" challenge, one pocket per layer
  (12 rocks each) and one Area per layer.
- The **Ember Heart** charm comes from the obsidian altar (`docs/gdd/10-equipment.md`). Find how it is
  granted now (grep it); keep it working. The **Obsidian Tear** secret gem (Magma Fang equipped with
  the heat meter full) and the **Magma Worm** Guardian (a later milestone) are not built here, but the
  cave must leave room for them: no Guardian logic now.
- Node counts and placement rules are unchanged (wall mining about 90%, floor about 10% against
  walls, same per-layer counts as today). Rocks look like black rock cracked with orange. Lava
  nodes stay the special node.

## Shape and size

- A cavern roughly 340 studs wide and 300 long, 5 layers stepping down about 100 studs in total
  (about 20 per layer), ceiling 50 to 70 studs above each stage's floor. It starts at the cave's gate at
  the end of Cave 3's exit tunnel (find it from the Cave 3 "As built" section) and runs south. If it
  needs more room than the gap before Cave 5, move Caves 5 to 12 back as one block with one offset,
  exactly as Caves 3 to 12 were moved before. `build_caves.luau` applies the offset and must skip
  Caves 1 to 4 on a rerun. Report the offset.
- **The delta.** The Mother Vein enters at the north through the Lava Falls and runs south. At each
  stage it splits into a **West, Middle and East vein** that run side by side, are crossed by
  bridges, and rejoin at the bottom. Between the veins are long **basalt ridges** (islands) where the
  players walk and mine. Lava falls, about 20 studs high, connect each stage to the next, with
  a stair or ramp beside each.

```
                 NORTH: Cave 3 exit tunnel (red-lit, warm)
                                  |
                           [ SLUICE GATE ]   (buy Cave 4)
                                  |
   L1  Lava Falls: the Mother Vein pours in from a notch in the north wall
          West ridge        Forge Ruins + camp (middle ridge)        East ridge
                                  |                          rail causeway ----> OBSIDIAN ALTAR island
         ======= veins split: West vein | Middle vein | East vein =======
   L2   Ash Run (W)         Cinder Hall (M)             Basalt Teeth hopping course (E)
   L3   Ember Tunnels (W)   Slag Pits (M, cool pool)    Smoke Gallery (E) -> the sealed forge
   L4   Glass Shore (W)     MAGMA DEEP (M, a broad lava lake with islands)    Brimstone Hall (E)
   L5   Burning Bedrock ---> Core Vent ---> THE CRUCIBLE (every vein rejoins, Magma Worm arena)
                                  |
                    exit tunnel to Cave 5's gate, frost on the walls
```

- **Main route: the Ridge Road.** One continuous causeway on the middle ridge from the camp down
  through every layer, crossing the veins on bridges. Each layer's blocker is on the Ridge Road at the
  head of the stair beside that stage's lava fall. The West and East ridges are loops and side trips
  reached by bridges, never the only way.
- **Lava is scenery, never a path.** Lava rivers and pools are visual (`Neon`, cracked-lava
  Terrain, animated or tinted parts); nothing damages or kills. Every lava edge has a basalt
  curb plus an invisible collision wall taller than any jump the game allows (default about 7 studs,
  so at least 20 tall), and every bridge has side walls, so a player can never enter lava or reach a
  lower layer without its blocker. Verify with raycasts and pathfinding.
- **Cooling pools.** Green `CoolPool` pools at: the camp, and at least two per layer in open mining
  areas, spaced so that no point on the main route or in a mining area is more than about 150 studs
  from a pool (heat fills in 90 seconds). The pools are the cave's green oases: shallow, glowing, with
  steam where they meet hot rock.
- Passages and bridges at least 10 studs wide and 14 high; touch and gamepad work everywhere. The
  cavern is open and wide, so the real narrow points are the bridges and the tubes.

## Entrance: the Slag Sluice (unique set piece)

Players still buy Cave 4 at its gate (680,000, then it stays open forever). The way in is unlike
Cave 1 (open pit), Cave 2 (the root door) and Cave 3 (the growing bridge):

- Cave 3's exit tunnel is already warm and red. Continue it as a long, narrow **lava tube**:
  ribbed black walls, hairline orange cracks that get thicker and brighter as you walk (the
  "veins"), heat haze, drifting embers, a low rumble and a slow pulse of light that travels along the
  cracks toward the gate like a heartbeat. No view of the cave yet.
- The tube ends at the **Slag Sluice**: a heavy dwarven iron sluice gate set in a dam of cooled
  lava (black crust with glowing cracks) that holds back the Mother Vein. Chains, a winch wheel,
  and a scorched iron sign with the name card and price. Orange light leaks through the gaps.
- Buying it: the winches clank, the sluice rises on its chains (reuse the gate "open pose" from
  Caves 2 and 3), a **surge of glowing lava** rushes through a channel under the grating beside the
  path and races away down the first vein, embers burst, a hot wind pushes past (a brief warm tint
  and light camera shake, never strobing), and the cracks in the tube **flare brighter in a wave**
  from the gate outward. The camera follows the surge out to the first view: the Lava Falls, the
  Forge Ruins and the glowing delta ahead. That reveal after a dim, claustrophobic tube is the
  moment.
- Only the gate pieces and the entrance's surge and flare animate; the rest of the cave is lit
  the same way for everyone. Gate theme stays `cooledLava`. Update the BUY_CAVE row in
  `docs/gdd/03-game-feel.md` (the sluice rises, the lava surges through, the veins flare; add a
  heat-wind and clank sound note; no sound asset yet is fine).
- Once open, the player walks out of the dam doorway onto a cooled-crust causeway toward the camp. The
  lava surge channel stays, running as the Mother Vein beside the path, behind curbs.

## Layers (each its own personality)

1. **Lava Falls (layer 1, free with the cave).** The first stage, a wide dark hall around the foot
   of the Lava Falls: a thundering curtain of lava from a notch in the north wall into the first
   basin.
   - **Lava Falls:** the entrance hall by the falls, with a ledge path that passes behind a thin
     sheet of lava (visual only, never touching it). Camp and sell cart at the foot of the falls on the
     middle ridge, with a cooling pool (keep selling and any camp function working).
   - **Forge Ruins:** a dwarven forge-town on the middle ridge: iron frames, anvils, chimneys,
     bellows, cold furnaces, a fireproof bucket with the **duck** in it, an anvil that is still
     faintly warm (note 1).
   - **Obsidian Altar:** an island in a lava pool on the east side, reached by an iron **rail
     causeway** over the lava from the Forge Ruins (a minecart sits at the platform as a prop; riding
     is not built, the causeway is walkable and wide). The hidden altar chamber (hidden area 1)
     is a small domed room of black glass on the island, with the altar and the Ember Heart source.
2. **Ash Run (layer 2).** A grey, soft-ground stage buried in ash, lit by cinder cones.
   - **Ash Run:** long ash dunes between ridges, drifting ash and ember specks; a cooling pool at the
     far end of the run.
   - **Cinder Hall:** a hall of glowing cinder cones and bronze shimmer.
   - **Basalt Teeth:** a field of tall hexagonal basalt columns of different heights. The
     **lava-rock hopping course** (the challenge) crosses it by hopping columns over a lava pool
     (start and finish markers, readable on touch and gamepad, never required to progress, with a
     catch ledge so a missed hop returns the player to the start without leaving the layer).
3. **Ember Tunnels (layer 3).** The veins narrow into lava tubes.
   - **Ember Tunnels:** a cluster of branching tubes with lava trickling in channels along the
     floors (the capillaries), rock-rich walls and lava nodes.
   - **Slag Pits:** pits of cooling slag, mottled black and orange, with a cooling pool and the
     lava-node cluster.
   - **Smoke Gallery:** a long gallery filled with drifting smoke (use fog in the area, never so thick
     that mobile players lose the route), chimneys glowing overhead. The **sealed forge** (hidden area 2)
     is a dwarven foundry vault behind a cooled-lava wall at its far end, opened by breaking its cracked
     wall like a pocket (no new game logic).
4. **Magma Deep (layer 4).** The deepest open stage.
   - **Magma Deep:** the broad lava lake in the middle, with islands, the Ridge Road crossing on a long
     iron causeway, lava falls feeding it. A cooling pool on each shore.
   - **Glass Shore:** the west shore, a beach of black obsidian glass, very reflective and glinting
     (and a ruined second cart track whose note tells of the altar, note 4).
   - **Brimstone Hall:** the east hall, yellow sulfur crystals and vents, a sharp colour change from
     the red and black.
5. **Burning Bedrock (layer 5).** The floor itself glows.
   - **Burning Bedrock:** white-hot veins in black rock, heat haze over the whole stage.
   - **Core Vent:** a roaring vent in the floor with a column of glowing lava rising to the ceiling
     and a pale-pink glow around it (the Spinel's hint). Safe to approach; the curbs hold.
   - **The Crucible:** a huge bowl, at least 60 studs across, open and flat-floored, where every vein
     rejoins; a giant glowing core in the middle (the Magmaheart's home). The Magma Worm Guardian
     arrives in a later milestone and will use it. Build no Guardian logic now.

## Layer blockers (the buy gates between layers)

Each layer is bought as today. The blocker sits on the Ridge Road at the head of the stair beside
that stage's lava fall, and opens when its layer is bought. Same mechanism as Caves 1 to 3; new
themes, all of fire and metal:

| Layer | Blocker |
| --- | --- |
| 2 | A black obsidian slab that cracks and shatters |
| 3 | A slag dam of cooled lava with glowing cracks that crumbles |
| 4 | An iron portcullis in a basalt arch that lifts on chains |
| 5 | A fallen giant basalt column that splits in two |

Placeholders are fine. Players can see the next stage's glow past or over each blocker.

## Exit to Cave 5

From the Crucible a short tunnel leaves south to Cave 5's gate. As you walk it, the glow cools,
frost forms on the walls, and steam rises where the cold meets the heat ("below the fire, everything
turns to ice"). Cave 5 keeps its current map until its turn; only its gate or entry ramp may move
to make the join work. Report exactly what moved.

## Secrets, notes and the reserved easter egg

- **Hidden area 1: the obsidian altar** (island chamber) and **hidden area 2: the sealed forge**
  (vault behind a cooled-lava wall). Each has a chest or daily-chest spot like earlier caves.
- **Notes (five), spread down the layers:** the warm-anvil note in the Forge Ruins (layer 1), the
  "heat slows my arms, I cool my hands in the green pools" note by a cooling pool in Ash Run (layer 2),
  the lava-nodes-pay-double note in the Slag Pits (layer 3), the "a cart track crosses the lava" note at
  the ruined track on Glass Shore (layer 4) and the "below the fire, everything turns to ice" note at the
  start of the exit tunnel (layer 5). Text is fixed in `Journal.luau`.
- **Duck:** in a fireproof iron bucket in the Forge Ruins.
- **Easter egg (not built yet):** the marshmallow stick. Only reserve the spot: a small ledge by a
  lava pool in a hard-to-spot corner (for example off Cinder Hall) marked `EasterEggSpot = true` on a
  part in `Cave4.MagmaMarks`, left empty.

## Gems and the look

The cave is built from its gems, not decorated afterward. The palette is **black, deep orange-red
and bronze**, with two surprises: **sulfur yellow** in Brimstone Hall and a **pale pink glow** at the
Core Vent.

| Gem | In the cave |
| --- | --- |
| Obsidian | Glossy black glass: Glass Shore, the altar chamber, curbs and bridges |
| Basalt Glass | The cooled crust everywhere: dark rock with glowing orange cracks |
| Carnelian | Orange-red stone around the Forge Ruins and cinder cones |
| Fire Agate | Bronze shimmer on the walls of Cinder Hall and Ash Run (colour-shift parts) |
| Sunstone | Copper glitter flecks in the walls of Brimstone Hall and Basalt Teeth |
| Ruby | Cherry-red crystal clusters in Burning Bedrock and the Crucible |
| Spinel | A rare hot-pink glow around the Core Vent and its deepest rocks |
| Magmaheart | The glowing core in the Crucible and the heart of the Core Vent |

**Dark but readable.** Lava, glowing cracks, Neon parts and embers are the light sources; keep
Lighting brightness and ambient low (a dim warm ambient so geometry never goes pure black; mobile
players must see the route), a warm-red `ColorCorrection`, heat haze over the hottest stages, ash and ember
particles, and `Atmosphere` for smoke. Use Neon parts for most glow and PointLights only at key
spots with shadows off, so the cave runs on mobile. Do not flash or strobe. Terrain materials:
Basalt, Slate and Rock for walls, CrackedLava for lava and the floor veins, Ground and Mud for ash.
Keep the part count comparable to Cave 3 without the rock markers (report how many you added).

## Props (a model for every detail)

Placeholders first, built from parts in the low-poly style (docs/assets.md), or ModelLibrary / free
Creator Store models with scripts stripped. Needed: the Mother Vein and Lava Falls (layered neon
sheets and particles), hexagonal basalt columns (a few rotated blocks each, or a stripped
Creator Store basalt column), the Slag Sluice (gate, chains, winch, sign), iron bridges and causeways
with glowing curbs, the rail causeway, track and a cart, the forge-town set (anvils, furnaces,
bellows, chimneys, iron frames, a fireproof bucket and duck), obsidian glass slabs and shards, cinder
cones, slag mounds, sulfur crystals and vents, steam and smoke emitters, lava nodes, the green cooling
pools, the Crucible core and Core Vent plume, the four blockers, the altar and its chamber, and chests
for the hidden rooms. No prop may block a bridge, a stair, a wall rock or a spawn point.

## How places get registered

Follow Caves 1 to 3: `tools/studio/build_cave4_veins.luau` (terrain and structure) and
`build_cave4_world.luau` (props, blockers, camp, secrets), markers in `Cave4.MagmaMarks`, a
`magmaContent` function and zone table in `build_exploration.luau` (ids `4.zone.1` to `4.zone.15`,
`4.hidden.1`, `4.hidden.2`, ...), CoolPools placed from marks and tagged `CoolPool`, then `ONLY` to
Cave 4 in `build_exploration.luau` and `place_nodes.luau`. Do not rerun anything that deletes Layer
folders, spawn points or pockets, and do not let `build_caves.luau` wipe Caves 1 to 4.

## Build order

1. Terrain and structure first (the tube, the gate site, the delta with its veins and ridges, the
   Ridge Road, bridges, stairs, the lava falls, the Crucible, the exit tunnel). Do not stop for
   review; keep going. Self-check instead of screenshots, in a `tools/studio/check_cave4_route.luau`:
   - a `PathfindingService` path (radius about 2, height 5, jumping allowed) from Cave 3's exit tunnel
     through the Slag Sluice, down the Ridge Road and every layer with all blockers open, to the
     Crucible and on to Cave 5's gate; and every side trip (the altar causeway, both hidden areas,
     the hopping course, the three ridges, all pockets);
   - with one blocker closed and the rest open, no path past it (no bridge, ridge or stair shortcut);
   - raycast every lava edge and bridge for curbs and invisible walls (nobody can enter lava or
     reach a lower layer);
   - raycast passage widths and heights against 10 x 14;
   - **heat coverage:** every point on the main route and every mining area is within about 150
     studs of a `CoolPool` that `MechanicService` would accept;
   - every Area, spawn point and pocket sits in its layer.
2. Props, blockers, lighting, camp, secrets, hidden areas, notes, duck and `Cave4.MagmaMarks`, then
   `magmaContent` and the CoolPools.
3. `ONLY` to Cave 4, run `build_exploration.luau` and `place_nodes.luau` per layer if a call is too
   long.
4. `bash tools/check.sh`; `python3 tests.py` in `tools/balance/` if you touched any config; playtest
   in Studio (with heat building and a cooling pool resetting it) and read the console.
5. Update `docs/gdd/08-caves.md` (a "Cave 4: Magma Veins, the molten delta" section under Cave
   rework, short, in the same style as Caves 1 to 3), the BUY_CAVE row in `docs/gdd/03-game-feel.md`
   and the Cave 4 props table in `docs/assets.md`; mark Cave 4 built in `docs/caves/README.md` and add
   an "As built" section here. Report which doc lines changed so they can be mirrored in the live
   design doc.
6. Commit with a clear message and push; Studio then File, Save to Roblox.

## Done when

- After buying it, a player walks out of the Slag Sluice, follows the Ridge Road through all five
  stages (buying each blocker) to the Crucible and on to Cave 5's gate; every blocker opens.
- Nobody can enter lava or skip a layer; every spot in the cave is within reach of a cooling pool and
  the heat mechanic works as before.
- All five layers have their three zones, name signs and rocks; node counts match the old build; lava
  nodes read clearly.
- The hopping course, both hidden areas (with the Ember Heart source working), five notes, the duck
  and the egg marker exist.
- It is dark but readable on mobile; it plays on touch (hold to mine) and PC; no new console errors;
  the check loop passes.

## As built (2026-12-09)

### Where things are

x runs east, z runs away from Cave 3. The design's "north" is −z (toward Cave 3) and its "south"
is +z (toward Cave 5). Heights are walking surfaces.

- **Caves 5 to 12 moved** as one block by **(22, −56, 376)** (`tools/studio/move_caves_5_12.luau`,
  7,439 parts; `build_caves.luau` carries the same offset as `CAVE5_OFFSET` and now skips Caves 1
  to 4). Cave 5's ramp top went from (−14, −279.8, 1014.5) to (8, −335.8, 1390.5), the end of
  Cave 4's exit tunnel. Nothing else in Cave 5 changed.
- **The tube:** Cave 3's exit tunnel carries on 20 wide on a part floor at −256 (level with Cave
  3's `ExitFloor`) from z 876. Ribbed walls, cracks that brighten toward the gate, embers, a low
  rumble. The **Slag Sluice** (`Cave4.Gate`, 21 × 22) stands at z 941 in the dam. Past it a ramp
  rises 2 studs to the cavern.
- **Stages,** x −168..184, ceilings about 60 up. Every cliff line is on the 4-stud voxel grid.

  | Stage | z | Surface |
  | --- | --- | --- |
  | L1 Lava Falls | 944..1032 | −254 |
  | L2 Ash Run | 1032..1100 | −274 |
  | L3 Ember Tunnels | 1100..1172 | −294 |
  | L4 Magma Deep | 1172..1244 | −314 |
  | L5 Burning Bedrock | 1244..1352 (z 1244..1270 is the lava basin) | −334 |

- **Veins:**
  - The Mother Vein (x −2..16) pours from a notch over the dam and runs down L1.
  - From L2 to L4 there are the West (x −98..−80), Middle (−2..16) and East (94..112) veins, falling
    over every cliff into the next stage and finally into the L5 basin.
  - L1 has the Altar Pool (x 40..184, z 962..1018) round the island (r 18 at (108, 990)).
  - L4's middle vein widens into the Magma Deep lake (x −36..40, z 1182..1232) with two rock islets.
  - L5 has the Core Vent (r 7 at (130, 1316)) with its plume and pink glow.
  - Lava is Neon parts in trenches 4 deep with a CrackedLava bed; nothing damages.
- **The Ridge Road:**
  - Camp at (−50, 966), then the Forge Ruins.
  - Stair 1 (x −60..−46), the L2 middle bridge, stair 2 (50..64), the L3 middle bridge, stair 3
    (−76..−62), the Magma Deep iron causeway (z 1199..1213), and stair 4 (50..64) over the basin.
  - The Crucible (a bowl r 40 at (8, 1312) with a rim of basalt teeth and the core on a pedestal),
    then the exit tunnel (x 0..16) to Cave 5, frosting over as it goes.
  - Stairs are 14 wide and 44 long. Each blocker stands at the head of its stair.
- **Side trips:**
  - The rail causeway (z 983..997, with track and a minecart) from the Forge Ruins over the Mother
    Vein and the Altar Pool to the island.
  - West and east bridges on L2 to L4 (14 wide).
- **Blockers:** an obsidian slab that shatters (2), a slag dam that crumbles (3), an iron
  portcullis in a basalt arch that lifts (4), and a fallen basalt column that splits and slides
  apart (5).
- **Secrets:**
  - Hidden 1 is the obsidian altar chamber on the island: a ring of black glass walls with a dome,
    the doorway facing south, the altar, the Ember Heart source and a chest. Discovering it grants
    the Ember Heart as before.
  - Hidden 2 is the sealed forge, L3's pocket room off the east wall at z 1135. Break the
    cooled-lava wall to get in; it has a foundry crucible, a mould, an anvil and a chest.
  - Notes:
    1. On the warm anvil in the Forge Ruins.
    2. By the Ash Run pool.
    3. In the Slag Pits.
    4. At the ruined cart track on Glass Shore.
    5. At the start of the exit tunnel.
  - The duck is in the fireproof bucket in the Forge Ruins.
  - `EasterEggSpot` is at (−24, −274, 1043), by the small curbed lava puddle against the cliff off
    Cinder Hall.
  - The Journal's `layer` field says note 1 is on layer 2 and the challenge on layer 1. The places
    follow this design file (notes 1 to 5 on layers 1 to 5; the challenge in Basalt Teeth on
    layer 2), as Cave 3's did.
- **Hopping course (L2, Basalt Teeth):**
  - Six basalt columns over a lava pit (x 128..172, z 1044..1084), 2 to 3 studs apart.
  - A catch grating 4 down (`ChallengeFail`) and a ramp back to the start.
  - Rock spurs close the walk-round, so the finish nook is reached only across the columns.
- **Pockets:** one per stage, through the side walls: L1 west, L2 west, L3 east (the sealed
  forge), L4 east and L5 west.
- **Cooling pools:**
  - 18 in all: the camp's, plus 2 to 4 per stage.
  - The tagged `CoolPool` is an invisible box 14 × 6 × 14, from 1 under the surface to 5 over it,
    over a green `PoolWater` slab with steam and a light.
  - It is a box because a slab is too thin: a standing character's root is 3 up, outside a thin
    slab's reach of 3.
- **Mood:** `MagmaCaveController` (client) eases to a dim warm ambient and a warm colour
  correction inside the box between `Cave4`'s `MoodMin` and `MoodMax` attributes (the tube and the
  delta), and eases back on leaving. No flashing.
- **Built by:**
  1. `tools/studio/build_cave4_veins.luau`: terrain, every walkable part, curbs, lava, `NoRock`
     volumes and `Cave4.MagmaMarks`.
  2. `build_cave4_world.luau`: Areas, gates, the camp, props and lights.
  3. `build_exploration.luau` (`magmaContent`) and `place_nodes.luau`, both set to Cave 4 only.
     `place_nodes` treats Cave 4 like Cave 3 (one Area band per stage), keeps markers out of
     `NoRock` boxes and other layers' Areas, and runs per layer.
- **Part counts:**

  | Group | Parts |
  | --- | --- |
  | Structure (79 floors, 462 curbs and walls, 46 lava, 21 volumes) | 608 |
  | Dressing (props and lights) | 615 |
  | Gate pieces (all five gates) | 105 |
  | Journal, Mechanics (pools), Camp, Marks | 143 |
  | **Total without spawn markers** | **1,515** |
  | Spawn markers | 819 |
  | **Total** | **2,334** |

  Cave 3 has 1,951 parts without its markers. Per-layer rock counts are unchanged; they come from
  config.

### Lessons (also in `docs/caves/README.md`)

- **Smooth terrain draws a flat floor about 2 studs above the voxel line its solid voxels stop
  at.** Carve on the grid, but place parts, curbs, pools and marks on the real surface (the builder
  keeps both: `Y` for terrain, `W` for the surface). The first pass had every curb 2 studs low and
  every cooling pool out of reach.
- **Cliff and drop lines must be on the 4-stud grid.** Off it, a half-filled voxel leaves a
  rounded lip past the curb line that the pathfinder (and a lucky player) can walk round a curb's
  end on. Invisible walls also reach 4 studs below the surface, and curbs along a vein run 1.5
  past the cliff.
- `GateController` built each gate's piece list once, so with streaming on, pieces that arrived
  later never opened. Layer 3's slag dam stood after it was bought. Gates now pick up pieces that
  stream in late and set them to the gate's state.

### Self-check (`tools/studio/check_cave4_route.luau`)

The check uses an agent of radius 2 and height 5, with jumping allowed. Final run:

- **Main route, every gate open:** every leg found a path:
  - Cave 3's exit → tube → Slag Sluice → camp → Forge Ruins.
  - Stairs 1–4 and the stage between each pair (the middle bridges, the Magma Deep causeway).
  - L5 → Crucible → exit tunnel → Cave 5's gate → into Cave 5.
- **Passage size:** no point on the main route is under 10 × 14. The narrowest are the stairs at
  11.6 wide; the lowest headroom is 16 (the exit tunnel).
- **Side trips:** all found a path:
  - the rail causeway to the island and into the altar chamber;
  - the east strip and the east land past the pool;
  - the west ledge under the lava curtain;
  - both ridges on L2, L3 and L4 by their bridges;
  - Basalt Teeth, the hop start and across the columns to the finish (1 jump);
  - the marshmallow ledge, Glass Shore, Brimstone Hall;
  - Burning Bedrock west, the Core Vent and the east end;
  - all five pocket rooms with their walls broken.
- **One gate closed:** with only the Slag Sluice or one layer blocker shut, no path reached any of
  three points past it (15 of 15 NoPath).
- **Lava:**
  - No path from any stage reaches any of the 19 lava pools (a waypoint in a pool's footprint
    more than 1.5 below the surface counts as entering).
  - Rays across every lava edge and every cliff, 1 to 19 studs up from walkable ground: 1,222
    hit a curb wall or rock and 176 are where a bridge, causeway or stair carries on, with 0 gaps.
  - All edge walls are at least 20 tall (24 including the 4 below the surface).
- **Heat:**
  - The 2,824 walkable sample points (a 6-stud grid over every stage, the stairs and the
    pockets) are all within 150 studs of a pool; the farthest is 141, at L1's north-east corner.
  - A character standing in each of the 18 pools is inside it as `MechanicService` tests.
- **Areas:**
  - Each layer has one band Area; layers 2 to 5 also have a Fast Travel Area at the stair's foot.
  - Every spawn point is inside its own layer's Area, none is in another layer's Area or in a
    `NoRock` box, and each layer has one pocket with 12 spawns.

### Playtest

- Every layer blocker (2 to 5) was bought at its stair head. All five gates opened for the owner,
  both on purchase and on a fresh join.
- Heat rose 0.13 in 12 s on L2 (the 90-second fill) and dropped to 0 after 3 s in a cooling pool.
- The Crucible reads as cave 4, layer 5.
- The test profile already owned Cave 4, so the Slag Sluice's buy animation was not seen live.
  Its pieces were checked at their open pose.
- No errors in the console. A `ContentId 203785492` warning comes from outside the repo; the id
  is not set on any instance in the place.
