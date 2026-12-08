--!strict
--[[
	An Endless milestone's eggs and crates, opened for the player the moment
	the milestone is claimed (`Balance.Endless.milestones`; owner,
	2026-11-11: "YES REAL REWARDS BUT MAKE IT MORE LIKE 5 EGGS AND 5 CRATES.
	ROBLOX GAMES HAVE THAT EXTREME REWARD. I WANT IT TO FEEL NECESSARY TO
	BEAT THESE ROOMS").

	Free, and granted here on the server before anything is shown, so a
	disconnect a moment later loses nothing: the pets and weapons are in the
	profile, which `Data/Wallet` writes. The eggs are the best egg open to
	the player and the crates the best stocked crate for the class they are
	playing (`Util/PrizeRules`); with a `rarity` on the milestone, one of
	each batch is sure to be at least that rare. The client is told what
	came out (`Remotes.EndlessPrize`) only to draw it (`UI/EndlessPrize`).

	Called once per milestone per account: `Wallet.claimEndlessMilestones`
	returns a milestone only the first time its floor is reached, and that
	is the only caller's source (`Run/RoomController.clearedFloor`).

	The crates are rolled here rather than through `Data/Shop`, which
	requires `Run/RoomController` and so cannot be required by it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local LuckRules = require(ReplicatedStorage.Shared.Util.LuckRules)
local Pity = require(ReplicatedStorage.Shared.Util.Pity)
local PrizeRules = require(ReplicatedStorage.Shared.Util.PrizeRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RewardPickRules = require(ReplicatedStorage.Shared.Util.RewardPickRules)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)

local Hatchery = require(script.Parent.Hatchery)
local Luck = require(script.Parent.Luck)
local PlayerData = require(script.Parent.PlayerData)
local Rewards = require(script.Parent.Rewards)
local RunSession = require(script.Parent.Parent.Run.RunSession)
local Shoutouts = require(script.Parent.Shoutouts)
local Wallet = require(script.Parent.Wallet)

local log = Log.forTag("EndlessPrizes")

local EndlessPrizes = {}

local random = Random.new()

type Weapon = { weapon: string, new: boolean }

--[[ Puts the strongest of weapons just gained in hand, if it beats the one
     held. Set by `Data/Shop`, which owns that rule and requires the room
     controller; this module may not, since the room controller requires
     it. ]]
EndlessPrizes.takeUp = nil :: ((player: Player, gained: { string }) -> ())?

--[[ Opens `n` of area `index`'s crate for the class the player is
     playing, unpaid (a milestone's, or the Soulstone shop's once it has
     been paid for): rolled as a bought crate is, the pity counted, the
     first sure to be at least `least` when one is named. ]]
function EndlessPrizes.crates(player: Player, index: number, n: number, least: string?): { Weapon }
	local profile = PlayerData.get(player)
	local session = RunSession.get(player)
	local class = if session then session.loadout.class else nil
	local pool = ShopRules.cratePool(index, class)
	if not profile or #pool == 0 or n < 1 then
		return {}
	end
	local mythics = Pity.mythics(pool)
	local results: { Weapon } = {}
	for i = 1, n do
		local since = Pity.since(profile.pity.crates, tostring(index))
		local entry: ShopRules.Entry?
		if i == 1 and least then
			local sure = PrizeRules.guaranteed(pool, least)
			entry = sure[random:NextInteger(1, #sure)]
		elseif Pity.forced(since) and #mythics > 0 then
			entry = mythics[random:NextInteger(1, #mythics)]
		else
			-- a lucky open of the player's own, if they have one (`Data/Luck`)
			local luck = LuckRules.crate(Luck.opens(player))
			entry = ShopRules.roll(pool, random:NextNumber(), random:NextNumber(), luck)
			if luck > 1 then
				Luck.spend(player)
			end
		end
		if entry then
			profile.pity.crates[tostring(index)] = Pity.after(since, entry.rarity == "Mythic")
			table.insert(results, {
				weapon = entry.weapon,
				new = Wallet.grantWeapon(player, entry.weapon),
			})
			Shoutouts.rolled(player, "Weapon", entry.weapon)
		end
	end
	log.info("%s opened %d crates of area %d", player.Name, n, index)
	--[[ A free crate is a crate opened: it counts for OPEN A WEAPON CRATE
	     (the daily quest, the starter list and the goal), and a weapon in it
	     stronger than the one held goes in hand by itself, as a bought
	     crate's does (the every-class run-through, 2026-11-16: seven free
	     crates left the quest at 0 / 1, and a Ranger with an Epic bow in the
	     bag still held the Twig Bow after ten wins). ]]
	local gained: { string } = {}
	for _, result in results do
		table.insert(gained, result.weapon)
	end
	local takeUp = EndlessPrizes.takeUp
	if takeUp and #gained > 0 then
		takeUp(player, gained)
	end
	Rewards.note(player, "crates", #results)
	return results
end

--[[ The best crate the player has reached that has weapons for the class
     they are playing. ]]
function EndlessPrizes.bestCrate(player: Player): number?
	local session = RunSession.get(player)
	local profile = PlayerData.get(player)
	return PrizeRules.crateIndex(
		if session then session.loadout.class else nil,
		if profile then profile.bossesBeaten else nil
	)
end

--[[ Hatches and opens what `milestone` gives `player`, and tells their
     screen what came out. Nothing for a milestone that gives neither. ]]
function EndlessPrizes.grant(player: Player, milestone: Balance.EndlessMilestone)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	local pets = {}
	local eggs = milestone.eggs or 0
	if eggs > 0 then
		local key = PrizeRules.eggKey(profile.bossesBeaten)
		if key then
			pets = Hatchery.grantMany(player, key, eggs, milestone.rarity)
		end
	end
	local weapons: { Weapon } = {}
	local crates = milestone.crates or 0
	local index = if crates > 0 then EndlessPrizes.bestCrate(player) else nil
	if index then
		weapons = EndlessPrizes.crates(player, index, crates, milestone.rarity)
	end
	--[[ The milestone's set pick (room 100's Voidglass: any one of its four,
	     one for each class), owed until taken on the lobby's pick panel
	     (`Util/RewardPickRules`). The milestone is claimed once a profile. ]]
	local pick = milestone.pick
	if pick then
		Wallet.owePick(player, RewardPickRules.endlessId(milestone.floor), pick)
	end
	if #pets + #weapons > 0 then
		Remotes.event(Remotes.EndlessPrize)
			:FireClient(player, milestone.floor, milestone.name, pets, weapons)
	end
end

return EndlessPrizes
