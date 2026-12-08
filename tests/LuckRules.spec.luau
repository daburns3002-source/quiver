--!strict
--[[
	A player's own lucky opens (`Util/LuckRules`, `Config/FreeChest`; owner,
	2026-12-07: "double luck for the next 10 eggs and chests"): the count
	kept clean, the luck an egg and a chest are rolled at, and what double
	luck does to a chest's odds (`Util/ShopRules.roll`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EggRules = require(ReplicatedStorage.Shared.Util.EggRules)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local FreeChest = require(ReplicatedStorage.Shared.Config.FreeChest)
local LuckRules = require(ReplicatedStorage.Shared.Util.LuckRules)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local TestRunner = require(script.Parent.TestRunner)

--[[ The summed chance of the rarities `wanted` in an egg's pool. ]]
local function eggShare(pool: { EggRules.Entry }, wanted: { [string]: boolean }): number
	local sum = 0
	for _, entry in pool do
		if wanted[entry.rarity] then
			sum += entry.chance
		end
	end
	return sum
end

return function(t: TestRunner.Helper)
	t.test("the count is a whole number from 0, whatever is stored", function()
		t.equal(LuckRules.read(nil), 0)
		t.equal(LuckRules.read("7"), 0)
		t.equal(LuckRules.read(-2), 0)
		t.equal(LuckRules.read(0 / 0), 0)
		t.equal(LuckRules.read(7.9), 7)
		t.equal(LuckRules.read(1e9), LuckRules.MOST)
		t.equal(LuckRules.add(3, 10), 13)
		t.equal(LuckRules.add(3, -5), 3, "nothing is taken by adding")
		t.equal(LuckRules.spend(3), 2)
		t.equal(LuckRules.spend(0), 0, "never below none")
	end)

	t.test("the chest gives ten opens at double luck", function()
		t.equal(FreeChest.luckOpens, 10)
		t.equal(FreeChest.luck, 2)
		t.equal(FreeChest.coins, 5000)
		t.equal(FreeChest.gems, 100)
	end)

	t.test("a lucky open adds to the luck running; none changes nothing", function()
		t.equal(LuckRules.egg(1, 0), 1)
		t.equal(LuckRules.egg(2, 0), 2)
		t.equal(LuckRules.egg(1, 4), 2, "double with nothing running")
		t.equal(LuckRules.egg(2, 1), 3, "on top of a boost, as boosts add")
		t.equal(LuckRules.egg(3, 1), 4, "worth having even under every boost")
		t.equal(LuckRules.crate(0), 1)
		t.equal(LuckRules.crate(9), 2)
		t.isNil(LuckRules.words(0))
		t.equal(LuckRules.words(7), "2x LUCK: 7 LEFT")
	end)

	t.test("an egg's Legendary and Mythic chances double on a lucky open", function()
		local wanted = { Legendary = true, Mythic = true }
		local seen = false
		for _, egg in Eggs.list do
			local plain = EggRules.pool(egg.key, LuckRules.egg(1, 0))
			local lucky = EggRules.pool(egg.key, LuckRules.egg(1, 1))
			local before = eggShare(plain, wanted)
			if before > 0 and before < 0.25 then
				seen = true
				t.near(eggShare(lucky, wanted), before * 2, 1e-9, `{egg.key} doubles`)
				local total = 0
				for _, entry in lucky do
					total += entry.chance
				end
				t.near(total, 1, 1e-9, `{egg.key} still adds up`)
			end
		end
		t.isTrue(seen, "an egg with a Legendary or Mythic was checked")
	end)

	t.test("a chest's Legendary and Mythic chances double on a lucky open", function()
		local seen = false
		for index in Shop.crates do
			for _, chest in Shop.chests do
				local pool = ShopRules.cratePool(index, chest.class)
				local plain, lucky, total = 0, 0, 0
				for _, entry in pool do
					local chance = ShopRules.chance(index, entry, chest.class, 2)
					total += chance
					if entry.rarity == "Legendary" or entry.rarity == "Mythic" then
						plain += ShopRules.chance(index, entry, chest.class)
						lucky += chance
					end
				end
				if #pool > 0 and plain > 0 and plain < 0.25 then
					seen = true
					t.near(lucky, plain * 2, 1e-9, `crate {index} {chest.class} doubles`)
					t.near(total, 1, 1e-9, `crate {index} {chest.class} still adds up`)
					-- and with no luck named the odds are the ones on the dashboard
					for _, entry in pool do
						t.near(
							ShopRules.chance(index, entry, chest.class, 1),
							ShopRules.chance(index, entry, chest.class),
							1e-12
						)
					end
				end
			end
		end
		t.isTrue(seen, "a chest with a Legendary or Mythic was checked")
	end)

	t.test("a lucky roll lands on a Mythic where a plain one misses", function()
		for index in Shop.crates do
			for _, chest in Shop.chests do
				local pool = ShopRules.cratePool(index, chest.class)
				local mythic = 0
				for _, entry in pool do
					if entry.rarity == "Mythic" then
						mythic += ShopRules.chance(index, entry, chest.class)
					end
				end
				if mythic > 0 and mythic < 0.25 then
					-- the rarest is last: a roll just inside the doubled share
					local r = 1 - mythic * 1.5
					local plain = ShopRules.roll(pool, r, 0)
					local lucky = ShopRules.roll(pool, r, 0, 2)
					t.isTrue(plain ~= nil and plain.rarity ~= "Mythic", `crate {index} plain`)
					t.isTrue(lucky ~= nil and lucky.rarity == "Mythic", `crate {index} lucky`)
				end
			end
		end
	end)
end
