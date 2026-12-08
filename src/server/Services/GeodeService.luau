--!strict
-- Geodes (docs/gdd/04-mining-gameplay.md, Geodes: the roll moment). A geode node drops a closed
-- geode of its cave; geodes wait in the profile (they take no backpack slot) until cracked at a
-- Geode Station (a part tagged "GeodeStation", in Gem Plaza and the Vault workshop). Cracking
-- one gives 3 rolls on its cave's odds with x1.25 Gem Luck (4 with the Crystal Spiderling);
-- Crystal and Star Geodes add a step of size or quality 25% of the time. Cracking uses your
-- luck at that moment, so saving geodes for a Gem Rush pays.
--
-- API: GeodeService.add(player, cave, count), GeodeService.crack(player, cave, count),
--      GeodeService.kindOf(cave)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local InventoryService = require(script.Parent.InventoryService)
local RollService = require(script.Parent.RollService)
local TravelService = require(script.Parent.TravelService)
local Finds = require(script.Parent.Finds)

local STATION_TAG = "GeodeStation"

local GeodeService = {}

-- The geode kind a cave drops (Stone, Crystal or Star).
function GeodeService.kindOf(cave: number): { [string]: any }
	for _, kind in Config.Economy.geodes.kinds do
		if cave >= kind.fromCave and cave <= kind.toCave then
			return kind
		end
	end
	return Config.Economy.geodes.kinds[1]
end

function GeodeService.add(player: Player, cave: number, count: number)
	local profile = DataService.get(player)
	-- Auto-Crack (perk): geodes crack where they drop, unless the bag is full.
	if profile and (profile.perks.AutoCrack or 0) > 0 and not InventoryService.isFull(player) then
		local results = GeodeService.open(player, cave, count)
		Net.fire("GeodesCracked", player, GeodeService.kindOf(cave).name, results)
		return
	end
	local geodes
	DataService.update(player, function(data)
		local key = tostring(cave)
		data.geodes[key] = (data.geodes[key] or 0) + count
		geodes = table.clone(data.geodes)
	end)
	if geodes then
		Net.fire("GeodesChanged", player, geodes)
	end
end

local function nearStation(player: Player): boolean
	for _, station in CollectionService:GetTagged(STATION_TAG) do
		if station:IsA("BasePart") and TravelService.near(player, station) then
			return true
		end
	end
	return false
end

-- Cracks up to `count` geodes from `cave`. Answers (ok, reason?, results) where results lists
-- every roll: { key, gemId, tier, value, level, oneIn, mutation, secret }.
-- Reasons: "far", "none", "bag", "unknown".
function GeodeService.crack(player: Player, cave: number, count: number): (boolean, string?, { any }?)
	local profile = DataService.get(player)
	if not (profile and Config.Caves.list[cave]) or count < 1 then
		return false, "unknown", nil
	end
	if not nearStation(player) then
		return false, "far", nil
	end
	count = math.min(count, Config.Economy.geodes.maxPerCrack, profile.geodes[tostring(cave)] or 0)
	if count < 1 then
		return false, "none", nil
	end
	if InventoryService.isFull(player) then
		return false, "bag", nil
	end
	local geodes
	DataService.update(player, function(data)
		local key = tostring(cave)
		local left = (data.geodes[key] or 0) - count
		data.geodes[key] = (if left > 0 then left else nil) :: any
		geodes = table.clone(data.geodes)
	end)
	Net.fire("GeodesChanged", player, geodes)
	return true, nil, GeodeService.open(player, cave, count)
end

-- Rolls `count` geodes from `cave` (already taken from the player or never stored) and collects
-- the finds. Returns the results list.
function GeodeService.open(player: Player, cave: number, count: number): { any }
	local kind = GeodeService.kindOf(cave)
	local rolls = StatService.get(player, "geodeRolls") or Config.Economy.geodes.rolls
	local results = {}
	for _ = 1, count * rolls do
		local find = RollService.rollBreak(player, {
			cave = cave,
			layer = 1,
			sparkle = false,
			source = "geode",
			step = kind.step,
		})
		if find then
			Finds.collect(player, find, cave, 1)
			table.insert(results, {
				key = find.key,
				gemId = find.gemId,
				tier = find.tier,
				value = find.value,
				level = find.level,
				oneIn = find.oneIn,
				mutation = find.mutation,
				secret = find.secret,
			})
		end
	end
	return results
end

function GeodeService.start()
	Net.handle("CrackGeode", function(player, cave: number, count: number)
		return GeodeService.crack(player, cave, count)
	end)
	DataService.onLoaded(function(player, data)
		Net.fire("GeodesChanged", player, table.clone(data.geodes))
	end)
end

return GeodeService
