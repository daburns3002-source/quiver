--!strict
--[[
	The weapon crates and store (`Config/Shop`, `Util/ShopRules`), on the
	server: the client asks, this decides. A crate is rolled here with the
	server's own `Random` (CLAUDE.md non-negotiable 2, like a hatch); every
	price is checked and paid whole through `Data/Wallet`; nothing a client
	says sets a total, a roll or an owned weapon.

	- `Remotes.ShopOpenCrate(index, count, class)`: pays the chest, rolls
	  among that class's weapons, grants it (a duplicate is one more C copy
	  to merge, `Util/MergeRules`), and answers `ShopCrateOpened`.
	- `Remotes.MergeItem(kind, key, tier)`: three copies of a weapon or pet
	  at one tier into one of the next, checked here; the held weapon's new
	  damage applies at once.
	- `Remotes.ShopBuy(weapon)`: pays the store's price and grants it.
	- `Remotes.ShopEquip(weapon)`: holds an owned weapon in runs (its class
	  with it), saved; applied at once in the lobby, else from the next run.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClassList = require(ReplicatedStorage.Shared.Util.ClassList)
local Classes = require(ReplicatedStorage.Shared.Config.Classes)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Inbound = require(script.Parent.Parent.Net.Inbound)
local LiveState = require(ReplicatedStorage.Shared.Util.LiveState)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)

local Analytics = require(script.Parent.Analytics)
local EndlessPrizes = require(script.Parent.EndlessPrizes)
local Hatchery = require(script.Parent.Hatchery)
local Lobby = require(script.Parent.Parent.Run.Lobby)
local Luck = require(script.Parent.Luck)
local LuckRules = require(ReplicatedStorage.Shared.Util.LuckRules)
local Pity = require(ReplicatedStorage.Shared.Util.Pity)
local PlayerData = require(script.Parent.PlayerData)
local Rewards = require(script.Parent.Rewards)
local RoomController = require(script.Parent.Parent.Run.RoomController)
local RunSession = require(script.Parent.Parent.Run.RunSession)
local Shoutouts = require(script.Parent.Shoutouts)
local Wallet = require(script.Parent.Wallet)

local log = Log.forTag("Shop")

local ShopServer = {}

--[[ Seconds between one player's requests: a held button cannot spend a
     wallet faster than the screen can show what happened. ]]
local GAP = 0.35
local lastAsk: { [Player]: number } = {}
local random = Random.new()
local crateOpened = Remotes.event(Remotes.ShopCrateOpened)

local function allowed(player: Player): boolean
	local now = os.clock()
	if now - (lastAsk[player] or -math.huge) < GAP then
		return false
	end
	lastAsk[player] = now
	return PlayerData.get(player) ~= nil
end

--[[ Puts the saved weapon in hand: its class and the weapon itself. ]]
local function hold(player: Player, weapon: string?)
	local session = RunSession.get(player)
	local entry = weapon and ShopRules.find(weapon)
	if not session or not entry then
		return
	end
	session.loadout.class = entry.class
	session.loadout.weapon = entry.weapon
	RunSession.applyLoadout(session)
end

--[[ Weapons just gained: one stronger than what the player holds, for the
     class they play, goes in hand by itself (`ShopRules.upgrade`). Set
     below, once `classOf` is. ]]
local takeUp: (player: Player, gained: { string }) -> ()

local function openCrate(player: Player, index: unknown, count: unknown, class: unknown)
	if
		type(index) ~= "number"
		or type(count) ~= "number"
		or not table.find(Shop.counts, count)
		or not allowed(player)
	then
		return
	end
	--[[ An area's crate is three chests, one a class (owner, 2026-11-01),
	     so the class is part of what is being paid for and is checked here
	     like the rest: an unknown one buys nothing. ]]
	local chest = ShopRules.chest(class)
	if not chest then
		return
	end
	local crate = Shop.crates[index]
	local pool = if crate then ShopRules.cratePool(index, chest.class) else {}
	local profile = PlayerData.get(player)
	if
		not crate
		or #pool == 0
		or not profile
		or not ShopRules.crateOpen(index :: number, profile.bossesBeaten)
	then
		return
	end
	local n = count :: number
	if not Wallet.pay(player, { coins = crate.price * n }, nil, "Crate", crate.name) then
		return
	end
	local mythics = Pity.mythics(pool)
	local results = {}
	for _ = 1, n do
		-- the 100th crate since the last Mythic is one (`Util/Pity`)
		local since = Pity.since(if profile then profile.pity.crates else nil, tostring(index))
		local entry: ShopRules.Entry?
		if Pity.forced(since) and #mythics > 0 then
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
			if profile then
				profile.pity.crates[tostring(index)] = Pity.after(since, entry.rarity == "Mythic")
			end
			-- a duplicate is a saved C copy to merge (owner, 2026-10-28), so no refund
			local new = Wallet.grantWeapon(player, entry.weapon)
			Shoutouts.rolled(player, "Weapon", entry.weapon)
			log.info(
				"%s opened the %s %s chest: %s%s",
				player.Name,
				crate.name,
				chest.name,
				entry.weapon,
				if new then "" else " (again)"
			)
			table.insert(results, { weapon = entry.weapon, new = new })
		end
	end
	local gained: { string } = {}
	for _, result in results do
		table.insert(gained, result.weapon)
	end
	takeUp(player, gained)
	Rewards.note(player, "crates", #results)
	if #results > 0 then
		Analytics.cratePulled(player, crate.name, chest.class, #results)
	end
	crateOpened:FireClient(player, index, results, chest.class)
end

local function buy(player: Player, weapon: unknown)
	if type(weapon) ~= "string" or not allowed(player) then
		return
	end
	local entry = ShopRules.find(weapon)
	local price = entry and ShopRules.price(entry)
	local profile = PlayerData.get(player)
	if
		not entry
		or not price
		or Wallet.owns(player, weapon)
		or not profile
		or not ShopRules.buyable(entry, profile.bossesBeaten, nil, LiveState.now())
	then
		return
	end
	if Wallet.pay(player, price, entry.rarity, "Weapon", entry.weapon) then
		Wallet.grantWeapon(player, weapon)
		takeUp(player, { weapon })
	end
end

--[[ The class the player plays: their saved weapon's, else the one in
     hand. Gear equips only within it (owner, 2026-10-27: "after the player
     chooses their class, it should load them into the game with their
     class only"); `switchClass` changes it. ]]
local function classOf(player: Player): string?
	--[[ The class being played first. The save could say another (a choice made
	     during a run is saved and not yet held), and asking it refused a switch
	     to that class as "already that class" while the player stood there as
	     the old one. ]]
	local session = RunSession.get(player)
	if session then
		return session.loadout.class
	end
	local profile = PlayerData.get(player)
	local entry = profile and profile.equipped and ShopRules.find(profile.equipped)
	return entry and entry.class
end

function takeUp(player: Player, gained: { string })
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	local best = ShopRules.upgrade(gained, classOf(player), profile.equipped, function(weapon)
		return Wallet.weaponTier(player, weapon)
	end)
	if not best then
		return
	end
	Wallet.equip(player, best)
	if RoomController.inLobby() then
		hold(player, best)
	else
		--[[ Won during a run (an Endless milestone's crate, Victory's chest,
		     a class level's): in hand from the next card or the next run,
		     whichever comes first, since both apply the loadout
		     (`RunSession.applyLoadout`, `resetRun`). Not applied here: that
		     would give a fallen player health. ]]
		local session = RunSession.get(player)
		if session then
			session.loadout.weapon = best
		end
	end
	log.info("%s takes up the %s", player.Name, best)
end

local function equip(player: Player, weapon: unknown)
	if type(weapon) ~= "string" or not allowed(player) then
		return
	end
	local entry = ShopRules.find(weapon)
	if not entry or not Wallet.owns(player, weapon) or entry.class ~= classOf(player) then
		return
	end
	Wallet.equip(player, weapon)
	if RoomController.inLobby() then
		hold(player, weapon)
	end
end

--[[ The class select screen's CHOOSE: the class's own weapon in hand (the
     class with it), and the look saved. Only a class that is open
     (`Util/ClassList`): never one still locked on its card. ]]
local function chooseClass(player: Player, class: unknown, look: unknown)
	if
		type(class) ~= "string"
		or not ClassList.isOpen(class)
		or type(look) ~= "string"
		or not allowed(player)
	then
		return
	end
	local starter = Classes[class] and Classes[class].weapon
	if not starter or not Wallet.owns(player, starter) then
		return
	end
	--[[ The look is saved only: the class bodies were taken out (owner,
	     2026-11-07, "get rid of the class models entirely"), so every
	     player wears their own Roblox avatar. ]]
	Wallet.setLook(player, look)
	Wallet.equip(player, starter)
	if RoomController.inLobby() then
		hold(player, starter)
		-- into the lobby fresh, at its spawn, behind the loading screen
		if player.Character then
			Lobby.place(player.Character)
		end
	end
	Analytics.step(player, "ClassSelect")
	log.info("%s chose the %s (%s)", player.Name, class, look)
end

--[[ The gear screen's class switch (owner, 2026-10-27: "the player should
     be able to switch classes in the gear screen", then "the equipped items
     that the player has should reset when switching to a new class"): the
     class's own weapon in hand, the class with it, and both pet slots
     emptied. In the lobby only. ]]
local function switchClass(player: Player, class: unknown)
	if type(class) ~= "string" or not ClassList.isOpen(class) or not allowed(player) then
		return
	end
	local starter = Classes[class] and Classes[class].weapon
	if not starter or not Wallet.owns(player, starter) or not RoomController.inLobby() then
		return
	end
	if classOf(player) == class then
		return
	end
	Wallet.equip(player, starter)
	for slot = 1, SaveSchema.PET_SLOTS do
		Wallet.equipPet(player, slot, nil)
	end
	Hatchery.apply(player)
	hold(player, starter)
	log.info("%s switched to the %s", player.Name, class)
end

--[[ The item card's MERGE (owner, 2026-10-28: "the player has to get 3 of 1
     tier and then they can merge into the next tier"). `Data/Wallet.merge`
     checks the three; a merged weapon in hand gets its damage now. ]]
local function merge(player: Player, kind: unknown, key: unknown, tier: unknown)
	if
		type(kind) ~= "string"
		or type(key) ~= "string"
		or type(tier) ~= "string"
		or not allowed(player)
	then
		return
	end
	if Wallet.merge(player, kind, key, tier) then
		-- for the merge goal (`Config/Goals`)
		Rewards.note(player, "merges", 1)
		local session = RunSession.get(player)
		if session and RoomController.inLobby() then
			RunSession.applyLoadout(session)
		end
	end
end

function ShopServer.start()
	-- a free crate's weapon goes in hand as a bought one's does
	EndlessPrizes.takeUp = takeUp
	Inbound.on(Remotes.ChooseClass, chooseClass)
	Inbound.on(Remotes.SwitchClass, switchClass)
	Inbound.on(Remotes.ShopOpenCrate, openCrate)
	Inbound.on(Remotes.ShopBuy, buy)
	Inbound.on(Remotes.ShopEquip, equip)
	Inbound.on(Remotes.MergeItem, merge)
	-- Studio only: fill the wallet to test the shop
	Inbound.debug(Remotes.DebugWallet, function(player, coins, gems, items)
		if not RunService:IsStudio() then
			return
		end
		if type(coins) == "number" then
			Wallet.addCoins(player, math.min(coins, 1e6))
		end
		if type(gems) == "number" then
			Wallet.addGems(player, math.min(gems, 1e5))
		end
		if type(items) == "number" then
			for id in Economy.items do
				Wallet.addItem(player, id, math.min(items, 100))
			end
		end
	end)
	-- the saved weapon is in hand from the start
	PlayerData.onLoaded(function(player)
		local profile = PlayerData.get(player)
		if profile and profile.equipped then
			hold(player, profile.equipped)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastAsk[player] = nil
	end)
end

return ShopServer
