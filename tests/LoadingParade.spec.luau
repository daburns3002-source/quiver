--!strict
--[[
	The loading cover's pet parade (`Util/LoadingParade`): the player's own
	pets, slots first; the starter area's for a player with few; only pets
	with a picture; never more than the path holds.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemIcons = require(ReplicatedStorage.Shared.Util.ItemIcons)
local LoadingParade = require(ReplicatedStorage.Shared.Util.LoadingParade)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local TestRunner = require(script.Parent.TestRunner)

local function pet(area: string): Pets.Pet
	return { name = "", rarity = "Common", area = area }
end
local PETS: { [string]: Pets.Pet } = {
	A = pet("MossyGlade"),
	B = pet("MossyGlade"),
	C = pet("Thornwood"),
	D = pet("Thornwood"),
	E = pet("Thornwood"),
	F = pet("MossyGlade"),
}
local SHOWN = { A = "a", B = "b", C = "c", D = "d", E = "e" }
local function pictureOf(key: string): string
	return (SHOWN :: { [string]: string })[key] or ""
end

return function(t: TestRunner.Helper)
	t.test("no save yet: the starter area's pets, by key", function()
		local keys = LoadingParade.pick(nil, PETS, pictureOf)
		t.equal(table.concat(keys, ","), "A,B", "F has no picture, C-E are not starters")
	end)

	t.test("slots walk first, then the most copies", function()
		local profile = { pets = { C = 1, D = 5, E = 2 }, equippedPets = { [1] = "C" } }
		t.equal(table.concat(LoadingParade.pick(profile, PETS, pictureOf), ","), "C,D,E")
	end)

	t.test("a player with few pets gets the starters too", function()
		local profile = { pets = { D = 1 }, equippedPets = {} }
		t.equal(table.concat(LoadingParade.pick(profile, PETS, pictureOf), ","), "D,A,B")
	end)

	t.test("a slot holding a pet not owned is skipped, odd saves do not break it", function()
		local odd: any = { pets = { C = 0 }, equippedPets = { "C" :: any, 7 } }
		local keys = LoadingParade.pick(odd, PETS, pictureOf)
		t.equal(table.concat(keys, ","), "A,B")
		t.equal(#LoadingParade.pick({ pets = "lots" }, PETS, pictureOf), 2)
	end)

	t.test("never more than the path holds, and each pet once", function()
		local owned = {}
		for key in Pets do
			owned[key] = 1
		end
		local keys = LoadingParade.pick({ pets = owned, equippedPets = {} }, Pets, ItemIcons.pet)
		t.equal(#keys, LoadingParade.MAX)
		local seen = {}
		for _, key in keys do
			t.isTrue(seen[key] == nil, key .. " twice")
			seen[key] = true
		end
	end)

	t.test("every starter pet has a picture", function()
		local keys = LoadingParade.pick(nil, Pets, ItemIcons.pet)
		t.isTrue(#keys >= LoadingParade.FEW, "only " .. #keys .. " starters walk")
		for _, key in keys do
			t.equal(Pets[key].area, LoadingParade.STARTER_AREA)
		end
	end)
end
