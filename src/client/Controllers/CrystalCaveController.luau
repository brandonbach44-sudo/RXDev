--!strict
-- Cave 3's crystal set pieces (docs/caves/cave03-crystal-caverns.md), on this device only.
-- Parts come from tools/studio/build_cave3_world.luau and build_cave3_cathedral.luau, found by
-- tag (and picked up as they stream in):
--   * SingingCrystal (attributes Order 1-5, Pitch, a ProximityPrompt): each hums louder as you
--     come near and rings its note when struck. Striking all five in order (the rainbow on the
--     vault door, lowest band first) opens every VaultDoor here: it fades, stops colliding and
--     light pours out. A wrong note starts the tune again. The door is only a door: the server
--     pays for the vault (its Hidden box) when you walk in, as for any hidden area.
--   * CrystalChime: rings softly as you pass (each at most every 2 s).
--   * ChimeStep: the Chime Gate's grown bridge rings faintly under your feet.
--   * ShardTile: a glowing tile (named ChallengeFail) cracks and flashes when you step on it;
--     the server ends a Shard Bridge challenge run on the same touch (JournalService).
--   * BreathingLight: the crown jewel, the chest glow and the geode heart pulse slowly, like a
--     sleeper's breath.
--   * RefractionBeam: walking through a beam of the light lattice tints the room its colour.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local SoundController = require(script.Parent.SoundController)

local CrystalCaveController = {}

local player = Players.LocalPlayer
local HUM_RANGE = 24 -- studs: singing crystals hum within this
local CHIME_RANGE = 7
local CHIME_COOLDOWN = 2
local STEP_COOLDOWN = 0.35
local BEAM_RANGE = 2.5
local BREATH_SECONDS = 3.2 -- in, then out

local nextNote = 1
local vaultOpen = false
local hums: { [BasePart]: Sound } = {}
local chimeAt: { [BasePart]: number } = {}
local lastStep = 0
local tileAt: { [BasePart]: number } = {}

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isMine(hit: BasePart): boolean
	local character = player.Character
	return character ~= nil and hit:IsDescendantOf(character)
end

local function flash(part: BasePart, color: Color3)
	local before = part.Color
	part.Color = color
	TweenService:Create(part, TweenInfo.new(0.6), { Color = before }):Play()
end

---------------------------------------------------------------- the vault

local function openVault()
	if vaultOpen then
		return
	end
	vaultOpen = true
	SoundController.play("HIDDEN_FOUND")
	for _, door in CollectionService:GetTagged("VaultDoor") do
		if door:IsA("BasePart") then
			door.CanCollide = false
			TweenService:Create(door, TweenInfo.new(1.2), { Transparency = 0.9 }):Play()
			for _, band in door:GetDescendants() do
				if band:IsA("BasePart") then
					TweenService:Create(band, TweenInfo.new(1.2), { Transparency = 1 }):Play()
				end
			end
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(255, 250, 235)
			glow.Range = 30
			glow.Brightness = 0
			glow.Parent = door
			TweenService:Create(glow, TweenInfo.new(1.5), { Brightness = 3 }):Play()
			TweenService:Create(glow, TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, false, 2), {
				Brightness = 0.8,
			}):Play()
		end
	end
end

local function strike(crystal: BasePart)
	local order = crystal:GetAttribute("Order")
	local pitch = crystal:GetAttribute("Pitch")
	SoundController.play("CHIME", { at = crystal, pitch = if type(pitch) == "number" then pitch else 1 })
	flash(crystal, Color3.new(1, 1, 1))
	if vaultOpen or type(order) ~= "number" then
		return
	end
	if order == nextNote then
		nextNote += 1
		if nextNote > 5 then
			task.delay(0.4, openVault)
		end
	else
		-- A wrong note: a dull ring, and the tune starts again (this note may begin it).
		task.delay(0.15, SoundController.play, "CHIME", { at = crystal, pitch = 0.45, volume = 0.6 })
		nextNote = if order == 1 then 2 else 1
	end
end

local function addSinging(crystal: Instance)
	if not crystal:IsA("BasePart") or hums[crystal] then
		return
	end
	local hum = Instance.new("Sound")
	hum.SoundId = "rbxassetid://9125879362"
	hum.Looped = true
	hum.Volume = 0
	local pitch = crystal:GetAttribute("Pitch")
	hum.PlaybackSpeed = 0.5 * (if type(pitch) == "number" then pitch else 1)
	hum.RollOffMaxDistance = HUM_RANGE * 2
	hum.Parent = crystal
	hums[crystal] = hum
	local prompt = crystal:FindFirstChildWhichIsA("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function()
			strike(crystal)
		end)
	end
end

---------------------------------------------------------------- chimes, steps and tiles

local function addStep(deck: Instance)
	if not deck:IsA("BasePart") then
		return
	end
	deck.Touched:Connect(function(hit)
		if not isMine(hit) or os.clock() - lastStep < STEP_COOLDOWN then
			return
		end
		lastStep = os.clock()
		SoundController.play("CHIME", { at = deck, pitch = Random.new():NextNumber(1.4, 1.9), volume = 0.25 })
	end)
end

local function addTile(tile: Instance)
	if not (tile:IsA("BasePart") and tile.Name == "ChallengeFail") then
		return
	end
	tile.Touched:Connect(function(hit)
		if not isMine(hit) or os.clock() - (tileAt[tile] or 0) < 1 then
			return
		end
		tileAt[tile] = os.clock()
		SoundController.play("SHARD_CRACK", { at = tile })
		flash(tile, Color3.new(1, 1, 1))
	end)
end

local function breathe(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local glow = part:FindFirstChildWhichIsA("PointLight")
	local info = TweenInfo.new(BREATH_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(part, info, { Transparency = math.min(1, part.Transparency + 0.35) }):Play()
	if glow then
		TweenService:Create(glow, info, { Brightness = glow.Brightness * 0.35 }):Play()
	end
end

---------------------------------------------------------------- the light lattice

local tint: ColorCorrectionEffect? = nil
local tintUntil = 0

local function nearBeam(beam: BasePart, at: Vector3): boolean
	local localAt = beam.CFrame:PointToObjectSpace(at)
	return math.abs(localAt.Z) <= beam.Size.Z / 2 and Vector2.new(localAt.X, localAt.Y).Magnitude <= BEAM_RANGE
end

local function tintTo(color: Color3)
	if not tint then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "RefractionTint"
		made.Parent = Lighting
		tint = made
	end
	local effect = tint :: ColorCorrectionEffect
	tintUntil = os.clock() + 1.5
	TweenService:Create(effect, TweenInfo.new(0.3), { TintColor = Color3.new(1, 1, 1):Lerp(color, 0.35) }):Play()
end

---------------------------------------------------------------- the loop

local function watch(tagName: string, add: (Instance) -> ())
	for _, item in CollectionService:GetTagged(tagName) do
		add(item)
	end
	CollectionService:GetInstanceAddedSignal(tagName):Connect(add)
end

function CrystalCaveController.start()
	watch("SingingCrystal", addSinging)
	watch("ChimeStep", addStep)
	watch("ShardTile", addTile)
	watch("BreathingLight", breathe)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local r = root()
			if not r then
				continue
			end
			local at = r.Position
			for crystal, hum in hums do
				if not crystal.Parent then
					hums[crystal] = nil
					continue
				end
				local d = (crystal.Position - at).Magnitude
				local volume = if d < HUM_RANGE then 0.35 * (1 - d / HUM_RANGE) else 0
				hum.Volume = volume
				if volume > 0 and not hum.IsPlaying then
					hum:Play()
				elseif volume == 0 and hum.IsPlaying then
					hum:Stop()
				end
			end
			local now = os.clock()
			for _, chime in CollectionService:GetTagged("CrystalChime") do
				if chime:IsA("BasePart") and now - (chimeAt[chime] or 0) > CHIME_COOLDOWN then
					local flat = Vector3.new(chime.Position.X - at.X, 0, chime.Position.Z - at.Z)
					if flat.Magnitude < CHIME_RANGE and math.abs(chime.Position.Y - at.Y) < 10 then
						chimeAt[chime] = now
						SoundController.play("CHIME", {
							at = chime,
							pitch = Random.new():NextNumber(1.1, 1.8),
							volume = 0.4,
						})
					end
				end
			end
			for _, beam in CollectionService:GetTagged("RefractionBeam") do
				if beam:IsA("BasePart") and nearBeam(beam, at) then
					tintTo(beam.Color)
					break
				end
			end
			local effect = tint
			if effect and now > tintUntil and effect.TintColor ~= Color3.new(1, 1, 1) then
				TweenService:Create(effect, TweenInfo.new(0.8), { TintColor = Color3.new(1, 1, 1) }):Play()
			end
		end
	end)
end

return CrystalCaveController
