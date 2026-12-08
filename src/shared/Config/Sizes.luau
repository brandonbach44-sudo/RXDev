--!strict
-- Size roll. Weights and multipliers: docs/gdd/02-numbers-and-balance.md and
-- docs/gdd/06-variants-and-mutations.md; sensitivities: docs/gdd/01-build-plan.md (Formulas).
-- weight is a percentage; sensitivity s scales how much Size Luck helps: w' = w * (1 + (L - 1) * s).

export type Size = {
	id: string,
	weight: number,
	multiplier: number,
	sensitivity: number,
	backpackSlots: number,
}

local list: { Size } = {
	{ id = "Tiny", weight = 15, multiplier = 0.5, sensitivity = 0, backpackSlots = 1 },
	{ id = "Small", weight = 25, multiplier = 0.8, sensitivity = 0, backpackSlots = 1 },
	{ id = "Normal", weight = 45, multiplier = 1, sensitivity = 0, backpackSlots = 1 },
	{ id = "Large", weight = 10, multiplier = 1.5, sensitivity = 0.5, backpackSlots = 1 },
	{ id = "Huge", weight = 4, multiplier = 3, sensitivity = 0.75, backpackSlots = 1 },
	{ id = "Giant", weight = 0.9, multiplier = 8, sensitivity = 0.9, backpackSlots = 5 },
	{ id = "Colossal", weight = 0.1, multiplier = 25, sensitivity = 1, backpackSlots = 20 },
}

local byId: { [string]: Size } = {}
for _, size in list do
	byId[size.id] = size
end

return {
	list = list,
	byId = byId,
	default = "Normal",
}
