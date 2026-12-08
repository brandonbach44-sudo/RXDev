--!strict
-- Secret gem checks (docs/gdd/07-secret-gems.md), pure so tests can drive them. After the normal
-- roll, every secret whose condition is met rolls at 1 in `oneIn` x (1 + secret chance bonus);
-- the first hit replaces the gem. Gem Luck never changes these chances.
-- Cave mechanic conditions (milestone 8) read the fields below; relic conditions compare the
-- equipped pickaxe with the relic's id and stay false until relics exist (milestone 9).
local Shared = script.Parent.Parent
local Secrets = require(Shared.Config.Secrets)

local SecretOdds = {}

export type SecretContext = {
	cave: number,
	layer: number,
	event: string?,
	node: string?,
	now: number, -- os.time()
	dailyBreaks: number, -- breaks so far today (UTC), counting this one
	secondsInCave: number, -- time since the player entered this cave
	pickaxeOrder: number, -- 1 Wooden ... 10 Starforged
	rebirths: number,
	breaksSinceRebirth: number?,
	ascensions: number,
	charms: { [string]: boolean }?,
	fakesInARow: number?,
	-- Perk secrets (milestone 7)
	tier: string?, -- the tier rolled for this break
	quality: string?,
	glitchTheory: boolean?,
	secondLook: boolean?, -- a Common rerolled through Second Look on this break
	luckyStreakFull: boolean?, -- the Lucky Streak bonus is at its +25% maximum
	twinSame: boolean?, -- Double Strike's second roll is the same gem as the first
	-- Cave mechanics (milestone 8)
	highTide: boolean?,
	hauntedLanterns: boolean?,
	mushroomStacks: number?,
	heat: number?, -- 0 to 1
	upsideDown: boolean?,
	perfectHeartbeats: number?, -- perfect heartbeat hits in a row, counting this one
	place: string?, -- the hidden area (Journal discovery id) the player stands in
	relic: string?, -- the equipped pickaxe id (relic pickaxes arrive in milestone 9)
}

local IRON_ORDER = 4

local RULES: { [string]: (SecretContext) -> boolean } = {
	firstTenBreaksOfDay = function(c)
		return c.dailyBreaks <= Secrets.dawnBreaks
	end,
	bloomNode = function(c)
		return c.node == "bloom" and c.event == "CrystalBloom"
	end,
	thirtyMinutesInCave = function(c)
		return c.secondsInCave >= Secrets.patienceSeconds
	end,
	firstTenBreaksAfterRebirth10 = function(c)
		return c.rebirths >= 10 and (c.breaksSinceRebirth or math.huge) <= Secrets.dawnBreaks
	end,
	meteorNodeWithIronOrBetter = function(c)
		return c.node == "meteor" and c.event == "MeteorShower" and c.pickaxeOrder >= IRON_ORDER
	end,
	bloodNode = function(c)
		return c.node == "blood" and c.event == "BloodMoon"
	end,
	foolsEyeAfterThreeFakes = function(c)
		return c.charms ~= nil and c.charms.FoolsEye == true and (c.fakesInARow or 0) >= 3
	end,
	secondLookCommonReroll = function(c)
		return c.secondLook == true
	end,
	fullLuckyStreak = function(c)
		return c.luckyStreakFull == true
	end,
	doubleStrikeSameGem = function(c)
		return c.twinSame == true
	end,
	glitchTheoryCommonGlitched = function(c)
		return c.glitchTheory == true and c.tier == "Common" and c.quality == "Glitched"
	end,
	ascensionOnLayer5 = function(c)
		return c.ascensions >= 1 and c.layer >= 5
	end,
	prismChamberWithPrismPick = function(c)
		return c.place == "3.hidden.1" and c.relic == "PrismPick"
	end,
	magmaFangFullHeat = function(c)
		return c.relic == "MagmaFang" and (c.heat or 0) >= 1
	end,
	yetiTuskOnLayer5 = function(c)
		return c.relic == "YetiTusk" and c.layer >= 5
	end,
	highTide = function(c)
		return c.highTide == true
	end,
	clamNodeWithKrakenHook = function(c)
		return c.node == "clam" and c.relic == "KrakenHook"
	end,
	ghostlightDuringHauntedLanterns = function(c)
		return c.charms ~= nil and c.charms.Ghostlight == true and c.hauntedLanterns == true
	end,
	fiveMushroomStacksWithSporecutter = function(c)
		return c.relic == "Sporecutter" and (c.mushroomStacks or 0) >= 5
	end,
	dragonVaultWithDragonScale = function(c)
		return c.place == "9.hidden.1" and c.charms ~= nil and c.charms.DragonScale == true
	end,
	upsideDownWithGravityBoots = function(c)
		return c.upsideDown == true and c.relic == "GravityBoots"
	end,
	observatoryWithStarCompass = function(c)
		return c.place == "11.hidden.1" and c.charms ~= nil and c.charms.StarCompass == true
	end,
	fiftiethPerfectHeartbeat = function(c)
		local n = c.perfectHeartbeats or 0
		return n > 0 and n % 50 == 0
	end,
	launchWeek = function(c)
		local week = Secrets.launchWeek
		return week.from ~= nil and week.to ~= nil and c.now >= week.from and c.now <= week.to
	end,
}

local function inPlace(secret: Secrets.Secret, cave: number): boolean
	if secret.cave and secret.cave ~= cave then
		return false
	end
	if secret.minCave and cave < secret.minCave then
		return false
	end
	return true
end

-- The secrets whose condition this break meets.
function SecretOdds.eligible(context: SecretContext): { Secrets.Secret }
	local out = {}
	for _, secret in Secrets.list do
		local rule = RULES[secret.rule]
		if rule and inPlace(secret, context.cave) and rule(context) then
			table.insert(out, secret)
		end
	end
	return out
end

-- Rolls every eligible secret; returns the first hit, or nil.
function SecretOdds.roll(context: SecretContext, chanceBonus: number, rng: Random): Secrets.Secret?
	for _, secret in SecretOdds.eligible(context) do
		if rng:NextNumber() < math.min(1, (1 / secret.oneIn) * (1 + chanceBonus)) then
			return secret
		end
	end
	return nil
end

return SecretOdds
