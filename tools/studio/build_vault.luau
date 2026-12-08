--!nocheck
-- Placeholder Vault for milestone 4, run once in Studio's Edit data model (Studio MCP
-- execute_luau). World content lives in the cloud-saved place, not git; this script is kept
-- so the placeholders can be rebuilt the same way. Running it again replaces what it built.
--
-- Builds (conventions: src/server/Services/VaultService.luau):
--   ServerStorage.VaultTemplate   the private room every player gets a copy of: Floor
--                                 (PrimaryPart), walls, roof, lights, Spawn, Exit, Pedestal1..5,
--                                 Chest1..3, OwnerSign
--   workspace.World.GemPlaza.VaultDoors   Door1..12 along the plaza's east side

local ServerStorage = game:GetService("ServerStorage")

local W, D, H, T = 64, 44, 18, 2 -- room interior width (X), depth (Z), height; wall thickness
local STONE = Color3.fromRGB(86, 80, 104)
local FLOOR = Color3.fromRGB(70, 62, 88)
local GOLD = Color3.fromRGB(220, 180, 90)

local function part(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function light(parent, pos)
	local lamp = part(parent, "Lamp", Vector3.new(1.4, 1.4, 1.4), CFrame.new(pos), Color3.fromRGB(255, 220, 160), Enum.Material.Neon, { CanCollide = false })
	local l = Instance.new("PointLight")
	l.Range = 36
	l.Brightness = 1.6
	l.Color = Color3.fromRGB(255, 225, 180)
	l.Parent = lamp
end

-- Clear an earlier run.
local old = ServerStorage:FindFirstChild("VaultTemplate")
if old then
	old:Destroy()
end
local oldDoors = workspace.World.GemPlaza:FindFirstChild("VaultDoors")
if oldDoors then
	oldDoors:Destroy()
end

---------------------------------------------------------------- the room
local room = Instance.new("Model")
room.Name = "VaultTemplate"
local floor = part(room, "Floor", Vector3.new(W + 2 * T, 2, D + 2 * T), CFrame.new(0, -1, 0), FLOOR, Enum.Material.Marble)
room.PrimaryPart = floor
part(room, "Roof", Vector3.new(W + 2 * T, 2, D + 2 * T), CFrame.new(0, H + 1, 0), STONE, Enum.Material.Slate)
part(room, "Wall", Vector3.new(W + 2 * T, H, T), CFrame.new(0, H / 2, D / 2 + T / 2), STONE, Enum.Material.Slate)
part(room, "Wall", Vector3.new(W + 2 * T, H, T), CFrame.new(0, H / 2, -D / 2 - T / 2), STONE, Enum.Material.Slate)
part(room, "Wall", Vector3.new(T, H, D), CFrame.new(W / 2 + T / 2, H / 2, 0), STONE, Enum.Material.Slate)
part(room, "Wall", Vector3.new(T, H, D), CFrame.new(-W / 2 - T / 2, H / 2, 0), STONE, Enum.Material.Slate)
-- A gold trim and a carpet down the middle, so it reads as a treasure room.
part(room, "Trim", Vector3.new(W, 0.6, 0.6), CFrame.new(0, H - 2, D / 2 - 0.3), GOLD, Enum.Material.Metal)
part(room, "Carpet", Vector3.new(8, 0.1, D - 6), CFrame.new(0, 0.05, 0), Color3.fromRGB(140, 30, 40), Enum.Material.Fabric)
for x = -W / 2 + 10, W / 2 - 10, 22 do
	for z = -D / 2 + 10, D / 2 - 10, 24 do
		light(room, Vector3.new(x, H - 1.5, z))
	end
end

-- Arrival point by the south door, and the way back to the plaza.
part(room, "Spawn", Vector3.new(6, 1, 6), CFrame.new(0, 0.5, -D / 2 + 6), FLOOR, Enum.Material.SmoothPlastic, {
	Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
})
part(room, "Exit", Vector3.new(8, 11, 1), CFrame.new(0, 5.5, -D / 2 + 0.6), Color3.fromRGB(120, 84, 50), Enum.Material.WoodPlanks)

-- Five pedestals in an arc facing the door; gems sit on their top face.
for i = 1, 5 do
	local x = (i - 3) * 11
	local z = D / 2 - 12 + math.abs(i - 3) * -2
	part(room, `Pedestal{i}`, Vector3.new(4, 4, 4), CFrame.new(x, 2, z), Color3.fromRGB(225, 220, 235), Enum.Material.Marble)
	part(room, "Plinth", Vector3.new(5, 0.6, 5), CFrame.new(x, 0.3, z), GOLD, Enum.Material.Metal)
end

-- Storage chests along the side walls; they fill with storage.
for i, x in { -W / 2 + 5, W / 2 - 5 } do
	part(room, `Chest{i}`, Vector3.new(6, 4, 4), CFrame.new(x, 2, -2), Color3.fromRGB(130, 90, 50), Enum.Material.WoodPlanks, { Transparency = 0.35 })
end
part(room, "Chest3", Vector3.new(6, 4, 4), CFrame.new(-W / 2 + 5, 2, 8), Color3.fromRGB(130, 90, 50), Enum.Material.WoodPlanks, { Transparency = 0.35 })

part(room, "OwnerSign", Vector3.new(14, 3, 0.5), CFrame.new(0, H - 5, D / 2 - 0.4), Color3.fromRGB(120, 84, 50), Enum.Material.WoodPlanks)
room.Parent = ServerStorage

---------------------------------------------------------------- the doors
local doors = Instance.new("Folder")
doors.Name = "VaultDoors"
for i = 1, 12 do
	local z = -12 + (i - 1) * 6
	local pos = Vector3.new(40, 4, z)
	part(doors, `Door{i}`, Vector3.new(4.5, 8, 1), CFrame.lookAt(pos, pos + Vector3.new(-1, 0, 0)), Color3.fromRGB(100, 70, 45), Enum.Material.WoodPlanks)
	part(doors, "Frame", Vector3.new(5.5, 9, 1.2), CFrame.lookAt(pos + Vector3.new(0.3, 0.5, 0), pos + Vector3.new(-1, 0.5, 0)), Color3.fromRGB(80, 76, 90), Enum.Material.Slate)
end
part(doors, "Sign", Vector3.new(1, 3, 20), CFrame.new(41, 11, 21), Color3.fromRGB(120, 84, 50), Enum.Material.WoodPlanks)
local gui = Instance.new("BillboardGui")
gui.Size = UDim2.fromOffset(240, 50)
gui.StudsOffset = Vector3.new(0, 2.6, 0)
gui.MaxDistance = 120
local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.Font = Enum.Font.FredokaOne
label.TextScaled = true
label.TextColor3 = Color3.fromRGB(255, 230, 160)
label.TextStrokeTransparency = 0.2
label.Text = "VAULTS"
label.Parent = gui
gui.Parent = doors:FindFirstChild("Sign")
doors.Parent = workspace.World.GemPlaza

return `room parts {#room:GetDescendants()}, doors {#doors:GetChildren()}`
