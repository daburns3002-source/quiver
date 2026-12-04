--!strict
--[[
	How a weapon not yet held is had, every way, for its locked card in
	GEAR (`UI/GearScreen`) and the GET IT button under it (2026-12-04, the
	skin-unlock list; owner: "do all of that"). Every locked weapon used to
	say OPEN CRATES AT THE BLACKSMITH, which was wrong for a Legendary
	(never in a crate: coins and its boss's items) and for a themed set's
	weapon (in no crate at all). Pure, so `tests/UnlockRules.spec` pins it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClassLevels = require(ReplicatedStorage.Shared.Config.ClassLevels)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Pity = require(script.Parent.Pity)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopRules = require(script.Parent.ShopRules)
local SoulstoneShop = require(ReplicatedStorage.Shared.Config.SoulstoneShop)

local UnlockRules = {}

--[[ Where GET IT takes the player: the Blacksmith's CRATES (on the area's
     crate and the weapon's class's chest), its STORE (on the area), its
     SETS (on the weapon's set, in the set's week), or the Soulstone
     shop's SKINS. ]]
export type Go = "Crate" | "Store" | "Sets" | "Soulstones"

export type Route = {
	--[[ One short line on the card, in capitals. ]]
	words: string,
	go: Go?,
}

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function crateName(area: number): string
	local crate = Shop.crates[area]
	return if crate then crate.name else "AN AREA'S"
end

--[[ Every way to have `entry` (`ShopRules.catalog`), most direct first,
     for a player holding `items` (boss items by key, for a Legendary's
     progress) whose set weapons `onSale` says can be bought this week.
     Empty for a class's own weapon, held from the start. ]]
function UnlockRules.routes(
	entry: ShopRules.Entry,
	items: { [string]: number }?,
	onSale: boolean?
): { Route }
	local out: { Route } = {}
	if entry.earned then
		table.insert(out, {
			words = entry.howEarned
				or `REACH {string.upper(entry.class)} LEVEL {ClassLevels.weaponLevel}`,
		})
		return out
	end
	if entry.set then
		local price = ShopRules.price(entry)
		if price then
			table.insert(out, {
				words = if onSale
					then `ON THE SETS SHELF THIS WEEK`
					else `THE SETS SHELF, IN ITS WEEK`,
				go = if onSale then "Sets" else nil,
			})
		end
		table.insert(out, {
			words = `{commas(SoulstoneShop.setPrice)} SOULSTONES AS A {string.upper(entry.class)}`,
			go = "Soulstones",
		})
		table.insert(out, { words = "OR A WEEKLY TOURNAMENT PICK" })
		return out
	end
	if entry.rarity == "Common" then
		return out
	end
	local crate = crateName(entry.area)
	local price = ShopRules.price(entry)
	if entry.rarity == "Legendary" then
		if price then
			table.insert(out, {
				words = `BLACKSMITH STORE: {commas(price.coins or 0)} COINS`,
				go = "Store",
			})
			for item, needed in price.items or ({} :: { [string]: number }) do
				local info = Economy.items[item]
				local held = math.min(if items then items[item] or 0 else 0, needed)
				table.insert(out, {
					words = `{if info then info.name else item} {held}/{needed}`
						.. (if info then ` (FROM {string.upper(info.boss)})` else ""),
				})
			end
		end
		return out
	end
	table.insert(out, { words = `OPEN {crate} CRATES`, go = "Crate" })
	if entry.rarity == "Mythic" then
		table.insert(out, { words = `SURE BY YOUR {Pity.EVERY}TH {crate} CRATE` })
	elseif price and price.gems then
		table.insert(out, { words = `OR BUY IT: {commas(price.gems)} GEMS`, go = "Store" })
	end
	return out
end

--[[ Where GET IT goes for these routes: the first that goes anywhere, nil
     for none (an earned weapon, a set's off its week with no Soulstone
     line). ]]
function UnlockRules.go(routes: { Route }): Go?
	for _, route in routes do
		if route.go then
			return route.go
		end
	end
	return nil
end

return UnlockRules
