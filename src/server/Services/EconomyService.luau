--!strict
-- Cash and selling. Every sell point (the Appraiser and each cave's sell cart) is a part
-- tagged "SellPoint" with a ProximityPrompt; the server checks the seller is really there.
-- Locked gems never sell, and keep-best copies (first finds, records, Epic and up, Prized)
-- go to the Vault instead. Auto-sell filters arrive with automation in milestone 6.
--
-- API: EconomyService.sellAll(player) -> (cash, gemCount), EconomyService.priceOf(player, key)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GemInfo = require(ReplicatedStorage.Shared.GemInfo)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local InventoryService = require(script.Parent.InventoryService)
local BookService = require(script.Parent.BookService)

local SELL_TAG = "SellPoint"

local EconomyService = {}

-- Cash for one gem: value x (1 + sell bonuses) x (1 + that gem's mastery), rounded down.
function EconomyService.priceOf(player: Player, key: string): number
	local info = GemInfo.describe(key)
	local profile = DataService.get(player)
	if not (info and profile) then
		return 0
	end
	local mastery = BookService.masteryOf(profile, info.gemId)
	return math.floor(info.value * (1 + (StatService.get(player, "sellBonus") or 0)) * (1 + mastery))
end

function EconomyService.sellAll(player: Player): (number, number)
	-- Keep-best: marked copies go to the Vault instead of the cart.
	InventoryService.moveKeptToVault(player)
	local profile = DataService.get(player)
	if not profile then
		return 0, 0
	end
	local keys = {}
	for key in profile.backpack do
		if not profile.locked[key] then
			table.insert(keys, key)
		end
	end
	local removed = InventoryService.clear(player, keys)
	local cash, gems = 0, 0
	for key, count in removed do
		cash += EconomyService.priceOf(player, key) * count
		gems += count
	end
	if cash > 0 then
		DataService.update(player, function(data)
			data.currency.cash += cash
			data.stats.cashEarned += cash
		end)
	end
	Net.fire("Sold", player, cash, gems)
	return cash, gems
end

local function nearSellPoint(player: Player, point: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - point.Position).Magnitude <= Config.Economy.sellRangeStuds
end

local function hook(point: Instance)
	if not point:IsA("BasePart") then
		return
	end
	local prompt = point:FindFirstChildWhichIsA("ProximityPrompt")
	if not prompt then
		warn(`[EconomyService] sell point {point:GetFullName()} has no ProximityPrompt`)
		return
	end
	prompt.Triggered:Connect(function(player)
		if nearSellPoint(player, point) then
			EconomyService.sellAll(player)
		end
	end)
end

function EconomyService.start()
	for _, point in CollectionService:GetTagged(SELL_TAG) do
		hook(point)
	end
	CollectionService:GetInstanceAddedSignal(SELL_TAG):Connect(hook)
end

return EconomyService
