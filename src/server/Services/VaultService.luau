--!strict
-- The Vault in the world (docs/gdd/13-vault-and-style.md): each player's private room, its
-- labelled pedestals and storage chests, the row of Vault doors in Gem Plaza, visiting, and the
-- Signature Gem above every player's nameplate. Storage and pedestal data live in
-- InventoryService; this draws them and moves people between the plaza and the rooms.
--
-- World layout (built in Studio; see tools/studio/build_vault.luau):
--   ServerStorage.VaultTemplate   Model, PrimaryPart = Floor. Children: Spawn (arrival point),
--                                 Exit (way back to the plaza), Pedestal1..5 (a gem sits on top),
--                                 Chest1..n (fill up with storage), OwnerSign
--   workspace.World.GemPlaza.VaultDoors   Door1..12 parts, one per server slot
-- Rooms are cloned per player into workspace.World.Vaults, far from the mine, while the owner is
-- in the server. Anyone in the server can visit: by the owner's door, or by name (VisitVault).
--
-- Effects: VAULT_ENTER (the client's door and lights moment, on VaultEntered), VAULT_PLACE (the
-- gem rises onto its pedestal and the label lights; Legendary and up get a glass case).
--
-- API: VaultService.enter(player, owner), VaultService.leave(player), VaultService.roomOf(player)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)

local ROOM_ORIGIN = Vector3.new(0, 600, 3000)
local ROOM_SPACING = 300
local MAX_SLOTS = Config.Economy.serverSize
local SIGNATURE_NAME = "SignatureGem"

local VaultService = {}

type Room = { model: Model, slot: number, shown: { [string]: string } }

local rooms: { [Player]: Room } = {}
local slots: { [number]: Player } = {}
local visiting: { [Player]: Player } = {} -- visitor -> owner whose room they are in
local shownSignature: { [Player]: string } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function moveTo(player: Player, part: BasePart, ahead: number?)
	local character = player.Character
	if character then
		character:PivotTo(part.CFrame * CFrame.new(0, part.Size.Y / 2 + 3, -(ahead or 0)))
	end
end

local function doorOf(owner: Player): BasePart?
	local room = rooms[owner]
	local plaza = workspace:FindFirstChild("World") and (workspace :: any).World:FindFirstChild("GemPlaza")
	local doors = plaza and plaza:FindFirstChild("VaultDoors")
	local door = room and doors and doors:FindFirstChild(`Door{room.slot}`)
	return if door and door:IsA("BasePart") then door else nil
end

---------------------------------------------------------------- drawing

local function plainPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

local function textLabel(parent: Instance, text: string, size: number, color: Color3, y: number)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, size + 6)
	label.Position = UDim2.fromOffset(0, y)
	label.Font = Enum.Font.FredokaOne
	label.TextSize = size
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = parent
end

-- The pedestal label: full name, odds of that exact find, where and when (docs/gdd/13).
local function labelFor(profile: any, key: string): { string }
	local info = GemInfo.describe(key) :: GemInfo.Info
	local find = profile.finds[key]
	local lines = { `{info.tier.badge} {info.name}` }
	if find then
		table.insert(lines, `1 in {Format.commas(find.oneIn)}`)
		local cave = Config.Caves.list[find.cave]
		table.insert(lines, `{cave and cave.name or "?"}, layer {find.layer}, {os.date("!%d %B", find.at)}`)
	else
		local gem = Config.Gems.byId[info.gemId]
		table.insert(lines, Config.Caves.list[if gem then gem.cave else 1].name)
	end
	return lines
end

-- Draws one pedestal's gem, case and label. `animate` plays VAULT_PLACE.
local function drawPedestal(owner: Player, room: Room, slot: number, key: string?, animate: boolean)
	local pedestal = room.model:FindFirstChild(`Pedestal{slot}`)
	if not (pedestal and pedestal:IsA("BasePart")) then
		return
	end
	local old = pedestal:FindFirstChild("Display")
	if old then
		old:Destroy()
	end
	local profile = DataService.get(owner)
	local info = key and GemInfo.describe(key)
	if not (profile and key and info) then
		return
	end
	local display = Instance.new("Model")
	display.Name = "Display"
	local top = pedestal.CFrame * CFrame.new(0, pedestal.Size.Y / 2, 0)
	local size = if info.tier.rank >= Config.Economy.vault.glassCaseFromRank then 2.4 else 1.8

	local gem = plainPart("Gem", Vector3.one * size, info.color, Enum.Material.SmoothPlastic)
	gem.Shape = Enum.PartType.Ball
	gem.Reflectance = 0.1
	local rest = top * CFrame.new(0, size / 2 + 0.6, 0)
	gem.CFrame = if animate then rest * CFrame.new(0, -size, 0) else rest
	gem.Parent = display
	if info.tier.rank >= 4 then
		local light = Instance.new("PointLight")
		light.Color = info.tier.color
		light.Range = 12
		light.Brightness = 2
		light.Parent = gem
	end
	if info.prized then -- a gold base so visitors see a Prized gem at a glance
		local base = plainPart(
			"GoldBase",
			Vector3.new(pedestal.Size.X * 0.9, 0.3, pedestal.Size.Z * 0.9),
			Color3.fromRGB(255, 200, 60),
			Enum.Material.Neon
		)
		base.CFrame = top * CFrame.new(0, 0.15, 0)
		base.Parent = display
	end
	local case: Part? = nil
	if info.tier.rank >= Config.Economy.vault.glassCaseFromRank then
		case = plainPart(
			"GlassCase",
			Vector3.new(size + 1.2, size + 1.8, size + 1.2),
			Color3.fromRGB(200, 230, 255),
			Enum.Material.Glass
		)
		local caseRest = top * CFrame.new(0, (size + 1.8) / 2, 0);
		(case :: Part).Transparency = 0.7
		(case :: Part).CFrame = if animate then caseRest * CFrame.new(0, 6, 0) else caseRest;
		(case :: Part).Parent = display
		if animate then
			task.delay(0.6, function()
				TweenService:Create(case :: Part, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { CFrame = caseRest })
					:Play()
			end)
		end
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(260, 74)
	gui.StudsOffsetWorldSpace = Vector3.new(0, size / 2 + 2.2, 0)
	gui.MaxDistance = 40
	gui.LightInfluence = 0
	gui.Adornee = gem
	gui.Enabled = not animate
	for i, line in labelFor(profile, key) do
		textLabel(
			gui,
			line,
			if i == 1 then 18 else 14,
			if i == 1 then info.tier.color else Color3.fromRGB(235, 230, 245),
			(i - 1) * 22
		)
	end
	gui.Parent = display
	display.Parent = pedestal

	if animate then -- VAULT_PLACE: the gem rises, then the label lights up
		TweenService:Create(gem, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = rest })
			:Play()
		task.delay(0.6, function()
			gui.Enabled = true
		end)
	end
end

-- Chests fill with storage: each one's Fill part grows with its share of the storage.
local function drawChests(owner: Player, room: Room)
	local profile = DataService.get(owner)
	if not profile then
		return
	end
	local share = math.clamp(InventoryService.storageUsed(profile.storage) / math.max(profile.storageSize, 1), 0, 1)
	local chests = {}
	for _, child in room.model:GetChildren() do
		if child:IsA("BasePart") and string.match(child.Name, "^Chest%d+$") then
			table.insert(chests, child)
		end
	end
	table.sort(chests, function(a, b)
		return a.Name < b.Name
	end)
	for i, chest in chests do
		local own = math.clamp(share * #chests - (i - 1), 0, 1)
		local found = chest:FindFirstChild("Fill")
		local fill: Part
		if found and found:IsA("Part") then
			fill = found
		else
			fill = plainPart("Fill", Vector3.one, Color3.fromRGB(120, 200, 255), Enum.Material.Neon)
			fill.Parent = chest
		end
		local height = math.max(own * chest.Size.Y * 0.9, 0.05)
		fill.Size = Vector3.new(chest.Size.X * 0.8, height, chest.Size.Z * 0.8)
		fill.CFrame = chest.CFrame * CFrame.new(0, -chest.Size.Y / 2 + height / 2 + 0.05, 0)
		fill.Transparency = if own > 0 then 0.2 else 1
	end
end

-- The Signature Gem: a small gem and its name floating above the player's nameplate.
local function drawSignature(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild(SIGNATURE_NAME)
	if old then
		old:Destroy()
	end
	local profile = DataService.get(player)
	local key = profile and InventoryService.signatureOf(profile)
	local info = key and GemInfo.describe(key)
	if not info then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = SIGNATURE_NAME
	gui.Size = UDim2.fromOffset(200, 26)
	gui.StudsOffset = Vector3.new(0, 3.4, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromOffset(16, 16)
	icon.Position = UDim2.new(0.5, -60, 0.5, -8)
	icon.Rotation = 45
	icon.BackgroundColor3 = info.color
	icon.BorderSizePixel = 0
	icon.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = info.tier.color
	stroke.Thickness = 2
	stroke.Parent = icon
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -40, 1, 0)
	label.Position = UDim2.fromOffset(40, 0)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 15
	label.TextColor3 = info.tier.color
	label.TextStrokeTransparency = 0.3
	label.Text = info.gemName
	label.Parent = gui
	gui.Parent = head
end

-- Door label: owner name and Signature Gem; prompt to enter (owner) or visit (everyone else).
local function drawDoor(owner: Player)
	local door = doorOf(owner)
	if not door then
		return
	end
	local profile = DataService.get(owner)
	local key = profile and InventoryService.signatureOf(profile)
	local info = key and GemInfo.describe(key)
	local gui = door:FindFirstChild("OwnerLabel") :: BillboardGui?
	if not gui then
		local made = Instance.new("BillboardGui")
		made.Name = "OwnerLabel"
		made.Size = UDim2.fromOffset(220, 50)
		made.StudsOffsetWorldSpace = Vector3.new(0, door.Size.Y / 2 + 2, 0)
		made.MaxDistance = 60
		made.Parent = door
		gui = made
	end
	local labelGui = gui :: BillboardGui
	labelGui:ClearAllChildren()
	textLabel(labelGui, `{owner.DisplayName}'s Vault`, 18, Color3.fromRGB(255, 230, 160), 0)
	if info then
		textLabel(labelGui, info.gemName, 14, info.tier.color, 24)
	end
	door:SetAttribute("OwnerUserId", owner.UserId)
	local prompt = door:FindFirstChildWhichIsA("ProximityPrompt")
	if not prompt then
		local made = Instance.new("ProximityPrompt")
		made.HoldDuration = 0
		made.MaxActivationDistance = 10
		made.RequiresLineOfSight = false
		made.Triggered:Connect(function(who)
			local ownerId = door:GetAttribute("OwnerUserId")
			local target = ownerId and Players:GetPlayerByUserId(ownerId :: number)
			if target then
				VaultService.enter(who, target)
			end
		end)
		made.Parent = door
		prompt = made
	end
	(prompt :: ProximityPrompt).ActionText = "Enter"
	(prompt :: ProximityPrompt).ObjectText = `{owner.DisplayName}'s Vault`
end

local function clearDoor(slot: number)
	local plaza = workspace:FindFirstChild("World") and (workspace :: any).World:FindFirstChild("GemPlaza")
	local doors = plaza and plaza:FindFirstChild("VaultDoors")
	local door = doors and doors:FindFirstChild(`Door{slot}`)
	if door then
		door:SetAttribute("OwnerUserId", nil)
		for _, child in door:GetChildren() do
			if child.Name == "OwnerLabel" or child:IsA("ProximityPrompt") then
				child:Destroy()
			end
		end
	end
end

-- Redraws everything that shows this player's Vault, animating newly placed gems.
local function refresh(owner: Player)
	local room = rooms[owner]
	local profile = DataService.get(owner)
	if not (room and profile) then
		return
	end
	for slot = 1, Config.Economy.vault.pedestalsStart do
		local id = tostring(slot)
		local key = profile.pedestals[id]
		if room.shown[id] ~= key then
			drawPedestal(owner, room, slot, key, key ~= nil)
			room.shown[id] = key :: any
		end
	end
	drawChests(owner, room)
	drawSignature(owner)
	drawDoor(owner)
end

---------------------------------------------------------------- rooms and visits

local function makeRoom(owner: Player)
	local template = ServerStorage:FindFirstChild("VaultTemplate")
	if not (template and template:IsA("Model")) then
		warn("[VaultService] ServerStorage.VaultTemplate is missing; Vaults are disabled")
		return
	end
	local slot
	for i = 1, MAX_SLOTS do
		if not slots[i] then
			slot = i
			break
		end
	end
	if not slot then
		return
	end
	local model = template:Clone()
	model.Name = `Vault_{owner.UserId}`
	model:SetAttribute("OwnerUserId", owner.UserId)
	model:PivotTo(CFrame.new(ROOM_ORIGIN + Vector3.new((slot - 1) * ROOM_SPACING, 0, 0)))
	local world = workspace:WaitForChild("World")
	local folder = world:FindFirstChild("Vaults")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Vaults"
		folder.Parent = world
	end
	model.Parent = folder
	slots[slot] = owner
	rooms[owner] = { model = model, slot = slot, shown = {} }

	local sign = model:FindFirstChild("OwnerSign")
	if sign and sign:IsA("BasePart") then
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(300, 40)
		gui.StudsOffset = Vector3.new(0, 2, 0)
		textLabel(gui, `{owner.DisplayName}'s Vault`, 26, Color3.fromRGB(255, 230, 160), 0)
		gui.Parent = sign
	end
	local exit = model:FindFirstChild("Exit")
	if exit and exit:IsA("BasePart") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Leave"
		prompt.ObjectText = "Back to Gem Plaza"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function(who)
			VaultService.leave(who)
		end)
		prompt.Parent = exit
	end
	refresh(owner)
end

local function removeRoom(owner: Player)
	local room = rooms[owner]
	if not room then
		return
	end
	-- Anyone still inside goes back to the plaza.
	for visitor, host in visiting do
		if host == owner and visitor ~= owner then
			visiting[visitor] = nil
			local door = doorOf(owner)
			if door then
				moveTo(visitor, door, 6)
			end
			Net.fire("VaultEntered", visitor, nil)
		end
	end
	clearDoor(room.slot)
	room.model:Destroy()
	slots[room.slot] = nil
	rooms[owner] = nil
end

function VaultService.roomOf(player: Player): Model?
	local room = rooms[player]
	return room and room.model
end

-- Takes `player` into `owner`'s Vault (their own, or a visit).
function VaultService.enter(player: Player, owner: Player): boolean
	local room = rooms[owner]
	local spawn = room and room.model:FindFirstChild("Spawn")
	if not (spawn and spawn:IsA("BasePart") and rootOf(player)) then
		return false
	end
	visiting[player] = owner
	moveTo(player, spawn)
	Net.fire("VaultEntered", player, owner.UserId, owner.DisplayName)
	return true
end

-- Back to Gem Plaza, in front of the Vault door the player came through.
function VaultService.leave(player: Player): boolean
	local owner = visiting[player]
	visiting[player] = nil
	local door = owner and doorOf(owner)
	local plaza = workspace:FindFirstChild("World") and (workspace :: any).World:FindFirstChild("GemPlaza")
	local fallback = plaza and plaza:FindFirstChild("SpawnLocation")
	if door then
		moveTo(player, door, 6)
	elseif fallback and fallback:IsA("BasePart") then
		moveTo(player, fallback)
	end
	Net.fire("VaultEntered", player, nil)
	return true
end

function VaultService.start()
	InventoryService.onVaultChanged(refresh)
	DataService.onLoaded(function(player)
		makeRoom(player)
	end)
	DataService.onChanged(function(player, data)
		-- Storage fills and empties as gems come and go: keep the chests in step.
		local room = rooms[player]
		if room then
			drawChests(player, room)
		end
		-- A new rarest find becomes the default Signature Gem.
		local signature = InventoryService.signatureOf(data)
		if signature and signature ~= shownSignature[player] then
			shownSignature[player] = signature
			drawSignature(player)
			drawDoor(player)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			drawSignature(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			drawSignature(player)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		removeRoom(player)
		visiting[player] = nil
		shownSignature[player] = nil
	end)

	Net.handle("VisitVault", function(player, userId: number)
		local owner = Players:GetPlayerByUserId(userId)
		return owner ~= nil and VaultService.enter(player, owner)
	end)
	Net.handle("GoHome", function(player)
		return VaultService.enter(player, player)
	end)
	Net.handle("LeaveVault", function(player)
		return VaultService.leave(player)
	end)
end

return VaultService
