--!strict
--[[
	Studio's unlock-everything profile (`Util/StudioUnlock`; owner,
	2026-12-04: "unlock everything so i can playtest").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClassLevels = require(ReplicatedStorage.Shared.Config.ClassLevels)
local ClassList = require(ReplicatedStorage.Shared.Util.ClassList)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local StudioUnlock = require(ReplicatedStorage.Shared.Util.StudioUnlock)
local TestRunner = require(script.Parent.TestRunner)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)

return function(t: TestRunner.Helper)
	t.test("a fresh profile comes out with everything", function()
		local p = SaveSchema.default()
		StudioUnlock.apply(p)
		for area in Economy.areas do
			t.isTrue(p.bossesBeaten[area] == true, `{area}'s boss is not beaten`)
		end
		t.isTrue(p.levelsBeaten["1-1"] == true)
		for weapon in WeaponStats.weapons do
			t.isTrue(p.weapons[weapon] == true, `{weapon} is not held`)
			t.notNil(p.tiers.weapons[weapon], `{weapon} has no merge tier`)
		end
		for pet in Pets do
			t.isTrue((p.pets[pet] or 0) >= 1, `{pet} is not held`)
		end
		for _, class in ClassList.all() do
			t.isTrue(
				p.classLevels[class].level >= ClassLevels.weaponLevel,
				`{class} is under its golden level`
			)
		end
		t.isTrue(p.coins >= StudioUnlock.COINS and p.gems >= StudioUnlock.GEMS)
		t.isTrue(p.tutorialDone)
		t.isTrue(p.tipsSeen.EndlessGuide, "the Endless guide read")
		t.equal(p.look, SaveSchema.LOOKS[1], "class select passed")
	end)

	t.test("it only adds: nothing held is lowered", function()
		local p = SaveSchema.default()
		p.coins = StudioUnlock.COINS * 2
		local first = next(Pets)
		if first then
			p.pets[first] = 7
			p.tiers.pets[first] = { C = 1, B = 2 }
		end
		StudioUnlock.apply(p)
		t.equal(p.coins, StudioUnlock.COINS * 2)
		if first then
			t.equal(p.pets[first], 7)
			t.equal(p.tiers.pets[first].B, 2)
		end
	end)
end
