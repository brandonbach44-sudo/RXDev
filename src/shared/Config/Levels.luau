--!strict
-- Levels and XP. Source: docs/gdd/15-skill-tree.md (How the tree works, Levels and XP).
-- XP per tier lives on each tier (Config.Tiers). Every break gives
--   tier XP x (1 + caveBonus x cave number) x size multiplier x quality multiplier,
-- and the next level needs xpBase x level ^ xpExponent XP. Each level gives a perk point;
-- spending them arrives in milestone 7.

local Levels = {
	caveBonus = 0.25,
	xpBase = 100,
	xpExponent = 1.6,
	cap = 200,
	pointsPerLevel = 1,
}

-- XP needed to go from `level` to `level + 1`.
function Levels.xpToNext(level: number): number
	return math.floor(Levels.xpBase * level ^ Levels.xpExponent + 0.5)
end

return Levels
