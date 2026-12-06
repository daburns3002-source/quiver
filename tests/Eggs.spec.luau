--!strict
--[[
	The eggs (`Config/Eggs`, `Config/Pets`, `Util/EggRules`): every pet has a
	rarity the eggs roll and an egg that exists, an egg's chances add up to
	one with the Mythic rarest, a roll covers every pet in proportion, the
	Mossy Egg holds eight of the forest pets, and both eggs are open from the
	start for now. Also the models: every one has a pet behind it, and every
	Legendary and Mythic among them wears its aura.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EggRules = require(ReplicatedStorage.Shared.Util.EggRules)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Launch = require(ReplicatedStorage.Shared.Config.Launch)
local PetAuras = require(ReplicatedStorage.Shared.Config.PetAuras)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	--[[ A pet with no egg is benched, not broken (eight to an egg): what
	     must hold is that nobody points at an egg that is not there. ]]
	t.test("every pet has a rarity the eggs roll, and any egg it names exists", function()
		for pet, info in Pets do
			t.notNil(Eggs.odds[info.rarity], pet)
			if info.egg then
				t.notNil(EggRules.find(info.egg), pet)
			end
		end
	end)

	--[[ A model with no `Config/Pets` row would never hatch and never show
	     a name: `Util/EggRules` reads the pool from `Pets`, not from the
	     models folder. ]]
	t.test("every pet model has a pet behind it", function()
		for _, model in ReplicatedStorage.Shared.Config.PetModels:GetChildren() do
			t.notNil(Pets[model.Name], model.Name)
		end
	end)

	--[[ Owner's standing rule: every Legendary and Mythic glows
	     (`Config/PetAuras`). Since 2026-11-06 a Mythic need not be
	     rainbow (CLAUDE.md rule 12), so this asks for a glow, any glow --
	     and of every such pet in `Config/Pets`, modelled yet or not, so
	     one cannot be imported dark. ]]
	t.test("every Legendary and Mythic wears an aura", function()
		for key, info in Pets do
			if info.rarity ~= "Legendary" and info.rarity ~= "Mythic" then
				continue
			end
			t.notNil(PetAuras.looks[PetAuras.pets[key]], key)
		end
	end)

	--[[ Drowned Village (docs/PETS-DROWNED.md): the owner's five Tripo
	     pets and the three Claude Design ones (2026-12-06), all modelled and
	     all in the Drowned Egg. ]]
	t.test("the Drowned Village's eight are modelled and in its egg", function()
		for _, pet in
			{
				"DockOtter",
				"ReedDuck",
				"SlateTurtle",
				"BuoyPuffer",
				"Inkpot",
				"TideWilf",
				"TollPrince",
				"AbyssJelly",
			}
		do
			t.notNil(Pets[pet], pet)
			t.notNil(ReplicatedStorage.Shared.Config.PetModels:FindFirstChild(pet), pet)
			if Pets[pet] then
				t.equal(Pets[pet].egg, "DrownedEgg", pet)
			end
		end
	end)

	t.test("every egg holds eight pets, chances adding to one", function()
		for _, egg in Eggs.list do
			t.equal(#EggRules.pool(egg.key), 8, egg.key)
		end
		local pool = EggRules.pool("MossyEgg")
		local total = 0
		local mythic = math.huge
		for _, entry in pool do
			total += entry.chance
			if entry.rarity == "Mythic" then
				mythic = entry.chance
			end
		end
		t.isTrue(math.abs(total - 1) < 1e-9, `chances add to {total}`)
		for _, entry in pool do
			t.isTrue(entry.chance >= mythic, entry.pet)
		end
	end)

	--[[ Bogheart Caverns (docs/PETS-BOGHEART.md): all eight imported
	     2026-11-06 and in the Bogheart Egg, one Mythic among them. ]]
	t.test("the Bogheart Egg holds the Bogheart eight", function()
		local pool = EggRules.pool("BogheartEgg")
		t.equal(#pool, 8)
		for _, entry in pool do
			t.equal(Pets[entry.pet].egg, "BogheartEgg", entry.pet)
		end
		t.equal(pool[#pool].pet, "PrismLeviathan")
	end)

	t.test("rolls follow the chances across the whole range", function()
		local pool = EggRules.pool("MossyEgg")
		local counts: { [string]: number } = {}
		local steps = 2000
		for i = 0, steps - 1 do
			local entry = EggRules.roll(pool, (i + 0.5) / steps)
			t.notNil(entry)
			if entry then
				counts[entry.pet] = (counts[entry.pet] or 0) + 1
			end
		end
		for _, entry in pool do
			local share = (counts[entry.pet] or 0) / steps
			t.isTrue(math.abs(share - entry.chance) <= 1 / steps + 1e-9, entry.pet)
		end
	end)

	--[[ The Mossy Egg is open from the start. Every later egg is open from
	     the start only while the launch switch is off (playtest), and opens
	     with the boss it waits on once it is on (`Config/Launch.locks`, on
	     since 2026-11-19). ]]
	t.test("the first egg is open from the start, the others as the switch says", function()
		for _, key in { "MossyEgg", "ThornwoodEgg", "BogheartEgg" } do
			local egg = EggRules.find(key)
			t.notNil(egg, key)
			if egg then
				local waits = egg.atLaunch ~= nil or egg.unlock ~= nil
				t.equal(EggRules.open(egg, {}), not (waits and Launch.locks), key)
				local boss = egg.unlock or egg.atLaunch
				if boss then
					t.isTrue(EggRules.open(egg, { [boss] = true }), `{key} opens with {boss}`)
				end
			end
		end
	end)

	t.test("an egg with an unlock stays shut until its boss is beaten", function()
		local gated =
			{ key = "x", name = "X", area = "Thornwood", price = 1, unlock = "MossyGlade" }
		t.isFalse(EggRules.open(gated :: any, {}))
		t.isTrue(EggRules.open(gated :: any, { MossyGlade = true }))
	end)

	t.test("a shut egg names the boss it waits on, not always King Bloblin", function()
		local after = {
			key = "x",
			name = "X",
			area = "BogheartCaverns",
			price = 1,
			unlock = "DrownedVillage",
		}
		t.equal(EggRules.lockWords(after :: any, {}), "BEAT OLD TOLLCRAB")
		t.isNil(EggRules.lockWords(after :: any, { DrownedVillage = true }), "beaten: open")
		for _, egg in Eggs.list do
			local words = EggRules.lockWords(egg, {}, true)
			if egg.atLaunch then
				t.isTrue(words ~= nil and string.find(words, "BEAT ", 1, true) == 1, egg.key)
			end
		end
	end)

	t.test("a hatched pet goes into an empty slot by itself, rarest first", function()
		-- the Mossy Egg's rarest and commonest, whatever they are
		local pool = EggRules.pool("MossyEgg")
		local common, rare = pool[1].pet, pool[#pool].pet
		t.isTrue(EggRules.ORDER[pool[#pool].rarity] > EggRules.ORDER[pool[1].rarity])

		-- nothing in the slots: the rarest takes slot 1, the next slot 2
		local filled = EggRules.fill({}, 2, { common, rare })
		t.equal(filled[1], rare)
		t.equal(filled[2], common)

		-- a slot the player filled is never changed, and a pet is in one slot only
		local kept = EggRules.fill({ [1] = common }, 2, { common, common, rare })
		t.isNil(kept[1])
		t.equal(kept[2], rare)
		t.isNil(next(EggRules.fill({ [1] = common }, 2, { common })))

		-- only the slots open to the player, and nothing when both are full
		t.isNil(EggRules.fill({}, 1, { common, rare })[2])
		t.isNil(next(EggRules.fill({ [1] = common, [2] = rare }, 2, { rare })))
	end)

	t.test("two pet slots, a third with the pass, matching the save", function()
		t.equal(#Eggs.slots, SaveSchema.PET_SLOTS)
		t.equal(StoreRules.petSlots({}), 2)
		t.equal(StoreRules.petSlots({ PetSlot = true }), #Eggs.slots)
	end)
end
