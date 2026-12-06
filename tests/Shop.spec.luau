--!strict
--[[
	The weapon shop's rules (`Config/Shop`, `Util/ShopRules`): the owner's
	crate prices, what a crate can give (Uncommon, Rare, Epic, a small Mythic
	chance; never a Legendary or a class weapon), what the store charges
	(gems; a Legendary coins and its boss's items; never a Mythic), and that
	a roll covers every rarity in proportion.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Lobby = require(ReplicatedStorage.Shared.Config.Lobby)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	t.test("the crates cost 500, 1,000, 2,000, 4,000, 10,000, 20,000", function()
		local prices = { 500, 1000, 2000, 4000, 10000, 20000 }
		t.equal(#Shop.crates, #prices)
		for i, price in prices do
			t.equal(Shop.crates[i].price, price)
		end
	end)

	t.test("the Mossy Glade crate holds Uncommon to Epic and Mythic, nothing else", function()
		local pool = ShopRules.cratePool(1)
		t.isTrue(#pool > 0)
		local seen: { [string]: boolean } = {}
		for _, entry in pool do
			t.isTrue(entry.rarity ~= "Legendary" and entry.rarity ~= "Common", entry.weapon)
			seen[entry.rarity] = true
		end
		for _, rarity in { "Uncommon", "Rare", "Epic", "Mythic" } do
			t.isTrue(seen[rarity], `no {rarity} in the crate`)
		end
	end)

	t.test("Mythic is the rarest roll", function()
		for rarity, weight in Shop.crateOdds do
			if rarity ~= "Mythic" then
				t.isTrue(Shop.crateOdds.Mythic < weight, rarity)
			end
		end
	end)

	t.test("rolls follow the odds across the whole range", function()
		local pool = ShopRules.cratePool(1)
		local counts: { [string]: number } = {}
		local steps = 1000
		for i = 0, steps - 1 do
			local entry = ShopRules.roll(pool, (i + 0.5) / steps, 0.5)
			t.notNil(entry)
			if entry then
				counts[entry.rarity] = (counts[entry.rarity] or 0) + 1
			end
		end
		local total = 0
		for _, weight in Shop.crateOdds do
			total += weight
		end
		for rarity, weight in Shop.crateOdds do
			t.near((counts[rarity] or 0) / steps, weight / total, 0.01, rarity)
		end
	end)

	--[[ Three chests to an area, one a class (owner, 2026-11-01: "It
	     should be 3 separate chests"). ]]
	t.test("each chest holds one class, and the three are the whole crate", function()
		local whole = ShopRules.cratePool(1)
		local counted = 0
		for _, chest in Shop.chests do
			local pool = ShopRules.cratePool(1, chest.class)
			t.isTrue(#pool > 0, `{chest.name}: an empty chest`)
			for _, entry in pool do
				t.equal(entry.class, chest.class, entry.weapon)
			end
			counted += #pool
		end
		t.equal(counted, #whole, "the three chests are the crate, no more and no less")
	end)

	--[[ The reason `crateOdds.Mythic` is 1 and not 3: a chest holds one
	     class, so one Mythic, and choosing a class must not treble the
	     chance of pulling one (owner, 2026-10-28: "make the odds of
	     pulling a mythic 1%"). ]]
	t.test("a Mythic is about 1% of an open, from any chest of any area", function()
		for index, crate in Shop.crates do
			if not crate.stocked then
				continue
			end
			for _, chest in Shop.chests do
				local pool = ShopRules.cratePool(index, chest.class)
				local mythic = nil
				local sum = 0
				for _, entry in pool do
					sum += ShopRules.chance(index, entry, chest.class)
					if entry.rarity == "Mythic" then
						mythic = entry
					end
				end
				local name = `{crate.name} {chest.name}`
				t.near(sum, 1, 1e-9, `{name}: the chances do not add up`)
				t.notNil(mythic, `{name}: no Mythic in the chest`)
				if mythic then
					--[[ The Drowned Village has no Uncommon bow: its share goes
					     to the Rare and the Epic, never to the Mythic. ]]
					t.near(ShopRules.chance(index, mythic, chest.class), 0.01, 0.003, name)
				end
			end
		end
	end)

	t.test("a stronger weapon for the class goes in hand by itself, never a weaker", function()
		-- a class's starter and something rarer it can hold, from the catalog
		local starter: string?, better: string?, other: string? = nil, nil, nil
		for _, entry in ShopRules.catalog() do
			if entry.class == "Ranger" and entry.rarity == "Common" then
				starter = starter or entry.weapon
			elseif entry.class == "Ranger" and not better then
				better = entry.weapon
			elseif entry.class ~= "Ranger" and entry.rarity ~= "Common" then
				other = other or entry.weapon
			end
		end
		t.notNil(starter)
		t.notNil(better)
		t.notNil(other)
		local function atC(_weapon: string): string?
			return "C"
		end
		local s, b, o = starter :: string, better :: string, other :: string
		t.isTrue(ShopRules.strength(b, "C") > ShopRules.strength(s, "C"))
		t.equal(ShopRules.upgrade({ b }, "Ranger", s, atC), b)
		-- not a weaker one, not the same one, not another class's
		t.isNil(ShopRules.upgrade({ s }, "Ranger", b, atC))
		t.isNil(ShopRules.upgrade({ b }, "Ranger", b, atC))
		t.isNil(ShopRules.upgrade({ o }, "Ranger", s, atC))
		-- a merge tier counts: the same weapon merged up is stronger
		t.isTrue(ShopRules.strength(s, "B") > ShopRules.strength(s, "C"))
		t.isNil(ShopRules.upgrade({}, "Ranger", s, atC))
	end)

	t.test("only a class's own chest can be opened", function()
		t.equal(#Shop.chests, 4, "a chest a class: bow, staff, sword, dagger")
		for _, chest in Shop.chests do
			t.notNil(ShopRules.chest(chest.class), chest.class)
		end
		t.isNil(ShopRules.chest("Duelist"), "a class there is not is no chest")
		t.isNil(ShopRules.chest(nil))
		t.isNil(ShopRules.chest(7))
	end)

	t.test("areas with no weapons for sale have an empty crate (a silhouette)", function()
		for index, crate in Shop.crates do
			local pool = ShopRules.cratePool(index)
			if crate.stocked then
				t.isTrue(#pool > 0, `{crate.name} is stocked and sells nothing`)
			else
				t.isNil(ShopRules.roll(pool, 0.5, 0.5))
			end
		end
	end)

	--[[ The later areas' crates (owner, 2026-11-13): open while the game is
	     in playtest, and at launch shut until the boss their area's portal
	     waits on is beaten, so gear stronger than the glade's is not sold
	     to a glade-only player. ]]
	t.test("a later crate waits at launch on what its portal waits on", function()
		local stocked = 0
		for index, crate in Shop.crates do
			if not crate.stocked or index == 1 then
				continue
			end
			stocked += 1
			t.isTrue(ShopRules.crateOpen(index, {}, false), `{crate.name} shut in playtest`)
			t.notNil(crate.atLaunch, `{crate.name} is open to a new player at launch`)
			t.isFalse(ShopRules.crateOpen(index, {}, true), `{crate.name} open at launch`)
			t.isTrue(
				ShopRules.crateOpen(index, { [crate.atLaunch :: string] = true }, true),
				`{crate.name} stays shut after its boss`
			)
			t.isTrue(
				string.find(ShopRules.crateWords(index, {}, true) or "", "BEAT", 1, true) ~= nil,
				`{crate.name} does not say what opens it`
			)
			local portal: any = nil
			for _, each in Lobby.portals do
				if string.upper(each.name or "") == crate.name then
					portal = each
				end
			end
			t.notNil(portal, `{crate.name} has no portal`)
			if portal then
				--[[ A portal waits on a boss, or on a level ("1-10"): the
				     last level of an area, whose crate is that area's. ]]
				local gate = portal.atLaunch or {}
				local level = gate.requires and tonumber(string.match(gate.requires, "^(%d+)%-"))
				local waits = gate.boss
					or (level and Shop.crates[level] and Shop.crates[level].area)
				t.equal(crate.atLaunch, waits, crate.name)
			end
		end
		t.isTrue(
			stocked >= 3,
			"Thornwood's, the Drowned Village's and Bogheart's crates are stocked"
		)
		t.isTrue(ShopRules.crateOpen(1, nil, true), "the first crate is always open")
		t.isNil(ShopRules.crateWords(1, nil, true))
	end)

	t.test("the store: Legendaries alone, for coins and boss items", function()
		for _, entry in ShopRules.catalog() do
			local price = ShopRules.price(entry)
			if entry.set then
				-- a themed set's weapon is priced by its set, coins and gems
				-- (`WeaponSets.spec`)
				continue
			elseif entry.rarity == "Legendary" and not entry.earned then
				t.notNil(price, entry.weapon)
				local item = Economy.areas[Shop.crates[entry.area].area].bossItem
				t.isTrue(price ~= nil and (price.coins or 0) > 0, entry.weapon)
				t.equal(price and price.items and price.items[item], Shop.legendaryItems)
			else
				--[[ Everything else comes out of a crate: an Uncommon, a Rare
					     or an Epic since 2026-12-05 (owner: "you should not be
					     able to buy the uncommons rares and epics"), a Mythic, a
					     class weapon; a golden weapon is earned
					     (`Config/ClassLevels`). ]]
				t.isNil(price, entry.weapon)
			end
		end
	end)

	t.test("every weapon a player can own has its 2D icon, and every boss item too", function()
		for _, entry in ShopRules.catalog() do
			t.notNil(ShopAssets.weapons[entry.weapon], entry.weapon)
		end
		--[[ A boss item is drawn only once its area's crate is stocked (its
		     Legendaries cost it); until then no screen shows one, and
		     `ConfigConsistency.spec` holds a stocked area to having it. ]]
		for _, crate in Shop.crates do
			local area = Economy.areas[crate.area]
			if crate.stocked and area then
				t.notNil(ShopAssets.items[area.bossItem], area.bossItem)
			end
		end
	end)
end
