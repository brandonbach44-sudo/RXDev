--!strict
-- Every ProximityPrompt in the world (sell carts, gates, the Forge, Journal items, minecarts,
-- mushrooms...) drawn in the "Crystal Glass" theme: a clear glass chip above the prompt with
-- the key to press (E, or the gamepad's X button glyph), the action and the object, and a fill
-- that grows while a hold prompt is held. Roblox still handles the input; on touch the chip is
-- a button that holds the prompt while pressed.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.UI.Theme)

local PromptController = {}

local player = Players.LocalPlayer
local folder: Folder
local shown: { [ProximityPrompt]: BillboardGui } = {}

local function useCustom(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Style = Enum.ProximityPromptStyle.Custom
	end
end

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): (string, string)
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return "", UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		return "Tap", ""
	end
	return UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode) or prompt.KeyboardKeyCode.Name, ""
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Prompt"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(360, 64)
	gui.SizeOffset = Vector2.new(0, 0.8)
	gui.Adornee = prompt.Parent :: any
	gui.Active = true

	local chip = Instance.new("TextButton")
	chip.Name = "Chip"
	chip.Text = ""
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position = UDim2.fromScale(0.5, 0.5)
	chip.Size = UDim2.fromOffset(0, 52)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.AutoButtonColor = false
	chip.Selectable = false
	chip.Parent = gui
	Theme.panel(chip, "clear", "chip")
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = chip
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = chip

	-- Hold progress: a fill across the chip.
	local fill = Instance.new("Frame")
	fill.Name = "Hold"
	fill.BackgroundColor3 = Theme.tints.clear.stroke
	fill.BackgroundTransparency = 0.65
	fill.Size = UDim2.fromScale(0, 1)
	fill.Position = UDim2.fromOffset(-10, 0)
	fill.BorderSizePixel = 0
	fill.ZIndex = 0
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, Theme.radius.chip)
	fillCorner.Parent = fill
	fill.Parent = chip

	local text, image = keyText(prompt, inputType)
	local key = Instance.new("Frame")
	key.Name = "Key"
	key.LayoutOrder = 1
	key.Size = UDim2.fromOffset(34, 34)
	key.AutomaticSize = Enum.AutomaticSize.X
	key.BackgroundColor3 = Color3.fromRGB(245, 242, 255)
	key.BackgroundTransparency = if image ~= "" then 1 else 0
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(0, 8)
	keyCorner.Parent = key
	key.Parent = chip
	if image ~= "" then
		local glyph = Instance.new("ImageLabel")
		glyph.BackgroundTransparency = 1
		glyph.Size = UDim2.fromOffset(34, 34)
		glyph.Image = image
		glyph.Parent = key
	else
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromOffset(34, 34)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Text = text
		label.FontFace = Theme.fonts.body
		label.TextSize = 18
		label.TextColor3 = Theme.text_.outline
		local keyPad = Instance.new("UIPadding")
		keyPad.PaddingLeft = UDim.new(0, 8)
		keyPad.PaddingRight = UDim.new(0, 8)
		keyPad.Parent = label
		label.Parent = key
	end

	local action = Instance.new("TextLabel")
	action.Name = "Action"
	action.LayoutOrder = 2
	action.BackgroundTransparency = 1
	action.Size = UDim2.fromOffset(0, 52)
	action.AutomaticSize = Enum.AutomaticSize.X
	action.RichText = true
	action.Text = if prompt.ObjectText ~= ""
		then `{prompt.ActionText} <font color="#{Theme.text_.muted:ToHex()}">{prompt.ObjectText}</font>`
		else prompt.ActionText
	action.Parent = chip
	Theme.text(action, 20, "body")

	-- Touch: holding the chip holds the prompt.
	chip.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			prompt:InputHoldBegin()
		end
	end)
	chip.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			prompt:InputHoldEnd()
		end
	end)

	gui.Parent = folder
	local scale = Instance.new("UIScale")
	scale.Parent = chip
	Theme.pop(chip)
	return gui
end

function PromptController.start()
	folder = Instance.new("Folder")
	folder.Name = "Prompts"
	folder.Parent = player:WaitForChild("PlayerGui")
	for _, d in workspace:GetDescendants() do
		useCustom(d)
	end
	workspace.DescendantAdded:Connect(useCustom)
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		local old = shown[prompt]
		if old then
			old:Destroy()
		end
		shown[prompt] = build(prompt, inputType)
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local gui = shown[prompt]
		shown[prompt] = nil
		if gui then
			gui:Destroy()
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
		local gui = shown[prompt]
		local fill = gui and gui:FindFirstChild("Hold", true) :: Frame?
		if fill then
			fill.Size = UDim2.fromScale(0, 1)
			TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), {
				Size = UDim2.new(1, 28, 1, 0),
			}):Play()
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
		local gui = shown[prompt]
		local fill = gui and gui:FindFirstChild("Hold", true) :: Frame?
		if fill then
			TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(0, 1) }):Play()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local gui = shown[prompt]
		local chip = gui and gui:FindFirstChild("Chip") :: GuiObject?
		if chip then
			Theme.pop(chip)
		end
	end)
end

return PromptController
