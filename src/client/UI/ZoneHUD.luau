--!strict
-- ZONE_ENTER: entering a named zone shows its name at top centre for 3 seconds, then it fades.
-- Zones are the Journal's "Zone" boxes (attribute ZoneName) and any part named "ZoneName" with
-- a ZoneName attribute (the Gem Plaza mine entrance). A first visit adds a line under the name
-- (JournalScreen passes "+25 Prisms" through ZoneHUD.show).
--
-- API: ZoneHUD.start(), ZoneHUD.show(name, sub?)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)

local ZoneHUD = {}

local SHOW_SECONDS = 3
local CHECK_SECONDS = 0.4

local card: TextLabel
local subLabel: TextLabel
local shownAt = 0
local current: string? = nil

local function fade(label: TextLabel, to: number, seconds: number)
	TweenService:Create(label, TweenInfo.new(seconds), { TextTransparency = to }):Play()
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, TweenInfo.new(seconds), { Transparency = to }):Play()
	end
end

-- Shows a zone name (and an optional line under it) for 3 s, then fades it.
function ZoneHUD.show(name: string, sub: string?)
	card.Text = string.upper(name)
	subLabel.Text = sub or ""
	card.Visible = true
	card.TextTransparency = 1
	subLabel.TextTransparency = 1
	fade(card, 0, 0.3)
	fade(subLabel, 0, 0.3)
	Theme.pop(card)
	shownAt = os.clock()
	local stamp = shownAt
	task.delay(SHOW_SECONDS, function()
		if shownAt == stamp then
			fade(card, 1, 0.6)
			fade(subLabel, 1, 0.6)
		end
	end)
end

local function inside(part: BasePart, position: Vector3): boolean
	local l = part.CFrame:PointToObjectSpace(position)
	local h = part.Size / 2
	return math.abs(l.X) <= h.X and math.abs(l.Y) <= h.Y and math.abs(l.Z) <= h.Z
end

-- Zone parts, kept as they stream in and out.
local zones: { [BasePart]: boolean } = {}
local function track(d: Instance)
	if d:IsA("BasePart") and (d.Name == "Zone" or d.Name == "ZoneName") then
		zones[d] = true
	end
end

local function zoneAt(position: Vector3): string?
	for part in zones do
		if part.Parent then
			local name = part:GetAttribute("ZoneName")
			if type(name) == "string" and name ~= "" and inside(part, position) then
				return name
			end
		else
			zones[part] = nil
		end
	end
	return nil
end

function ZoneHUD.start()
	local root = Theme.layer("Popups")
	card = Widgets.label("", 30, {
		Name = "ZoneName",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(600, 38),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.lightText(Theme.tints.teal),
		Visible = false,
	}, root)
	Theme.text(card, 30, "display", Theme.lightText(Theme.tints.teal))
	subLabel = Widgets.label("", 15, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 2),
		Size = UDim2.fromOffset(600, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, card)
	local world = workspace:WaitForChild("World")
	for _, d in world:GetDescendants() do
		track(d)
	end
	world.DescendantAdded:Connect(track)
	world.DescendantRemoving:Connect(function(d)
		if d:IsA("BasePart") then
			zones[d] = nil
		end
	end)
	task.spawn(function()
		local player = Players.LocalPlayer
		while true do
			task.wait(CHECK_SECONDS)
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local name = zoneAt(hrp.Position)
				if name ~= current then
					current = name
					if name then
						SoundController.play("ZONE_ENTER", { volume = 0.5 })
						ZoneHUD.show(name)
					end
				end
			end
		end
	end)
end

return ZoneHUD
