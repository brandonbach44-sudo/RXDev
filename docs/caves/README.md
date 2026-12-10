# Cave design files

One file per cave, written before the cave is built. `docs/gdd/08-caves.md` stays the overview
(prices, odds, travel, what makes each cave different). The file for a cave says what its *place*
is like and how to build it. If they disagree about layout or props, the cave file wins. Numbers
still come only from `docs/gdd/02-numbers-and-balance.md` and `src/shared/Config`.

| Cave | File | Status |
| --- | --- | --- |
| 1 Sunlit Quarry | `cave01-sunlit-quarry.md` | Built (as-built notes and lessons) |
| 2 Mossy Tunnels | `cave02-mossy-tunnels.md` | Built (as-built notes at the end) |
| 3 Crystal Caverns | `cave03-crystal-caverns.md` | Built once; **being redesigned** (read its "REWORK" section first): felt like a building |
| 4 Magma Veins | `cave04-magma-veins.md` | Built; will be reworked after Cave 3 (feels boxy) |
| 5 Frostbite Depths | `cave05-frostbite-depths.md` | Designed, **needs redesign** before building (the plan was a rectangle) |
| 6 to 12 | not written yet | Follow the same shape when their turn comes |

## Rules for every cave

- **A cave must feel like a cave, not a building.** No perfect circles, rectangles, concentric rings or
  straight walls. Carve irregular caverns from terrain with noise, slope the floors, vary the ceiling
  height, hang stalactites. Natural rock rims instead of straight curbs. Cave 3's "REWORK" section is
  the model for this. A maze is its own cave later, not a feature every cave shares.

- **Each cave is its own place.** Its own shape, personality and layout; no two caves share a
  floor plan. Cave 1 is an open pit, Cave 2 is a root maze following a stream, Cave 3 is a
  crystal cathedral stepping down around a sleeping giant, Cave 4 is a dark molten delta of lava
  veins stepping down five stages.
- **Each cave has a unique entrance set piece.** Players still buy their way in at the gate
  (price and `gateTheme` from config), but the gate and the way in are different every time.
- **Do not touch the game's numbers.** Prices, odds, rock health, node counts, rebirth and the
  economy are out of scope for cave work. A cave rebuild changes the place only.
- **Every cool detail needs a model.** Build props from parts in the low-poly style or take
  free Creator Store models with scripts stripped (docs/assets.md). Placeholders are fine.
- **Mine the walls.** Rocks sit mostly in the walls (about 90%), a few on the floor against walls.
  Keep every wall reachable and never block a rock with a prop.
- **Wide and mobile-safe.** Passages at least 10 studs wide and 14 high; the mobile camera and
  touch hold-to-mine must work everywhere.
- **Levels follow layers.** Each layer is its own height band; a themed blocker on the route opens
  when the layer is bought. Level stretches next to a route stay at that layer's height so a lower
  level never opens a hole beside the route.
- **Reserve, don't build, the easter egg.** Mark one awkward hiding spot with the attribute
  `EasterEggSpot = true` on a part in the cave's marks folder and leave it empty.
- **Journal names are fixed.** Zone names, notes, hidden-area names and challenges live in
  `src/shared/Config/Journal.luau`; place them, don't rename them.

## How a cave is built

1. Terrain blockout first, then keep going without stopping for review (screenshots are not
   used). Self-check the route instead: a PathfindingService path from the cave's start to its
   exit with every blocker open, passage width and height raycasts, and no holes or floating
   route pieces. Report the results at the end.
2. Props, blockers, lighting, camp, secrets, marker parts in `CaveN.<Name>Marks`.
3. Register places in `tools/studio/build_exploration.luau` (zones, hidden areas, notes, pockets,
   Areas), then set `ONLY` there and in `place_nodes.luau` to that cave and run both.
4. `bash tools/check.sh`, playtest in Studio, read the console.
5. Update `docs/gdd/08-caves.md` (short section under Cave rework) and any `docs/gdd/03-game-feel.md`
   line the cave changes; list the changed lines in your report.
6. Commit; Studio then File, Save to Roblox.

## Lessons from Cave 1 (apply to every cave)

- Check heights on both sides of a route; a lowered level once left holes next to the haul road.
- Make sure the plaza or entrance joins the cave with no gap.
- Place props on the ground (raycast), not at guessed heights; several props sank into terrain.
- Free models built from generator scripts (cube3D / ProceduralModel) need scripts and were
  rejected; build those props from parts.
- Studio cannot read triangle counts of meshes the account doesn't own; keep props simple.
- A whole cave's nodes can exceed one Studio MCP call; run `place_nodes.luau` per layer with
  `_G.PLACE_NODES_LAYERS`.

## Lessons from Cave 4 (apply to every cave)

- Smooth terrain draws a flat floor about 2 studs above the voxel line its solid voxels stop at.
  Carve on the 4-stud grid, but put parts, curbs, pools and marks on the real surface (raycast it).
- Put every cliff or drop line on the 4-stud grid. Off the grid, a half-filled voxel leaves a lip
  past the curb that a path can walk round a curb's end on. Let invisible walls reach a few studs
  below the surface.
- `MechanicService` tests a player's root (about 3 above the floor) against a tagged part's bounds
  plus a small reach. Make tagged areas (cool pools and the like) tall invisible boxes, not thin
  slabs.
- With streaming on, gate pieces can arrive after their gate. `GateController` now handles that;
  check every blocker opens for an owner after a fresh join.
- Studio can drop the MCP connection mid-build (the session id changes; once, unsaved work was
  lost). Save to Roblox as a checkpoint after each big step.
