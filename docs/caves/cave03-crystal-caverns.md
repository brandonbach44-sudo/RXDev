# Cave 3: Crystal Caverns, the Sleeping King

Design file for the Cave 3 rebuild. Read `docs/caves/README.md` first (shared rules and the build
method), then this file, then `docs/caves/cave02-mossy-tunnels.md` for how Cave 2 ended (its exit
ledge is Cave 3's first view). Where this file and `docs/gdd/08-caves.md` disagree about the
*place*, this file wins. Numbers (price, odds, rock health, node counts) still come from
`docs/gdd/02-numbers-and-balance.md` and `src/shared/Config`; **do not change any of them.** Do not
change the gem list either: a gem overhaul is being designed separately.

## One-line idea

A sealed crystal cathedral built around a colossal **Sleeping Dwarf King**, crystallised and seated
on a great throne in the middle of the dome. He is about 100 studs tall, deep sapphire-violet,
bearded in frosted selenite, crowned with a prism jewel, both hands resting on the haft of a giant
pickaxe planted point-down between his knees. He sleeps with his head bowed and his face toward the
entrance. Five ring galleries step down around him from his crown to his boots, joined by glass
bridges, a spiral stair and hidden crystal passages. The only light is the crystals' own, led by a
slow, breathing glow in his chest. The whole place hums, chimes and flashes rainbow. Personality
words: glassy, musical, luminous, reflective, intricate, ancient.

Where the other caves differ: Cave 1 is an open pit under the sky, Cave 2 is a stream maze through
roots. Cave 3 is **vertical and enclosed, and it has a character in it**: you descend the body of a sleeping
giant, always seeing where you are going and where you have been, across the void.

## What stays fixed (config and docs)

- Name Crystal Caverns, price 73,000, rock health 32, mechanic `geodes` (geode nodes give 3 rolls in
  one break), special node `geode`, `gateTheme` `crystalWall`, top tier Epic, Prized gem Prism Quartz.
- Gems: Fluorite, Selenite (Common), Garnet, Lapis Lazuli (Uncommon), Opal, Iolite (Rare),
  Sapphire, Prism Quartz (Epic). Colours and looks are in `src/shared/Config/Gems.luau`; the cave is
  built around them (see Gems and the look).
- Five layers, three Journal zones per layer (zone n is on layer ceil(n/3)), names fixed in
  `src/shared/Config/Journal.luau`:
  - **Layer 1, Echo Hall:** Echo Hall, Shard Bridge, Prism Chamber.
  - **Layer 2, Chime Gallery:** Chime Gallery, Glass Narrows, Violet Hollow.
  - **Layer 3, Mirror Pool:** Mirror Pool, Quartz Forest, Singing Ledge.
  - **Layer 4, Refraction Deep:** Refraction Deep, Halo Cave, Crystal Throat.
  - **Layer 5, Prism Bedrock:** Prism Bedrock, Glass Root, Hum Chamber.
- Everything `tools/studio/build_exploration.luau` and the Journal expect for Cave 3 must exist:
  hidden areas "The Prism Chamber vault" and "The geode heart", five notes, the duck frozen inside a
  crystal, the crown-reflection easter-egg marker, the "Cross the Shard Bridge clean" challenge, one
  pocket per layer (12 rocks each) and one Area per layer.
- The **Echo Crystal** secret gem (`prismChamberWithPrismPick`, `docs/gdd/07-secret-gems.md`) is
  mined in the Prism Chamber. Find how that rule identifies the Prism Chamber (grep it) and keep it
  working in the new map.
- Node counts and placement rules are unchanged (wall mining about 90%, floor about 10% against
  walls, same per-layer counts as today). Rocks here look like crystal clusters in the walls.

## Shape and size

- A dome roughly 300 studs across and about 130 high inside. The King and throne stand in the
  middle: about 100 studs tall seated (throne base about 20 of that), about 60 wide at the
  shoulders, with the crown near the apex. Total descent from Cave 2's exit ledge to the bottom is
  about 100 studs, about 20 per layer. Cave 3's footprint was never fixed; if it needs more room
  than the current gap before Cave 4, move Caves 4 to 12 back as one block with one offset exactly
  as Cave 2 did (`build_caves.luau` applies the offset and must skip Caves 1, 2 and 3 on a rerun).
  Report the offset.
- **Ring galleries.** Each layer is a ring around the King at a different part of his body (see
  Layers), but no two rings are alike: different width, different radius, different personality. Rings
  are cut into the dome wall and also float as terraces nearer him. The void between them is open so
  you can see across and down.
- **The King is scenery, not a path.** Keep the statue visual (`KingStatue`) separate from everything
  players walk on. Players never stand on his body; galleries, bridges, the lap basin platform and the
  throne steps are their own structure parts, so the statue can later be swapped for a custom
  (Meshy) model without breaking a route. Give the statue `CanCollide = false` or keep it far enough
  (at least 12 studs) from every walkable edge that nobody can jump onto it, and verify that.
- **Main route.** A wide spiral stair hugging the outer dome wall takes players down layer by layer
  (it passes behind each layer's blocker). Bridges, ledges and hidden crystal passages are shortcuts,
  loops and side trips, never the only way.
- **Never fall past a layer.** The paid layers must not be skippable. Every open edge has a crystal
  curb or railing taller than any jump the game allows (default jump is about 7 studs, so use at least
  10, or an invisible collision wall behind it) and every bridge has side walls. Verify with a raycast and pathfinding that no walkable route reaches a lower layer
  except through its blocker.
- Passages and bridges at least 10 studs wide and 14 high. Touch and gamepad must work everywhere.

## Entrance: the Chime Gate (unique set piece)

Players still buy Cave 3 at its gate (73,000, then it stays open forever). The way in is different
from Cave 1 (open pit) and Cave 2 (the root door):

- Cave 2's exit tunnel changes as you go: the moss and roots thin out, the stone turns dry and
  pale, then threads of quartz appear, then the walls begin to glitter. The light shifts from green
  to blue-violet, and a faint hum rises (placeholder sound is fine).
- The tunnel opens onto the **high exit ledge**, level with the King's brow, and the first view of
  the cathedral: the colossal sleeping face of the Dwarf King across the void, his crown jewel
  glinting, the rings stepping down his body, bridges glinting. This is the reveal moment.
- Across the gap in front of you stands the gate: a **wall of crystals, each tuned to a note**,
  built across the first bridge span so the far side (Echo Hall's landing) is visible but out of
  reach. The sign with the name card and price hangs on it.
- Buying it: the crystals ring a rising scale, one after another, and rise out of the way, then
  **a crystal bridge grows across the gap piece by piece** (about 3 seconds) from the ledge to Echo
  Hall, pointing straight at his face. The camera follows the growing bridge. The finished bridge stays, with a faint chime when
  walked on. Reuse the BUY_CAVE feel; update its line in `docs/gdd/03-game-feel.md` (the Chime Gate:
  a rising scale of notes, the bridge grows; the leafy rustle is Cave 2's, not this one).
- Gate theme stays `crystalWall`. Gate pieces already support an "open pose" (Cave 2 added it);
  reuse that. If the growing bridge needs a new gate behaviour, add it to the gate code in a small,
  tested change.
- The gate must keep working for players who arrive later: the bridge simply exists once the cave
  is open.

## Layers (each its own personality, each a part of the King)

The galleries run down his body from crown to boots. Zone names are fixed; the part of the King
beside each is a guide, not a rule, so a zone may sit on the dome wall nearby.

1. **Echo Hall (layer 1, free with the cave), the crown and shoulders.** The landing gallery at his
   brow. Tall frosted **selenite** wands like the frozen strands of his hair and beard, a long hall
   where footsteps and swings ring back as soft chimes.
   - **Echo Hall:** the long gallery with the camp and sell cart at the far end (keep selling and any
     camp function working).
   - **Shard Bridge:** a glass-tile bridge across the void to a platform at his shoulder. Some tiles
     glow (neon) and trigger a crack-and-flash if touched; this is the "Cross the Shard Bridge
     clean" challenge (start and finish markers, readable on touch and gamepad, never required to
     progress).
   - **Prism Chamber:** inside his crown, an antechamber around the **prism jewel**, which splits
     light into coloured beams on the floor. The five **singing crystals** stand around it, each a
     different colour and pitch (gems set in the crown), humming louder as you near. Hitting them in
     the right order opens the **Prism Chamber vault** (hidden area 1): a small domed room behind the
     crown jewel with rocks, where the Echo Crystal can drop. The order is hinted by the colours of
     the beams and the Journal note; do not make it a guess.
2. **Chime Gallery (layer 2), the beard, chest and cloak.** Dwarves braid bells into their beards, and
   his is hung with crystal chimes of every size that ring as you pass. A small abandoned gem
   cutter's workshop (cutting wheel, benches, a lantern) shows his people once worked here.
   - **Glass Narrows:** a tight cut through glassy, mirrored armour plates at his side that fakes
     endless depth (still 10 studs wide and 14 high).
   - **Violet Hollow:** a hall in the folds of his cloak: banded purple-green **fluorite** and deep
     violet **iolite**. A hidden crack in his breastplate, found by a glinting seam, leads to **the
     geode heart** (hidden area 2): a giant geode inside his chest, glowing and slowly pulsing, lined
     with big geodes (rocks). It opens by a trigger that does not need new game logic (for example,
     breaking the geode node beside the seam).
3. **Mirror Pool (layer 3), the hands and lap.** A wide **scrying basin** rests in his lap: a still,
   deep-blue pool that reflects the dome and the crown. The **crown egg** crystal stands at its
   edge (marker only, see below).
   - **Quartz Forest:** a forest of tall quartz spires growing from the armrests and floor of the
     ring; you weave through it. The **duck frozen inside a crystal** is in here.
   - **Singing Ledge:** a high ledge near his hands where the air makes the crystals sing. Good rocks
     and a view back up the cathedral. The giant pickaxe's **prism head** glints here.
4. **Refraction Deep (layer 4), the knees and shins.** The pickaxe's prism head splits light into
   beams that cross the hall in a lattice; walking through them changes the colour of the room.
   - **Halo Cave:** a ring-shaped cave with a halo of light around its opening.
   - **Crystal Throat:** a long narrowing funnel toward the bottom, with a few pale web patches as a
     foreshadow of the Crystal Spider Queen (no Guardian logic now).
5. **Prism Bedrock (layer 5), the boots and the throne.** The throne's crystal roots run into the
   floor. The glass turns smoky and the rock glows **red**, a Garnet vein warming the floor under the
   throne (this matches the Journal note and leads toward Magma Veins).
   - **Glass Root:** the great crystal roots of the throne running into the floor.
   - **Hum Chamber:** the hollow under the throne where the hum is loudest, a clear open cavern at
     least 60 studs across (the Crystal Spider Queen Guardian arrives in a later milestone and will
     use it).

## Layer blockers (the buy gates between layers)

Each layer is bought as today; the blocker sits on the main route (the outer spiral stair) and opens
when its layer is bought. Same mechanism as Cave 1 and 2; new themes, all of crystal:

| Layer | Blocker |
| --- | --- |
| 2 | A lattice of crystal bars that retracts into the ceiling |
| 3 | A frosted selenite wall that cracks and slides apart |
| 4 | A fallen giant crystal blocking the stair that breaks into shards |
| 5 | A red-veined sealed door in the dome wall, opened by a ring of lit crystals |

Placeholders are fine. Players can see the next layer past or over each blocker.

## Exit to Cave 4

The bottom of the cathedral leads out of the Hum Chamber by a short, warm, red-lit tunnel to Cave 4's
gate. Cave 4 keeps its current map until its turn; only its gate or entry ramp may move to make the
join work. Report exactly what moved. The tunnel gets warmer and redder as you go, so players feel
Magma Veins coming.

## Secrets, notes and the reserved easter egg

- **Hidden area 1: the Prism Chamber vault** (behind his crown jewel; singing crystals, above) and
  **hidden area 2: the geode heart** (inside his chest, above). Each has a chest or daily-chest spot
  like Cave 1 and 2.
- **Notes (five), spread down the layers:** the hum note by the Prism Chamber, the "played them in
  order" note in the vault, the geode note near the geode heart, the crown note at Mirror Pool, the
  "warm again, rock glows red" note beneath the throne. Text is fixed in `Journal.luau`.
- **Duck:** frozen inside a crystal in Quartz Forest.
- **Easter egg (not built yet):** the crown reflection. Only reserve the spot: one awkward hidden
  crystal at the basin's edge, where the pool shows the King's crown on your own reflection, marked `EasterEggSpot = true` on a part in `Cave3.CaveMarks`,
  left empty.

## Gems and the look

The cave is built from its gems, not decorated afterward. The King and the overall palette are
**deep sapphire-violet**, the cave's signature colour.

| Gem | In the cave |
| --- | --- |
| Selenite | His frosted beard and hair, the giant wands in Echo Hall |
| Fluorite | The banded purple-green folds of his cloak in Violet Hollow |
| Iolite | The violet-blue stones of his crown and in Halo Cave |
| Lapis Lazuli | His navy armour plates flecked with gold, in Refraction Deep and Crystal Throat |
| Sapphire | The deep royal blue of his body and throne, and the Mirror Pool |
| Opal | His inlays and the walls, which flash rainbow as you move (colour-shift parts) |
| Prism Quartz | The prism jewel in his crown and the pickaxe's prism head, rainbow at the core |
| Garnet | The red glow under the throne in layer 5 |

Lighting is crystal light: the slow, breathing glow in the King's chest and the crown jewel are the
main sources (large, softly pulsing lights, like a sleeper's breath), each layer has its own accent
colour, and nothing is pure black so mobile players can see. Materials: Glass and Neon for crystals,
Slate and Rock for the dome wall. Prefer solid parts over unions and keep the part count comparable
to Cave 2 (report how many you added).

## The King is a placeholder for now

Build the Sleeping King as a **simple placeholder** and spend no time on detail: a blocky seated
giant from a few big parts with the right silhouette (throne, body, bowed head with beard, crown,
arms, the pickaxe) in the sapphire-violet palette, with the crown jewel and chest glow as lights.
The owner is making the real model (generated from a 2D concept in Meshy) and will drop it in later.
So:

- Keep it one model named `KingStatue`, about 100 studs tall seated, with its pivot at the centre of
  the throne base on the floor, facing the entrance ledge, so a replacement can be placed by pivot.
- Keep the lights (crown jewel, chest glow) as separate parts outside the model so they survive
  the swap.
- Everything players walk on stays in separate structure parts (see Shape and size).

## Props (a model for every detail)

Placeholders first, built from parts in the low-poly style (docs/assets.md), or ModelLibrary / free
Creator Store models with scripts stripped. Needed: the **Sleeping King** (a stylised, blocky seated giant from big parts for now: body, head
with closed eyes, selenite beard, crown with a prism jewel, arms, the pickaxe, cloak folds, armour
plates and the throne; kept as one `KingStatue` model so a custom Meshy model can replace it later),
selenite wands, quartz spires,
fluorite and iolite clusters, geodes of several sizes (the geode nodes need a clear read), crystal
chimes, glass tiles, prisms and light beams, a mirror panel set, the lap basin, the singing crystals (five
distinct), the gem cutter's workshop, a frozen duck crystal, the crown crystal, curbs and railings,
bridges, the Chime Gate crystals and sign, the four blockers, and chests for the hidden rooms.
No prop may block a bridge, a stair, a wall rock or a spawn point.

## How places get registered

Follow Cave 1 and 2: `tools/studio/build_cave3_cathedral.luau` (terrain and structure),
`build_cave3_world.luau` (props, blockers, camp, secrets), markers in `Cave3.CaveMarks`, a
`crystalContent` function and zone table in `build_exploration.luau` (ids `3.zone.1` to `3.zone.15`,
`3.hidden.1`, `3.hidden.2`, ...), then `ONLY` to Cave 3 in `build_exploration.luau` and
`place_nodes.luau`. Do not rerun anything that deletes Layer folders, spawn points or pockets, and
do not let `build_caves.luau` wipe Caves 1 to 3.

## Build order

1. Terrain and structure first (dome, the King placeholder, rings, stair, bridges, the Chime Gate site, the
   exit tunnel). Do not stop for review; keep going. Self-check instead of screenshots:
   - a `PathfindingService` path (radius about 2, height 5, jumping allowed) from Cave 2's exit
     ledge across the Chime Gate bridge, down every layer with all blockers open, to the Hum
     Chamber and on to Cave 4's gate;
   - a check that **with a blocker closed, no path reaches a lower layer** (no fall-through, no
     bridge shortcut), and that every open edge has its curb (taller than a jump) and nobody can reach the King's body;
   - raycast passage widths and heights against 10 x 14;
   - confirm every Area, spawn point and pocket sits in its layer, and the gate and its bridge work
     for a player who bought the cave in a previous session.
2. Props, blockers, lighting, camp, secrets, hidden areas, notes, duck and `Cave3.CaveMarks`, then
   `crystalContent`.
3. `ONLY` to Cave 3, run `build_exploration.luau` and `place_nodes.luau` per layer if a call is too
   long.
4. `bash tools/check.sh`; `python3 tests.py` in `tools/balance/` if you touched any config; playtest
   in Studio and read the console.
5. Update `docs/gdd/08-caves.md` (a "Cave 3: Crystal Caverns, the crystal cathedral" section under
   Cave rework, short, in the same style as Caves 1 and 2) and the BUY_CAVE row in
   `docs/gdd/03-game-feel.md`; add a Cave 3 props table to `docs/assets.md`; mark Cave 3 built in
   `docs/caves/README.md` and add an "As built" section here. Report which doc lines changed so they
   can be mirrored in the live design doc.
6. Commit with a clear message; Studio then File, Save to Roblox.

## Done when

- After buying it, a player crosses the grown crystal bridge from Cave 2's exit ledge into Echo Hall
  and can walk the main route to the Hum Chamber and on to Cave 4's gate; every blocker opens.
- No layer can be skipped by falling, by a bridge or by jumping onto the King.
- The King is clearly visible from the entrance ledge, sleeping, and reads as a dwarf king on a throne
  even with placeholder parts.
- All five layers have their three zones, name signs and rocks; node counts match the old build; geode
  nodes read clearly.
- The Shard Bridge challenge, the five singing crystals and the Prism Chamber vault (with the Echo
  Crystal rule working) all function; the geode heart, five notes, the duck and the egg marker exist.
- It plays on touch (hold to mine) and PC; the camera does not clip; no new console errors; the check
  loop passes.
