--!strict
--[[
	The Robux deals and class bundles (`Config/RobuxStore`,
	`Util/BundleRules`; owner, 2026-12-06: "come up with cheap robux
	bundles", "they need to scale with the farthest arena reached", "a
	mythic weapon bundle for each class ... a starter bundle for 99 robux",
	"a 1 time purchase"). The prices and amounts are starting numbers:
	these hold what must stay true when they are tuned.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BundleRules = require(ReplicatedStorage.Shared.Util.BundleRules)
local ClassList = require(ReplicatedStorage.Shared.Util.ClassList)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local EggRules = require(ReplicatedStorage.Shared.Util.EggRules)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local PrizeRules = require(ReplicatedStorage.Shared.Util.PrizeRules)
local RobuxStore = require(ReplicatedStorage.Shared.Config.RobuxStore)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local TestRunner = require(script.Parent.TestRunner)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)

--[[ A player who has beaten every area's boss. ]]
local function everything(): { [string]: boolean }
	local beaten: { [string]: boolean } = {}
	for area in Economy.areas do
		beaten[area] = true
	end
	return beaten
end

local function product(key: string): RobuxStore.Product
	local found = StoreRules.product(key)
	assert(found, `{key} is in Config/RobuxStore`)
	return found
end

local function byArt(art: string): { RobuxStore.Product }
	local out = {}
	for _, item in RobuxStore.products do
		if item.art == art then
			table.insert(out, item)
		end
	end
	return out
end

return function(t: TestRunner.Helper)
	t.test("a new player's bundle is the Mossy Glade's: its egg, its crate, its prices", function()
		local first = Eggs.list[1]
		t.equal(BundleRules.eggPrice(nil), first.price)
		t.equal(BundleRules.eggPrice({}), first.price)
		local sack = BundleRules.contents(product("CoinSack"), "Ranger", {})
		t.equal(sack.coins, 3 * first.price)
		t.equal(sack.gems, 0)
		local eggs = BundleRules.contents(product("EggPack"), "Ranger", {})
		t.equal(eggs.eggKey, first.key)
		t.equal(eggs.eggs, 4)
		for _, class in ClassList.open() do
			local crates = BundleRules.contents(product("CratePack"), class, {})
			t.equal(crates.crate, 1, `{class}'s first crate`)
			t.equal(crates.crates, 4)
		end
		local hunter = BundleRules.contents(product("HunterBundle"), "Ranger", {})
		t.equal(hunter.gems, 60)
		t.equal(hunter.eggs, 2)
		t.equal(hunter.crates, 2)
		t.equal(hunter.coins, first.price)
	end)

	t.test("everything but the gems follows the furthest area reached", function()
		local all = everything()
		local bestKey = PrizeRules.eggKey(all)
		t.notNil(bestKey)
		local best = EggRules.find(bestKey :: string)
		assert(best, "the best egg is an egg")
		t.isTrue(best.price > Eggs.list[1].price, "the furthest egg costs more than the first")
		t.equal(BundleRules.eggPrice(all), best.price)
		for _, deal in byArt("deal") do
			local early = BundleRules.contents(deal, "Ranger", {})
			local late = BundleRules.contents(deal, "Ranger", all)
			t.equal(late.gems, early.gems, `{deal.key}'s gems are the same in every area`)
			t.equal(late.eggs, early.eggs)
			t.equal(late.crates, early.crates)
			if deal.eggCoins then
				-- as many eggs' worth wherever the buyer is
				t.equal(late.coins / best.price, early.coins / Eggs.list[1].price)
			end
			if deal.bestEggs then
				t.equal(late.eggKey, bestKey, `{deal.key} hatches the furthest egg`)
			end
			if deal.bestCrates then
				t.equal(late.crate, PrizeRules.crateIndex("Ranger", all))
				t.isTrue((late.crate or 0) > 1, `{deal.key} opens a later crate`)
			end
		end
	end)

	t.test("coins never shrink as more bosses are beaten", function()
		local beaten: { [string]: boolean } = {}
		local last = BundleRules.eggPrice(beaten)
		for _, egg in Eggs.list do
			if egg.unlock then
				beaten[egg.unlock] = true
			end
			if egg.atLaunch then
				beaten[egg.atLaunch] = true
			end
			local now = BundleRules.eggPrice(beaten)
			t.isTrue(now >= last, `beating up to {egg.key} leaves coins at {now}, from {last}`)
			last = now
		end
	end)

	t.test("every deal is cheaper than the cheapest gem pack, and no better for gems", function()
		local cheapest: RobuxStore.Product? = nil
		for _, pack in byArt("gem") do
			if not cheapest or pack.robux < cheapest.robux then
				cheapest = pack
			end
		end
		assert(cheapest, "there are gem packs")
		local rate = (cheapest.gems or 0) / cheapest.robux
		local deals = byArt("deal")
		t.isTrue(#deals >= 5, "the five deals")
		local daily = 0
		for _, deal in deals do
			t.isTrue(deal.robux < cheapest.robux, `{deal.key} costs under {cheapest.robux}`)
			t.isTrue(BundleRules.scales(deal), `{deal.key} follows the buyer`)
			t.isNil(deal.coins, `{deal.key}'s coins are counted in eggs, not fixed`)
			if deal.daily then
				daily += 1
			else
				-- sold without limit, so never a cheaper way to gems than a gem pack
				t.isTrue(
					(deal.gems or 0) / deal.robux < rate,
					`{deal.key} gives gems cheaper than {cheapest.key}`
				)
			end
			-- eggs and crates are random: paid random items, with their odds shown
			t.equal(
				deal.paidRandom == true,
				deal.bestEggs ~= nil or deal.bestCrates ~= nil,
				`{deal.key}'s paidRandom`
			)
		end
		t.equal(daily, 1, "one Daily Deal")
		-- eggs straight are a better buy than the coins for them, which can buy anything
		local sack, pack = product("CoinSack"), product("EggPack")
		t.isTrue(
			(pack.bestEggs or 0) / pack.robux > (sack.eggCoins or 0) / sack.robux,
			"the Egg Pack beats the Coin Sack for eggs"
		)
	end)

	t.test("each open class has a 99 Robux bundle with its own Mythic, bought once", function()
		local bundles = byArt("class")
		local seen: { [string]: boolean } = {}
		for _, bundle in bundles do
			local class = bundle.mythic
			assert(class, `{bundle.key} names a class`)
			t.isTrue(ClassList.isOpen(class), `{bundle.key}'s {class} can be chosen`)
			t.isFalse(seen[class] == true, `{class} has one bundle`)
			seen[class] = true
			t.equal(bundle.robux, 99)
			t.isTrue(bundle.once == true, `{bundle.key} is bought once`)
			-- the Mythic is fixed, not rolled: no odds to show, nobody shut out
			t.isFalse(bundle.paidRandom == true, `{bundle.key} is not a paid random item`)
			t.isNil(bundle.bestEggs)
			t.isNil(bundle.bestCrates)
			for label, beaten in
				{ new = {}, done = everything() } :: { [string]: { [string]: boolean } }
			do
				local weapon = BundleRules.contents(bundle, nil, beaten).weapon
				assert(weapon, `{bundle.key} gives a {label} player a Mythic`)
				local entry = ShopRules.find(weapon)
				assert(entry, `{weapon} can be owned`)
				t.equal(entry.class, class, `{weapon} is the {class}'s`)
				t.equal(entry.rarity, "Mythic")
				t.isTrue(ShopRules.merges(weapon), `{weapon} merges, so a second copy counts`)
				-- from the furthest crate that player has reached
				t.equal(
					WeaponStats.weapons[weapon].area,
					PrizeRules.crateIndex(class, beaten),
					`{bundle.key} for a {label} player`
				)
			end
		end
		for _, class in ClassList.open() do
			t.isTrue(seen[class] == true, `{class} has a bundle`)
		end
	end)

	t.test("a class bundle leaves the shelf once bought; the Daily Deal waits a day", function()
		local purchases = StoreRules.empty()
		local ranger, deal, sack =
			product("RangerBundle"), product("DailyDeal"), product("CoinSack")
		local function onShelf(key: string): boolean
			for _, item in StoreRules.shelf(purchases, false) do
				if item.key == key then
					return true
				end
			end
			return false
		end
		t.isTrue(onShelf("RangerBundle"))
		t.isFalse(StoreRules.bought(purchases, ranger))
		t.isFalse(StoreRules.dealt(purchases, deal, 20000))

		StoreRules.mark(purchases, ranger, 20000)
		t.isTrue(StoreRules.bought(purchases, ranger))
		t.isFalse(onShelf("RangerBundle"), "bought: gone")
		t.isTrue(onShelf("WardenBundle"), "the other classes' stay")
		t.isFalse(purchases.starterBought, "the starter pack is its own")
		t.isTrue(onShelf("StarterPack"))
		t.isFalse(StoreRules.canPrompt("RangerBundle", purchases, {}, false, 20000))

		StoreRules.mark(purchases, deal, 20000)
		t.isTrue(StoreRules.dealt(purchases, deal, 20000), "bought today")
		t.isTrue(onShelf("DailyDeal"), "it stays, and says TOMORROW")
		t.isFalse(StoreRules.canPrompt("DailyDeal", purchases, {}, false, 20000))
		t.isFalse(StoreRules.dealt(purchases, deal, 20001), "back the next day")
		t.isFalse(StoreRules.dealt(purchases, deal, nil), "a day not known yet shuts nothing")

		-- a product sold again and again is never marked
		StoreRules.mark(purchases, sack, 20000)
		t.isFalse(StoreRules.bought(purchases, sack))
		t.isFalse(StoreRules.dealt(purchases, sack, 20000))

		-- and all of it comes back out of a save, with nothing else kept
		local stored: any = {
			dealDay = 20000.9,
			once = { RangerBundle = true, WardenBundle = "yes", CoinSack = true, Nothing = true },
		}
		local read = StoreRules.read(stored)
		t.equal(read.dealDay, 20000)
		t.isTrue(read.once.RangerBundle == true)
		t.isNil(read.once.WardenBundle, "only true is bought")
		t.isNil(read.once.CoinSack, "not a once-a-player product")
		t.isNil(read.once.Nothing)
		t.equal(StoreRules.read({ dealDay = -3 }).dealDay, 0)
	end)
end
