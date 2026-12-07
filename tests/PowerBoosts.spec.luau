--!strict
--[[
	What a player carries into a run on top of their weapon
	(`Util/PowerBoosts`; owner, 2026-12-04): every class level makes the
	class stronger, and pets in the slots add max health.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClassLevels = require(ReplicatedStorage.Shared.Config.ClassLevels)
local PetCombat = require(ReplicatedStorage.Shared.Config.PetCombat)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local PowerBoosts = require(ReplicatedStorage.Shared.Util.PowerBoosts)
local TestRunner = require(script.Parent.TestRunner)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

return function(t: TestRunner.Helper)
	t.test("every class level past 1 adds damage and health, and level 1 adds none", function()
		local first = PowerBoosts.classLevel(1)
		t.equal(first.damage, 0)
		t.equal(first.health, 0)
		local last = 0
		for level = 2, ClassLevels.cap do
			local boost = PowerBoosts.classLevel(level)
			t.isTrue(boost.damage > last, `level {level} adds no damage`)
			t.isTrue(boost.health > 0, `level {level} adds no health`)
			last = boost.damage
		end
		t.isTrue(near(PowerBoosts.classLevel(10).damage, 9 * ClassLevels.perLevel.damage))
		t.equal(PowerBoosts.levelWords(2), "+3% ATK  +3% HP")
		-- a run that reached two levels says both on its level-up card
		t.equal(PowerBoosts.gainWords(2, 4), "+6% ATK  +6% HP")
		t.equal(PowerBoosts.gainWords(3, 4), PowerBoosts.levelWords(4))
	end)

	t.test("every pet rarity adds health, and a rarer pet adds more", function()
		local order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
		local last = 0
		for _, rarity in order do
			local share = PetCombat.health[rarity]
			t.isTrue(
				share ~= nil and share > last,
				`{rarity} adds no more than the rarity under it`
			)
			last = share
		end
		local key, pet = next(Pets)
		if key and pet then
			local share = PetCombat.health[pet.rarity]
			t.isTrue(
				near(PowerBoosts.petHealth({ key }, nil), share),
				"an unmerged pet adds its rarity's share"
			)
			t.isTrue(
				PowerBoosts.petHealth({ key }, { [key] = { S = 1 } }) > share,
				"a merged-up pet adds no more"
			)
		end
		t.equal(PowerBoosts.petHealth(nil, nil), 0)
	end)

	t.test("a profile's level and pets add up; no profile adds nothing", function()
		local none = PowerBoosts.of(nil, "Ranger")
		t.equal(none.damage, 0)
		t.equal(none.health, 0)
		local key = next(Pets)
		local boost = PowerBoosts.of({
			classLevels = { Ranger = { level = 5, xp = 0 } },
			equippedPets = { key :: string },
			tiers = { pets = {}, weapons = {} },
		}, "Ranger")
		t.isTrue(near(boost.damage, 4 * ClassLevels.perLevel.damage))
		t.isTrue(boost.health > 4 * ClassLevels.perLevel.health, "the pet's health is not added")
		local other = PowerBoosts.of({ classLevels = { Ranger = { level = 5, xp = 0 } } }, "Warden")
		t.equal(other.damage, 0, "one class's level made another stronger")
	end)
end
