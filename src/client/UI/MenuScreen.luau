--!strict
-- The menu (M, or L2 on a gamepad): every screen the HUD's nav opens, plus the tools
-- that used to crowd the HUD (Odds, Warp, Remote Sell, Home, Invite). Each entry is a big
-- tinted button with its key hint; entries that need a perk only show once it is owned.
--
-- API: MenuScreen.add(id, text, tint, action?, fn, order, visible?), MenuScreen.toggle(),
--      MenuScreen.close()
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controllers = script.Parent.Parent.Controllers
local SoundController = require(Controllers.SoundController)
local Controls = require(Controllers.Controls)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local _ = ReplicatedStorage

local MenuScreen = {}

type Entry = { button: TextButton, visible: (() -> boolean)? }

local screen: Frame
local panel: Frame
local grid: Frame
local entries: { Entry } = {}

local function refresh()
	for _, entry in entries do
		entry.button.Visible = entry.visible == nil or entry.visible()
	end
end

function MenuScreen.close()
	screen.Visible = false
end

function MenuScreen.toggle()
	screen.Visible = not screen.Visible
	if screen.Visible then
		refresh()
		SoundController.play("UI_CLICK")
	end
end

-- Adds an entry. `fn` runs after the menu closes (so the screen it opens takes over).
function MenuScreen.add(
	id: string,
	text: string,
	tint: string,
	action: string?,
	fn: () -> (),
	order: number,
	visible: (() -> boolean)?
)
	local button = Widgets.button("", (Theme.tints :: any)[tint].light, {
		Name = id,
		LayoutOrder = order,
		Tint = tint,
	}, grid)
	Theme.panel(button, tint, "nav")
	local icon = Theme.icon(button, id, 30, Theme.lightText((Theme.tints :: any)[tint]))
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 14)
	Widgets.label(text, 17, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -8, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, button)
	if action then
		local hint = Controls.hint(button, action, 22)
		hint.Position = UDim2.fromOffset(8, 8)
	end
	button.Activated:Connect(function()
		screen.Visible = false
		fn()
	end)
	table.insert(entries, { button = button, visible = visible })
end

function MenuScreen.start()
	screen = Theme.screen("Menu", "Menus")
	panel = Widgets.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 420),
		Tint = "clear",
	}, screen)
	Theme.titleBar(panel, "clear")
	Widgets.label("Menu", 26, {
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -80, 0, 52),
		ZIndex = 3,
	}, panel)
	local close = Widgets.button("X", Color3.fromRGB(255, 110, 100), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(40, 36),
		Tint = "red",
		ZIndex = 3,
	}, panel)
	close.Activated:Connect(MenuScreen.close)
	grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromOffset(20, 68)
	grid.Size = UDim2.new(1, -40, 1, -84)
	grid.Parent = panel
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(136, 100)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid
	Theme.menu(screen, { panel = panel, close = MenuScreen.close })
end

return MenuScreen
