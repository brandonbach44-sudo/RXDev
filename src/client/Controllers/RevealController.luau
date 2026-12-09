--!strict
-- Gem reveals. A found gem arcs out of the broken rock, bobs, then flies to the player
-- (GEM_POP, GEM_COLLECT, VALUE_POPUP). FIND_POPUP: a glass chip at the rock in the gem's rarity
-- tint shows the tier badge, tier name and gem name (never colour alone), rising and fading
-- over 1.5 s; nothing floats over the player. Bigger finds add effects by Celebration level:
-- 1 a coloured burst and a "Rare!" pop-up, 2 a light beam and a tiny camera shake,
-- 3 and up a bigger burst and a longer hold (full level 3+ shows come in later milestones).
-- Epic and better gems glow.
--
-- Other players' finds show too (OtherFound): the same gem pops out and flies to them, at half
-- size and without sounds below level 1, the "Rare!" pop-up or camera shake; their find pop-up
-- (with the finder's name) shows only for Legendary or better, and their level 2+ beams show,
-- as the Celebration table says.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Parent.UI.Theme)

local RevealController = {}

local player = Players.LocalPlayer
local rng = Random.new()

local GLOW_FROM_RANK = 4 -- Epic
local HOLD_SECONDS = { 0.45, 0.8, 1.2, 1.8 } -- by level 0, 1, 2, 3+
local FIND_POPUP_SECONDS = 1.5 -- the find pop-up rises and fades over this
local FIND_POPUP_RISE = 2.5 -- studs
local OTHERS_POPUP_FROM_RANK = 5 -- other players' finds get a pop-up from Legendary up

-- FIND_POPUP: a glass chip at the broken rock in the gem's rarity tint, with the tier badge,
-- tier and gem name (never colour alone); it rises and fades over FIND_POPUP_SECONDS. It stays
-- where the rock was: nothing follows the gem or floats over a player.
local function findPopup(at: Vector3, tier: any, name: string, level: number, finder: string?)
	local anchor = Instance.new("Part")
	anchor.Name = "FindPopup"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(at)
	anchor.Parent = workspace
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(300, 36)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.2, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 90
	local group = Instance.new("CanvasGroup")
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Position = UDim2.fromScale(0.5, 0.5)
	group.Size = UDim2.fromOffset(0, 32)
	group.AutomaticSize = Enum.AutomaticSize.X
	group.Parent = gui
	local tint = Theme.rarity(tier.color)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 5)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = group
	Theme.glassGroup(group, tint, "chip")
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(0, 32)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.ZIndex = 2
	row.Parent = group
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	local badge = Instance.new("TextLabel")
	badge.Size = UDim2.fromOffset(22, 22)
	badge.BackgroundColor3 = tier.color
	badge.Text = tier.badge
	badge.TextSize = 15
	badge.ZIndex = 2
	badge.LayoutOrder = 1
	badge.Parent = row
	Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 6)
	Theme.text(badge, 15, "display", Color3.new(1, 1, 1))
	local text = Instance.new("TextLabel")
	text.AutomaticSize = Enum.AutomaticSize.X
	text.Size = UDim2.fromOffset(0, 24)
	text.BackgroundTransparency = 1
	text.Text = if finder then `{finder}: {tier.name} · {name}` else `{tier.name} · {name}`
	text.ZIndex = 2
	text.LayoutOrder = 2
	text.Parent = row
	Theme.text(text, if level >= 2 then 19 else 16, "display", Theme.lightText(tint))
	gui.Parent = anchor
	Theme.pop(group)
	TweenService:Create(gui, TweenInfo.new(FIND_POPUP_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(0, 1.2 + FIND_POPUP_RISE, 0),
	}):Play()
	TweenService:Create(
		group,
		TweenInfo.new(
			FIND_POPUP_SECONDS * 0.5,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In,
			0,
			false,
			FIND_POPUP_SECONDS * 0.5
		),
		{ GroupTransparency = 1 }
	):Play()
	Debris:AddItem(anchor, FIND_POPUP_SECONDS + 0.1)
end

local function popText(at: BasePart, text: string, color: Color3, size: number, offsetY: number, seconds: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(240, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextSize = size
	textLabel.Parent = gui
	Theme.text(textLabel, size, "display", color)
	Theme.glow(textLabel, Theme.rarity(color))
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = textLabel
	gui.Parent = at
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	TweenService:Create(gui, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(0, offsetY + 2.5, 0),
	}):Play()
	task.delay(seconds * 0.6, function()
		TweenService
			:Create(textLabel, TweenInfo.new(seconds * 0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
			:Play()
	end)
	Debris:AddItem(gui, seconds)
end

local function burst(gem: BasePart, color: Color3, amount: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.7, 0)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(8, 16)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Enabled = false
	emitter.Parent = gem
	emitter:Emit(amount)
end

local function beam(position: Vector3, color: Color3)
	local column = Instance.new("Part")
	column.Shape = Enum.PartType.Cylinder
	column.Size = Vector3.new(60, 1.2, 1.2)
	column.CFrame = CFrame.new(position + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	column.Material = Enum.Material.Neon
	column.Color = color
	column.Transparency = 0.3
	column.Anchored = true
	column.CanCollide = false
	column.CanQuery = false
	column.CanTouch = false
	column.Parent = workspace
	TweenService:Create(column, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Size = Vector3.new(60, 0.2, 0.2),
	}):Play()
	Debris:AddItem(column, 1.2)
end

local function shakeCamera(strength: number, seconds: number)
	local camera = workspace.CurrentCamera
	local started = os.clock()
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

local DUST_COLOR = Color3.fromRGB(185, 120, 255)

-- The message for a shattered gem: what it would take to keep one.
local function keepMessage(hardness: number): string
	local keeper, needsMax = Config.Pickaxes.keeperFor(hardness)
	if not keeper then
		return "Too hard for any pickaxe yet!"
	end
	if needsMax then
		return `Too hard! Keep it with a {keeper.name} at level 10`
	end
	return `Too hard! Keep it with a {keeper.name}`
end

local function shatter(gem: BasePart, find: any, owner: Player?)
	SoundController.play("SHATTER", { at = gem, volume = if owner then 0.5 else 1 })
	gem.Color = Color3.fromRGB(150, 150, 160)
	gem.Material = Enum.Material.Glass
	gem.Transparency = 0.3
	burst(gem, Color3.fromRGB(220, 220, 235), if owner then 8 else 18)
	popText(gem, "SEEN", Color3.fromRGB(170, 170, 180), 30, 3.2, 1.1)
	if not owner then
		popText(gem, keepMessage(find.hardness or 0), Color3.fromRGB(255, 140, 120), 18, 4.8, 2.2)
	end
	task.wait(0.35)
	-- Dust flies to the finder.
	local character = (owner or player).Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	gem.Color = DUST_COLOR
	burst(gem, DUST_COLOR, 14)
	if root then
		local fly = TweenService:Create(gem, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = root.CFrame,
			Size = Vector3.one * 0.15,
		})
		fly:Play()
		fly.Completed:Wait()
		if not owner and (find.dust or 0) > 0 then
			popText(root, `+{Format.short(find.dust)} Dust`, DUST_COLOR, 20, 2.5, 0.8)
		end
	end
	gem:Destroy()
end

-- `owner` is nil for your own finds, or the other player who found it.
local function reveal(find: any, owner: Player?)
	local info = GemInfo.describe(find.key)
	if not info then
		return
	end
	local shown = info.disguise or info.tier -- a Fool's gem pretends until it cracks
	local level = math.clamp(find.level or 0, 0, 6)
	local normal: Vector3 = if typeof(find.normal) == "Vector3" then find.normal else Vector3.yAxis
	local outward = normal * Vector3.new(1, 0, 1) -- wall nodes throw the gem out into the room
	outward = if outward.Magnitude > 0.3 then outward.Unit else Vector3.zero
	local origin = find.position + normal * 1.5 + Vector3.new(0, 0.5, 0)

	local gem = Instance.new("Part")
	gem.Name = "FoundGem"
	gem.Shape = Enum.PartType.Ball
	gem.Size = Vector3.one * (if level >= 2 then 1.6 else 1.2) * (if owner then 0.7 else 1)
	gem.Material = Enum.Material.Glass
	gem.Color = info.color
	gem.Reflectance = 0.2
	gem.Anchored = true
	gem.CanCollide = false
	gem.CanQuery = false
	gem.CanTouch = false
	gem.CFrame = CFrame.new(origin)
	gem.Parent = workspace

	if shown.rank >= GLOW_FROM_RANK then
		local light = Instance.new("PointLight")
		light.Color = shown.color
		light.Range = 10
		light.Brightness = 3
		light.Parent = gem
		local aura = Instance.new("Part")
		aura.Shape = Enum.PartType.Ball
		aura.Size = gem.Size * 1.7
		aura.Material = Enum.Material.Neon
		aura.Color = shown.color
		aura.Transparency = 0.75
		aura.Anchored = true
		aura.CanCollide = false
		aura.CanQuery = false
		aura.CanTouch = false
		aura.CFrame = gem.CFrame
		aura.Parent = gem
		local follow
		follow = RunService.RenderStepped:Connect(function()
			if aura.Parent then
				aura.CFrame = gem.CFrame
			else
				follow:Disconnect()
			end
		end)
	end

	if not owner or shown.rank >= OTHERS_POPUP_FROM_RANK then
		findPopup(origin, shown, info.name, level, if owner then owner.DisplayName else nil)
	end
	SoundController.play("GEM_POP", { at = gem, pitch = 0.9 + shown.rank * 0.06, volume = if owner then 0.5 else 1 })
	burst(gem, shown.color, (6 + level * 12) // (if owner then 2 else 1))
	if level >= 1 and not owner then
		SoundController.play(`REVEAL_{math.min(level, 3)}`)
		popText(gem, `{shown.name}!`, shown.color, 26 + level * 4, 3.2, 1.2)
	elseif level >= 1 then
		SoundController.play(`REVEAL_{math.min(level, 3)}`, { at = gem, volume = 0.6 })
	end
	if level >= 2 then
		beam(find.position, shown.color)
		if not owner then
			shakeCamera(0.004 * level, 0.35)
		end
	end
	if find.forced and not owner then
		popText(gem, "Lucky streak!", Color3.fromRGB(255, 230, 120), 16, 4.6, 1.4)
	end

	-- GEM_POP: arc out and land beside the rock, then bob.
	local side = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
	side = if side.Magnitude > 0 then side.Unit else Vector3.xAxis
	local throw = if outward.Magnitude > 0 then (outward * 3.2 + side * 1.2) else side * 2.8
	-- Land on the floor in front of a wall node, or beside a floor node.
	local above = Vector3.new(find.position.X + throw.X, find.position.Y + 3, find.position.Z + throw.Z)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances =
		{ gem, workspace:FindFirstChild("MyRocks") :: Instance, player.Character :: Instance }
	local ground = workspace:Raycast(above, Vector3.new(0, -14, 0), params)
	local floorY = if ground then ground.Position.Y else find.position.Y
	local landing = Vector3.new(above.X, floorY + 1.2, above.Z)
	local arc = TweenService:Create(gem, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(landing + Vector3.new(0, 1.5, 0)),
	})
	arc:Play()
	arc.Completed:Wait()
	TweenService:Create(gem, TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		CFrame = CFrame.new(landing + Vector3.new(0, 2, 0)) * CFrame.Angles(0, math.pi / 2, 0),
	}):Play()
	task.wait(HOLD_SECONDS[math.min(level, 3) + 1])

	-- SHATTER: too hard for the pickaxe. It cracks like glass, gets a grey "SEEN" stamp and
	-- turns into dust that flies to the finder; your own shatters say what would keep it.
	if find.shattered then
		shatter(gem, find, owner)
		return
	end

	-- REVEAL_FAKE (placeholder): a Fool's gem cracks and gets stamped.
	if info.fool then
		gem.Color = Color3.fromRGB(110, 100, 90)
		popText(gem, "FAKE!", Color3.fromRGB(240, 70, 60), 30, 3.2, 1)
		task.wait(0.5)
	end

	-- GEM_COLLECT and VALUE_POPUP: fly to the finder, shrink, "+value" (yours only).
	local character = (owner or player).Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and owner then
		local fly = TweenService:Create(gem, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = root.CFrame,
			Size = Vector3.one * 0.2,
		})
		fly:Play()
		fly.Completed:Wait()
	elseif root then
		local fly = TweenService:Create(gem, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = root.CFrame,
			Size = Vector3.one * 0.2,
		})
		fly:Play()
		fly.Completed:Wait()
		SoundController.play("GEM_COLLECT", { pitch = 1.1 })
		popText(root :: BasePart, `+{Format.short(info.value)}`, Color3.fromRGB(255, 220, 90), 22, 2.5, 0.6)
	end
	gem:Destroy()
end

function RevealController.start()
	Net.listen("GemFound", function(find)
		task.spawn(reveal, find)
	end)
	Net.listen("OtherFound", function(owner: Player, position: Vector3, find)
		if typeof(owner) == "Instance" and owner:IsA("Player") then
			task.spawn(reveal, {
				key = find.key,
				level = find.level,
				position = position,
				normal = find.normal,
				shattered = find.shattered,
			}, owner)
		end
	end)
end

return RevealController
