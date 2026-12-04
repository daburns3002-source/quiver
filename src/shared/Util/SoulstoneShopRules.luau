--!strict
--[[
	The Soulstone shop's rules (`Config/SoulstoneShop`; owner, 2026-11-11,
	asked what Soulstones should buy: eggs and crates). Soulstones are the
	Endless currency (`SaveSchema.soulstones`), paid only by Endless, and
	until now nothing sold for them (the 2026-11-11 loop and UI review).

	What is for sale to a player, and at what price. The server checks a
	purchase against exactly this (`Server/Data/SoulstoneShop`) and the
	screen draws exactly this (`UI/SoulstoneShop`).
]]

local Config = require(script.Parent.Parent.Config.SoulstoneShop)
local EggRules = require(script.Parent.EggRules)
local Eggs = require(script.Parent.Parent.Config.Eggs)
local Shop = require(script.Parent.Parent.Config.Shop)
local ShopRules = require(script.Parent.ShopRules)

local SoulstoneShopRules = {}

export type Kind = "Egg" | "Crate" | "Set"

export type Offer = {
	kind: Kind,
	--[[ An egg's key, a crate's place in `Config/Shop.crates` as text, or a
	     themed set's key. ]]
	key: string,
	name: string,
	--[[ The price of one, in Soulstones. ]]
	price: number,
	--[[ A set's weapon for the class played: what its press buys. ]]
	weapon: string?,
}

--[[ The shop's tabs, in order: eggs, crates and the themed sets' weapons
     (owner, 2026-12-02: "the soulstones shop should also have a weapon skin
     line"). ]]
SoulstoneShopRules.TABS = table.freeze({
	table.freeze({ kind = "Egg" :: Kind, words = "EGGS" }),
	table.freeze({ kind = "Crate" :: Kind, words = "CRATES" }),
	table.freeze({ kind = "Set" :: Kind, words = "SKINS" }),
})

--[[ How many of a kind one press may buy: a set's weapon is sold once, as
     the Blacksmith sells it; eggs and crates by `Config.counts`. ]]
function SoulstoneShopRules.countsFor(kind: unknown): { number }
	return if kind == "Set" then { 1 } else Config.counts
end

--[[ An area's place in the campaign (`Config/Shop.crates`' order), 1 for
     the first; 1 for an area that is not listed. ]]
local function areaIndex(area: string): number
	for index, crate in Shop.crates do
		if crate.area == area then
			return index
		end
	end
	return 1
end

--[[ One of area `index`'s eggs or crates: the base price, doubling an
     area. ]]
function SoulstoneShopRules.price(index: number): number
	return Config.base * 2 ^ (math.max(1, index) - 1)
end

--[[ Whether `count` is a number of `kind` one press may buy (an egg's or
     crate's when no kind is named). ]]
function SoulstoneShopRules.countAllowed(count: unknown, kind: unknown?): boolean
	return type(count) == "number" and table.find(SoulstoneShopRules.countsFor(kind), count) ~= nil
end

--[[ Everything for sale to a player who has beaten these bosses and plays
     `class`: each egg open to them that has pets, then each crate open to
     them that has weapons for the class, in campaign order; then each
     stocked themed set's weapon for the class, in the SETS shelf's order.
     Sets wait on no boss and on no week here (the Blacksmith sells a set
     only in its week, `Util/SetRotation`); without a class there is no
     set weapon to name, so none. A set weapon the store does not price
     (`ShopRules.price`: an earned one, the Wishcutter, Nebula and
     Petalfall Blades) is not sold here either: without that a Warden
     bought them for Soulstones, past the season pass and Endless room
     100 (found 2026-12-04, the skin-unlock list). ]]
function SoulstoneShopRules.offers(bossesBeaten: { [string]: boolean }, class: string?): { Offer }
	local out: { Offer } = {}
	for _, egg in Eggs.list do
		if EggRules.open(egg, bossesBeaten) and #EggRules.pool(egg.key) > 0 then
			table.insert(out, {
				kind = "Egg",
				key = egg.key,
				name = egg.name,
				price = SoulstoneShopRules.price(areaIndex(egg.area)),
			})
		end
	end
	for index, crate in Shop.crates do
		--[[ Open to them as the coin crate is (`ShopRules.crateOpen`): without
		     it Soulstones bought a later area's crate, Mythic and all, before
		     its launch lock was beaten (found 2026-11-28, the hacker pass). ]]
		if ShopRules.crateOpen(index, bossesBeaten) and #ShopRules.cratePool(index, class) > 0 then
			table.insert(out, {
				kind = "Crate",
				key = tostring(index),
				name = `{crate.name} CRATE`,
				price = SoulstoneShopRules.price(index),
			})
		end
	end
	if class then
		for _, set in Shop.sets do
			local pool = {}
			for _, entry in ShopRules.setPool(set.key, class) do
				if ShopRules.price(entry) ~= nil then
					table.insert(pool, entry)
				end
			end
			if set.stocked and #pool > 0 then
				table.insert(out, {
					kind = "Set",
					key = set.key,
					name = set.name,
					price = Config.setPrice,
					weapon = pool[1].weapon,
				})
			end
		end
	end
	return out
end

--[[ The offer a purchase names, or nil if it is not for sale to them. ]]
function SoulstoneShopRules.find(
	bossesBeaten: { [string]: boolean },
	class: string?,
	kind: unknown,
	key: unknown
): Offer?
	for _, offer in SoulstoneShopRules.offers(bossesBeaten, class) do
		if offer.kind == kind and offer.key == key then
			return offer
		end
	end
	return nil
end

return SoulstoneShopRules
