# Cave 1: Sunlit Quarry (as built)

Built in commit 93d7dee. The full description of the place is in `docs/gdd/08-caves.md` under
"Cave rework, Cave 1: Sunlit Quarry, the open pit"; this file does not repeat it. It records the
build pipeline and what to reuse or avoid when building the next caves.

## Pipeline

- `tools/studio/build_cave1_quarry.luau`: terrain (terraces, haul road, galleries, waterfall,
  floor tunnel to Cave 2's gate) and the `Cave1.QuarryMarks` marker parts.
- `tools/studio/build_cave1_world.luau`: Areas, gates, camp, waterfall, props from parts.
- `tools/studio/build_exploration.luau`: `quarryContent` reads the marks and makes the Journal
  zones (`QUARRY_ZONES`), hidden areas, notes, pockets. Discovery ids look like `1.zone.7`.
- `tools/studio/place_nodes.luau`: rocks, about 145 to 285 wall spawns per layer, about 10% floor,
  12 per pocket. Both scripts have an `ONLY` setting; it is currently set to Cave 1.

## What worked

- A terrain blockout checkpoint before any props caught shape problems early.
- One height band per layer, so standing at a height puts you in that layer's Area.
- Themed blockers on the route; the next level visible over them.
- Marker parts for everything the exploration script needs, so the world and the Journal stay in
  sync when the map is rebuilt.

## What to avoid

- Lowered levels leaving holes beside the route; flat stretches must keep their layer's height.
- Props sunk into terrain; place on raycast hits.
- Generator-script (cube3D) Creator Store models; they need scripts.
- Crystals and some props are still rough: art pass later.

## Hand-offs to Cave 2

- The floor tunnel runs level from the Quarry Floor to Cave 2's gate. Cave 2's rebuild starts at
  that gate and lowers or moves only Cave 3's gate if the join needs it (see the Cave 2 file).
- The easter-egg cranny is on terrace 2's west wall (`EasterEggSpot`, empty for now).
