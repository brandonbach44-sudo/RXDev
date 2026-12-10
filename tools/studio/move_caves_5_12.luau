--!nocheck
-- One-off (2026-12-09, Cave 4 rebuild): moves Caves 5 to 12 as one block by a single fixed
-- offset so the rebuilt Cave 4 (docs/caves/cave04-magma-veins.md) has room: a molten delta about
-- 350 studs wide and 410 long, stepping down 80 studs from its Slag Sluice to the Crucible. Run
-- once in Studio's Edit data model (Studio MCP execute_luau), before build_cave4_veins.luau.
--
-- Everything in workspace.World.Caves.Cave5..Cave12 is part-built (no terrain, no models), so
-- every BasePart's CFrame moves by OFFSET, as move_caves_4_12.luau did. build_caves.luau carries
-- the same offset (CAVE5_OFFSET).
--
-- Cave 5's ramp top (the old Cave 4 hall's north doorway) was (-14, -279.8, 1014.5); it lands at
-- (8, -335.8, 1390.5), the end of the exit tunnel south from the Crucible (floor -336, centred on
-- x 8). Cave 12's deepest layer floor goes down by 56 (FallenPartsDestroyHeight is -1000).
--
-- Guard: the move is recorded on Cave5 (attribute MovedForCave4); running again does nothing.

local OFFSET = Vector3.new(22, -56, 376)

local Caves = workspace.World.Caves
local cave5 = Caves.Cave5
if cave5:GetAttribute("MovedForCave4") then
	return "already moved by " .. tostring(cave5:GetAttribute("MovedForCave4"))
end

local moved = 0
for id = 5, 12 do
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
cave5:SetAttribute("MovedForCave4", OFFSET)
return `moved {moved} parts in Caves 5-12 by {OFFSET}`
