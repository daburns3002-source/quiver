--!strict
--[[
	The egg hatchery and the pets taken into runs (`Config/Eggs`,
	`Util/EggRules`), on the server: the client asks, this decides. Every
	hatch is rolled here with the server's own `Random` (CLAUDE.md
	non-negotiable 2), every egg paid whole through `Data/Wallet`.

	- `Remotes.HatchEgg(key, count)`: pays `count` eggs (1 or 3), rolls each,
	  keeps every pet (a second of one is another C copy to merge,
	  `Util/MergeRules`), and answers `EggHatched`.
	- `Remotes.EquipPet(slot, pet)`: an owned pet into slot 1 or 2, or nil to
	  empty it; saved.

	The pets in a player's slots are their `Pet` and `Pet2` attributes
	(`Config/Eggs.slots`), which `Combat/PetCombat` fights with and
	`Fx/PetPreview` walks at heel.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EggRules = require(ReplicatedStorage.Shared.Util.EggRules)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Inbound = require(script.Parent.Parent.Net.Inbound)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Sandbox = require(ReplicatedStorage.Shared.Config.Sandbox)

local Analytics = require(script.Parent.Analytics)
local Boosts = require(script.Parent.Boosts)
local Luck = require(script.Parent.Luck)
local LuckRules = require(ReplicatedStorage.Shared.Util.LuckRules)
local Passes = require(script.Parent.Passes)
local Pity = require(ReplicatedStorage.Shared.Util.Pity)
local PlayerData = require(script.Parent.PlayerData)
local PrizeRules = require(ReplicatedStorage.Shared.Util.PrizeRules)
local Rewards = require(script.Parent.Rewards)
local Shoutouts = require(script.Parent.Shoutouts)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local Wallet = require(script.Parent.Wallet)

local log = Log.forTag("Hatchery")

local Hatchery = {}

--[[ Seconds between one player's requests, as the shop's. ]]
local GAP = 0.35
local lastAsk: { [Player]: number } = {}
local random = Random.new()
local eggHatched = Remotes.event(Remotes.EggHatched)

local function allowed(player: Player): boolean
	local now = os.clock()
	if now - (lastAsk[player] or -math.huge) < GAP then
		return false
	end
	lastAsk[player] = now
	return PlayerData.get(player) ~= nil
end

--[[ The saved slots onto the Player's attributes: the ones open to this
     player (the third with the Extra Pet Slot pass), which is what
     `Combat/PetCombat` and the pets at heel read. Called again when a pass
     is bought (`Data/Purchases`). ]]
function Hatchery.apply(player: Player)
	local profile = PlayerData.get(player)
	local open = StoreRules.petSlots(Passes.owned(player))
	for slot, attribute in Eggs.slots do
		player:SetAttribute(
			attribute,
			if profile and slot <= open then profile.equippedPets[slot] else nil
		)
	end
end

type Result = { pet: string, new: boolean }

--[[ Rolls `n` of an egg's pool for a player and keeps every pet, the
     pity counted; what hatched goes straight into any empty slot open to
     them, rarest first (`EggRules.fill`; until 2026-11-14 only a player's
     very first pet did). A slot the player filled is never changed.

     `pool` is the egg's at the luck running. While the player has lucky
     opens of their own (`Data/Luck`, `Util/LuckRules`) each egg left to
     chance is rolled from the luckier pool instead and uses one. ]]
local function rollEggs(
	player: Player,
	profile: any,
	key: string,
	pool: { EggRules.Entry },
	n: number
): { Result }
	local results: { Result } = {}
	local hatched: { string } = {}
	local mythics = Pity.mythics(pool)
	local lucky: { EggRules.Entry }? = nil
	for _ = 1, n do
		-- the 100th egg since the last Mythic hatches one (`Util/Pity`)
		local since = Pity.since(profile.pity.eggs, key)
		local entry: EggRules.Entry?
		if Pity.forced(since) and #mythics > 0 then
			entry = mythics[random:NextInteger(1, #mythics)]
		elseif Luck.opens(player) > 0 then
			local luckier = lucky or EggRules.pool(key, LuckRules.egg(Boosts.luck(), 1))
			lucky = luckier
			entry = EggRules.roll(luckier, random:NextNumber())
			Luck.spend(player)
		else
			entry = EggRules.roll(pool, random:NextNumber())
		end
		if entry then
			profile.pity.eggs[key] = Pity.after(since, entry.rarity == "Mythic")
			local new = Wallet.grantPet(player, entry.pet)
			table.insert(results, { pet = entry.pet, new = new })
			table.insert(hatched, entry.pet)
			Shoutouts.rolled(player, "Pet", entry.pet)
		end
	end
	local open = StoreRules.petSlots(Passes.owned(player))
	local filled = EggRules.fill(profile.equippedPets, open, hatched)
	for slot, pet in filled do
		Wallet.equipPet(player, slot, pet)
	end
	if next(filled) ~= nil then
		Hatchery.apply(player)
	end
	return results
end

--[[ A free egg, the run's to give (a level's first clear,
     `Run/RoomController`): rolled and kept as a bought one is, unpaid and
     whether or not its area is open yet. Returns the pet, for the Victory
     screen to reveal; nil if there is nothing to give. ]]
function Hatchery.grantFree(player: Player, key: string): Result?
	local profile = PlayerData.get(player)
	local pool = EggRules.pool(key, Boosts.luck())
	if not profile or not EggRules.find(key) or #pool == 0 then
		return nil
	end
	local results = rollEggs(player, profile, key, pool, 1)
	Analytics.hatched(player, key, results, "Free")
	log.info("%s was given a free %s", player.Name, key)
	return results[1]
end

--[[ `n` free eggs at once, a prize's to give (an Endless milestone,
     `Data/EndlessPrizes`): rolled and kept as bought ones are, the pity
     counted. With `least`, the first is sure to be at least that rarity
     (`Util/PrizeRules.guaranteed`). Returns the pets, to show. ]]
function Hatchery.grantMany(player: Player, key: string, n: number, least: string?): { Result }
	local profile = PlayerData.get(player)
	local pool = EggRules.pool(key, Boosts.luck())
	if not profile or not EggRules.find(key) or #pool == 0 or n < 1 then
		return {}
	end
	local results: { Result } = {}
	local left = n
	if least then
		local sure = PrizeRules.guaranteed(pool, least)
		local entry = sure[random:NextInteger(1, #sure)]
		profile.pity.eggs[key] =
			Pity.after(Pity.since(profile.pity.eggs, key), entry.rarity == "Mythic")
		table.insert(results, { pet = entry.pet, new = Wallet.grantPet(player, entry.pet) })
		Shoutouts.rolled(player, "Pet", entry.pet)
		left -= 1
	end
	for _, result in rollEggs(player, profile, key, pool, left) do
		table.insert(results, result)
	end
	Analytics.hatched(player, key, results, "Prize")
	log.info("%s was given %d free %s", player.Name, n, key)
	return results
end

--[[ Whether the player's coins buy an open egg, for Victory's nudge. ]]
function Hatchery.canHatch(player: Player): boolean
	local profile = PlayerData.get(player)
	if not profile then
		return false
	end
	for _, egg in Eggs.list do
		if profile.coins >= egg.price and EggRules.open(egg, profile.bossesBeaten) then
			return true
		end
	end
	return false
end

local function hatch(player: Player, key: unknown, count: unknown)
	if
		type(key) ~= "string"
		or type(count) ~= "number"
		or not table.find(Eggs.counts, count)
		or not allowed(player)
	then
		return
	end
	local n = count :: number
	local profile = PlayerData.get(player)
	local egg = EggRules.find(key)
	local pool = EggRules.pool(key, Boosts.luck())
	if not profile or not egg or #pool == 0 or not EggRules.open(egg, profile.bossesBeaten) then
		return
	end
	if not Wallet.pay(player, { coins = egg.price * n }, nil, "Egg", key :: string) then
		return
	end
	local results = rollEggs(player, profile, key, pool, n)
	Rewards.note(player, "hatches", #results)
	Analytics.hatched(player, key, results, "Bought")
	log.info("%s hatched %d %s", player.Name, n, egg.name)
	eggHatched:FireClient(player, key, results)
end

local function equip(player: Player, slot: unknown, pet: unknown)
	if type(slot) ~= "number" or (pet ~= nil and type(pet) ~= "string") or not allowed(player) then
		return
	end
	Wallet.equipPet(player, slot, pet :: string?)
	Hatchery.apply(player)
end

function Hatchery.start()
	Inbound.on(Remotes.HatchEgg, hatch)
	Inbound.on(Remotes.EquipPet, equip)
	PlayerData.onLoaded(Hatchery.apply)
	--[[ Studio only: a full wallet, the areas opened to try every egg, and
	     the levels beaten that other things wait on (1-10 opens the Endless
	     portal). ]]
	local test = Sandbox.testUnlock
	if RunService:IsStudio() and test then
		PlayerData.onLoaded(function(player)
			Wallet.addCoins(player, test.coins)
			Wallet.addGems(player, test.gems)
			for _, area in test.bosses do
				Wallet.markBeaten(player, area)
			end
			for _, level in test.levels do
				Wallet.beatLevel(player, level)
			end
		end)
	end
	Inbound.on(Remotes.ProfileRequest, function(player)
		if allowed(player) then
			Wallet.send(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastAsk[player] = nil
	end)
end

return Hatchery
