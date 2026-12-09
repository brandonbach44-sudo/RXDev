--!nocheck
-- One-off (2026-12-09, Cave 2 rebuild): moves Caves 3 to 12 as one block by a single fixed
-- offset so the rebuilt Cave 2 (docs/caves/cave02-mossy-tunnels.md) has room: about 260 x 220
-- studs, about 60 studs of descent. Run once in Studio's Edit data model (Studio MCP
-- execute_luau), before build_cave2_tunnels.luau.
--
-- Everything in workspace.World.Caves.Cave3..Cave12 is part-built (no terrain, no models, no
-- position attributes; checked before the move), so every BasePart's CFrame moves by OFFSET:
-- gates, ramps, Areas, spawn markers, camps, sell carts, Journal zones, hidden boxes, pockets
-- and props alike. Their layout relative to each other is unchanged. The server reads every
-- position from these parts (TravelService, NodeService, JournalService), so nothing in src/
-- stores a cave position. build_caves.luau carries the same offset (LATER_CAVES_OFFSET).
--
-- Cave 3's ramp top was Cave 2's old north door, (-14, -38, 415); it lands at (-14, -132, 511),
-- the end of Cave 2's exit tunnel from the Old Well. Cave 12's deepest layer floor goes from
-- -366 to -460, so FallenPartsDestroyHeight drops from -500 to -1000.
--
-- Guard: the move is recorded on Cave3 (attribute MovedBy); running again does nothing.

local OFFSET = Vector3.new(0, -94, 96)

local Caves = workspace.World.Caves
local cave3 = Caves.Cave3
if cave3:GetAttribute("MovedBy") then
	return "already moved by " .. tostring(cave3:GetAttribute("MovedBy"))
end

local moved = 0
for id = 3, 12 do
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
cave3:SetAttribute("MovedBy", OFFSET)
workspace.FallenPartsDestroyHeight = -1000
return `moved {moved} parts by {OFFSET}`
