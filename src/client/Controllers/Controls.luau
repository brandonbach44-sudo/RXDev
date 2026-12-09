--!strict
-- The key map, for keyboard and gamepad, in one place (PC and console first; touch uses the
-- on-screen buttons). Screens ask for an action by name and get called when its key or
-- button is pressed; key hints next to buttons show the keyboard key, and swap to the gamepad
-- button glyph whenever a gamepad was used last.
--
--   action    keyboard   gamepad        does
--   mine      E (hold)   R2 (hold)      mines the nearest rock (E goes to a prompt when one shows)
--   interact  E          X              the prompt in front of you (Roblox ProximityPrompts)
--   ping      F          Y              Prospector's Ping
--   sell      G          L1             sells at a nearby cart (anywhere with Remote Sell)
--   menu      M          L2             the menu of every screen
--   book      B          D-pad up       Collection Book
--   vault     V          D-pad right    Vault
--   pets      P          D-pad down     Companions
--   skills    K          D-pad left     Skill Tree
--   journal   J          R1             Explorer's Journal
--   home      H          (menu)         back to Gem Plaza (or leave a Vault)
--   here      Q (hold)   R3 (hold)      shows the Here panel (luck, event, mutations) while held
--   back      (X button) B              closes the open menu
-- D-pad shortcuts only fire while no menu has gamepad selection (then the D-pad moves it).
-- Clashes found and fixed: Tab belongs to Roblox's player list and Select (View) to its UI
-- selection toggle; both swallow the key before any script sees it, so the menu moved to M
-- and L2. C (the old Companions key) became P. E mines only while no prompt is showing.
--
-- API: Controls.on(action, fn), Controls.onHold(action, began, ended), Controls.hint(parent,
--      action, size?) -> Frame, Controls.gamepad() -> boolean, Controls.keyName(action),
--      Controls.changed (Signal: input device switched), Controls.promptShown() -> boolean
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Theme = require(script.Parent.Parent.UI.Theme)

export type Action = { key: Enum.KeyCode?, pad: Enum.KeyCode?, label: string, text: string? }

local Controls = {
	changed = Signal.new() :: Signal.Signal<boolean>,
}

Controls.map = {
	mine = { key = Enum.KeyCode.E, pad = Enum.KeyCode.ButtonR2, label = "Mine" },
	interact = { key = Enum.KeyCode.E, pad = Enum.KeyCode.ButtonX, label = "Interact" },
	ping = { key = Enum.KeyCode.F, pad = Enum.KeyCode.ButtonY, label = "Ping" },
	sell = { key = Enum.KeyCode.G, pad = Enum.KeyCode.ButtonL1, label = "Sell" },
	menu = { key = Enum.KeyCode.M, pad = Enum.KeyCode.ButtonL2, label = "Menu" },
	book = { key = Enum.KeyCode.B, pad = Enum.KeyCode.DPadUp, label = "Book" },
	vault = { key = Enum.KeyCode.V, pad = Enum.KeyCode.DPadRight, label = "Vault" },
	pets = { key = Enum.KeyCode.P, pad = Enum.KeyCode.DPadDown, label = "Pets" },
	skills = { key = Enum.KeyCode.K, pad = Enum.KeyCode.DPadLeft, label = "Skills" },
	journal = { key = Enum.KeyCode.J, pad = Enum.KeyCode.ButtonR1, label = "Journal" },
	home = { key = Enum.KeyCode.H, label = "Home" },
	here = { key = Enum.KeyCode.Q, pad = Enum.KeyCode.ButtonR3, label = "Here" },
	back = { pad = Enum.KeyCode.ButtonB, label = "Back" },
} :: { [string]: Action }

local DPAD = {
	[Enum.KeyCode.DPadUp] = true,
	[Enum.KeyCode.DPadDown] = true,
	[Enum.KeyCode.DPadLeft] = true,
	[Enum.KeyCode.DPadRight] = true,
}

local DPAD_ARROWS = {
	[Enum.KeyCode.DPadUp] = "▲",
	[Enum.KeyCode.DPadRight] = "▶",
	[Enum.KeyCode.DPadDown] = "▼",
	[Enum.KeyCode.DPadLeft] = "◀",
} :: { [Enum.KeyCode]: string }

local handlers: { [string]: { () -> () } } = {}
local holds: { [string]: { began: () -> (), ended: () -> () } } = {}
local shownPrompts = 0
local pad = false

function Controls.gamepad(): boolean
	return pad
end

function Controls.promptShown(): boolean
	return shownPrompts > 0
end

function Controls.on(action: string, fn: () -> ())
	handlers[action] = handlers[action] or {}
	table.insert(handlers[action], fn)
end

function Controls.onHold(action: string, began: () -> (), ended: () -> ())
	holds[action] = { began = began, ended = ended }
end

local function fire(action: string)
	local list = handlers[action]
	if list then
		for _, fn in list do
			task.spawn(fn)
		end
	end
end

local function actionFor(keyCode: Enum.KeyCode): string?
	for name, action in Controls.map do
		if (action.key == keyCode or action.pad == keyCode) and name ~= "interact" then
			if not holds[name] then
				return name
			end
		end
	end
	return nil
end

local function holdFor(keyCode: Enum.KeyCode): string?
	for name in holds do
		local action = Controls.map[name]
		if action and (action.key == keyCode or action.pad == keyCode) then
			return name
		end
	end
	return nil
end

-- The keyboard key's short name ("E", "Tab").
function Controls.keyName(action: string): string
	local a = Controls.map[action]
	if not a or not a.key then
		return ""
	end
	return a.text or UserInputService:GetStringForKeyCode(a.key) or a.key.Name
end

---------------------------------------------------------------- hints

type Hint = { frame: Frame, label: TextLabel, image: ImageLabel, action: string }
local hints: { Hint } = {}

local function paint(hint: Hint)
	local a = Controls.map[hint.action]
	local onPad = pad and a and a.pad ~= nil
	local arrow = if onPad then DPAD_ARROWS[(a :: Action).pad :: Enum.KeyCode] else nil
	if arrow then
		-- Every D-pad direction has the same glyph, so its hint is an arrow.
		hint.image.Visible = false
		hint.label.Visible = true
		hint.label.Text = arrow
		hint.frame.BackgroundTransparency = 0.05
	elseif onPad then
		local image = UserInputService:GetImageForKeyCode((a :: Action).pad :: Enum.KeyCode)
		hint.image.Image = image
		hint.image.Visible = image ~= ""
		hint.label.Visible = image == ""
		hint.label.Text = ((a :: Action).pad :: Enum.KeyCode).Name:gsub("^Button", ""):gsub("^DPad", "D-")
		hint.frame.BackgroundTransparency = 1
	else
		hint.image.Visible = false
		hint.label.Visible = true
		hint.label.Text = Controls.keyName(hint.action)
		hint.frame.BackgroundTransparency = 0.05
	end
	-- Touch-only devices show no hints; a keyboard action shows its key, a gamepad its button.
	hint.frame.Visible = onPad or (a ~= nil and a.key ~= nil and UserInputService.KeyboardEnabled)
end

-- A small key chip ("E", "Tab", or the gamepad button) for an action, placed in `parent`.
function Controls.hint(parent: Instance, action: string, size: number?): Frame
	local s = size or 26
	local frame = Instance.new("Frame")
	frame.Name = "KeyHint"
	frame.Size = UDim2.fromOffset(s, s)
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.BackgroundColor3 = Color3.fromRGB(245, 242, 255)
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = frame
	local label = Instance.new("TextLabel")
	label.Name = "Key"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(0, s)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.FontFace = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)
	label.TextSize = math.floor(s * 0.6)
	label.TextColor3 = Color3.fromRGB(20, 15, 58)
	label.Parent = frame
	local image = Instance.new("ImageLabel")
	image.Name = "Pad"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromOffset(s, s)
	image.Visible = false
	image.Parent = frame
	frame.Parent = parent
	local hint: Hint = { frame = frame, label = label, image = image, action = action }
	table.insert(hints, hint)
	frame.Destroying:Connect(function()
		local at = table.find(hints, hint)
		if at then
			table.remove(hints, at)
		end
	end)
	paint(hint)
	return frame
end

local forced: boolean? = nil

local function setPad(value: boolean)
	if forced ~= nil then
		value = forced
	end
	if value == pad then
		return
	end
	pad = value
	Theme.padMode = pad
	for _, hint in hints do
		paint(hint)
	end
	Controls.changed:Fire(pad)
end

---------------------------------------------------------------- input

local function onBegan(input: InputObject, processed: boolean)
	local keyCode = input.KeyCode
	if keyCode.Name == "Unknown" then
		return
	end
	-- Typing in a text box never fires actions.
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local gamepadInput = input.UserInputType.Name:match("^Gamepad") ~= nil
	if keyCode == Enum.KeyCode.ButtonB then
		fire("back")
		return
	end
	local hold = holdFor(keyCode)
	if hold then
		-- E belongs to a prompt while one shows.
		if keyCode == Enum.KeyCode.E and Controls.promptShown() then
			return
		end
		if not processed or gamepadInput then
			holds[hold].began()
		end
		return
	end
	if DPAD[keyCode] and GuiService.SelectedObject then
		return -- the D-pad is moving the menu selection
	end
	if processed and not gamepadInput then
		return
	end
	local action = actionFor(keyCode)
	if action then
		fire(action)
	end
end

local function onEnded(input: InputObject)
	local hold = holdFor(input.KeyCode)
	if hold then
		holds[hold].ended()
	end
end

-- Studio tests: the Studio input tool sends gamepad buttons as keyboard input, so tests force
-- gamepad mode (hints, menu selection) with this. nil goes back to following the last input.
function Controls.forcePad(value: boolean?)
	forced = value
	if value ~= nil then
		setPad(value)
	end
end

function Controls.start()
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputEnded:Connect(onEnded)
	ProximityPromptService.PromptShown:Connect(function()
		shownPrompts += 1
	end)
	ProximityPromptService.PromptHidden:Connect(function()
		shownPrompts = math.max(0, shownPrompts - 1)
	end)
	setPad(UserInputService:GetLastInputType().Name:match("^Gamepad") ~= nil)
	UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
		if kind.Name:match("^Gamepad") then
			setPad(true)
		elseif
			kind == Enum.UserInputType.Keyboard
			or kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.MouseMovement
			or kind == Enum.UserInputType.Touch
		then
			setPad(false)
		end
	end)
end

return Controls
