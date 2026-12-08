--!strict
-- Friends-in-server luck (docs/gdd/02-numbers-and-balance.md, B): each Roblox friend playing in
-- your server, in any cave, adds +3% Gem Luck, up to 3 friends. Good Company (Explorer perk,
-- milestone 7) adds +1% per friend per rank. A friend counts while they have mined in the last
-- friendActiveSeconds, so an idle friend parked in the server does not.
-- Announcements, leaderboards and Vault visits arrive in later milestones.
--
-- API: SocialService.friendBonus(friendCount, goodCompanyRank)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local StatService = require(script.Parent.StatService)
local NodeService = require(script.Parent.NodeService)

local SOURCE = "friends"
local GOOD_COMPANY = "GoodCompany"

local SocialService = {}

local friendsOf: { [Player]: { [Player]: boolean } } = {}

-- Pure: the Gem Luck boost from `friendCount` active friends.
function SocialService.friendBonus(friendCount: number, goodCompanyRank: number): number
	local social = Config.Economy.social
	local rank = math.clamp(goodCompanyRank, 0, social.goodCompanyRanks)
	local perFriend = social.friendLuck + social.goodCompanyPerRank * rank
	return perFriend * math.clamp(friendCount, 0, social.friendMax)
end

local function link(a: Player, b: Player)
	local ok, isFriend = pcall(a.IsFriendsWithAsync, a, b.UserId)
	if ok and isFriend then
		friendsOf[a] = friendsOf[a] or {}
		friendsOf[b] = friendsOf[b] or {}
		friendsOf[a][b] = true
		friendsOf[b][a] = true
	end
end

local function recount(player: Player)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local now = os.time()
	local active = 0
	local friends = friendsOf[player]
	if friends then
		for friend in friends do
			local recent = now - NodeService.lastHitAt(friend) <= Config.Economy.social.friendActiveSeconds
			if friend.Parent == Players and recent then
				active += 1
			end
		end
	end
	StatService.setBoost(player, SOURCE, SocialService.friendBonus(active, profile.perks[GOOD_COMPANY] or 0))
end

function SocialService.start()
	local function joined(player: Player)
		for _, other in Players:GetPlayers() do
			if other ~= player then
				task.spawn(link, player, other)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	Players.PlayerAdded:Connect(joined)
	Players.PlayerRemoving:Connect(function(player)
		local friends = friendsOf[player]
		if friends then
			for friend in friends do
				local theirs = friendsOf[friend]
				if theirs then
					theirs[player] = nil
				end
			end
		end
		friendsOf[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(Config.Economy.friendCheckSeconds)
			for _, player in Players:GetPlayers() do
				recount(player)
			end
		end
	end)
end

return SocialService
