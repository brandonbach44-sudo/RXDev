--!strict
-- The backpack list: every gem you carry with its tier badge, name, count and value, best first.
-- Layout built in Studio: StarterGui.HUD.Backpack with Title, Close, Total, List and Empty;
-- List holds a hidden Row template (Stripe and Badge in the tier colour, GemName, Count, Value).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.Controllers.State)

local BackpackScreen = {}

local panel: Frame
local template: Frame

local function refresh()
	if not panel.Visible then
		return
	end
	local list = (panel :: any).List :: ScrollingFrame
	for _, child in list:GetChildren() do
		if child:IsA("Frame") and child ~= template then
			child:Destroy()
		end
	end

	local rows = {}
	local total = 0
	for key, count in State.bag do
		local info = GemInfo.describe(key)
		if info then
			table.insert(rows, { info = info, count = count })
			total += info.value * count
		end
	end
	table.sort(rows, function(a, b)
		if a.info.value ~= b.info.value then
			return a.info.value > b.info.value
		end
		return a.info.name < b.info.name
	end)

	for i, row in rows do
		local shown = row.info.disguise or row.info.tier
		local item = template:Clone()
		item.Name = row.info.key
		item.LayoutOrder = i
		item.Visible = true
		local badge = (item :: any).Badge :: TextLabel
		badge.Text = shown.badge
		badge.BackgroundColor3 = shown.color
		local stripe = item:FindFirstChild("Stripe") :: Frame?
		if stripe then
			stripe.BackgroundColor3 = shown.color
		end
		local name = (item :: any).GemName :: TextLabel
		name.Text = `{row.info.name}  <font color="#{shown.color:ToHex()}">{shown.name}</font>`
		name.RichText = true
		local count = (item :: any).Count :: TextLabel
		count.Text = `x{row.count}`
		local value = (item :: any).Value :: TextLabel
		value.Text = `${Format.short(row.info.value * row.count)}`
		item.Parent = list
	end
	local empty = (panel :: any).Empty :: TextLabel
	empty.Visible = #rows == 0
	local summary = (panel :: any).Total :: TextLabel
	summary.Text = `{State.used}/{State.capacity} slots · worth ${Format.short(total)}`
end

function BackpackScreen.toggle()
	panel.Visible = not panel.Visible
	refresh()
end

function BackpackScreen.start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("HUD")
	panel = gui:WaitForChild("Backpack") :: Frame
	template = panel:WaitForChild("List"):WaitForChild("Row") :: Frame
	template.Visible = false
	panel.Visible = false
	local close = (panel :: any).Close :: TextButton
	close.Activated:Connect(function()
		panel.Visible = false
	end)
	State.changed:Connect(function(what)
		if what == "bag" then
			refresh()
		end
	end)
end

return BackpackScreen
