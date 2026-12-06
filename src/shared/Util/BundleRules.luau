--!strict
--[[
	What a Robux bundle gives a player, by how far they have come
	(`Config/RobuxStore`; owner, 2026-12-06: "they need to scale with the
	farthest arena reached"). Pure, so `tests/BundleRules.spec` pins it; the
	server grants with it (`Server/Data/Purchases`) and the STORE draws with
	it (`UI/RobuxStore`), so what a banner shows is what is given.

	- **Gems are fixed.** A gem is worth the same in every area.
	- **Eggs and crates** are of the best egg the buyer has reached and the
	  best crate for the class they play, the same two a free prize gives
	  (`Util/PrizeRules`): by the launch's gates whichever way the launch
	  switch is, so a playtest sells what the launch will.
	- **Coins** are counted in that best egg's price (`eggCoins`), on top of
	  any fixed `coins`: coins for three eggs are 1,500 in the Mossy Glade
	  and 60,000 in Frostpeak Pass.
	- **A class bundle's Mythic** is the one in the furthest area's crate
	  the buyer has reached that has that class's weapons, whatever class
	  they play now. Every class holds its own starter weapon from the
	  first join (`SaveSchema`), so any class's Mythic can be played.
]]

local EggRules = require(script.Parent.EggRules)
local Eggs = require(script.Parent.Parent.Config.Eggs)
local PrizeRules = require(script.Parent.PrizeRules)
local RobuxStore = require(script.Parent.Parent.Config.RobuxStore)
local ShopRules = require(script.Parent.ShopRules)

local BundleRules = {}

type Beaten = { [string]: boolean }

export type Contents = {
	gems: number,
	coins: number,
	--[[ The egg hatched `eggs` times, nil when it gives none (or none is
	     open, which no profile has: the first egg waits on nothing). ]]
	eggKey: string?,
	eggs: number,
	--[[ The crate (`Config/Shop.crates` index) opened `crates` times. ]]
	crate: number?,
	crates: number,
	--[[ The Mythic a class bundle gives. ]]
	weapon: string?,
}

--[[ What one of the buyer's best egg costs: the price coins are counted
     in. The first egg's if they have none open. ]]
function BundleRules.eggPrice(bossesBeaten: Beaten?): number
	local key = PrizeRules.eggKey(bossesBeaten)
	local egg = if key then EggRules.find(key) else nil
	local first = Eggs.list[1]
	return if egg then egg.price elseif first then first.price else 0
end

--[[ `class`'s Mythic for a player who has beaten these bosses: the one in
     the furthest area's crate they have reached, or in the nearest one
     before it that has one. Nil for a class with no Mythic in any crate. ]]
function BundleRules.mythic(class: string, bossesBeaten: Beaten?): string?
	local best = PrizeRules.crateIndex(class, bossesBeaten)
	if not best then
		return nil
	end
	for index = best, 1, -1 do
		if ShopRules.crateOpen(index, bossesBeaten, true) then
			for _, entry in ShopRules.cratePool(index, class) do
				if entry.rarity == "Mythic" then
					return entry.weapon
				end
			end
		end
	end
	return nil
end

--[[ What `product` gives a player of `class` (nil: no class known, so no
     crate is named) who has beaten these bosses. ]]
function BundleRules.contents(
	product: RobuxStore.Product,
	class: string?,
	bossesBeaten: Beaten?
): Contents
	local eggs = product.bestEggs or 0
	local crates = product.bestCrates or 0
	local coins = product.coins or 0
	if product.eggCoins then
		coins += product.eggCoins * BundleRules.eggPrice(bossesBeaten)
	end
	return {
		gems = product.gems or 0,
		coins = coins,
		eggKey = if eggs > 0 then PrizeRules.eggKey(bossesBeaten) else nil,
		eggs = eggs,
		crate = if crates > 0 then PrizeRules.crateIndex(class, bossesBeaten) else nil,
		crates = crates,
		weapon = if product.mythic then BundleRules.mythic(product.mythic, bossesBeaten) else nil,
	}
end

--[[ Whether `product` scales: something in it follows the buyer. ]]
function BundleRules.scales(product: RobuxStore.Product): boolean
	return product.bestEggs ~= nil
		or product.bestCrates ~= nil
		or product.eggCoins ~= nil
		or product.mythic ~= nil
end

return BundleRules
