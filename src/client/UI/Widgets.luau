--!strict
-- Small UI builders shared by every screen made in code. They build the widget, then hand it
-- to Theme ("Crystal Glass") for its look, so every screen follows the theme tokens. A colour
-- passed for a panel or button picks the nearest theme tint (Theme.tint).
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Widgets = {}

Widgets.FONT = Enum.Font.FredokaOne -- replaced by Theme.fonts when the widget is themed
Widgets.PANEL = Color3.fromRGB(34, 28, 74) -- row and track backgrounds inside glass panels
Widgets.PANEL_LIGHT = Color3.fromRGB(60, 50, 120)
Widgets.STROKE = Theme.text_.outline
Widgets.TEXT = Theme.text_.color
Widgets.MUTED = Theme.text_.muted
Widgets.GOOD = Theme.tints.green.light
Widgets.BAD = Color3.fromRGB(255, 110, 100)
Widgets.GOLD = Theme.tints.gold.light
Widgets.DUST = Theme.tints.lilac.light
Widgets.MIN_TAP = 44 -- smallest button height, in pixels, so phones can hit it

export type Props = { [string]: any }

-- Creates an instance, sets props and parents it last.
function Widgets.new(class: string, props: Props?, parent: Instance?): any
	local object = Instance.new(class) :: any
	for key, value in (props or {}) :: Props do
		object[key] = value
	end
	if parent then
		object.Parent = parent
	end
	return object
end

function Widgets.round(object: GuiObject, radius: number?)
	Widgets.new("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, object)
end

function Widgets.outline(object: GuiObject, color: Color3?, thickness: number?)
	Widgets.new("UIStroke", {
		Color = color or Theme.tints.clear.stroke,
		Thickness = thickness or Theme.stroke.thickness,
		Transparency = Theme.stroke.transparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, object)
end

-- A glass panel. props.Tint names a theme tint; a very dark BackgroundColor3 makes a track
-- (a bar's background) instead: solid deep violet, rounded.
function Widgets.panel(props: Props?, parent: Instance?): Frame
	local p = table.clone(props or {}) :: Props
	local tintName = p.Tint
	p.Tint = nil
	local color = p.BackgroundColor3
	local track = typeof(color) == "Color3" and select(3, (color :: Color3):ToHSV()) < 0.15
	local frame = Widgets.new("Frame", { BorderSizePixel = 0 }, nil)
	for key, value in p do
		(frame :: any)[key] = value
	end
	if track then
		frame.BackgroundColor3 = Theme.text_.outline
		frame.BackgroundTransparency = 0.25
		Widgets.round(frame, Theme.radius.chip)
	else
		local transparency = p.BackgroundTransparency
		Theme.panel(frame, tintName or color, "panel")
		if transparency and transparency > frame.BackgroundTransparency then
			frame.BackgroundTransparency = math.min(transparency, 0.45)
		end
	end
	frame.Parent = parent
	return frame
end

function Widgets.label(text: string, size: number, props: Props?, parent: Instance?): TextLabel
	local label = Widgets.new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Widgets.FONT,
		Text = text,
		TextSize = size,
		TextColor3 = Widgets.TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = true,
	}, nil)
	for key, value in (props or {}) :: Props do
		(label :: any)[key] = value
	end
	Theme.text(label, size)
	-- A label with a dark background (a toast, a chip) turns into a glass chip.
	if label.BackgroundTransparency < 1 then
		local _, _, v = label.BackgroundColor3:ToHSV()
		if v < 0.35 then
			Theme.panel(label, "clear", "chip")
		end
	end
	label.Parent = parent
	return label
end

function Widgets.button(text: string, color: Color3, props: Props?, parent: Instance?): TextButton
	local button = Widgets.new("TextButton", {
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Font = Widgets.FONT,
		Text = text,
		TextSize = 18,
		TextColor3 = Color3.fromRGB(20, 18, 28),
		RichText = true,
	}, nil)
	local p = table.clone(props or {}) :: Props
	local tintName = p.Tint
	p.Tint = nil
	for key, value in p do
		(button :: any)[key] = value
	end
	Theme.button(button, tintName or color, "chip")
	button.Parent = parent
	return button
end

function Widgets.list(parent: Instance, padding: number, horizontal: boolean?): UIListLayout
	return Widgets.new("UIListLayout", {
		Padding = UDim.new(0, padding),
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
end

function Widgets.pad(parent: Instance, pixels: number)
	Widgets.new("UIPadding", {
		PaddingTop = UDim.new(0, pixels),
		PaddingBottom = UDim.new(0, pixels),
		PaddingLeft = UDim.new(0, pixels),
		PaddingRight = UDim.new(0, pixels),
	}, parent)
end

local function scaleOf(object: GuiObject): UIScale
	local scale = object:FindFirstChildOfClass("UIScale")
	if scale then
		return scale
	end
	return Widgets.new("UIScale", {}, object)
end

-- A quick grow-and-settle, for counters and buttons that just changed.
function Widgets.pulse(object: GuiObject, size: number?)
	local scale = scaleOf(object)
	local base = (scale:GetAttribute("Base") :: number?) or 1
	scale.Scale = base * (size or 1.15)
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = base })
		:Play()
end

-- CANT_AFFORD: the object shakes side to side and flashes red.
function Widgets.shake(object: GuiObject)
	local start = object.Position
	for i, dx in { -8, 7, -5, 3, 0 } do
		task.delay(i * 0.05, function()
			object.Position = start + UDim2.fromOffset(dx, 0)
		end)
	end
	if object:IsA("TextButton") or object:IsA("TextLabel") then
		local text = object :: any
		local old = text.TextColor3
		text.TextColor3 = Widgets.BAD
		task.delay(0.35, function()
			text.TextColor3 = old
		end)
	end
end

return Widgets
