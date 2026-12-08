--!strict
-- The backpack list: every gem you carry with its tier badge, name, count and value, best first.
-- Layout built in Studio: StarterGui.HUD.Backpack with Title, Close, Total, List and Empty;
-- List holds a hidden Row template (Stripe and Badge in the tier colour, GemName, Count, Value).
-- Code adds Send to Vault: a "Vault" button on each row and "Send all to Vault" in the header
-- (locked gems stay in the bag). Works from anywhere.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.Controllers.State)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Widgets = require(script.Parent.Widgets)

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
		name.Size = UDim2.new(1, -270, 1, 0)
		local toVault = Widgets.button("Vault", Color3.fromRGB(120, 200, 255), {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -132, 0.5, 0),
			Size = UDim2.fromOffset(72, 34),
			TextSize = 14,
		}, item)
		local key = row.info.key
		toVault.Activated:Connect(function()
			local moved = Net.invoke("SendToVault", { key })
			if moved and moved > 0 then
				SoundController.play("VAULT_PLACE", { volume = 0.6 })
			else
				Widgets.shake(toVault)
				SoundController.play("CANT_AFFORD")
			end
		end)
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
	local sendAll = Widgets.button("Send all to Vault", Color3.fromRGB(120, 200, 255), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -62, 0, 12),
		Size = UDim2.fromOffset(160, 40),
		TextSize = 15,
	}, panel)
	sendAll.Activated:Connect(function()
		local keys = {}
		local locked = (State.vault and State.vault.locked) or {}
		for key in State.bag do
			if not locked[key] and #keys < Config.Economy.vault.maxKeysPerRequest then
				table.insert(keys, key)
			end
		end
		local moved = if #keys > 0 then Net.invoke("SendToVault", keys) else 0
		if moved and moved > 0 then
			SoundController.play("VAULT_PLACE")
		else
			Widgets.shake(sendAll)
			SoundController.play("CANT_AFFORD")
		end
	end)
	State.changed:Connect(function(what)
		if what == "bag" then
			refresh()
		end
	end)
end

return BackpackScreen
