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

## Inventory
| File | What | Concept | Model |
| --- | --- | --- | --- |
| rock_cave1_a | Tall layered sandstone slabs, flat back | done | to make |
| rock_shared_a | Wide low slab ledge, neutral grey | done | to make |
| rock_shared_b | Rounded chunky boulder, neutral grey (near front-on view; retry for a 3/4 view optional) | done | to make |
