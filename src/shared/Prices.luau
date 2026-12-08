--!strict
-- What a purchase costs after perks and token upgrades, shared by the server (which charges it)
-- and the client (which shows it):
--   * pickaxes below your best ever: Swift Climb, 2% less per level
--   * gear and pickaxe upgrades: Cheapskate, 3% less per rank
--   * depth layers: Deep Delver, half price
-- `owner` is a profile, or the client's progress snapshot, with bestPickaxe and tokenShop.
local Shared = script.Parent
local Config = require(Shared.Config)
local RebirthRules = require(Shared.RebirthRules)

local Prices = {}

function Prices.pickaxe(owner: any, pickaxeId: string): number
	return RebirthRules.pickaxePrice(owner, pickaxeId)
end

-- `discount` is the upgradeDiscount stat.
function Prices.gear(basePrice: number, discount: number?): number
	return math.floor(basePrice * (1 - (discount or 0)))
end

function Prices.upgrade(pickaxeId: string, level: number, discount: number?): number
	return math.floor(Config.Pickaxes.upgradeCost(pickaxeId, level) * (1 - (discount or 0)))
end

-- `layerDiscount` is the layerDiscount stat (Deep Delver).
function Prices.layer(cave: number, layer: number, layerDiscount: number?): number
	return math.floor(Config.Caves.layerPrice(cave, layer) * (1 - (layerDiscount or 0)))
end

return Prices
