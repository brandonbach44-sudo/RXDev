--!strict
-- "Crystal Glass": the one place every UI token lives, and the helpers that apply them.
-- Every screen builds through Widgets, which calls these, so changing a token here restyles
-- the whole game.
--
-- Universal styling (StyleSheet) is not used: Rojo cannot author StyleRule property tables
-- from files, and a sheet built at runtime would only repeat these helpers. If that changes,
-- the tokens below are what a sheet would read.
--
-- Layers: three ScreenGuis, HUD (DisplayOrder 0), Menus (10) and Popups (20), with
-- ResetOnSpawn off and ScreenInsets CoreUISafeInsets. Each has a Root frame scaled from a
-- 1280 x 720 reference (UIScale), so layouts are written once at that size and hold at 1080p
-- and on a TV. Theme.slot(name) gives the HUD's anchored corners, 48 px from every edge.
--
-- Art pass: Theme.icons maps icon names to image ids ("" = the placeholder glyph shows), and
-- Theme.panelFrame is a 9-slice image every panel gets in an ImageLabel named "Frame9" once it
-- is set. Filling those in needs no code changes.
--
-- API: Theme.tints, Theme.tint(name or Color3), Theme.rarity(color), Theme.panel(frame, tint,
--      kind?), Theme.button(button, tint, kind?), Theme.text(label, size?, role?),
--      Theme.glow(label, tint), Theme.titleBar(panel, tint, height?), Theme.icon(parent, name,
--      size), Theme.layer(name), Theme.screen(name, layer), Theme.slot(name), Theme.menu(target,
--      options), Theme.countTo(label, value, format, key), Theme.pop(object), Theme.shake(object)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = {}

---------------------------------------------------------------- tokens

export type Tint = { name: string, light: Color3, dark: Color3, stroke: Color3 }

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function tint(name: string, light: string, dark: string, stroke: string): Tint
	return { name = name, light = hex(light), dark = hex(dark), stroke = hex(stroke) }
end

Theme.tints = {
	gold = tint("gold", "#FFD66E", "#82461A", "#FFE096"), -- Cash, Book
	cyan = tint("cyan", "#7FE0FF", "#144682", "#AAEBFF"), -- Prisms, Vault
	lilac = tint("lilac", "#DCC8FF", "#50328C", "#E1D2FF"), -- Dust
	teal = tint("teal", "#5CF2B0", "#0F5A50", "#96FACD"), -- Level/XP, Journal
	pink = tint("pink", "#FF82C8", "#781E5A", "#FFB4E1"), -- Pets
	violet = tint("violet", "#BE8CFF", "#461E8C", "#D2AFFF"), -- Skills
	orange = tint("orange", "#FFA050", "#783214", "#FFC896"), -- Bag, Forge
	green = tint("green", "#6EE682", "#145A28", "#AAF5B9"), -- Sell, confirm
	clear = tint("clear", "#FFFFFF", "#3C3278", "#EBF0FF"), -- prompts, Menu, neutral panels
	red = tint("red", "#FF7A6E", "#7A1E1E", "#FFB0A8"), -- close, cancel, warnings
}

Theme.barFill = { hex("#FFD36B"), hex("#FF7A3D") } -- the bag bar's fill, light to dark
Theme.fullPulse = hex("#BE8CFF") -- the bag pulses violet when full

Theme.radius = { panel = 18, chip = 14, nav = 22 }
Theme.stroke = { thickness = 2, transparency = 0.15 }
Theme.panelTransparency = 0.2 -- never above 0.45, so panels stay readable
-- A 1 px white highlight along every panel's top inner edge.
Theme.shine = { transparency = 0.6, inset = 6 }
-- The Cash panel's shimmer: a light band sweeps across it every `period` seconds.
Theme.shimmer = { period = 8, seconds = 1.2, transparency = 0.82 }
-- 160 degrees in CSS terms (top-left light to bottom-right dark); UIGradient.Rotation counts
-- from left-to-right, so that is 70.
Theme.gradientRotation = 70
Theme.highlight = 0.7 -- how far the gradient's light end leans toward the dark tint
Theme.darkEnd = 0.45 -- how far the gradient's dark end leans toward black
Theme.dim = { color = hex("#070616"), transparency = 0.4 } -- behind open menus

-- Fonts. Lilita One is not a built-in Roblox family: the display face falls back to Fredoka
-- One until a Lilita One font asset is uploaded (put its id here). Body text is Nunito
-- ExtraBold (Builder Sans Bold if Nunito were missing).
Theme.fonts = {
	display = Font.fromEnum(Enum.Font.FredokaOne),
	body = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold),
}

Theme.text_ = {
	color = Color3.new(1, 1, 1),
	outline = hex("#140F3A"),
	outlineThickness = 1.5,
	glowThickness = 4,
	glowTransparency = 0.5,
	muted = Color3.fromRGB(196, 190, 232),
}

Theme.reference = Vector2.new(1280, 720)
Theme.margin = 48
Theme.navSize = 56
Theme.gap = 12 -- between HUD pieces
Theme.minTouch = 44 -- the smallest touch target
Theme.minScale = 0.55 -- small phone screens stop shrinking here

-- Image ids for the art pass ("" shows the placeholder glyph).
Theme.icons = {
	cash = "rbxassetid://85213408962163",
	prisms = "rbxassetid://90886787625362",
	dust = "rbxassetid://97205062170067",
	book = "rbxassetid://116073344573855",
	vault = "rbxassetid://72998978432504",
	pets = "rbxassetid://81959467102450",
	skills = "rbxassetid://81620824796036",
	journal = "rbxassetid://117701171054770",
	bag = "rbxassetid://136848772717117",
	sell = "rbxassetid://90704117303809",
	menu = "",
	ping = "rbxassetid://75810109398591",
	level = "",
}
Theme.glyphs = {
	cash = "$",
	prisms = "◆",
	dust = "∴",
	book = "B",
	vault = "V",
	pets = "P",
	skills = "★",
	journal = "J",
	bag = "▣",
	sell = "$",
	menu = "≡",
	ping = "◎",
	level = "",
	here = "i",
}
Theme.panelFrame = "" -- 9-slice panel image for the art pass
Theme.panelFrameSlice = Rect.new(24, 24, 72, 72)

---------------------------------------------------------------- colour helpers

-- A tint by name, or the tint whose light colour is closest to a colour (old Widgets colours).
function Theme.tint(value: string | Color3 | Tint | nil): Tint
	if type(value) == "string" then
		return (Theme.tints :: any)[value] or Theme.tints.clear
	elseif type(value) == "table" then
		return value :: Tint
	elseif typeof(value) == "Color3" then
		local color = value :: Color3
		local h, s, v = color:ToHSV()
		if v < 0.35 or s < 0.12 then
			return Theme.tints.clear -- dark panels and greys
		end
		local best, bestD = Theme.tints.clear, math.huge
		for _, t in Theme.tints :: { [string]: Tint } do
			if t ~= Theme.tints.clear then
				local th, ts, tv = t.light:ToHSV()
				local dh = math.min(math.abs(h - th), 1 - math.abs(h - th))
				local d = dh * 3 + math.abs(s - ts) * 0.5 + math.abs(v - tv) * 0.3
				if d < bestD then
					best, bestD = t, d
				end
			end
		end
		return best
	end
	return Theme.tints.clear
end

-- A tint made from a gem rarity colour: light, dark and stroke from the same hue.
function Theme.rarity(color: Color3): Tint
	return {
		name = "rarity",
		light = color:Lerp(Color3.new(1, 1, 1), 0.25),
		dark = color:Lerp(Color3.new(0, 0, 0), 0.65),
		stroke = color:Lerp(Color3.new(1, 1, 1), 0.45),
	}
end

-- A light version of a tint, for text on its panel.
function Theme.lightText(t: Tint): Color3
	return t.light:Lerp(Color3.new(1, 1, 1), 0.55)
end

---------------------------------------------------------------- building blocks

local function child(parent: Instance, class: string, name: string): any
	local found = parent:FindFirstChild(name)
	if found and found.ClassName == class then
		return found
	end
	local made = Instance.new(class)
	made.Name = name
	made.Parent = parent
	return made
end

local function corner(object: GuiObject, radius: number)
	local c = object:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = object
end

local function borderStroke(object: GuiObject, t: Tint, thickness: number?, transparency: number?)
	local stroke: UIStroke? = nil
	for _, s in object:GetChildren() do
		if s:IsA("UIStroke") and s.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			stroke = s
		end
	end
	local made = stroke or Instance.new("UIStroke")
	made.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	made.Color = t.stroke
	made.Thickness = thickness or Theme.stroke.thickness
	made.Transparency = transparency or Theme.stroke.transparency
	made.Parent = object
	return made
end

-- Light tint to dark tint at 160 degrees. The light end is a highlight on the top-left edge,
-- so the panel reads as dark tinted glass (the mockup), not a pastel card.
local function gradient(object: GuiObject, t: Tint)
	local g = object:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, t.light:Lerp(t.dark, Theme.highlight)),
		ColorSequenceKeypoint.new(0.35, t.dark),
		ColorSequenceKeypoint.new(1, t.dark:Lerp(Color3.new(0, 0, 0), Theme.darkEnd)),
	})
	g.Rotation = Theme.gradientRotation
	g.Parent = object
end

-- A UIGradient tints an object's own text as well as its background, so on a glass button or
-- chip the text moves to a child label ("Text") the gradient does not touch. The child follows
-- every text property the screen sets on the object, so screens keep setting button.Text.
local LIFTED = {
	"Text",
	"TextColor3",
	"TextSize",
	"FontFace",
	"TextXAlignment",
	"TextYAlignment",
	"RichText",
	"TextWrapped",
	"TextScaled",
	"TextTruncate",
	"LineHeight",
}
local function liftText(object: GuiObject): TextLabel?
	if not (object:IsA("TextButton") or object:IsA("TextLabel")) then
		return nil
	end
	local found = object:FindFirstChild("Text")
	if found and found:IsA("TextLabel") then
		return found
	end
	-- An object that lays out children keeps its own text: an extra child would join its layout.
	local source = object :: any
	if object:FindFirstChildWhichIsA("UIGridStyleLayout") or (object:IsA("TextButton") and source.Text == "") then
		return nil -- an empty button is a container for its own children
	end
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = object.ZIndex
	label.Active = false
	label.Selectable = false
	for _, prop in LIFTED do
		(label :: any)[prop] = source[prop]
		object:GetPropertyChangedSignal(prop):Connect(function()
			(label :: any)[prop] = source[prop]
		end)
	end
	local syncing = false
	local function hideOwn()
		if syncing then
			return
		end
		syncing = true
		if source.TextTransparency < 1 then
			label.TextTransparency = source.TextTransparency
		end
		source.TextTransparency = 1
		source.TextStrokeTransparency = 1
		syncing = false
	end
	hideOwn()
	object:GetPropertyChangedSignal("TextTransparency"):Connect(hideOwn)
	object:GetPropertyChangedSignal("TextStrokeTransparency"):Connect(function()
		if not syncing and source.TextStrokeTransparency < 1 then
			syncing = true
			source.TextStrokeTransparency = 1
			syncing = false
		end
	end)
	object:SetAttribute("ThemedText", true) -- its text is the child's now
	label.Parent = object
	return label
end
Theme.liftText = liftText

-- The glass look on any frame or button: white base under a light-to-dark gradient of the
-- tint, rounded, with a thin translucent stroke. `kind` picks the corner: "panel" (18),
-- "chip" (14) or "nav" (22).
function Theme.panel(frame: GuiObject, value: any?, kind: string?)
	local t = Theme.tint(value)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = math.min(Theme.panelTransparency, 0.45)
	frame.BorderSizePixel = 0
	corner(frame, (Theme.radius :: any)[kind or "panel"] or Theme.radius.panel)
	borderStroke(frame, t)
	gradient(frame, t)
	frame:SetAttribute("Tint", t.name)
	-- The top highlight line. A panel that lays out its children (a list) would take it in as
	-- an item, so it is added once the panel is built, and only where there is no layout.
	if not frame:GetAttribute("Shined") then
		frame:SetAttribute("Shined", true)
		task.defer(function()
			if
				frame.Parent
				and not frame:FindFirstChildWhichIsA("UIGridStyleLayout")
				and not frame:FindFirstChild("Shine")
			then
				local shine = Instance.new("Frame")
				shine.Name = "Shine"
				shine.BackgroundColor3 = Color3.new(1, 1, 1)
				shine.BackgroundTransparency = Theme.shine.transparency
				shine.BorderSizePixel = 0
				local pad = frame:FindFirstChildOfClass("UIPadding")
				local left = if pad then pad.PaddingLeft.Offset else 0
				local right = if pad then pad.PaddingRight.Offset else 0
				local top = if pad then pad.PaddingTop.Offset else 0
				local r = (Theme.radius :: any)[kind or "panel"] or Theme.radius.panel
				shine.Position = UDim2.fromOffset(r * 0.6 - left, 1 - top)
				shine.Size = UDim2.new(1, -(r * 1.2) + left + right, 0, 1)
				shine.ZIndex = frame.ZIndex + 8
				shine.Active = false
				shine.Parent = frame
			end
		end)
	end
	local lifted = liftText(frame)
	if lifted and not lifted:GetAttribute("ThemedText") then
		Theme.text(lifted, nil, nil)
	end
	-- Screens still set BackgroundColor3 for states (a selected tab, an affordable item):
	-- any colour set later re-tints the glass instead.
	if not frame:GetAttribute("Glass") then
		frame:SetAttribute("Glass", true)
		frame:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
			local color = frame.BackgroundColor3
			if color ~= Color3.new(1, 1, 1) then
				local again = Theme.tint(color)
				frame.BackgroundColor3 = Color3.new(1, 1, 1)
				borderStroke(frame, again)
				gradient(frame, again)
				frame:SetAttribute("Tint", again.name)
				local ring = (frame :: any).SelectionImageObject
				if ring then
					local s = ring:FindFirstChildOfClass("UIStroke")
					if s then
						s.Color = again.stroke
					end
				end
			end
		end)
	end
	-- The 9-slice frame slot for the art pass: added only once Theme.panelFrame names an
	-- image (an extra child would join a panel's list layout, so it is not there until needed).
	if Theme.panelFrame ~= "" and not frame:FindFirstChild("Frame9") then
		local nine = Instance.new("ImageLabel")
		nine.Name = "Frame9"
		nine.BackgroundTransparency = 1
		nine.Size = UDim2.fromScale(1, 1)
		nine.Image = Theme.panelFrame
		nine.ScaleType = Enum.ScaleType.Slice
		nine.SliceCenter = Theme.panelFrameSlice
		nine.ZIndex = frame.ZIndex
		nine.Active = false
		nine.Selectable = false
		nine.LayoutOrder = -1
		nine.Parent = frame
	end
end

-- A CanvasGroup (it fades as a whole) cannot carry the glass itself: its gradient would tint
-- everything inside. It gets a "Glass" frame behind its content instead; returns that frame.
function Theme.glassGroup(group: CanvasGroup, value: any?, kind: string?): Frame
	group.BackgroundTransparency = 1
	local glass = group:FindFirstChild("Glass") :: Frame?
	if not glass then
		local made = Instance.new("Frame")
		made.Name = "Glass"
		made.Size = UDim2.fromScale(1, 1)
		made.ZIndex = 0
		made.Active = false
		made.Parent = group
		glass = made
	end
	local g = glass :: Frame
	-- Reach past the group's padding to its edges.
	local pad = group:FindFirstChildOfClass("UIPadding")
	local l = if pad then pad.PaddingLeft.Offset else 0
	local r = if pad then pad.PaddingRight.Offset else 0
	local tp = if pad then pad.PaddingTop.Offset else 0
	local b = if pad then pad.PaddingBottom.Offset else 0
	g.Position = UDim2.fromOffset(-l, -tp)
	g.Size = UDim2.new(1, l + r, 1, tp + b)
	Theme.panel(g, value, kind)
	-- Rounded corners for the whole group, so the fade keeps them.
	local c = group:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, (Theme.radius :: any)[kind or "panel"] or Theme.radius.panel)
	c.Parent = group
	return g
end

-- Styles text: the display face for numbers, titles and pop-ups, the body face for the rest;
-- white (or `color`) with a dark outline so it reads on bright caves.
function Theme.text(label: any, size: number?, role: string?, color: Color3?)
	local display = role == "display" or (role == nil and (size or label.TextSize) >= 22)
	label.FontFace = if display then Theme.fonts.display else Theme.fonts.body
	if size then
		label.TextSize = size
	end
	if color then
		label.TextColor3 = color
	else
		local _, s, v = label.TextColor3:ToHSV()
		-- Dark text on a bright button was the old look; on glass it turns white.
		if v < 0.35 or (s < 0.1 and v < 0.75) then
			label.TextColor3 = Theme.text_.color
		end
	end
	label.TextStrokeTransparency = 1
	if not label:GetAttribute("ThemedText") then
		label:SetAttribute("ThemedText", true)
		label:GetPropertyChangedSignal("TextColor3"):Connect(function()
			local _, s, v = label.TextColor3:ToHSV()
			if v < 0.35 or (s < 0.1 and v < 0.6) then
				label.TextColor3 = Theme.text_.color
			end
		end)
	end
	local stroke: UIStroke? = nil
	for _, s in label:GetChildren() do
		if s:IsA("UIStroke") and s.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual and s.Name ~= "Glow" then
			stroke = s
		end
	end
	if label:IsA("TextButton") and label.BackgroundTransparency < 1 then
		-- A button's one UIStroke draws its border, so its text gets the classic text stroke in
		-- the outline colour instead.
		label.TextStrokeColor3 = Theme.text_.outline
		label.TextStrokeTransparency = 0
	else
		local made = stroke or Instance.new("UIStroke")
		made.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		made.Color = Theme.text_.outline
		made.Thickness = Theme.text_.outlineThickness
		made.Transparency = 0
		made.Parent = label
	end
end

-- A glow for big numbers and gem names: a copy of the text behind it with a wide stroke in
-- the tint. It follows the label's text.
function Theme.glow(label: TextLabel, value: any)
	local t = Theme.tint(value)
	local glow = label:FindFirstChild("GlowCopy") :: TextLabel?
	if not glow then
		local made = label:Clone()
		for _, c in made:GetChildren() do
			c:Destroy()
		end
		made.Name = "GlowCopy"
		made.BackgroundTransparency = 1
		made.Position = UDim2.fromScale(0, 0)
		made.AnchorPoint = Vector2.zero
		made.Size = UDim2.fromScale(1, 1)
		made.ZIndex = math.max(label.ZIndex - 1, 0)
		made.Parent = label
		label:GetPropertyChangedSignal("Text"):Connect(function()
			made.Text = label.Text
		end)
		label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
			made.TextTransparency = 1 - (1 - label.TextTransparency) * (1 - Theme.text_.glowTransparency)
		end)
		glow = made
	end
	local g = glow :: TextLabel
	g.TextColor3 = t.light
	g.TextTransparency = Theme.text_.glowTransparency
	local stroke = g:FindFirstChild("Glow") :: UIStroke? or Instance.new("UIStroke")
	stroke.Name = "Glow"
	stroke.Color = t.light
	stroke.Thickness = Theme.text_.glowThickness
	stroke.Transparency = Theme.text_.glowTransparency
	stroke.Parent = g
end

-- Buttons: the glass panel in their tint, text styled, a selection ring in the tint for
-- gamepads, and a squeeze to 0.95 when pressed.
local pressed: { [GuiButton]: boolean } = {}
function Theme.button(button: GuiButton, value: any?, kind: string?)
	local t = Theme.tint(value)
	Theme.panel(button, t, kind or "chip")
	local lifted = button:FindFirstChild("Text")
	if lifted and lifted:IsA("TextLabel") then
		Theme.text(lifted, nil, nil)
	elseif button:IsA("TextButton") then
		Theme.text(button, nil, nil)
	end
	button.AutoButtonColor = false
	button.Selectable = true
	-- The selection ring: drawn over the focused button by GuiService.
	local ring = Instance.new("Frame")
	ring.Name = "SelectionRing"
	ring.BackgroundTransparency = 1
	ring.Size = UDim2.fromScale(1, 1)
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0, ((Theme.radius :: any)[kind or "chip"] or Theme.radius.chip) :: number)
	ringCorner.Parent = ring
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = t.stroke
	ringStroke.Thickness = 3
	ringStroke.Parent = ring
	button.SelectionImageObject = ring
	if not pressed[button] then
		pressed[button] = true
		local scale = button:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = button
		local function down()
			TweenService
				:Create(scale, TweenInfo.new(0.06), { Scale = 0.95 * ((scale:GetAttribute("Focus") or 1) :: number) })
				:Play()
		end
		local function up()
			TweenService:Create(
				scale,
				TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = (scale:GetAttribute("Focus") or 1) :: number }
			):Play()
		end
		button.InputBegan:Connect(function(input)
			local kindOf = input.UserInputType
			if
				kindOf == Enum.UserInputType.MouseButton1
				or kindOf == Enum.UserInputType.Touch
				or input.KeyCode == Enum.KeyCode.ButtonA
			then
				down()
			end
		end)
		button.InputEnded:Connect(function(input)
			local kindOf = input.UserInputType
			if
				kindOf == Enum.UserInputType.MouseButton1
				or kindOf == Enum.UserInputType.Touch
				or input.KeyCode == Enum.KeyCode.ButtonA
			then
				up()
			end
		end)
		button.Destroying:Connect(function()
			pressed[button] = nil
		end)
	end
end

-- A title bar in the screen's tint across the top of a menu panel.
function Theme.titleBar(panel: GuiObject, value: any, height: number?)
	local t = Theme.tint(value)
	local bar = child(panel, "Frame", "TitleBar") :: Frame
	-- Reach past the panel's padding to its edges.
	local pad = panel:FindFirstChildOfClass("UIPadding")
	local left = if pad then pad.PaddingLeft.Offset else 0
	local right = if pad then pad.PaddingRight.Offset else 0
	local top = if pad then pad.PaddingTop.Offset else 0
	bar.Size = UDim2.new(1, left + right, 0, (height or 52) + top)
	bar.Position = UDim2.fromOffset(-left, -top)
	bar.ZIndex = panel.ZIndex
	bar.Active = false
	Theme.panel(bar, t, "panel")
	bar.BackgroundTransparency = 0.15
	local frameNine = bar:FindFirstChild("Frame9")
	if frameNine then
		frameNine:Destroy()
	end
	local stroke = bar:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 1
	end
	-- Square off the bar's lower corners.
	local filler = child(bar, "Frame", "Square") :: Frame
	filler.BorderSizePixel = 0
	filler.AnchorPoint = Vector2.new(0, 1)
	filler.Position = UDim2.fromScale(0, 1)
	filler.Size = UDim2.new(1, 0, 0, Theme.radius.panel)
	filler.BackgroundColor3 = Color3.new(1, 1, 1)
	filler.BackgroundTransparency = 0.15
	local g = filler:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	g.Color = ColorSequence.new(t.light:Lerp(t.dark, 0.5), t.dark)
	g.Parent = filler
	filler.ZIndex = bar.ZIndex
	-- Text in the panel's first row reads on top of the bar.
	for _, c in panel:GetChildren() do
		if c:IsA("GuiObject") and c ~= bar and c.Position.Y.Scale == 0 and c.Position.Y.Offset < (height or 52) - 8 then
			c.ZIndex = math.max(c.ZIndex, bar.ZIndex + 1)
			for _, d in c:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = math.max(d.ZIndex, bar.ZIndex + 1)
				end
			end
		end
	end
end

-- An icon slot: an ImageLabel the art pass fills (Theme.icons), with a placeholder glyph.
-- Placeholder icon shapes drawn with frames, until real icons arrive (Theme.icons): book,
-- vault door, paw, star and compass. Returns false for names it cannot draw.
local function shapePart(
	holder: Instance,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	round: number?,
	rotation: number?,
	transparency: number?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Rotation = rotation or 0
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(round, 0)
		c.Parent = f
	end
	local s = Instance.new("UIStroke")
	s.Color = Theme.text_.outline
	s.Thickness = 1
	s.Transparency = 0.3
	s.Parent = f
	f.Parent = holder
	return f
end

local SHAPES: { [string]: (Instance, Color3) -> () } = {
	book = function(h, c)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.7, 0.86), c, 0.12)
		shapePart(h, UDim2.fromScale(0.27, 0.5), UDim2.fromScale(0.1, 0.86), Theme.text_.outline, nil, nil, 0.4)
		shapePart(h, UDim2.fromScale(0.58, 0.35), UDim2.fromScale(0.36, 0.08), Theme.text_.outline, nil, nil, 0.45)
	end,
	vault = function(h, c)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.86), c, 0.16)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.46, 0.46), Theme.text_.outline, 1, nil, 0.35)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.08, 0.36), c, nil, 45)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.08, 0.36), c, nil, -45)
	end,
	pets = function(h, c)
		shapePart(h, UDim2.fromScale(0.5, 0.66), UDim2.fromScale(0.5, 0.42), c, 1)
		shapePart(h, UDim2.fromScale(0.2, 0.36), UDim2.fromScale(0.2, 0.24), c, 1)
		shapePart(h, UDim2.fromScale(0.4, 0.16), UDim2.fromScale(0.2, 0.24), c, 1)
		shapePart(h, UDim2.fromScale(0.6, 0.16), UDim2.fromScale(0.2, 0.24), c, 1)
		shapePart(h, UDim2.fromScale(0.8, 0.36), UDim2.fromScale(0.2, 0.24), c, 1)
	end,
	skills = function(h, c)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.6, 0.6), c, 0.1, 0)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.6, 0.6), c, 0.1, 45)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.22, 0.22), Color3.new(1, 1, 1), 1)
	end,
	journal = function(h, c)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.9), c, 1, nil, 0.1)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.68, 0.68), Theme.text_.outline, 1, nil, 0.45)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.14, 0.62), Color3.fromRGB(255, 110, 100), 0.5, 35)
		shapePart(h, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.14, 0.14), Color3.new(1, 1, 1), 1)
	end,
}

-- Draws a placeholder shape icon into `holder` (its children); false if there is none.
function Theme.shapeIcon(holder: Instance, name: string, color: Color3): boolean
	local draw = SHAPES[name]
	if not draw then
		return false
	end
	draw(holder, color)
	return true
end

function Theme.icon(parent: Instance, name: string, size: number, color: Color3?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromOffset(size, size)
	image.Image = (Theme.icons :: any)[name] or ""
	image:SetAttribute("IconName", name)
	local glyph = Instance.new("TextLabel")
	glyph.Name = "Glyph"
	glyph.BackgroundTransparency = 1
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.Text = if image.Image == "" then (Theme.glyphs :: any)[name] or "" else ""
	glyph.TextScaled = true
	glyph.TextColor3 = color or Theme.text_.color
	Theme.text(glyph, nil, "display", color or Theme.text_.color)
	glyph.Parent = image
	-- No image yet: a drawn placeholder shape where there is one, else the glyph.
	if image.Image == "" and Theme.shapeIcon(image, name, color or Theme.text_.color) then
		glyph.Visible = false
	end
	image.Parent = parent
	return image
end

---------------------------------------------------------------- layers and layout

local layers: { [string]: Frame } = {}
local placeSlots: () -> () = function() end
local LAYER_ORDER = { HUD = 0, Menus = 10, Popups = 20 }

local function fit(root: Frame, scale: UIScale)
	-- The ScreenGui's own size: the viewport less the top bar and safe insets.
	local gui = root.Parent :: ScreenGui
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		size = workspace.CurrentCamera.ViewportSize
	end
	local s = math.max(math.min(size.X / Theme.reference.X, size.Y / Theme.reference.Y), Theme.minScale)
	scale.Scale = s
	root.Size = UDim2.fromScale(1 / s, 1 / s)
	if root.Parent and root.Parent.Name == "HUD" then
		placeSlots()
	end
end

-- Text and buttons made without Widgets get the theme's fonts, outline and selection ring
-- when they appear in a themed ScreenGui.
function Theme.autoTheme(gui: Instance)
	local function apply(d: Instance)
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
			if not d:GetAttribute("ThemedText") and d.Name ~= "GlowCopy" and d.Name ~= "Key" then
				Theme.text(d, nil, nil)
			end
		end
		if d:IsA("GuiButton") and not d.SelectionImageObject and d.Selectable then
			local ring = Instance.new("Frame")
			ring.BackgroundTransparency = 1
			ring.Size = UDim2.fromScale(1, 1)
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, Theme.radius.chip)
			c.Parent = ring
			local s = Instance.new("UIStroke")
			s.Color = Theme.tints.clear.stroke
			s.Thickness = 3
			s.Parent = ring
			d.SelectionImageObject = ring
		end
	end
	for _, d in gui:GetDescendants() do
		apply(d)
	end
	gui.DescendantAdded:Connect(function(d)
		task.defer(apply, d)
	end)
end

-- The Root frame of a layer ("HUD", "Menus" or "Popups"), made on first use.
function Theme.layer(name: string): Frame
	local found = layers[name]
	if found then
		return found
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = LAYER_ORDER[name] or 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = root
	root.Parent = gui
	fit(root, scale)
	Theme.autoTheme(gui)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(root, scale)
	end)
	layers[name] = root
	return root
end

-- A screen point (AbsolutePosition) in a layer's Root coordinates, for flying effects.
function Theme.toLayer(layer: string, point: Vector2): Vector2
	local root = Theme.layer(layer)
	local scale = root:FindFirstChildOfClass("UIScale")
	return (point - root.AbsolutePosition) / (if scale then scale.Scale else 1)
end

-- A full-size, hidden container for one screen in a layer. Show it with .Visible.
function Theme.screen(name: string, layer: string?): Frame
	local root = Theme.layer(layer or "Menus")
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Visible = layer == "HUD"
	frame.Parent = root
	return frame
end

-- The HUD's anchored slots, 48 px in from the edges at the reference size. Slots with a list
-- stack what is put in them, in LayoutOrder.
-- Each slot: its anchor, and its offset from that corner in margins (x, y) plus extra pixels
-- (the left nav starts under the cash stack; the right column sits above the bottom row).
local SLOTS = {
	topLeft = { anchor = Vector2.new(0, 0), extra = Vector2.zero, list = "down" },
	topCenter = { anchor = Vector2.new(0.5, 0), extra = Vector2.zero, list = "down" },
	topRight = { anchor = Vector2.new(1, 0), extra = Vector2.zero, list = "down" },
	left = { anchor = Vector2.new(0, 0), extra = Vector2.new(0, 106), list = "down" },
	right = { anchor = Vector2.new(1, 1), extra = Vector2.new(0, 56), list = "up" },
	bottomCenter = { anchor = Vector2.new(0.5, 1), extra = Vector2.zero, list = "down" },
	bottomRight = { anchor = Vector2.new(1, 1), extra = Vector2.zero, list = "across" },
	bottomLeft = { anchor = Vector2.new(0, 1), extra = Vector2.zero, list = "up" },
}
local slots: { [string]: Frame } = {}

-- Keeps every slot at least Theme.margin real pixels from the edges: when the HUD is scaled
-- below 1 (a short window, the top bar), the margin in layout units grows to match.
placeSlots = function()
	local root = layers.HUD
	local scale = root and root:FindFirstChildOfClass("UIScale")
	local s = if scale then scale.Scale else 1
	local m = Theme.margin * math.max(1, 1 / s)
	for name, frame in slots do
		local def = (SLOTS :: any)[name]
		local x = if def.anchor.X == 0 then m elseif def.anchor.X == 1 then -m else 0
		local y = if def.anchor.Y == 0 then m + def.extra.Y else -m - def.extra.Y
		frame.Position = UDim2.new(def.anchor.X, x, def.anchor.Y, y)
	end
end

function Theme.slot(name: string): Frame
	local found = slots[name]
	if found then
		return found
	end
	local def = (SLOTS :: any)[name]
	local frame = Instance.new("Frame")
	frame.Name = `Slot_{name}`
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = def.anchor
	frame.Size = UDim2.fromOffset(0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.XY
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, Theme.gap)
	if def.list == "across" then
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Right
		list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	else
		list.HorizontalAlignment = if def.anchor.X == 1
			then Enum.HorizontalAlignment.Right
			elseif def.anchor.X == 0.5 then Enum.HorizontalAlignment.Center
			else Enum.HorizontalAlignment.Left
		list.VerticalAlignment = if def.list == "up" then Enum.VerticalAlignment.Bottom else Enum.VerticalAlignment.Top
	end
	list.Parent = frame
	frame.Parent = Theme.layer("HUD")
	slots[name] = frame
	placeSlots()
	return frame
end

---------------------------------------------------------------- menus

-- Open menus share one dim behind them; the last one opened takes gamepad selection and
-- closes on the gamepad's B button (Controls calls Theme.closeTop).
type MenuEntry = {
	target: GuiObject,
	panel: GuiObject?,
	first: (() -> GuiObject?)?,
	close: (() -> ())?,
	openedAt: number,
}
local menus: { MenuEntry } = {}
local dim: Frame? = nil

local function anyOpen(): MenuEntry?
	local top: MenuEntry? = nil
	for _, entry in menus do
		if entry.target.Visible and entry.target.Parent and (not top or entry.openedAt > top.openedAt) then
			top = entry
		end
	end
	return top
end

local function firstSelectable(root: Instance): GuiObject?
	local best: GuiObject? = nil
	local bestY, bestX = math.huge, math.huge
	for _, d in root:GetDescendants() do
		-- Start on real content, not the close (X) button in the title bar.
		local isClose = d:IsA("TextButton") and d.Text == "X"
		if d:IsA("GuiButton") and d.Selectable and d.Visible and d.AbsoluteSize.X > 0 and not isClose then
			local p = d.AbsolutePosition
			if p.Y < bestY - 4 or (math.abs(p.Y - bestY) <= 4 and p.X < bestX) then
				best, bestY, bestX = d, p.Y, p.X
			end
		end
	end
	return best
end

-- Set by Controls when the player switches between gamepad and keyboard/mouse.
Theme.padMode = false

local function usingGamepad(): boolean
	return Theme.padMode
end

-- True if the selection is a live object inside an open, visible screen.
local function selectionAlive(root: GuiObject): boolean
	local o = GuiService.SelectedObject
	return o ~= nil and o.Parent ~= nil and o:IsDescendantOf(root) and o.Visible
end

local function refreshDim()
	local top = anyOpen()
	if not dim then
		local made = Instance.new("Frame")
		made.Name = "Dim"
		made.BackgroundColor3 = Theme.dim.color
		made.BackgroundTransparency = 1
		made.Size = UDim2.fromScale(1, 1)
		made.ZIndex = 0
		made.Visible = false
		made.Active = true -- clicks behind an open menu stop here
		made.Parent = Theme.layer("Menus")
		dim = made
	end
	local d = dim :: Frame
	if top then
		if not d.Visible then
			d.Visible = true
			d.BackgroundTransparency = 1
			TweenService:Create(d, TweenInfo.new(0.18), { BackgroundTransparency = Theme.dim.transparency }):Play()
		end
	else
		d.Visible = false
		local o = GuiService.SelectedObject
		if o and (o.Parent == nil or o:IsDescendantOf(Theme.layer("Menus"))) then
			GuiService.SelectedObject = nil
		end
	end
end

-- Slides a panel up 24 px and fades it in (a cover in the dim colour fades away over it).
local function animateIn(panel: GuiObject)
	local start = panel.Position
	panel.Position = start + UDim2.fromOffset(0, 24)
	TweenService
		:Create(panel, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = start })
		:Play()
	local cover = Instance.new("Frame")
	cover.Name = "FadeCover"
	cover.BackgroundColor3 = Theme.dim.color
	cover.BackgroundTransparency = 0.1
	cover.Size = UDim2.fromScale(1, 1)
	cover.ZIndex = 50
	cover.Active = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, Theme.radius.panel)
	c.Parent = cover
	cover.Parent = panel
	local fade = TweenService:Create(cover, TweenInfo.new(0.2), { BackgroundTransparency = 1 })
	fade:Play()
	fade.Completed:Once(function()
		cover:Destroy()
	end)
end

export type MenuOptions = { panel: GuiObject?, first: (() -> GuiObject?)?, close: (() -> ())? }

-- Registers a menu: `target` is what turns Visible; options.panel slides in (default: the
-- target, or its biggest child panel); options.first picks the button the gamepad starts on;
-- options.close closes the menu the way its own close button does.
function Theme.menu(target: GuiObject, options: any)
	local opts = (options or {}) :: MenuOptions
	local entry: MenuEntry =
		{ target = target, panel = opts.panel, first = opts.first, close = opts.close, openedAt = 0 }
	table.insert(menus, entry)
	local wasOpen = false
	local function changed()
		local open = target.Visible
		if open and not wasOpen then
			entry.openedAt = os.clock()
			local panel = entry.panel or target
			if panel == target and target.BackgroundTransparency >= 1 then
				local biggest, area = nil, 0
				for _, c in target:GetChildren() do
					if c:IsA("GuiObject") and c.Visible and c.AbsoluteSize.X * c.AbsoluteSize.Y > area then
						biggest, area = c, c.AbsoluteSize.X * c.AbsoluteSize.Y
					end
				end
				panel = biggest or target
			end
			animateIn(panel)
			-- Screens that fill in after opening (a server call first) get a moment to.
			task.spawn(function()
				for _ = 1, 12 do
					task.wait(0.08)
					if not (usingGamepad() and target.Visible) or selectionAlive(target) then
						return
					end
					GuiService.SelectedObject = (entry.first and entry.first()) or firstSelectable(panel)
				end
			end)
		end
		wasOpen = open
		refreshDim()
	end
	target:GetPropertyChangedSignal("Visible"):Connect(changed)
	changed()
end

-- Watchdog: screens rebuild their lists (a new page, a refresh), which can destroy the selected
-- button. While a gamepad is in use and a menu is open, focus goes back to its first entry.
task.spawn(function()
	while true do
		task.wait(0.25)
		local top = anyOpen()
		if top and usingGamepad() and not selectionAlive(top.target) then
			GuiService.SelectedObject = (top.first and top.first()) or firstSelectable(top.panel or top.target)
		end
	end
end)

-- Closes the most recently opened menu (gamepad B). Returns true if one was open.
function Theme.closeTop(): boolean
	local top = anyOpen()
	if not top then
		return false
	end
	if top.close then
		top.close()
	else
		top.target.Visible = false
	end
	return true
end

function Theme.anyMenuOpen(): boolean
	return anyOpen() ~= nil
end

-- When a gamepad starts being used with a menu open, give it something selected.
function Theme.selectInTop()
	local top = anyOpen()
	if top and not GuiService.SelectedObject then
		GuiService.SelectedObject = (top.first and top.first()) or firstSelectable(top.panel or top.target)
	end
end

---------------------------------------------------------------- motion

-- Focused buttons grow to 1.06x (the ring itself comes from SelectionImageObject).
local focused: GuiObject? = nil
GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
	if focused then
		local scale = focused:FindFirstChildOfClass("UIScale")
		if scale then
			scale:SetAttribute("Focus", nil)
			TweenService:Create(scale, TweenInfo.new(0.12), { Scale = (scale:GetAttribute("Base") or 1) :: number })
				:Play()
		end
	end
	focused = GuiService.SelectedObject
	if focused then
		local scale = focused:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = focused
		local base = (scale:GetAttribute("Base") or 1) :: number
		scale:SetAttribute("Focus", base * 1.06)
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = base * 1.06 }):Play()
	end
end)

-- Counts a label's number up (or down) to `value` over 0.4 to 1.2 s. `key` names the counter
-- so a new count replaces the old one.
local counters: { [Instance]: { shown: number, tween: Tween? } } = {}
function Theme.countTo(label: TextLabel, value: number, format: (number) -> string)
	local state = counters[label]
	if not state then
		state = { shown = value, tween = nil }
		counters[label] = state
		label.Text = format(value)
		label.Destroying:Connect(function()
			counters[label] = nil
		end)
		return
	end
	local s = state :: { shown: number, tween: Tween? }
	if s.tween then
		s.tween:Cancel()
	end
	local number = Instance.new("NumberValue")
	number.Value = s.shown
	number.Changed:Connect(function(v)
		s.shown = v
		label.Text = format(math.floor(v + 0.5))
	end)
	local seconds = math.clamp(0.4 + math.log10(math.abs(value - s.shown) + 1) * 0.15, 0.4, 1.2)
	local tween = TweenService:Create(number, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { Value = value })
	s.tween = tween
	tween:Play()
	tween.Completed:Once(function()
		number:Destroy()
	end)
end

local function scaleOf(object: GuiObject): UIScale
	local scale = object:FindFirstChildOfClass("UIScale")
	if scale then
		return scale
	end
	local made = Instance.new("UIScale")
	made.Parent = object
	return made
end

-- Pop: 0.8 -> 1.05 -> 1.
function Theme.pop(object: GuiObject)
	local scale = scaleOf(object)
	local base = (scale:GetAttribute("Base") or 1) :: number
	scale.Scale = base * 0.8
	local grow = TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { Scale = base * 1.05 })
	grow:Play()
	grow.Completed:Once(function()
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = base }):Play()
	end)
end

-- A light band that sweeps across a panel every Theme.shimmer.period seconds (the Cash panel).
function Theme.addShimmer(panel: GuiObject)
	local band = Instance.new("Frame")
	band.Name = "Shimmer"
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BackgroundTransparency = 0
	band.BorderSizePixel = 0
	band.Size = UDim2.fromScale(1, 1)
	band.ZIndex = panel.ZIndex + 6
	band.Active = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, Theme.radius.panel)
	c.Parent = band
	local g = Instance.new("UIGradient")
	g.Rotation = 20
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, Theme.shimmer.transparency),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Offset = Vector2.new(-1, 0)
	g.Parent = band
	band.Parent = panel
	task.spawn(function()
		while band.Parent do
			g.Offset = Vector2.new(-1, 0)
			local sweep = TweenService:Create(g, TweenInfo.new(Theme.shimmer.seconds, Enum.EasingStyle.Sine), {
				Offset = Vector2.new(1, 0),
			})
			sweep:Play()
			task.wait(Theme.shimmer.period)
		end
	end)
end

-- A quick side-to-side shake.
function Theme.shake(object: GuiObject)
	local start = object.Position
	for i, dx in { -8, 7, -5, 3, 0 } do
		task.delay(i * 0.05, function()
			object.Position = start + UDim2.fromOffset(dx, 0)
		end)
	end
end

return Theme
