--!strict
-- The welcome-back screen (OFFLINE_RETURN, docs/gdd/03-game-feel.md): after time away, the
-- totals count up one by one (cash, drone gems, expeditions home), then a Collect button
-- bounces. The server has already paid; Collect just closes it, with CASH_GAIN coins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)
local Theme = require(script.Parent.Theme)

local WelcomeBack = {}

local gui: Frame
local panel: Frame
local lines: { TextLabel } = {}
local collect: TextButton
local shownAt = 0

local function countUp(label: TextLabel, prefix: string, to: number, suffix: string, seconds: number)
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(v)
		label.Text = `{prefix}{Format.commas(math.floor(v + 0.5))}{suffix}`
	end)
	label.Text = `{prefix}0{suffix}`
	local tween = TweenService:Create(value, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Value = to,
	})
	tween:Play()
	tween.Completed:Once(function()
		value:Destroy()
	end)
end

local function show(summary: { [string]: any })
	if os.clock() - shownAt < 2 then
		return -- the event and the join-time request can both arrive
	end
	shownAt = os.clock()
	gui.Visible = true
	collect.Visible = false
	for _, label in lines do
		label.Text = ""
	end
	lines[1].Text = `You were away {Format.duration(summary.away)}.`
	Widgets.pulse(panel, 1.08)
	SoundController.play("OFFLINE_RETURN")
	task.spawn(function()
		local parts: { { prefix: string, amount: number } } = {
			{ prefix = "Cash: $", amount = summary.cash or 0 },
			{ prefix = "Drone gems: ", amount = summary.droneGems or 0 },
			{ prefix = "Expeditions home: ", amount = summary.expeditions or 0 },
		}
		if (summary.dreamXp or 0) > 0 then -- Dream Miner
			table.insert(parts, { prefix = "Dream XP: ", amount = summary.dreamXp })
		end
		for i, part in parts do
			task.wait(0.45)
			countUp(lines[i + 1], part.prefix, part.amount, "", 0.5)
			SoundController.play("ROLL_REEL", { pitch = 1 + i * 0.1 })
		end
		task.wait(0.6)
		collect.Visible = true
		Widgets.pulse(collect, 1.3)
	end)
end

function WelcomeBack.start()
	gui = Theme.screen("WelcomeBack", "Menus")
	panel = Widgets.panel({
		Tint = "gold",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(360, 302),
	}, gui)
	Widgets.pad(panel, 14)
	Widgets.label("Welcome back!", 28, {
		Size = UDim2.new(1, 0, 0, 34),
		TextColor3 = Widgets.GOLD,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, panel)
	for i = 1, 5 do
		lines[i] = Widgets.label("", if i == 1 then 15 else 20, {
			Position = UDim2.fromOffset(0, 40 + (i - 1) * 32),
			Size = UDim2.new(1, 0, 0, 28),
			TextColor3 = if i == 1 then Widgets.MUTED else Widgets.TEXT,
			TextXAlignment = Enum.TextXAlignment.Center,
		}, panel)
	end
	collect = Widgets.button("Collect", Widgets.GOLD, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(160, Widgets.MIN_TAP),
		Visible = false,
	}, panel)
	collect.Activated:Connect(function()
		SoundController.play("CASH_GAIN")
		gui.Visible = false
	end)
	Theme.titleBar(panel, "gold")
	Theme.menu(gui, {
		panel = panel,
		first = function()
			return collect
		end,
		close = function()
			gui.Visible = false
		end,
	})
	Net.listen("OfflineEarnings", show)
	task.spawn(function()
		-- The summary may have gone out before this listener existed; ask once the profile is in.
		for _ = 1, 10 do
			task.wait(1)
			local summary = Net.invoke("GetOfflineSummary")
			if summary then
				show(summary)
				return
			end
		end
	end)
end

return WelcomeBack
