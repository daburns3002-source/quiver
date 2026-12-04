--!strict
--[[
	How a weapon not held is had (`Util/UnlockRules`), for GEAR's locked
	card and its GET IT (2026-12-04): every locked weapon said OPEN CRATES
	AT THE BLACKSMITH, wrong for a Legendary and a themed set's weapon.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local TestRunner = require(script.Parent.TestRunner)
local UnlockRules = require(ReplicatedStorage.Shared.Util.UnlockRules)

local function said(routes: { UnlockRules.Route }, words: string): boolean
	for _, route in routes do
		if string.find(route.words, words, 1, true) then
			return true
		end
	end
	return false
end

return function(t: TestRunner.Helper)
	t.test("every weapon not held from the start has a way, in capitals", function()
		for _, entry in ShopRules.catalog() do
			local routes = UnlockRules.routes(entry, nil, false)
			if entry.rarity ~= "Common" or entry.earned or entry.set then
				t.isTrue(#routes > 0, `{entry.weapon} says nothing about how it is had`)
			end
			for _, route in routes do
				t.equal(route.words, string.upper(route.words), `{entry.weapon}: {route.words}`)
			end
		end
	end)

	t.test("no crate is named for a weapon that is in none", function()
		for _, entry in ShopRules.catalog() do
			local routes = UnlockRules.routes(entry, nil, true)
			if entry.rarity == "Legendary" or entry.set or entry.earned then
				t.isFalse(said(routes, "CRATES"), `{entry.weapon} sends the player to a crate`)
				for _, route in routes do
					t.isTrue(route.go ~= "Crate", `{entry.weapon}'s GET IT opens a crate`)
				end
			elseif entry.rarity ~= "Common" then
				t.equal(UnlockRules.go(routes), "Crate", `{entry.weapon} opens no crate`)
			end
		end
	end)

	t.test("a Legendary counts its boss items held, and GET IT opens the store", function()
		for _, entry in ShopRules.catalog() do
			local price = ShopRules.price(entry)
			if entry.rarity == "Legendary" and not entry.set and price and price.items then
				local item, needed = next(price.items)
				if item and needed then
					local none = UnlockRules.routes(entry, nil, false)
					t.isTrue(said(none, `0/{needed}`), `{entry.weapon} hides its item count`)
					local most = UnlockRules.routes(entry, { [item] = needed + 5 }, false)
					t.isTrue(said(most, `{needed}/{needed}`), "more than asked overflows the count")
					t.equal(UnlockRules.go(none), "Store")
				end
			end
		end
	end)

	t.test("a set's weapon goes to its shelf only in its week, else the Soulstone shop", function()
		for _, entry in ShopRules.catalog() do
			if entry.set and not entry.earned then
				t.equal(UnlockRules.go(UnlockRules.routes(entry, nil, true)), "Sets")
				t.equal(UnlockRules.go(UnlockRules.routes(entry, nil, false)), "Soulstones")
			end
			if entry.earned then
				t.isNil(
					UnlockRules.go(UnlockRules.routes(entry, nil, true)),
					`{entry.weapon} is earned`
				)
			end
		end
	end)
end
