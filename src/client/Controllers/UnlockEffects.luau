--!strict
-- Moments for unlocks and purchases (docs/gdd/03-game-feel.md, Unlocks and purchases):
--   LEVEL_UP     ring of light rises from the player, level number pops, "+1 Perk Point" chip;
--                every 10th level a bigger burst and a title card
--   BUY_PICKAXE  sparks fly and the pickaxe's name card rises (FORGE_GEMS first when forged)
--   UPGRADE_LEVEL / UPGRADE_MAX  a hammer clang and "+10% power"; level 10 a golden flash, "MAX"
--   BUY_GEAR     a sparkle outline on the character
--   BUY_CAVE / BUY_LAYER  the new place's name card (the gate itself opens in GateController);
--                layer 5 shakes the screen
--   New book page: "New page!" and the first-find Prisms over the player (the book button's
--                page flip is in ProgressHUD); a mastery star: a star pop-up; SET_DONE: a trophy
--                card for a finished cave or tier set
--   VAULT_ENTER  the screen fades through black with the door sound and the Vault's name card
-- Placeholder visuals until final effects are made; none of them blocks input.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Parent.UI.Theme)

local UnlockEffects = {}

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local GOLD = Color3.fromRGB(255, 205, 60)

local gui: Frame
local cardBusyUntil = 0

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- A title card in the upper middle of the screen: grows in, holds, fades. Cards queue.
local function card(title: string, subtitle: string?, color: Color3, seconds: number?)
	local wait = math.max(cardBusyUntil - os.clock(), 0)
	local hold = seconds or 1.6
	cardBusyUntil = os.clock() + wait + hold + 0.4
	task.delay(wait, function()
		-- A glass card tinted by the moment's colour: pops in (0.8 -> 1.05 -> 1), holds, fades.
		local frame = Instance.new("CanvasGroup")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.3)
		frame.Size = UDim2.fromOffset(0, if subtitle and subtitle ~= "" then 104 else 76)
		frame.AutomaticSize = Enum.AutomaticSize.X
		frame.Parent = gui
		local tint = Theme.rarity(color)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 32)
		pad.PaddingRight = UDim.new(0, 32)
		pad.Parent = frame
		Theme.glassGroup(frame, tint, "panel")
		local main = Instance.new("TextLabel")
		main.Size = UDim2.fromOffset(0, 60)
		main.AutomaticSize = Enum.AutomaticSize.X
		main.Position = UDim2.fromOffset(0, 8)
		main.BackgroundTransparency = 1
		main.TextSize = 44
		main.Text = title
		main.Parent = frame
		Theme.text(main, 44, "display", Color3.new(1, 1, 1))
		Theme.glow(main, tint)
		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromOffset(0, 66)
		sub.Size = UDim2.fromOffset(0, 28)
		sub.AutomaticSize = Enum.AutomaticSize.X
		sub.BackgroundTransparency = 1
		sub.TextSize = 20
		sub.Text = subtitle or ""
		sub.Parent = frame
		Theme.text(sub, 20, "body", Theme.lightText(tint))
		Theme.pop(frame)
		task.wait(hold)
		TweenService:Create(frame, TweenInfo.new(0.4), { GroupTransparency = 1 }):Play()
		Debris:AddItem(frame, 0.45)
	end)
end

-- Text that pops above the player and floats up.
local function popAbove(text: string, color: Color3, size: number)
	local at = root()
	if not at then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(240, 50)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextSize = size
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = billboard
	billboard.Parent = at
	TweenService:Create(billboard, TweenInfo.new(1.2, Enum.EasingStyle.Quad), {
		StudsOffsetWorldSpace = Vector3.new(0, 7, 0),
	}):Play()
	task.delay(0.8, function()
		TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(billboard, 1.3)
end

local function sparks(at: BasePart, color: Color3, amount: number)
	local attachment = Instance.new("Attachment")
	attachment.Parent = at
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Speed = NumberRange.new(10, 20)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Enabled = false
	emitter.Parent = attachment
	emitter:Emit(amount)
	Debris:AddItem(attachment, 1.5)
end

-- LEVEL_UP: a neon ring rises around the player and fades.
local function ring(color: Color3, big: boolean)
	local at = root()
	if not at then
		return
	end
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.3, if big then 9 else 6, if big then 9 else 6)
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.35
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	local base = at.Position - Vector3.new(0, 2.8, 0)
	part.CFrame = CFrame.new(base) * CFrame.Angles(0, 0, math.pi / 2)
	part.Parent = workspace
	local started = os.clock()
	local seconds = if big then 1.4 else 1
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - started) / seconds
		if t >= 1 or not part.Parent then
			connection:Disconnect()
			part:Destroy()
			return
		end
		local follow = root()
		local center = if follow then follow.Position - Vector3.new(0, 2.8, 0) else base
		part.CFrame = CFrame.new(center + Vector3.new(0, t * 6, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		part.Transparency = 0.35 + t * 0.65
	end)
end

local function shake(strength: number, seconds: number)
	local camera = workspace.CurrentCamera
	local started = os.clock()
	local rng = Random.new()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t > seconds then
			connection:Disconnect()
			return
		end
		local fade = 1 - t / seconds
		camera.CFrame *= CFrame.Angles(
			rng:NextNumber(-1, 1) * strength * fade,
			rng:NextNumber(-1, 1) * strength * fade,
			0
		)
	end)
end

local function onLevelUp(level: number, points: number)
	local big = level % 10 == 0
	ring(Color3.fromRGB(150, 220, 255), big)
	SoundController.play("LEVEL_UP", { pitch = if big then 0.9 else 1 })
	popAbove(`Level {level}!`, Color3.fromRGB(150, 220, 255), if big then 34 else 28)
	task.delay(0.5, function()
		popAbove(`+{points} Perk Point{if points == 1 then "" else "s"}`, GOLD, 20)
		SoundController.play("POINT_GAIN")
	end)
	local at = root()
	if at then
		sparks(at, Color3.fromRGB(150, 220, 255), if big then 60 else 25)
	end
	if big then
		card(`Level {level}`, "A milestone level!", Color3.fromRGB(150, 220, 255), 2)
	end
end

local function onPurchased(kind: string, id: any, detail: any)
	local at = root()
	if kind == "pickaxe" then
		local pickaxe = Config.Pickaxes.byId[id]
		local tierBoost = pickaxe and pickaxe.order or 1
		if detail then
			SoundController.play("FORGE_GEMS")
		end
		task.delay(if detail then 0.4 else 0, function()
			SoundController.play("BUY_PICKAXE", { pitch = 1.1 - tierBoost * 0.03 })
			if at then
				sparks(at, Config.Looks.pickaxe(id).hitSparks, 20 + tierBoost * 8)
			end
			card(
				pickaxe and pickaxe.name or id,
				`Power {pickaxe and pickaxe.power or "?"} · Hardness {pickaxe and pickaxe.hardness or "?"}`,
				GOLD,
				1.4 + tierBoost * 0.1
			)
		end)
	elseif kind == "upgrade" then
		local level = detail :: number
		if level >= Config.Pickaxes.upgrade.maxLevel then
			SoundController.play("UPGRADE_MAX")
			popAbove("MAX", GOLD, 34)
			if at then
				sparks(at, GOLD, 50)
			end
			card("MAX", "+1 Hardness", GOLD, 1.4)
		else
			SoundController.play("UPGRADE_LEVEL", { pitch = 0.9 + level * 0.02 })
			popAbove(`+10% power · Lv {level}`, GOLD, 22)
		end
	elseif kind == "gear" then
		SoundController.play("BUY_GEAR")
		local character = player.Character
		if character then
			local highlight = Instance.new("Highlight")
			highlight.FillTransparency = 1
			highlight.OutlineColor = GOLD
			highlight.Parent = character
			TweenService:Create(highlight, TweenInfo.new(1.2), { OutlineTransparency = 1 }):Play()
			Debris:AddItem(highlight, 1.3)
		end
		if at then
			sparks(at, GOLD, 18)
		end
	elseif kind == "cave" then
		local cave = Config.Caves.list[id]
		SoundController.play("BUY_CAVE")
		shake(0.006, 0.6)
		card(`Cave {id}`, cave and cave.name or "", Color3.fromRGB(255, 230, 150), 2)
	elseif kind == "layer" then
		local layer = detail :: number
		local cave = Config.Caves.list[id]
		SoundController.play("BUY_LAYER")
		if layer >= #Config.Caves.layers then
			shake(0.008, 0.8)
		end
		card(
			`Layer {layer}: {Config.Caves.layers[layer].name}`,
			`{cave and cave.name or ""} · +{math.floor(Config.Caves.layers[layer].luckBonus * 100 + 0.5)}% luck`,
			Color3.fromRGB(255, 230, 150),
			1.8
		)
	elseif kind == "autoSwing" then
		SoundController.play("AUTO_TOGGLE")
		card("Auto-Swing", "Switch it on from the HUD", GOLD, 1.6)
	elseif kind == "autoMiner" then
		SoundController.play("AUTO_TOGGLE")
		if at then
			sparks(at, GOLD, 24)
		end
		card("Auto-Miner", "Switch it on from the HUD and pick a mode", GOLD, 1.8)
	elseif kind == "drone" then
		-- BUY_DRONE: the drone unfolds with a beep (the drone screen plays the sound).
		local drone = Config.Drones.byId[id]
		card(drone and drone.name or "Drone", `Rolling in Cave {detail}`, Color3.fromRGB(150, 220, 255), 1.4)
	end
end

local function onBook(gemId: string, _entry, flags)
	if not flags then
		return
	end
	local gem = Config.Gems.byId[gemId]
	if flags.firstFind and gem then
		popAbove(`New page: {gem.name}`, Config.Tiers.byId[gem.tier].color, 22)
		if (flags.prisms or 0) > 0 then
			task.delay(0.5, function()
				popAbove(`+{flags.prisms} Prisms`, Color3.fromRGB(150, 230, 255), 20)
			end)
		end
	end
	if flags.newMutation then
		local mutation = Config.Mutations.byId[flags.newMutation]
		SoundController.play("MUTATION")
		card(
			`New mutation: {flags.newMutation}`,
			`x{mutation and mutation.multiplier or "?"} value · +{Config.Collection.firstMutationPrisms} Prisms`,
			Color3.fromRGB(200, 150, 255),
			2
		)
	end
	if flags.star and gem then
		SoundController.play("STAR_GAIN")
		popAbove(`★ {flags.star} star: {gem.name}`, GOLD, 22)
	end
	if (flags.masteryPoints or 0) > 0 then
		popAbove(`+{flags.masteryPoints} Perk Point`, GOLD, 20)
	end
	local sets: { string } = flags.sets or {}
	for _, setId in sets do
		local kind, id = string.match(setId, "^(%a+):(.+)$")
		SoundController.play("SET_DONE")
		if kind == "cave" then
			local cave = Config.Caves.list[tonumber(id) or 0]
			card(
				"🏆 Set complete",
				`{cave and cave.name or ""}: +{math.floor(Config.Collection.caveSetSellBonus * 100)}% sale value`,
				GOLD,
				2.2
			)
		elseif kind == "tier" and id then
			local luck = Config.Collection.tierSetLuck[id] or 0
			card(
				"🏆 Set complete",
				`Every {id} gem: +{luck * 100}% luck, title "{Config.Collection.tierTitle(id)}"`,
				GOLD,
				2.4
			)
		end
	end
end

-- SECRET_FOUND: a title card, and the riddle reveals its answer.
local function onSecret(secretId: string, info)
	local secret = Config.Secrets.byId[secretId]
	if not secret then
		return
	end
	SoundController.play("SECRET_FOUND")
	card("SECRET FOUND", `{secret.name}: "{secret.riddle}"`, Color3.fromRGB(200, 150, 255), 3)
	if info and info.firstTime and (info.count or 0) > 0 then
		task.delay(3.4, function()
			popAbove(`Secrets found: {info.count}`, Color3.fromRGB(200, 150, 255), 20)
		end)
	end
end

-- VAULT_ENTER: a quick fade through black as the door swings, then the Vault's name.
local function onVaultEntered(ownerUserId: number?, ownerName: string?)
	local fade = Instance.new("Frame")
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BackgroundTransparency = 0
	fade.ZIndex = 20
	fade.Parent = gui
	TweenService:Create(fade, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	Debris:AddItem(fade, 0.7)
	if ownerUserId then
		SoundController.play("VAULT_ENTER")
		local mine = ownerUserId == player.UserId
		card(
			if mine then "Your Vault" else `{ownerName}'s Vault`,
			if mine then "Home sweet home" else "Visiting",
			GOLD,
			1.4
		)
	end
end

local function onReturned(cave: number, reason: string)
	local name = Config.Caves.list[cave] and Config.Caves.list[cave].name or ""
	card(
		if reason == "layer" then "That layer is sealed" else "That gate is sealed",
		`Back to the {name} camp · buy the gate to go deeper`,
		Color3.fromRGB(255, 140, 120),
		2
	)
end

function UnlockEffects.start()
	gui = Theme.layer("Popups")
	Net.listen("LevelUp", onLevelUp)
	Net.listen("Purchased", onPurchased)
	Net.listen("ReturnedToCamp", onReturned)
	Net.listen("BookChanged", onBook)
	Net.listen("VaultEntered", onVaultEntered)
	Net.listen("SecretFound", onSecret)
end

return UnlockEffects
