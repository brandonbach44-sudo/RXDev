--!strict
-- Weighted picks. Callers pass their own Random so rolls can be seeded in tests.

local WeightedRandom = {}

-- Returns the index of the chosen weight. Zero and negative weights are never picked.
function WeightedRandom.pickIndex(weights: { number }, rng: Random): number
	local total = 0
	for _, w in weights do
		if w > 0 then
			total += w
		end
	end
	assert(total > 0, "WeightedRandom.pickIndex: no positive weights")
	local roll = rng:NextNumber() * total
	local last = 0
	for i, w in weights do
		if w > 0 then
			last = i
			roll -= w
			if roll < 0 then
				return i
			end
		end
	end
	return last -- floating point left a sliver; give it to the last valid entry
end

-- Luck-adjusted weights: w' = w * (1 + (L - 1) * s). Used for sizes and qualities.
function WeightedRandom.luckWeights(weights: { number }, sensitivities: { number }, luck: number): { number }
	local out = table.create(#weights)
	for i, w in weights do
		out[i] = w * (1 + (luck - 1) * sensitivities[i])
	end
	return out
end

-- The same weights as probabilities that add up to 1.
function WeightedRandom.normalize(weights: { number }): { number }
	local total = 0
	for _, w in weights do
		total += math.max(w, 0)
	end
	local out = table.create(#weights)
	for i, w in weights do
		out[i] = if total > 0 then math.max(w, 0) / total else 0
	end
	return out
end

return WeightedRandom
