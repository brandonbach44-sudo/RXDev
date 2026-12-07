# Gem Depths: Game Design Document

Gem Depths (working title) is a Roblox gem-mining game: every rock is a roll on a rarity table, and every system pushes the player's odds toward rarer gems. Shiny cartoon gems, low-poly everything else, hold to mine on mobile.

The live design doc is in Claude Docs: https://claude.ai/artifact/CBMHqxaPMnnYgw7UUqN8eY. The files below are an export of it, one per tab. When the live doc changes, re-export these files in the same commit.

**Where numbers disagree, `gdd/02-numbers-and-balance.md` wins**, and the scripts in `tools/balance/` are its source.

| # | File | Covers |
|---|---|---|
| 00 | [Overview](gdd/00-overview.md) | Vision, core loop, odds system, gem catalog, tools, caves, automation, rebirth, plaza, economy, shop, battle pass, live-ops |
| 01 | [Build Plan](gdd/01-build-plan.md) | Tech stack, repo layout, config modules, services, save data, network calls, formulas, the 13 milestones with "done when" checks |
| 02 | [Numbers and Balance](gdd/02-numbers-and-balance.md) | Every odds table, luck formula, price, rebirth cost and the simulation results |
| 03 | [Game Feel](gdd/03-game-feel.md) | Celebration levels and the full animation and sound list (FX_/SFX_ ids) |
| 04 | [Mining Gameplay](gdd/04-mining-gameplay.md) | Rolls on break, lucky spots, Mimics, Ping, geodes, automation stages, offline earnings |
| 05 | [Gems](gdd/05-gems.md) | All 98 gems, values, prized gems, hardness, collection sets |
| 06 | [Variants and Mutations](gdd/06-variants-and-mutations.md) | Size, quality and the 16 mutations |
| 07 | [Secret Gems](gdd/07-secret-gems.md) | The 26 conditional secret gems |
| 08 | [Caves](gdd/08-caves.md) | The 12 caves, prices, layers, world layout, journal, hidden areas |
| 09 | [Guardians](gdd/09-guardians.md) | Boss fights, difficulty tiers, rewards, the 12 Guardians, the Deep Colossus |
| 10 | [Equipment](gdd/10-equipment.md) | Pickaxes, forge recipes, gear, enchants, charms, sockets, drones, consumables |
| 11 | [Companions and Rolls](gdd/11-companions-and-rolls.md) | Roll milestones, odds, the companion list, expeditions, auras |
| 12 | [Lucky Wheels](gdd/12-lucky-wheels.md) | The five wheels, prizes and the Daily Streak |
| 13 | [Vault and Style](gdd/13-vault-and-style.md) | The Vault, storage, pedestals, Signature Gem, Gemwear |
| 14 | [Gem Plaza](gdd/14-gem-plaza.md) | The five stands and the plaza layout |
| 15 | [Skill Tree](gdd/15-skill-tree.md) | The 5 branches and 67 perks |
| 16 | [Endgame](gdd/16-endgame.md) | Chapters, completion, long-term goals, update plan |
| 17 | [More Ideas](gdd/17-more-ideas.md) | Options for later updates |

Tabs 04, 07, 09, 11 to 14, 16 and 17 were exported as plain text with column-aligned tables; the rest are full markdown.
