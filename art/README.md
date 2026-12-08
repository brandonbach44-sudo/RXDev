# Art

Source art for Gem Depths, made outside Studio and imported before launch.
Plan: Build Plan tab, "Art sourcing" section of the design doc.

## Folders
- `concepts/` 2D reference images (.png), named the same as the model made from them
- `models/shared/` neutral grey base rocks used in every cave (.glb)
- `models/cave1/` … `models/cave12/` cave-specific rocks (.glb)
- `models/special/` special nodes: geode, lava node, clam, etc. (.glb)
- `models/crystals/` crystal shards (.glb)
- `models/gems/` gems (.glb)

## Rules
- Models: .glb, under 5,000 triangles per rock, 1,000 per crystal.
- Every prompt ends with the shared style sentence: "Clean hand-painted PBR textures, realistic rock material, slightly stylized proportions like a modern mobile game."
- Shared rocks are neutral grey; Studio recolours them per cave.
- Imported rock bases must be modelled so their back meets the wall: only the code-built placeholders get a buried root. To sink a model with a flat back plate (like rock_shared_c and rock_shared_d), give it a number attribute `ExtraDepth` (studs).

## Inventory
| File | What | Concept | Model |
| --- | --- | --- | --- |
| rock_cave1_a | Tall layered sandstone slabs, flat back | done | to make |
| rock_shared_a | Wide low slab ledge, neutral grey | done | to make |
| rock_shared_b | Rounded chunky boulder, neutral grey (near front-on view; retry for a 3/4 view optional) | done | to make |
| rock_shared_c | Jagged spur jutting out to a point, neutral grey, built-in flat back plate (must sit deep enough to hide it) | done | to make |
| rock_cave1_b | Leaning column of evenly stacked cut slabs, grey (quarry look; tint sandy for Cave 1) | done | to make |
| rock_shared_d | Craggy natural rock pillar, tall, neutral grey, large flat back block (must sit deep enough to hide it) | done | to make |
| crystal_a | Hexagonal shard with pointed tip, pale near-white (Gemini) | done | to make |
| crystal_b | Chunky hexagonal shard, blunt faceted tip, pale near-white (Gemini) | done | to make |
| crystal_c | Double-terminated hexagonal shard, tilted, pale near-white (Gemini) | done | to make |
| crystal_d | Cluster of two shards (tall + short leaning) on a pale broken base; base can be sunk into the rock (Gemini) | done | to make |
| crystal_e | Medium hexagonal shard, chipped uneven tip, crack down one face, pale near-white (Gemini) | done | to make |
| crystal_f | Tiny squat nub, short faceted point, pale near-white (Gemini) | done | to make |
