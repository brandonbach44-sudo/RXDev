# Cave 5: Frostbite Depths, the glass lake glacier

Design file for the Cave 5 rebuild. Read `docs/caves/README.md` first (shared rules and the build
method), then this file, then `docs/caves/cave04-magma-veins.md` (its "As built" section says where
the exit tunnel and Cave 5's gate are now). Where this file and `docs/gdd/08-caves.md` disagree about
the *place*, this file wins. Numbers (price, odds, rock health, node counts, cold numbers) still come
from `docs/gdd/02-numbers-and-balance.md` and `src/shared/Config`; **do not change any of them.** Do
not change the gem list either: a gem overhaul is being designed separately.

## One-line idea

A glacier hollowed out from the inside, built around a **Frozen Lake of glass-clear ice**. Upstairs
you walk across the lake and see the dark below it; downstairs you walk *under* it and look up at the
same lake as a glowing blue roof with an aurora shimmering through. Blue-white, quiet, bright
compared with Cave 4, with small warm orange campfires as the only comfort. Personality words: glassy,
hushed, blue, glittering, lonely, a little uncanny.

Where the other caves differ: Cave 1 is an open pit, Cave 2 a green stream maze, Cave 3 a sealed
dome with a sleeping king, Cave 4 a dark molten delta. Cave 5 is **a valley under a lake**: its
signature is seeing the same space from above and from below, and **sliding**, with slick ice slides
that are the way in and a timed race.

## What stays fixed (config and docs)

- Name Frostbite Depths, price 4,100,000, rock health 200, recommended pickaxe Steel, value multiplier
  x100, top tier Legendary, mechanic `cold`, special node `frozen`, `gateTheme` `iceWall`.
- **Cold** (`Config/Exploration.luau` and `MechanicService.luau`): cold fills over 120 seconds in the
  cave and slows walking and swings 30%; a part tagged `Campfire` empties it in about 2 seconds; the
  Snowglobe charm removes cold. **Frozen nodes** must be thawed with a Torch (a consumable) before they
  can be mined and then give +1 tier chance. Read how `MechanicService` finds a `Campfire` and how
  `build_exploration.luau` places them now, and keep all of it working. Do not change any cold numbers.
- Gems: Ice Quartz (Common), Blue Lace Agate (Uncommon), Kyanite, Zircon (Rare, Zircon is Prized),
  Tanzanite (Epic), Diamond, Glacier Pearl (Legendary, Glacier Pearl is Prized). Colours and looks
  are in `src/shared/Config/Gems.luau`; the cave is built around them (see Gems and the look).
- Five layers, three Journal zones per layer (zone n is on layer ceil(n/3)), names fixed in
  `src/shared/Config/Journal.luau`:
  - **Layer 1, Ice Slide (free with the cave):** Ice Slide, Frozen Lake, Yeti Den.
  - **Layer 2, Frost Gallery:** Frost Gallery, Snowdrift Hall, Icicle Run.
  - **Layer 3, Blue Hollow:** Blue Hollow, Glacier Stair, Rime Chamber.
  - **Layer 4, Frostbite Deep:** Frostbite Deep, Hoarfrost Bend, Silent Lake.
  - **Layer 5, Permafrost:** Permafrost, White Bedrock, The Cold Heart.
  - Do not rename zones. Each needs a visible, distinct spot in its layer.
- Everything the Journal and `build_exploration.luau` expect for Cave 5 must exist: hidden areas
  "The frozen miner's cave" and "The ice cellar", five notes, the duck wearing a scarf, the weekly-snowman
  easter-egg marker, the "Timed ice slide race" challenge, one pocket per layer (12 rocks each) and one
  Area per layer.
- The **frozen miner** (thaw him with 10 Ember Shards for the Snowglobe charm and a skin quest) and
  the **Snowheart** secret gem (Yeti Tusk equipped on layer 5) and the **Frost Yeti** Guardian are not
  built here, but the places must exist and leave room: the miner is a prop frozen in ice with his eyes
  open (a quest hook later; grep for how quests find places and keep any existing hook working), and
  the Yeti Den and The Cold Heart keep an open area at least 60 studs across. Build no Guardian or
  quest logic now.
- Node counts and placement rules are unchanged (wall mining about 90%, floor about 10% against walls,
  same per-layer counts as today). Rocks look like ice and frost-crusted stone. Frozen nodes stay the
  special node.

## Shape and size

- A glacier valley about 360 studs long and 280 wide, stepping down about 100 studs over five layers
  (about 20 per layer), ceilings 40 to 80 studs. It starts at the cave's gate at the end of Cave 4's
  exit tunnel (find it from the Cave 4 "As built" section) and runs south. If it needs more room than
  the gap before Cave 6, move Caves 6 to 12 back as one block with one offset, exactly as before.
  `build_caves.luau` applies the offset and must skip Caves 1 to 5 on a rerun. Report the offset.

```
              NORTH: Cave 4 exit tunnel (frost on the walls)
                                |
                       [ FROZEN WALL ]   (buy Cave 5)
                                |
                  ICE SLIDE (a wide chute, 3 to 4 seconds), stair beside it to walk back up
                                v
  L1   FROZEN LAKE basin: glass ice, aurora ceiling         Yeti Den (east cave)
       camp igloos + campfire on the west shore             snow path around the shore
                                |   stair down at the south shore, blocker at its head
  L2   Frost Gallery runs UNDER the lake (look up through the ice)  -> frozen miner's cave (hidden)
       Snowdrift Hall (S)                       Icicle Run: the ice-slide race course (E)
  L3   Blue Hollow (W)      GLACIER STAIR (giant stepped stair, main route)      Rime Chamber (E) -> ice cellar
  L4   Frostbite Deep (a crevasse, rope bridges)    Hoarfrost Bend     Silent Lake (S, dark water, thin ice shelf)
  L5   Permafrost ---> White Bedrock ---> THE COLD HEART (big chamber, a warm light frozen inside a giant ice block)
                                |
                  exit tunnel to Cave 6's gate: dripping, salty, the sound of waves
```

- **Main route: the Shore Path and Glacier Stair.** One continuous walkable route from the camp along
  the lake shore, down a stair at the south shore into the Frost Gallery, through every layer to The Cold
  Heart. Each layer's blocker is on that route at the head of its stair. Side caves, the Yeti Den, the
  race and the hidden areas are loops and side trips, never the only way.
- **Slides never skip a layer.** Slides are the signature, but a slide must never carry a player
  down past a layer they have not bought. The only slides are: the entrance chute (from the gate into
  layer 1, which is free), short chutes inside a layer, and the Icicle Run race (inside layer 2). Every
  slide has side walls at least 10 studs high, a safe flat run-out (a deep snowdrift or a rough patch
  that stops you) and an ice stair beside it for walking back up. Keep slopes moderate (about 15 to 20
  degrees) so speed stays controllable and the camera copes; test on touch.
- **Where it is slippery.** Only slides and the lake's open middle are slick (low-friction ice parts).
  Every mining spot, route, stair and bridge uses grippy materials (snow, Glacier terrain, slate) so
  mining and touch controls work normally; verify walking friction on routes.
- **The glass lake.** The Frozen Lake is a huge flat sheet (about 200 across) of translucent ice
  with the cave visible below it (do not show an infinite void: put the Frost Gallery's roof and
  glowing blue light under it). Seen from layer 2 it is a glowing blue ceiling about 20 studs above,
  with faint silhouettes of footprints, the camp's lights and aurora colour shifting through it. Nobody
  can break through it or fall into the gallery; the lake has a collision floor and invisible walls
  where needed.
- **Never fall past a layer.** Every drop, crevasse edge, stair-side and slide has a curb or an
  invisible collision wall taller than any jump the game allows (default about 7 studs, so at least
  20 tall), and every bridge has side walls. Verify with raycasts and pathfinding that no walkable route
  reaches a lower layer except through its blocker.
- **Campfires.** Warm orange `Campfire` spots in small shelters (igloos, ice huts, rock alcoves):
  at the camp and at least two per layer in open mining areas, so no point on the main route or in a
  mining area is more than about 150 studs from one (cold fills in 120 seconds). The orange glow is the
  cave's landmark colour: blue world, small warm hearths.
- Passages and bridges at least 10 studs wide and 14 high; touch and gamepad work everywhere.

## Entrance: the Frozen Wall and the Ice Slide (unique set piece)

Players still buy Cave 5 at its gate (4,100,000, then it stays open forever). The way in is unlike
Cave 1 (open pit), Cave 2 (the root door), Cave 3 (the growing bridge) and Cave 4 (the lava sluice):

- Cave 4's exit tunnel already turns frosty and steams where cold meets heat. Continue it: frost
  thickens on the walls, breath mist, the glow shifts from red to blue-white, a faint high whistle.
- The tunnel ends at the **Frozen Wall**: a thick wall of clear blue ice with **things frozen
  inside it** you can see: a miner's lantern with the flame still lit, a pickaxe, a rusted cart wheel,
  a giant tusk, a huge three-clawed print, a duck-sized frozen shape, and a row of frozen footprints
  that lead into the ice. The name card and price are on a frosted sign frozen into the wall. Cold blue
  light shows through it.
- Buying it: the ice spider-cracks from the middle with a loud, ringing crackle, the frozen things
  shake loose and drop, and the wall breaks apart (reuse the gate "open pose": pieces slide or fall
  aside). Behind it, a **wide chute of smooth ice** begins. The player is swept down it in a long swooping curve
  (3 to 4 seconds, the camera following) into the cave and lands in a deep snowdrift on the lake shore,
  with the whole glowing lake cavern, the aurora ceiling and the camp's warm fire opening up in front
  of them. The entrance chute is the **Ice Slide** zone.
- Walking back: an ice stair beside the chute climbs from the shore back to the gate door, so the
  cave can be left on foot. Once open, a player who walks in (or returns later) can use the stair or
  the chute.
- Gate theme stays `iceWall`. Update the BUY_CAVE row in `docs/gdd/03-game-feel.md` (the Frozen Wall
  cracks and drops its frozen things, the chute sweeps you into the cave; add a crackle sound and a
  whoosh note; no sound asset yet is fine).
- Gate pieces and the chute are the only things that animate; the cave is the same for everyone.

## Layers (each its own personality)

1. **Ice Slide (layer 1, free with the cave).** The lake cavern, brightly lit by the glassy blue
   glow, with an aurora ribbon moving slowly across the ceiling (animated neon planes, never strobing).
   - **Ice Slide:** the entrance chute and its snowdrift landing on the lake's north-west shore.
   - **Frozen Lake:** the glass lake and the snow shore path around it. The **camp** is a cluster of
     igloos and a big warm campfire with the sell cart on the west shore, the first campfire (keep selling
     and any camp function working). A few fishing holes and a half-buried sled are decoration. Make the
     lake lovely: it is the cave's first impression.
   - **Yeti Den:** a big cave off the east shore. Huge footprints lead in, with a nest of fur and bones,
     a gnawed giant tusk, and an open floor at least 60 studs across (the Frost Yeti Guardian arrives in
     a later milestone and will use it; build no Guardian logic now). Safe to enter.
2. **Frost Gallery (layer 2).** The gallery that runs **under the Frozen Lake**.
   - **Frost Gallery:** a long, bright blue hall with the lake as its roof. Rocks in the walls, and a
     **frozen miner's cave** (hidden area 1): a small chamber off the gallery, behind a cracked ice wall
     (like a pocket, no new game logic), where a miner stands frozen in a block of ice with his eyes
     open, with a chest. His quest is not built.
   - **Snowdrift Hall:** a soft, rolling hall of deep drifts. The **duck wearing a scarf** sits on a
     drift here.
   - **Icicle Run:** a long corridor of huge icicles with a winding slide course through it: the
     **timed ice slide race** (the challenge). Start pad, finish pad and a timer on the pad; checkpoints
     and bumpers; a fall or miss resets to the start; the course never leaves layer 2; never required to
     progress.
3. **Blue Hollow (layer 3).** Deep, saturated blue ice.
   - **Blue Hollow:** a hollow lined with blade-like blue crystals (kyanite) and deep blue glacier walls.
   - **Glacier Stair:** the glacier has fractured into a giant stepped stair, the **main route**
     through the layer; wide enough for the whole server to climb.
   - **Rime Chamber:** a white room of feathery rime crystals. **The ice cellar** (hidden area 2): an
     old miners' cellar frozen shut, with barrels, shelves and a chest, behind a cracked wall (like a
     pocket).
4. **Frostbite Deep (layer 4).** The coldest, darkest, quietest stage.
   - **Frostbite Deep:** a deep crevasse crossed by rope-and-plank bridges and iron-braced ice bridges,
     with side walls and curbs. Lit by thin blue light from below.
   - **Hoarfrost Bend:** a winding frosted tunnel; big footprints in the snow lead off toward the den
     (note 4).
   - **Silent Lake:** a still, black lake under a thin ice shelf in the far south, with a campfire on its
     shore. The water is visual only and never walkable or deadly; curbs and invisible walls keep
     players out. The air smells of salt: a hint of Cave 6.
5. **Permafrost (layer 5).** The deepest ground, frozen hard.
   - **Permafrost:** dark, ancient frozen earth with the bones of huge animals and old timber.
   - **White Bedrock:** pure white rock and ice, glittering.
   - **The Cold Heart:** a vast quiet chamber at least 60 studs across. In its centre a giant block of
     ice holds a **warm orange glow frozen inside** it (the Snowheart's hint, "deep cold, warm heart").
     Nothing to do with Cave 4's lava except as a quiet story link. A campfire at the edge.

## Layer blockers (the buy gates between layers)

Each layer is bought as today. The blocker sits on the main route at the head of that layer's stair
and opens when its layer is bought. Same mechanism as Caves 1 to 4; new themes, all of ice and snow:

| Layer | Blocker |
| --- | --- |
| 2 | A packed snow avalanche plug that slides away |
| 3 | A curtain of huge icicles that drop and shatter |
| 4 | A frozen waterfall slab that cracks and falls |
| 5 | A block of ice with an old pickaxe stuck in it that splits in two |

Placeholders are fine. Players can see the next stage's blue glow past or over each blocker.

## Exit to Cave 6

From The Cold Heart a short tunnel leaves south to Cave 6's gate. As you walk it, the ice turns wet and
begins to drip, the air smells of salt, a low sound of waves grows, and the last stretch has an
ankle-deep trickle of seawater on the floor ("there is water below"). Cave 6 keeps its current map until
its turn; only its gate or entry ramp may move to make the join work. Report exactly what moved.

## Secrets, notes and the reserved easter egg

- **Hidden area 1: the frozen miner's cave** (under the lake, off the Frost Gallery) and **hidden area
  2: the ice cellar** (off the Rime Chamber). Each has a chest or daily-chest spot like earlier caves.
- **Notes (five), spread down the layers:** the campfire note at the camp (layer 1), the frozen miner
  note near his cave (layer 2), the frozen-nodes note in Blue Hollow (layer 3), the big-footprints note at
  Hoarfrost Bend (layer 4), and the "water below, salt water" note at the start of the exit tunnel
  (layer 5). Text is fixed in `Journal.luau`.
- **Duck:** wearing a scarf, in Snowdrift Hall.
- **Easter egg (not built yet):** the weekly snowman, whose outfit changes each week. Only reserve the
  spot: a snowy, hard-to-spot corner (for example off Hoarfrost Bend) marked `EasterEggSpot = true` on a
  part in `Cave5.FrostMarks`, left empty.

## Gems and the look

The cave is built from its gems, not decorated afterward. The palette is **white, ice blue and
deep blue**, with warm orange only at campfires and the frozen glow, plus **aurora green and violet**
shimmering across the ceiling.

| Gem | In the cave |
| --- | --- |
| Ice Quartz | Clear frost shards on every wall and the glass of the lake |
| Blue Lace Agate | Pale blue lace banding in the walls of the Frost Gallery and Snowdrift Hall |
| Kyanite | Blade-like deep blue crystals in Blue Hollow |
| Zircon | Brilliant icy sparkle (sparkle particles) in the Rime Chamber and White Bedrock |
| Tanzanite | Blue-violet crystals deep in Frostbite Deep and the Cold Heart |
| Diamond | The glittering white at the heart of White Bedrock and the Cold Heart's block |
| Glacier Pearl | Frosted pearl-like spheres frozen in the Silent Lake's ice shelf and the ice cellar |

**Bright but cold.** Light comes from the ice's own blue glow (Neon and translucent parts), a cool
`ColorCorrection`, soft `Atmosphere` mist, falling snow and sparkle particles, with the aurora in the
lake cavern and warm campfires as accents. Keep it readable on mobile. Use Neon and Glass sparingly for
the translucent look and PointLights only at key spots with shadows off. Do not flash or strobe the aurora.
Terrain materials: Glacier and Snow for ice and drifts, Slate and Rock for stone; slick parts only on
slides and the lake middle. Keep the part count comparable to Cave 4 without the rock markers (report how
many you added).

## Props (a model for every detail)

Placeholders first, built from parts in the low-poly style (docs/assets.md), or ModelLibrary / free
Creator Store models with scripts stripped. Needed: the glass lake and its fishing holes, the Frozen Wall
with its frozen objects and sign, the entrance chute and the stair beside it, the aurora ribbons, igloos
and ice huts, campfires (tagged `Campfire`), the sell cart, sleds, icicles of many sizes, ice pillars,
snowdrifts, rime and blue crystal clusters, the ice slide race course with pads and timer, rope and
iron-braced bridges, the Yeti Den set (nest, bones, a tusk, footprints), the frozen miner in his ice
block, the cellar set (barrels, shelves), the duck with a scarf, the Cold Heart's ice block and warm light,
frozen nodes (they need a clear frozen look), the four blockers, snow and sparkle particles, and chests for
the hidden rooms. No prop may block a bridge, a stair, a slide, a wall rock or a spawn point.

## How places get registered

Follow Caves 1 to 4: `tools/studio/build_cave5_glacier.luau` (terrain and structure) and
`build_cave5_world.luau` (props, blockers, camp, secrets), markers in `Cave5.FrostMarks`, a
`frostContent` function and zone table in `build_exploration.luau` (ids `5.zone.1` to `5.zone.15`,
`5.hidden.1`, `5.hidden.2`, ...), Campfires placed from marks and tagged `Campfire`, then `ONLY` to
Cave 5 in `build_exploration.luau` and `place_nodes.luau`. Do not rerun anything that deletes Layer
folders, spawn points or pockets, and do not let `build_caves.luau` wipe Caves 1 to 5.

## Build order

1. Terrain and structure first (the tunnel, the gate site, the entrance chute and stair, the lake
   cavern, the Frost Gallery under it, the stairs and Glacier Stair, the crevasse, the Cold Heart, the
   exit tunnel). Do not stop for review; keep going. Self-check instead of screenshots, in a
   `tools/studio/check_cave5_route.luau`:
   - a `PathfindingService` path (radius about 2, height 5, jumping allowed) from Cave 4's exit tunnel
     through the Frozen Wall, around the lake shore and down every layer with all blockers open, to The
     Cold Heart and on to Cave 6's gate; every side trip (the Yeti Den, both hidden areas, the race
     course's start and finish, all pockets); and **the walk back up** from the shore to the gate;
   - with one blocker closed and the rest open, no path past it, and **no slide, drop or ledge
     crosses a layer boundary downward** (simulate a player sliding or jumping off every ledge by ray
     and slope checks);
   - raycast every slide for side walls and a flat run-out, and every crevasse and drop for curbs and
     invisible walls;
   - raycast passage widths and heights against 10 x 14;
   - **warmth coverage:** every point on the main route and every mining area is within about 150
     studs of a `Campfire` that `MechanicService` would accept;
   - every Area, spawn point and pocket sits in its layer; routes and mining spots are grippy (not
     slick).
2. Props, blockers, lighting, camp, secrets, hidden areas, notes, duck and `Cave5.FrostMarks`, then
   `frostContent` and the Campfires.
3. `ONLY` to Cave 5, run `build_exploration.luau` and `place_nodes.luau` per layer if a call is too
   long.
4. `bash tools/check.sh`; `python3 tests.py` in `tools/balance/` if you touched any config; playtest
   in Studio (with cold building and a campfire resetting it, a frozen node, and the slide race) and read
   the console.
5. Update `docs/gdd/08-caves.md` (a "Cave 5: Frostbite Depths, the glass lake glacier" section under
   Cave rework, short, in the same style as Caves 1 to 4), the BUY_CAVE row in `docs/gdd/03-game-feel.md`
   and the Cave 5 props table in `docs/assets.md`; mark Cave 5 built in `docs/caves/README.md` and add an
   "As built" section here. Report which doc lines changed so they can be mirrored in the live design
   doc.
6. Commit with a clear message and push; Studio then File, Save to Roblox.

## Done when

- After buying it, a player is swept down the chute into the lake cavern, can walk the shore path,
  buy and pass each blocker down through all five layers to The Cold Heart and on to Cave 6's gate, and
  can walk back up to the gate.
- No slide, drop or ledge skips a layer; every spot is near a campfire and the cold mechanic works as
  before; frozen nodes still need a Torch.
- The glass lake reads as a lake from above and a glowing roof from the Frost Gallery below.
- All five layers have their three zones, name signs and rocks; node counts match the old build.
- The slide race, both hidden areas, five notes, the duck and the egg marker exist; mining and routes
  are not slippery.
- It plays on touch (hold to mine) and PC; no new console errors; the check loop passes.
