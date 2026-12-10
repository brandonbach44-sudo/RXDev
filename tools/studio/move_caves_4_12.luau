--!nocheck
-- One-off (2026-12-09, Cave 3 rebuild): moves Caves 4 to 12 as one block by a single fixed
-- offset so the rebuilt Cave 3 (docs/caves/cave03-crystal-caverns.md) has room: a dome about
-- 280 studs across inside a rock mass about 430 across, and a Hum Chamber 126 studs under
-- Cave 2's exit ledge. Run once in Studio's Edit data model (Studio MCP execute_luau), before
-- build_cave3_cathedral.luau (since replaced by build_cave3_caverns.luau, which needed no
-- further offset).
--
-- Everything in workspace.World.Caves.Cave4..Cave12 is part-built (no terrain, no models, no
-- position attributes; checked before the move), so every BasePart's CFrame moves by OFFSET,
-- exactly as move_caves_3_12.luau did. The server reads every position from these parts, so
-- nothing in src/ stores a cave position. build_caves.luau carries the same offset
-- (CAVE4_OFFSET).
--
-- Cave 4's ramp top (the old Cave 3 hall's north doorway) was (-14, -156, 653); it lands at
-- (-14, -256, 873), the end of the exit tunnel from Cave 3's Hum Chamber. Cave 12's deepest
-- layer floor goes from -460 to -560 (FallenPartsDestroyHeight is already -1000).
--
-- Guard: the move is recorded on Cave4 (attribute MovedBy); running again does nothing.

local OFFSET = Vector3.new(0, -100, 220)

local Caves = workspace.World.Caves
local cave4 = Caves.Cave4
if cave4:GetAttribute("MovedBy") then
	return "already moved by " .. tostring(cave4:GetAttribute("MovedBy"))
end

local moved = 0
for id = 4, 12 do
	local caveFolder = Caves:FindFirstChild(`Cave{id}`)
	if caveFolder then
		local parts = {}
		for _, d in caveFolder:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			elseif d:IsA("Model") then
				error(`{d:GetFullName()} is a Model: move it with PivotTo`)
			end
		end
		for i, p in parts do
			p.CFrame = p.CFrame + OFFSET
			if i % 1500 == 0 then
				task.wait()
			end
		end
		moved += #parts
		task.wait()
	end
end
cave4:SetAttribute("MovedBy", OFFSET)
return `moved {moved} parts by {OFFSET}`
