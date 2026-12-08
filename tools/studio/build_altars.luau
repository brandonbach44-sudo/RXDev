--!nocheck
-- Milestone 7 placeholders, run once in Studio's Edit data model (Studio MCP execute_luau).
-- World content lives in the cloud-saved place, not git; this script is kept so they can be
-- rebuilt the same way. Running it again replaces what it built.
--
-- Builds, at the edge of Gem Plaza (docs/gdd/14-gem-plaza.md: "the rebirth altar and the skill
-- statue"):
--   GemPlaza.RebirthAltar: a glowing altar, tagged "RebirthAltar" with a ProximityPrompt
--     (RebirthService, RebirthScreen)
--   GemPlaza.SkillStatue: a miner statue on a plinth, tagged "SkillStatue" with a
--     ProximityPrompt (opens the Skill Tree; loadouts swap here, PerkService)
-- Everything it makes is tagged "M7Build" so a rerun can clear it first.

local CollectionService = game:GetService("CollectionService")

local BUILD_TAG = "M7Build"
local Plaza = workspace.World.GemPlaza

for _, old in CollectionService:GetTagged(BUILD_TAG) do
	old:Destroy()
end

local function part(parent, name, size, cframe, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	CollectionService:AddTag(p, BUILD_TAG)
	return p
end

local function prompt(parent, action, object)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 12
	pp.RequiresLineOfSight = false
	pp.Parent = parent
end

local function sign(parent, text, color)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(200, 40)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = parent
end

-- Rebirth altar: a stepped stone base with a glowing gold top, west side of the plaza.
local altarBase = part(
	Plaza,
	"RebirthAltarBase",
	Vector3.new(10, 1, 10),
	CFrame.new(24, 0.5, 20),
	Color3.fromRGB(120, 110, 130),
	Enum.Material.Slate
)
local altar = part(
	Plaza,
	"RebirthAltar",
	Vector3.new(5, 3, 5),
	CFrame.new(24, 2.5, 20),
	Color3.fromRGB(90, 80, 110),
	Enum.Material.Slate
)
part(altarBase, "Glow", Vector3.new(4, 0.4, 4), CFrame.new(24, 4.2, 20), Color3.fromRGB(255, 205, 60), Enum.Material.Neon)
CollectionService:AddTag(altar, "RebirthAltar")
prompt(altar, "Rebirth", "Rebirth Altar")
sign(altar, "Rebirth Altar", Color3.fromRGB(255, 205, 60))

-- Skill statue: a plinth with a blocky miner holding a pickaxe up, east side of the plaza.
local statue = part(
	Plaza,
	"SkillStatue",
	Vector3.new(4, 2, 4),
	CFrame.new(-20, 1, -2),
	Color3.fromRGB(150, 145, 160),
	Enum.Material.Marble
)
local stone = Color3.fromRGB(190, 185, 200)
part(statue, "Legs", Vector3.new(2, 2, 1), CFrame.new(-20, 3, -2), stone, Enum.Material.Marble)
part(statue, "Body", Vector3.new(2, 2, 1), CFrame.new(-20, 5, -2), stone, Enum.Material.Marble)
part(statue, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(-20, 6.6, -2), stone, Enum.Material.Marble)
part(statue, "Arm", Vector3.new(0.6, 2.2, 0.6), CFrame.new(-18.8, 6.6, -2), stone, Enum.Material.Marble)
part(statue, "Pick", Vector3.new(2.4, 0.4, 0.4), CFrame.new(-18.8, 7.8, -2), Color3.fromRGB(200, 150, 255), Enum.Material.Neon)
CollectionService:AddTag(statue, "SkillStatue")
prompt(statue, "Skill Tree", "Skill Statue")
sign(statue, "Skill Statue", Color3.fromRGB(200, 150, 255))

return "built the rebirth altar and the skill statue"
