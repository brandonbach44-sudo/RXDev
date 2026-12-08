--!strict
-- Explorer's Journal discoveries per cave: zones, hidden areas, notes, ducks, eggs, challenges.
-- Placeholder: filled in milestone 8 from docs/gdd/08-caves.md (Explorer's Journal).

return {
	byCave = {} :: { [number]: { any } },
	fullCaveGemLuck = 0.01, -- fully discovering a cave: +1% Gem Luck, permanently
}
