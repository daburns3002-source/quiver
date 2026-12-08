--!strict
--[[
	The FREE CHEST, on the server (`Config/FreeChest`, `Util/FreeChestRules`,
	`UI/RobuxStore`; owner, 2026-12-07): once a player, coins, gems and
	lucky opens (`Data/Luck`) for liking the game, favouriting it and
	joining the owner's community.

	- `Remotes.FreeChestFavourite`: the client says Roblox's favourite
	  prompt was accepted. Saved as it is: the server has no way to see a
	  favourite, so this step is the client's word, and all it is worth is
	  this one chest.
	- `Remotes.FreeChestClaim`: opens it. The server looks for the player in
	  the community itself, with `GroupService:GetGroupsAsync` — a fresh
	  question to Roblox each time, where `Player:IsInGroupAsync` keeps the
	  first answer it got for as long as the player stays, and so would
	  never see a join made from the chest. Marked opened before anything
	  is given, so it can never pay twice. Answered by
	  `Remotes.FreeChestAnswer(ok, why)`.

	A like is not here at all: Roblox shows no game who liked it.
	With no community set (`communityId = 0`) both remotes do nothing.
]]

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.FreeChest)
local FreeChestRules = require(ReplicatedStorage.Shared.Util.FreeChestRules)
local Inbound = require(script.Parent.Parent.Net.Inbound)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local Luck = require(script.Parent.Luck)
local PlayerData = require(script.Parent.PlayerData)
local Wallet = require(script.Parent.Wallet)

local log = Log.forTag("FreeChest")

local FreeChest = {}

--[[ Seconds between one player's asks of Roblox: a held button cannot
     spend the server's group requests. ]]
local GAP = 3
local lastAsk: { [Player]: number } = {}
--[[ A claim waiting on Roblox's answer, so a second press cannot start
     another beside it. ]]
local asking: { [Player]: boolean } = {}
local answer = Remotes.event(Remotes.FreeChestAnswer)

--[[ Whether Roblox says `player` is in the community now: nil if it could
     not be asked. Yields. ]]
local function inCommunity(player: Player): boolean?
	local ok, groups = pcall(function()
		return GroupService:GetGroupsAsync(player.UserId)
	end)
	if not ok then
		log.warn("could not ask for %s's communities: %s", player.Name, tostring(groups))
		return nil
	end
	return FreeChestRules.member(groups, Config.communityId)
end

local function favourited(player: Player)
	local profile = PlayerData.get(player)
	if not profile or not FreeChestRules.on() or profile.freeChest.favourite then
		return
	end
	profile.freeChest.favourite = true
	PlayerData.touch(player)
	Wallet.send(player)
	log.info("%s favourited for the free chest", player.Name)
end

local function claim(player: Player)
	local profile = PlayerData.get(player)
	if not profile or not FreeChestRules.shown(profile.freeChest) then
		return
	end
	if not profile.freeChest.favourite then
		answer:FireClient(player, false, "Favourite")
		return
	end
	local now = os.clock()
	if asking[player] or now - (lastAsk[player] or -math.huge) < GAP then
		answer:FireClient(player, false, "Wait")
		return
	end
	lastAsk[player] = now
	asking[player] = true
	local member = inCommunity(player)
	asking[player] = nil
	-- Roblox took a moment: the player may have left, or the save moved on
	profile = PlayerData.get(player)
	if not profile or not player.Parent then
		return
	end
	if member == nil then
		answer:FireClient(player, false, "Wait")
		return
	end
	if not FreeChestRules.ready(profile.freeChest, member) then
		answer:FireClient(player, false, "Join")
		return
	end
	-- marked and saved before anything is given, so it can never pay twice
	profile.freeChest.claimed = true
	PlayerData.touch(player)
	Luck.add(player, Config.luckOpens)
	Wallet.addCoins(player, Config.coins, "Starter", "FreeChest")
	Wallet.addGems(player, Config.gems, "Starter", "FreeChest")
	Wallet.send(player)
	answer:FireClient(player, true, nil)
	log.info("%s opened the free chest", player.Name)
end

function FreeChest.start()
	Inbound.on(Remotes.FreeChestFavourite, favourited)
	Inbound.on(Remotes.FreeChestClaim, claim)
	Players.PlayerRemoving:Connect(function(player)
		lastAsk[player] = nil
		asking[player] = nil
	end)
end

return FreeChest
