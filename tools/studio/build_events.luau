--!nocheck
-- Milestone 5 world pieces, run once in Studio's Edit data model (Studio MCP execute_luau).
-- World content lives in the cloud-saved place, not git; this keeps it rebuildable.
--   workspace.World.Caves.Cave1.Area   Cave 1's layer-1 box, so the client knows you are in
--                                      Cave 1 (Where.luau) and the gate check covers it too
--   workspace.World.GemPlaza.EventBoard  the event board; each client fills it from the clock
--                                        (src/client/UI/EventHUD.luau)
local CS = game:GetService("CollectionService")
local cave1 = workspace.World.Caves.Cave1
local old = cave1:FindFirstChild("Area")
if old then
	old:Destroy()
end
local area = Instance.new("Part")
area.Name = "Area"
area.Anchored = true
area.CanCollide = false
area.CanQuery = false
area.CanTouch = false
area.Transparency = 1
-- The quarry and its tunnels: x -90..90, floor at -14 up to the rim, z 86..242.
area.Size = Vector3.new(182, 30, 158)
area.CFrame = CFrame.new(0, 0, 164)
area.Parent = cave1
CS:AddTag(area, "M3Build")

local plaza = workspace.World.GemPlaza
local oldBoard = plaza:FindFirstChild("EventBoard")
if oldBoard then
	oldBoard:Destroy()
end
local board = Instance.new("Part")
board.Name = "EventBoard"
board.Anchored = true
board.Size = Vector3.new(14, 9, 0.6)
-- Beside the mine entrance, facing the spawn.
board.CFrame = CFrame.lookAt(Vector3.new(24, 6, 60), Vector3.new(24, 6, 0))
board.Color = Color3.fromRGB(70, 50, 35)
board.Material = Enum.Material.WoodPlanks
board.Parent = plaza
local post = Instance.new("Part")
post.Name = "EventBoardPost"
post.Anchored = true
post.Size = Vector3.new(1, 6, 1)
post.CFrame = CFrame.new(24, 1, 60.6)
post.Color = Color3.fromRGB(70, 50, 35)
post.Material = Enum.Material.Wood
post.Parent = plaza
