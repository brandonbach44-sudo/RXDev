--!nocheck
-- Zone names outside the Journal's cave zones (src/client/UI/ZoneHUD.luau): invisible boxes
-- named "ZoneName" with a ZoneName attribute show their name for 3 s when entered. Run in
-- Studio's Edit data model; running it again replaces them (tag "ZoneNames").
--   * Gem Plaza's mine entrance: the box replaces the always-on "MINE ENTRANCE" billboard on
--     its lintel, which this turns off.
local CollectionService = game:GetService("CollectionService")
local TAG = "ZoneNames"

for _, old in CollectionService:GetTagged(TAG) do
	old:Destroy()
end

local plaza = workspace.World.GemPlaza
local entrance = plaza:FindFirstChild("MineEntrance")
local made = {}
if entrance then
	local lintel = entrance:FindFirstChild("Lintel")
	local billboard = lintel and lintel:FindFirstChildOfClass("BillboardGui")
	if billboard then
		billboard.Enabled = false
	end
	local box = Instance.new("Part")
	box.Name = "ZoneName"
	box.Size = Vector3.new(22, 14, 16)
	box.CFrame = CFrame.new(0, 7, 68)
	box.Anchored = true
	box.Transparency = 1
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box:SetAttribute("ZoneName", "Mine Entrance")
	box.Parent = entrance
	CollectionService:AddTag(box, TAG)
	table.insert(made, "Mine Entrance")
end
return "zone names: " .. table.concat(made, ", ")
