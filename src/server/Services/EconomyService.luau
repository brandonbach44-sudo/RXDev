--!strict
-- Cash and selling. Every sell point (the Appraiser and each cave's sell cart) is a part
-- tagged "SellPoint" with a ProximityPrompt; the server checks the seller is really there.
-- Locked gems never sell, and keep-best copies (first finds, records, Epic and up, Prized)
-- go to the Vault instead. Auto-sell filters arrive with automation in milestone 6.
--
-- Merchant perks: Fool's Sense (Fool's gems x2, then x3), Midas Touch (Polished and better +25%,
-- and a 1% chance a sale pays double), Bulk Seller (+5% a rank when selling 100 or more gems),
-- Remote Sell (sell from anywhere at full value) and Interest (+1% a rank of banked cash every
-- 10 minutes, capped at an hour of recent income).
--
-- API: EconomyService.sellAll(player) -> (cash, gemCount), EconomyService.priceOf(player, key),
--      EconomyService.payInterest(player) -> cash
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
local Perks = Config.Perks
local rng = Random.new()

-- Index of each quality, for Midas Touch's "Polished and better".
local qualityOrder: { [string]: number } = {}
for i, quality in Config.Qualities.list do
	qualityOrder[quality.id] = i
end

local EconomyService = {}

-- Cash for one gem: value x (1 + sell bonuses) x (1 + that gem's mastery), rounded down.
function EconomyService.priceOf(player: Player, key: string): number
	local info = GemInfo.describe(key)
	local profile = DataService.get(player)
	if not (info and profile) then
		return 0
	end
	local mastery = BookService.masteryOf(profile, info.gemId)
	local bonus = StatService.get(player, "sellBonus") or 0
	if
		(StatService.get(player, "midas") or 0) > 0
		and qualityOrder[info.quality] >= qualityOrder[Perks.midas.fromQuality]
	then
		bonus += Perks.midas.bonus
	end
	local fool = if info.fool then Perks.foolsSellBase + (StatService.get(player, "foolsSell") or 0) else 1
	return math.floor(info.value * fool * (1 + bonus) * (1 + mastery))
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
	-- Bulk Seller: a bonus on big sales. Midas Touch: 1 sale in 100 pays double.
	if gems >= Perks.bulkSellGems then
		cash = math.floor(cash * (1 + (StatService.get(player, "bulkSell") or 0)))
	end
	local doubled = (StatService.get(player, "midas") or 0) > 0
		and cash > 0
		and rng:NextNumber() < Perks.midas.doubleChance
	if doubled then
		cash *= 2
	end
	if cash > 0 then
		DataService.update(player, function(data)
			data.currency.cash += cash
			data.stats.cashEarned += cash
		end)
	end
	Net.fire("Sold", player, cash, gems, doubled)
	return cash, gems
end

-- Interest: pays rank x 1% of banked cash, capped at an hour of recent income. Returns the cash.
function EconomyService.payInterest(player: Player): number
	local rate = StatService.get(player, "interest") or 0
	local profile = DataService.get(player)
	if rate <= 0 or not profile then
		return 0
	end
	local cap = profile.stats.incomePerHour * Perks.interest.capHours
	local cash = math.floor(math.min(profile.currency.cash * rate, cap))
	if cash <= 0 then
		return 0
	end
	DataService.update(player, function(data)
		data.currency.cash += cash
		data.stats.cashEarned += cash
	end)
	return cash
end

-- Remote Sell: sell from anywhere. Answers (ok, reason?).
local function sellRemote(player: Player): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "unknown"
	end
	if (profile.perks.RemoteSell or 0) < 1 then
		return false, "perk"
	end
	EconomyService.sellAll(player)
	return true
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
	Net.handle("SellRemote", sellRemote)
	-- Interest ticks for everyone online with the perk.
	task.spawn(function()
		while true do
			task.wait(Perks.interest.everySeconds)
			for _, player in game:GetService("Players"):GetPlayers() do
				task.spawn(EconomyService.payInterest, player)
			end
		end
	end)
end

return EconomyService
