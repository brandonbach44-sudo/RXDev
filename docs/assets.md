# Assets

Models and images the game uses that are not built in code. Models live in the cloud-saved
Roblox place under `ServerStorage.ModelLibrary`, not in git; this file records where each came
from.

## Style rule

The whole game is **stylised low-poly / cartoony**: flat or simply shaded colours, chunky
readable shapes, faceted crystals. It matches the blocky pickaxes, the low-poly crystals, the
HUD icons and the Crystal Glass UI.

- Do not add realistic or photo-textured models (realistic animals, gradient "rainbow" crystals,
  scanned rocks).
- One consistent look per cave: prefer models from the same creator or pack.
- Every model has its scripts deleted before it goes into ModelLibrary; skip any model that
  needs scripts to work.
- Free models only. Keep each prop under about 10k triangles and 200 parts.
- Anything added goes into the right ModelLibrary folder and gets a row below.

## ModelLibrary folders

Lights, Supports & Structures, Carts & Rails, Crates & Barrels, Tools & Machinery,
Plants & Nature, Crystals & Rocks, Water & Effects, Misc, and `_Later` (kept for later
milestones, not for cave dressing): `_Later/Equipment`, `_Later/Companions` and `_Later/Plaza`.

## Models kept

Source: these were inserted from the Toolbox before cataloguing, and none of them recorded
their Toolbox asset ID. "Creator" is the creator of the model's mesh (from its mesh asset), and
the asset ID is that mesh's. Part-built models have no mesh, so their source is unknown.

| Name | Folder | Creator (mesh) | Asset ID (mesh) | Notes |
| --- | --- | --- | --- | --- |
| Crystal 1 | Crystals & Rocks | Ninjaruton | 434581172 | blue cluster, about 5×10×7 studs |
| Crystal 2 | Crystals & Rocks | unknown | — | glass union, about 8×8×7 |
| Crystal 3 | Crystals & Rocks | unknown | — | union, about 5×6×4 |
| Dark Crystal | Crystals & Rocks | unknown | — | small glowing orb (2 unions), 4×4×4 |
| Purple_Crystal_Tree | Crystals & Rocks | Sailornaut29 | 136230349953379 | very large, 35×64×35 |
| diamond gem | Crystals & Rocks | Zombies1Million2 | 11856249275 | cut gem, 10×6×10 |
| Meshes/ico_sphere | Crystals & Rocks | Zombies1Million2 | 11926848797 | faceted red ball, 50×53×53 |
| Meshes/organic_gemPile01 | Crystals & Rocks | budgetFox | 5195542239 | large pink cluster, 80×85×56 |
| Meshy_3de4f6bb_20260818221701 | Crystals & Rocks | Loulou061102 | 140512486242662 | small blue ore lump (AI-made), 2×1×2 |
| Lemonade stand | _Later/Plaza | unknown (part-built) | — | 35 parts, cartoony stall |
| Shop | _Later/Plaza | XAXA (lantern mesh) | 3255273871 | 138 parts, lantern and "SHOP" sign |
| Blocky Pickaxe Set | _Later/Equipment | unknown (part-built) | — | 18 pickaxes, 225 parts |
| Pickaxes (8 tools) | _Later/Equipment | unknown (part-built) | — | Wooden to Aquatic Crystalline |
| Model shovel/Pickaxe (5 tools) | _Later/Equipment | willozzy_dev, 1SamDev | 12453312252, 14225724022 | its Iron Pickaxe held a `require()` loader script (deleted) |
| Dark Pickaxe MG Sub | _Later/Equipment | unknown (unions) | — | |
| DarkPickaxe | _Later/Equipment | Roblox | 22147051 | |
| Golden pickaxe | _Later/Equipment | Roblox | 22147051 | accessory |
| Fantasy Pickaxe | _Later/Equipment | unvailen | 80847821886829 | |
| Meshy_77b5b347_20260816222611 | _Later/Equipment | Loulou061102 | 128657754874741 | small AI-made pickaxe |
| PetPack | _Later/Companions | mixed (B3VEL, LuaBearyGood, others) | — | 97 pets, 990 parts |

Removed on 2026-12-09: both UIverse UI kits, defaultAccessory, Friendly_Raptor,
Cartoon_Spinosaurus and CRYSTAL.obj (style clash or unused), and Pink Crystal (same mesh as
the gem pile, glossy look clashes).

## Cave 1 (Sunlit Quarry) props

Built from parts by `tools/studio/build_cave1_world.luau` in the stylised low-poly look: flat
colours, SmoothPlastic, Wood, Metal and Slate, chunky shapes. One copy of each is kept in
ModelLibrary.

| Name | Folder | Creator | Asset ID | Notes |
| --- | --- | --- | --- | --- |
| Barrel, Crate, TNTCrate | Crates & Barrels | part-built (Claude) | — | 5–12 parts each |
| Wheelbarrow, DrillRig, Crane | Tools & Machinery | part-built (Claude) | — | the big crane is about 120 parts, with a cab |
| MineCart | Carts & Rails | part-built (Claude) | — | 12 parts, loaded with ore or empty |
| Lantern, LanternPost | Lights | part-built (Claude) | — | warm PointLight |
| Support, Scaffold, SiteOffice | Supports & Structures | part-built (Claude) | — | gallery timber frame, pole scaffold, plank hut |
| Signpost | Misc | part-built (Claude) | — | SurfaceGui text |
| Rubble, Bush, Tree | Plants & Nature | part-built (Claude) | — | ball-leaf trees, rock piles |

The rails, sleepers, safety fences, plank bridge, walkway and waterfall are built in place and
are not kept in ModelLibrary.

### Rejected for Cave 1 (2026-12-09)

These free cube3D Creator Store models matched the style, but they are ProceduralModels. Their
generator ModuleScripts build the parts, and without the scripts each one shows a red "OOF!"
placeholder. They were deleted, not kept.

| Name | Creator | Asset ID |
| --- | --- | --- |
| Lattice Crane | cube3D | 123324558858934 |
| Tnt Crate | cube3D | 110552392844978 |
| Mining Rig | cube3D | 113379989448904 |
| Palisade Fence | cube3D | 83268641698291 |
| Crane Boom | cube3D | 111493801716877 |
| Cross Signpost | cube3D | 135664089937693 |
| Drilling Tower | cube3D | 100349674651095 |
| Industrial Crane | cube3D | 120841256369732 |
| Handling Tower | cube3D | 72098397931264 |

## Cave 2 (Mossy Tunnels) props

Built from parts by `tools/studio/build_cave2_world.luau` in the same low-poly look. One copy of
each is kept in ModelLibrary.

| Name | Folder | Creator | Asset ID | Notes |
| --- | --- | --- | --- | --- |
| Fern, Mushroom, FungusCluster, LilyPad | Plants & Nature | part-built (Claude) | — | fungus caps are Neon with a PointLight |
| MossyBoulder | Crystals & Rocks | part-built (Claude) | — | slate ball with a moss cap |
| RootSupport, RopeBridge, AppraiserStall | Supports & Structures | part-built (Claude) | — | timber frame wrapped by a root; the stall dresses the camp's sell cart |
| MossLantern | Lights | part-built (Claude) | — | post or hanging, warm PointLight |
| BrokenCart | Carts & Rails | part-built (Claude) | — | tipped cart on mossy rails |
| MossSignpost, Frog, TalkingMushroom | Misc | part-built (Claude) | — | the talking mushroom has the `TalkingMushroom` attribute |

Roots, glowworms, the Mother Root, the gates and blockers are built in place and are not kept in
ModelLibrary.

## Cave 3 (Crystal Caverns) props

Built from parts by `tools/studio/build_cave3_world.luau` (2026-12-10 rework) in the same low-poly
look: faceted Glass and Neon crystals on rock, no textures. Every crystal comes from one
`crystalCluster` function (3 to 9 tapered spires round a base, leaning out, each a different
height, tilt and shade; small spires are one part, larger ones get a pointed tip), so the props are
generated in place rather than copied from ModelLibrary.

| Name | Folder | Creator | Asset ID | Notes |
| --- | --- | --- | --- | --- |
| CrystalCluster | Crystals & Rocks | part-built (Claude) | — | the one crystal function: wall and ceiling clusters, wands, spires, the throne rim's crystals, the duck's crystal |
| Stalactite, Stalagmite | Crystals & Rocks | part-built (Claude) | — | tapered stacked wedges, random height and lean, on every cavern roof and floor edge |
| SingingCrystal | Crystals & Rocks | part-built (Claude) | — | one of the five in the Prism Chamber; attributes `Order` and `Pitch` |
| CrystalChime | Crystals & Rocks | part-built (Claude) | — | a hanging glass chime on a cord in the Chime Gallery; rings as players pass (`CrystalChime` tag) |
| PrismJewel, PrismBeam, MirrorPlate, CrystalColumn, CrystalRoot, GarnetSeam, Flowstone | Crystals & Rocks | part-built (Claude) | — | the Prism Chamber's hanging prism and its beams; the Glass Narrows' mirror crystals; Refraction Deep's leaning columns; the throne's roots and the bedrock's red seams; the Chime Gallery's glassy flowstone |
| GeodeHeart, GeodeGlow | Crystals & Rocks | part-built (Claude) | — | the split-open geode's crystal lining and glow |
| Workshop (CuttingWheel, Bench, Lantern, Crate), TinyPick | Tools & Machinery | part-built (Claude) | — | the gem cutter's wheel, bench and lantern on a flowstone terrace; a dwarf pickaxe half-swallowed by crystal (scale cue) |
| DuckCrystal, WebPatch | Misc | part-built (Claude) | — | the crystal the Journal duck is frozen in; the Crystal Throat's pale web patches |

The Sleeping King (`Cave3.KingStatue`, 62 parts) is a placeholder that will be replaced by a custom
model, so it is not kept in ModelLibrary. The Chime Gate and its grown bridge, the blockers, the
Shard Bridge, the Mirror Pool and the lights are built in place and are not kept in ModelLibrary
either.

## Cave 4 (Magma Veins) props

Built from parts by `tools/studio/build_cave4_world.luau` (pools by `build_exploration.luau`) in the
same low-poly look: Basalt, Metal, Glass and Neon, no textures. One copy of each is kept in
ModelLibrary (attributes `Cave = 4`, `Source`).

| Name | Folder | Creator | Asset ID | Notes |
| --- | --- | --- | --- | --- |
| BasaltColumn, CinderCone, SlagMound | Crystals & Rocks | part-built (Claude) | — | a hexagonal column of three rotated blocks; a stepped cone with a glowing tip; a dark mound with lava spots |
| ObsidianShard, SulfurCluster, RubyCluster, SpinelCluster | Crystals & Rocks | part-built (Claude) | — | Glass shards and clusters in the cave's gem colours (Glass Shore, Brimstone Hall, Burning Bedrock, the Core Vent) |
| Anvil, ColdFurnace, Bellows, FireproofBucket, FoundryCrucible | Tools & Machinery | part-built (Claude) | — | the Forge Ruins set (the warm anvil has a faint glow and light; the duck sits in the bucket) and the sealed forge's crucible of molten gold |
| Minecart, BrokenTrack | Carts & Rails | part-built (Claude) | — | the cart at the altar island; a broken rail section from Glass Shore |
| MagmaCore, VentPlume, SulfurVent, CoolPool | Water & Effects | part-built (Claude) | — | the Crucible's core on its pedestal; the Core Vent's plume and pink halo; a steaming sulfur vent; a cooling pool's water and rim (the tagged `CoolPool` box is not in the copy) |
| PortcullisArch, ObsidianAltarChamber | Supports & Structures | part-built (Claude) | — | the layer 4 blocker's arch; the altar chamber's glass walls and dome, the altar and the Ember Heart source |
| ForgeFrame | Misc | part-built (Claude) | — | an iron post of the burnt-out forge hall |

The Slag Sluice, the blockers, the stairs, bridges, causeways, curbs, lava, falls, the tube's ribs,
the hopping columns, signs and lights are built in place and are not kept in ModelLibrary.

## Images

| Name | Asset ID | Used for |
| --- | --- | --- |
| icon_cash | 85213408962163 | Cash panel |
| icon_prisms | 90886787625362 | Prisms chip |
| icon_dust | 97205062170067 | Dust chip |
| icon_book | 116073344573855 | Book nav button |
| icon_vault | 72998978432504 | Vault nav button |
| icon_pets | 81959467102450 | Pets nav button |
| icon_skills | 81620824796036 | Skills nav button |
| icon_journal | 117701171054770 | Journal nav button |
| icon_bag | 136848772717117 | Bag bar |
| icon_sell | 90704117303809 | Sell chip |
| icon_ping | 75810109398591 | Ping chip |

All 11 icons were uploaded by Earl31946 and are set in `Theme.icons` (`src/client/UI/Theme.luau`).
