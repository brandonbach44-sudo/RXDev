--!strict
-- The collection book: first-find rewards, mastery stars and set bonuses.
-- First-find Prisms: docs/gdd/02-numbers-and-balance.md (Prisms) and
-- tools/balance/currencies.py FIRST_FIND_PRISMS. Mastery: docs/gdd/06-variants-and-mutations.md.
-- Sets: docs/gdd/05-gems.md (Collection sets); the tier-set split is the milestone 4 decision.

export type Star = {
	id: string,
	found: number, -- copies found to reach it
	value: number, -- sale value bonus for that gem
	sizeLuck: number?, -- Size Luck for that gem (applies once sizes roll, milestone 5)
	qualityLuck: number?, -- Quality Luck for that gem (milestone 5)
	badge: boolean?, -- a nameplate badge for that gem
}

local stars: { Star } = {
	{ id = "Bronze", found = 10, value = 0.05 },
	{ id = "Silver", found = 100, value = 0.10 },
	{ id = "Gold", found = 1_000, value = 0.20, sizeLuck = 0.05 },
	{ id = "Diamond", found = 10_000, value = 0.35, qualityLuck = 0.10 },
	{ id = "Master", found = 100_000, value = 0.50, badge = true },
}

local Collection = {
	-- Prisms paid once, the first time each gem is found.
	firstFindPrisms = {
		Common = 5,
		Uncommon = 10,
		Rare = 15,
		Epic = 25,
		Legendary = 40,
		Mythic = 75,
		Exotic = 150,
		Divine = 300,
		Celestial = 600,
	} :: { [string]: number },

	-- The Mutation Book (docs/gdd/06-variants-and-mutations.md): the first find of each mutation
	-- pays Prisms (docs/gdd/02-numbers-and-balance.md: 50 per first mutation) and a Gold Roll
	-- (tools/balance/companions.py FIRST_MUTATION_ROLL); all 16 give a title.
	firstMutationPrisms = 50,
	firstMutationRoll = "Gold",
	allMutationsTitle = "Mutant Collector",

	stars = stars,
	starsPerPerkPoint = 25, -- every 25 stars across all gems gives 1 skill point
	maxMasteryPerkPoints = 60,

	-- Finishing a cave set (every gem native to that cave): permanent sale value bonus.
	caveSetSellBonus = 0.02,
	-- Finishing a tier set (every gem of that tier): permanent Gem Luck and a title.
	tierSetLuck = {
		Common = 0.005,
		Uncommon = 0.005,
		Rare = 0.005,
		Epic = 0.01,
		Legendary = 0.01,
		Mythic = 0.01,
		Exotic = 0.015,
		Divine = 0.015,
		Celestial = 0.02,
	} :: { [string]: number },
}

-- How many stars a gem has after `found` copies (0 to 5), and the star reached, if any.
function Collection.starsFor(found: number): (number, Star?)
	local count, reached = 0, nil
	for i, star in stars do
		if found >= star.found then
			count, reached = i, star
		end
	end
	return count, reached
end

-- The sale value bonus mastery gives a gem after `found` copies.
function Collection.masteryValue(found: number): number
	local _, star = Collection.starsFor(found)
	return if star then star.value else 0
end

-- "Mythic Hunter" and so on, for finishing a tier set.
function Collection.tierTitle(tierId: string): string
	return `{tierId} Hunter`
end

return Collection
