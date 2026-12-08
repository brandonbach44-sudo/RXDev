--!strict
-- Cash counter and backpack bar. The layout is built in Studio (StarterGui.HUD); this fills it in.
--   HUD.Cash.Amount, HUD.Bag (button) with Bar.Fill, Count and Full.
-- Flying coins go straight into the ScreenGui: a full-screen frame on top would eat clicks.
-- Effects: SELL_COINS (coins fly into the counter, which counts up and pulses) and
-- BAG_FULL (the bag bulges and turns red with a FULL tag, one warning thunk).
-- On phone-sized screens the panels shrink to PHONE_SCALE (about half their area); the bag
-- keeps a larger invisible tap area so it stays easy to hit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local SoundController = require(Controllers.SoundController)
local MiningController = require(Controllers.MiningController)

local HUD = {}

local BAR_OK = Color3.fromRGB(90, 200, 120)
local BAR_NEAR = Color3.fromRGB(240, 190, 60)
local BAR_FULL = Color3.fromRGB(225, 70, 60)

local gui: ScreenGui
local shownCash = 0
local countTween: Tween? = nil

local function cashLabel(): TextLabel
	return (gui :: any).Cash.Amount
end

local FONT = Enum.Font.FredokaOne
local STROKE_NORMAL = Color3.fromRGB(14, 12, 24)
local STROKE_FULL = Color3.fromRGB(255, 80, 70)
local STROKE_GOLD = Color3.fromRGB(255, 214, 90)
local COIN_FLIGHT_SECONDS = 0.6 -- the counter starts counting as the first coins land
local PHONE_SCALE = 0.7 -- 0.7 x 0.7 is about half the area
local PHONE_MAX_HEIGHT = 500 -- a viewport this short or shorter is a phone in landscape
local MIN_TAP = 48 -- smallest tap area on screen, in pixels
local holdCountUntil = 0

local function uiScale(object: GuiObject): UIScale
	local found = object:FindFirstChildOfClass("UIScale")
	if found then
		return found
	end
	local scale = Instance.new("UIScale")
	scale.Parent = object
	return scale
end

local function baseScale(object: GuiObject): number
	return (uiScale(object):GetAttribute("Base") :: number?) or 1
end

local function pulse(object: GuiObject, size: number?)
	local scale = uiScale(object)
	local base = baseScale(object)
	scale.Scale = base * (size or 1.15)
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = base })
		:Play()
end

-- Shrinks the panels on phone-sized screens and keeps the bag's tap area at least MIN_TAP.
local function fitToScreen()
	local camera = workspace.CurrentCamera
	local phone = camera.ViewportSize.Y <= PHONE_MAX_HEIGHT
	local base = if phone then PHONE_SCALE else 1
	local bag = (gui :: any).Bag :: GuiObject
	for _, panel in { (gui :: any).Cash :: GuiObject, bag } do
		local scale = uiScale(panel)
		scale:SetAttribute("Base", base)
		scale.Scale = base
	end
	local pad = bag:FindFirstChild("TapArea") :: TextButton?
	if pad then
		-- Padding in the bag's own (unscaled) units, so it reaches MIN_TAP on screen.
		local short = math.min(bag.Size.X.Offset, bag.Size.Y.Offset) * base
		local extra = math.max(MIN_TAP - short, 0) / base / 2 + 4
		pad.Size = UDim2.new(1, extra * 2, 1, extra * 2)
	end
end

-- Counts the shown cash up (or down) to the real value over 0.4 to 1.2 seconds. After a
-- sale it waits for the coins to reach the counter first.
local function showCash()
	local wait = holdCountUntil - os.clock()
	if wait > 0 then
		task.delay(wait, showCash)
		return
	end
	local from, to = shownCash, State.cash
	if countTween then
		countTween:Cancel()
	end
	local value = Instance.new("NumberValue")
	value.Value = from
	value.Changed:Connect(function(v)
		shownCash = v
		cashLabel().Text = Format.commas(math.floor(v + 0.5))
	end)
	local seconds = math.clamp(0.4 + math.log10(math.abs(to - from) + 1) * 0.15, 0.4, 1.2)
	local tween = TweenService:Create(
		value,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Value = to }
	)
	countTween = tween
	tween:Play()
	tween.Completed:Once(function()
		value:Destroy()
	end)
end

local function showBag()
	local bag = (gui :: any).Bag
	local share = if State.capacity > 0 then math.min(State.used / State.capacity, 1) else 0
	local full = State.isFull()
	TweenService:Create(bag.Bar.Fill, TweenInfo.new(0.2), {
		Size = UDim2.fromScale(share, 1),
		BackgroundColor3 = if full then BAR_FULL elseif share >= 0.8 then BAR_NEAR else BAR_OK,
	}):Play()
	bag.Count.Text = `{State.used}/{State.capacity}`
	bag.Full.Visible = full
	-- Red while full: frame outline and icon.
	local stroke = bag:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, TweenInfo.new(0.2), { Color = if full then STROKE_FULL else STROKE_NORMAL }):Play()
	end
	local icon = bag:FindFirstChild("Icon")
	if icon then
		TweenService:Create(icon, TweenInfo.new(0.2), {
			BackgroundColor3 = if full then STROKE_FULL else Color3.fromRGB(176, 120, 64),
		}):Play()
	end
end

-- BAG_FULL: bulge, red, one thunk.
local function bagFull()
	local bag = (gui :: any).Bag :: GuiObject
	showBag()
	pulse(bag, 1.3)
	-- A quick wiggle, as if the bag is bursting.
	for i, angle in { -6, 5, -3, 0 } do
		task.delay(i * 0.06, function()
			bag.Rotation = angle
		end)
	end
	SoundController.play("BAG_FULL")
end

-- SELL_COINS: 5 to 30 coins burst from the screen centre and fly into the counter.
local function sellCoins(cash: number)
	local target = (gui :: any).Cash :: Frame
	local coins = math.clamp(math.floor(math.log10(cash + 1) * 6), 5, 30)
	local size = gui.AbsoluteSize
	local start = Vector2.new(size.X / 2, size.Y * 0.55)
	local finish = target.AbsolutePosition + target.AbsoluteSize / 2
	local rng = Random.new()
	for i = 1, coins do
		local coin = Instance.new("TextLabel")
		coin.Size = UDim2.fromOffset(22, 22)
		coin.AnchorPoint = Vector2.new(0.5, 0.5)
		coin.Position = UDim2.fromOffset(start.X, start.Y)
		coin.BackgroundColor3 = Color3.fromRGB(255, 205, 60)
		coin.Text = "$"
		coin.Font = FONT
		coin.TextSize = 14
		coin.TextColor3 = Color3.fromRGB(140, 90, 0)
		coin.ZIndex = 10
		coin.Parent = gui
		Instance.new("UICorner", coin).CornerRadius = UDim.new(1, 0)
		local spread = start + Vector2.new(rng:NextNumber(-140, 140), rng:NextNumber(-120, 40))
		task.delay(i * 0.025, function()
			local out =
				TweenService:Create(coin, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = UDim2.fromOffset(spread.X, spread.Y),
				})
			out:Play()
			out.Completed:Wait()
			local fly = TweenService:Create(coin, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(finish.X, finish.Y),
				Size = UDim2.fromOffset(12, 12),
			})
			fly:Play()
			fly.Completed:Wait()
			coin:Destroy()
			if i == 1 then
				local stroke = target:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = STROKE_GOLD
					TweenService:Create(stroke, TweenInfo.new(0.8), { Color = STROKE_NORMAL }):Play()
				end
			end
			pulse(target, 1.06 + math.min(i, 10) * 0.01)
			if i == coins then
				pulse(target, 1.2)
			end
		end)
	end
	SoundController.play("SELL_COINS")
	holdCountUntil = os.clock() + COIN_FLIGHT_SECONDS
end

function HUD.start(onBagPressed: () -> ())
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("HUD") :: ScreenGui
	cashLabel().Text = "0"
	showBag()

	State.changed:Connect(function(what)
		if what == "cash" then
			-- A sale sends Sold right after the new cash; let it set the coin-flight hold first.
			task.delay(0.05, showCash)
		elseif what == "bag" then
			showBag()
		end
	end)
	MiningController.onBagFull = bagFull
	Net.listen("BagFull", bagFull)
	Net.listen("Sold", function(cash: number)
		if cash > 0 then
			sellCoins(cash)
		end
	end)
	local bagButton = (gui :: any).Bag :: TextButton
	bagButton.Activated:Connect(onBagPressed)

	-- An invisible button a little larger than the bag, so a small bag is still easy to tap.
	local pad = Instance.new("TextButton")
	pad.Name = "TapArea"
	pad.Text = ""
	pad.BackgroundTransparency = 1
	pad.AnchorPoint = Vector2.new(0.5, 0.5)
	pad.Position = UDim2.fromScale(0.5, 0.5)
	pad.ZIndex = bagButton.ZIndex + 5
	pad.Parent = bagButton
	pad.Activated:Connect(onBagPressed)

	fitToScreen()
	local camera = workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitToScreen)
end

return HUD
