--!strict
-- Small UI builders shared by the screens made in code (Forge, progress bar), in the HUD's
-- style: Fredoka One, dark rounded panels with a thin outline. Placeholder look; the layouts
-- can move into Studio-built GUIs later without changing the screens' logic.
local TweenService = game:GetService("TweenService")

local Widgets = {}

Widgets.FONT = Enum.Font.FredokaOne
Widgets.PANEL = Color3.fromRGB(30, 27, 44)
Widgets.PANEL_LIGHT = Color3.fromRGB(46, 42, 66)
Widgets.STROKE = Color3.fromRGB(14, 12, 24)
Widgets.TEXT = Color3.fromRGB(245, 240, 255)
Widgets.MUTED = Color3.fromRGB(160, 152, 185)
Widgets.GOOD = Color3.fromRGB(90, 200, 120)
Widgets.BAD = Color3.fromRGB(225, 70, 60)
Widgets.GOLD = Color3.fromRGB(255, 205, 60)
Widgets.DUST = Color3.fromRGB(185, 120, 255)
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
		Color = color or Widgets.STROKE,
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, object)
end

function Widgets.panel(props: Props?, parent: Instance?): Frame
	local frame = Widgets.new("Frame", {
		BackgroundColor3 = Widgets.PANEL,
		BorderSizePixel = 0,
	}, nil)
	for key, value in (props or {}) :: Props do
		(frame :: any)[key] = value
	end
	Widgets.round(frame)
	Widgets.outline(frame)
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
	for key, value in (props or {}) :: Props do
		(button :: any)[key] = value
	end
	Widgets.round(button, 8)
	Widgets.outline(button)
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
