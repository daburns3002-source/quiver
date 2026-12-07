--!strict
--[[
	Class levels (`Config/ClassLevels`, `Util/ClassLevelRules`; owner,
	2026-11-14: "class specific leveling ... when a player gets to level 10
	on a certain class, they should unlock a golden weapon"): what a run
	pays, how XP becomes levels, what each level gives, that level 10 gives
	the class's golden weapon, and that a golden weapon is a Legendary that
	can be worn but is never sold or rolled.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClassLevelRules = require(ReplicatedStorage.Shared.Util.ClassLevelRules)
local ClassLevels = require(ReplicatedStorage.Shared.Config.ClassLevels)
local ClassList = require(ReplicatedStorage.Shared.Util.ClassList)
local Classes = require(ReplicatedStorage.Shared.Config.Classes)
local DexBook = require(ReplicatedStorage.Shared.Util.DexBook)
local MergeRules = require(ReplicatedStorage.Shared.Util.MergeRules)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local TestRunner = require(script.Parent.TestRunner)
local WeaponFx = require(ReplicatedStorage.Shared.Config.WeaponFx)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local function total(): number
	local sum = 0
	for _, need in ClassLevels.toNext do
		sum += need
	end
	return sum
end

return function(t: TestRunner.Helper)
	t.test("the table has a step for every level under the top, each longer", function()
		t.equal(#ClassLevels.toNext, ClassLevels.cap - 1)
		for level = 2, #ClassLevels.toNext do
			t.isTrue(
				ClassLevels.toNext[level] > ClassLevels.toNext[level - 1],
				"level " .. level .. " asks more than the one before"
			)
		end
		t.isNil(ClassLevelRules.need(ClassLevels.cap), "the top level needs nothing")
		t.equal(ClassLevelRules.need(1), ClassLevels.toNext[1])
	end)

	t.test("a run pays for what was cleared, and a win pays more", function()
		t.equal(ClassLevelRules.runXp(0, false), 0, "nothing cleared, nothing paid")
		t.equal(ClassLevelRules.runXp(4, false), 4 * ClassLevels.clearXp, "a loss still pays")
		t.equal(
			ClassLevelRules.runXp(10, true),
			10 * ClassLevels.clearXp + ClassLevels.winXp,
			"a win pays its bonus on top"
		)
		t.equal(ClassLevelRules.runXp(-3, false), 0)
		t.equal(ClassLevelRules.runXp(2.9, false), 2 * ClassLevels.clearXp)
		t.equal(ClassLevelRules.runXp(0 / 0, false), 0)
	end)

	t.test("the first won level reaches level 2, and level 10 is about 20 runs", function()
		-- 1-1 is ten rooms
		t.isTrue(ClassLevelRules.runXp(10, true) >= ClassLevels.toNext[1])
		local runs = total() / ClassLevelRules.runXp(15, true)
		t.isTrue(runs >= 12 and runs <= 30, "about 20 won runs, not " .. runs)
	end)

	t.test("every class a player can choose levels, and no other name does", function()
		for _, class in ClassList.open() do
			t.isTrue(ClassLevelRules.levels(class), class)
			--[[ A golden weapon, or said plainly to be waiting for one:
			     never neither, never both. ]]
			local waits = table.find(ClassLevels.waiting, class) ~= nil
			t.isTrue(
				(ClassLevels.weapons[class] ~= nil) ~= waits,
				class .. " has no golden weapon and is not waiting for one, or both"
			)
		end
		for _, class in ClassLevels.waiting do
			t.notNil(Classes[class], class .. " is a class")
		end
		for class in ClassLevels.weapons do
			t.notNil(Classes[class], class .. " is a class")
		end
		t.isFalse(ClassLevelRules.levels("Wizard"))
		t.isFalse(ClassLevelRules.levels(nil))
		t.isFalse(ClassLevelRules.levels(7))
	end)

	t.test("XP goes to the class played and to no other", function()
		local levels: ClassLevelRules.Levels = {}
		local gain = ClassLevelRules.add(levels, "Arcanist", 60)
		t.notNil(gain)
		t.equal(levels.Arcanist.level, 1)
		t.equal(levels.Arcanist.xp, 60)
		t.isNil(levels.Ranger)
		t.equal(ClassLevelRules.standing(levels, "Ranger").level, 1, "unplayed reads as level 1")
		t.equal(#(gain :: ClassLevelRules.Gain).reached, 0)
	end)

	t.test("XP carries over a level, and through several at once", function()
		local levels: ClassLevelRules.Levels = {}
		local one = ClassLevelRules.add(levels, "Ranger", ClassLevels.toNext[1] + 30) :: any
		t.equal(levels.Ranger.level, 2)
		t.equal(levels.Ranger.xp, 30)
		t.equal(one.before.level, 1)
		t.equal(one.before.xp, 0)
		t.equal(one.after.level, 2)
		t.equal(one.after.xp, 30)
		t.equal(one.reached[1], 2)
		local many = ClassLevelRules.add(
			levels,
			"Ranger",
			ClassLevels.toNext[2] + ClassLevels.toNext[3]
		) :: any
		t.equal(levels.Ranger.level, 4)
		t.equal(levels.Ranger.xp, 30)
		t.equal(#many.reached, 2)
		t.equal(many.reached[2], 4)
	end)

	t.test("every level reached has a notice, with what it really gave", function()
		local levels: ClassLevelRules.Levels = {}
		local none = ClassLevelRules.add(levels, "Ranger", 10)
		t.isNil(ClassLevelRules.notice(none), "XP that reaches no level says nothing")
		t.isNil(ClassLevelRules.notice(nil))
		-- every level from 2 to the top, one at a time: each has something to show
		for level = 2, ClassLevels.cap do
			local gain = ClassLevelRules.add(levels, "Ranger", ClassLevels.toNext[level - 1]) :: any
			local notice = ClassLevelRules.notice(gain) :: any
			t.notNil(notice, "level " .. level .. " has no notice")
			t.equal(notice.level, level)
			t.equal(notice.from, level - 1)
			t.equal(notice.class, "Ranger")
			local given = notice.coins + notice.gems + notice.eggs + notice.crates
			t.isTrue(
				given > 0 or notice.weapon ~= nil,
				"level " .. level .. " shows no reward on its card"
			)
		end
		-- two levels in one run: one notice, their gifts together
		local two: ClassLevelRules.Levels = {}
		local both =
			ClassLevelRules.add(two, "Warden", ClassLevels.toNext[1] + ClassLevels.toNext[2]) :: any
		local notice = ClassLevelRules.notice(both) :: any
		t.equal(notice.level, 3)
		t.equal(notice.from, 1)
		t.equal(notice.coins, ClassLevels.gifts[2].coins)
		t.equal(notice.crates, ClassLevels.gifts[3].crates)
		-- a crate there was none of to open was paid in gems, and the card says gems
		both.prizes = {}
		local swapped = ClassLevelRules.notice(both) :: any
		t.equal(swapped.crates, 0)
		t.equal(swapped.gems, ClassLevels.insteadGems)
		-- an opened one counts as what came out of it
		both.prizes = { { kind = "Crate", key = 1, results = { { weapon = "TwigBow" } } } }
		local opened = ClassLevelRules.notice(both) :: any
		t.equal(opened.crates, 1)
		t.equal(opened.gems, 0)
	end)

	t.test("each level from 2 to 9 has a gift, and a gain sums the ones it passed", function()
		for level = 2, ClassLevels.cap - 1 do
			local gift = ClassLevels.gifts[level]
			t.notNil(gift, "level " .. level .. " gives something")
			local worth = (gift.coins or 0)
				+ (gift.gems or 0)
				+ (gift.eggs or 0)
				+ (gift.crates or 0)
			t.isTrue(worth > 0)
		end
		t.equal(ClassLevels.gifts[3].crates, 1, "level 3 opens a weapon crate")
		t.equal(ClassLevels.gifts[5].eggs, 1, "level 5 hatches an egg")
		t.isNil(ClassLevels.gifts[1])
		local levels: ClassLevelRules.Levels = {}
		local gain = ClassLevelRules.add(
			levels,
			"Warden",
			ClassLevels.toNext[1] + ClassLevels.toNext[2]
		) :: any
		t.equal(gain.coins, ClassLevels.gifts[2].coins or 0)
		t.equal(gain.gems, ClassLevels.gifts[3].gems or 0)
		t.equal(gain.crates, 1, "level 3's crate is counted for the server to open")
		t.equal(gain.eggs, 0)
		local far = ClassLevelRules.add({}, "Ranger", 1150) :: any
		t.equal(far.after.level, 5 + 1, "1,150 XP is level 6")
		t.equal(far.crates, 1)
		t.equal(far.eggs, 1)
		t.isNil(gain.weapon, "no golden weapon before level 10")
	end)

	t.test("level 10 gives the class's golden weapon, once, and is the top", function()
		t.equal(ClassLevels.weaponLevel, 10)
		t.equal(ClassLevels.cap, 10)
		local levels: ClassLevelRules.Levels = { Ranger = { level = 9, xp = 0 } }
		local short = ClassLevelRules.add(levels, "Ranger", ClassLevels.toNext[9] - 1) :: any
		t.isNil(short.weapon)
		t.equal(levels.Ranger.level, 9)
		local gain = ClassLevelRules.add(levels, "Ranger", 500) :: any
		t.equal(levels.Ranger.level, 10)
		t.equal(levels.Ranger.xp, 0, "XP past the top is not kept")
		t.equal(gain.weapon, ClassLevels.weapons.Ranger)
		local after = ClassLevelRules.add(levels, "Ranger", 5000) :: any
		t.equal(levels.Ranger.level, 10)
		t.isNil(after.weapon, "given once")
		t.equal(#after.reached, 0)
		t.equal(ClassLevelRules.fraction(levels.Ranger), 1)
		t.equal(ClassLevelRules.words(10), "MAX LEVEL")
		t.equal(ClassLevelRules.words(3), "LEVEL 3")
	end)

	t.test("the whole table's XP at once lands exactly on the top", function()
		local levels: ClassLevelRules.Levels = {}
		local gain = ClassLevelRules.add(levels, "Arcanist", total()) :: any
		t.equal(levels.Arcanist.level, ClassLevels.cap)
		t.equal(#gain.reached, ClassLevels.cap - 1)
		t.equal(gain.weapon, ClassLevels.weapons.Arcanist)
	end)

	t.test("nothing is added for no XP, a broken number or no such class", function()
		local levels: ClassLevelRules.Levels = {}
		t.isNil(ClassLevelRules.add(levels, "Ranger", 0))
		t.isNil(ClassLevelRules.add(levels, "Ranger", -40))
		t.isNil(ClassLevelRules.add(levels, "Ranger", 0 / 0))
		t.isNil(ClassLevelRules.add(levels, "Wizard", 100))
		t.isNil((next(levels)))
	end)

	t.test("a saved level 10 is owed its golden weapon", function()
		local owed = ClassLevelRules.owed({
			Ranger = { level = 10, xp = 0 },
			Arcanist = { level = 9, xp = 700 },
		})
		t.equal(#owed, 1)
		t.equal(owed[1], ClassLevels.weapons.Ranger)
	end)

	t.test("levels live in the save and survive a rejoin", function()
		local profile = SaveSchema.default()
		t.isNil((next(profile.classLevels)), "a new player has none")
		ClassLevelRules.add(profile.classLevels, "Warden", 260)
		local again = SaveSchema.migrate(profile)
		t.equal(again.classLevels.Warden.level, 3)
		t.equal(again.classLevels.Warden.xp, 10)
	end)

	t.test("a golden weapon is a Legendary its own class wears, with an effect", function()
		for class, weapon in ClassLevels.weapons do
			local stats = WeaponStats.weapons[weapon]
			t.notNil(stats, weapon .. " has stats")
			t.equal(stats.rarity, "Legendary", weapon)
			t.isTrue(stats.earned == true, weapon .. " is marked earned")
			t.notNil(stats.innate, weapon .. " has a Legendary's extra effect")
			t.notNil(stats.effect, weapon .. " says what it does")
			local entry = ShopRules.find(weapon)
			t.notNil(entry, weapon .. " can be worn at Gear")
			t.equal((entry :: ShopRules.Entry).class, class)
			-- rule 12: it glows, in hand and in its shot or cleave
			local model = Weapons[weapon]
			t.notNil(model, weapon .. " has a model")
			t.notNil(model.aura, weapon .. " glows in hand")
			if Classes[class].swing then
				t.notNil(model.trailGlow, weapon .. "'s cleave glows")
				t.notNil(WeaponFx.cleaves[weapon], weapon .. " has its own cleave")
			else
				t.notNil(model.shotGlow, weapon .. "'s shots glow")
				t.notNil(WeaponFx.shots[weapon], weapon .. " has its own shot")
			end
		end
	end)

	t.test("a golden weapon is never sold and never rolled from a crate", function()
		for _, weapon in ClassLevels.weapons do
			local entry = ShopRules.find(weapon) :: ShopRules.Entry
			t.isNil(ShopRules.price(entry), weapon .. " has no price")
			for index in Shop.crates do
				for _, chest in Shop.chests do
					for _, other in ShopRules.cratePool(index, chest.class) do
						t.isTrue(other.weapon ~= weapon, weapon .. " is in crate " .. index)
					end
				end
				for _, other in ShopRules.cratePool(index) do
					t.isTrue(other.weapon ~= weapon, weapon .. " is in crate " .. index)
				end
			end
		end
	end)

	t.test("a golden weapon is in no area's Dex page", function()
		for _, entry in DexBook.entries("Weapons", nil) do
			for _, weapon in ClassLevels.weapons do
				t.isTrue(entry.key ~= weapon, weapon .. " is in the Dex")
			end
		end
	end)

	--[[ Owner, 2026-11-14: "for weapons with no duplicates such as these and
	     the weapons that you get for endless, there should not be a merge
	     tier". ]]
	t.test("a weapon that can never be had twice has no merge tier", function()
		for _, weapon in ClassLevels.weapons do
			t.isFalse(ShopRules.merges(weapon), weapon .. " merges")
			local plain = ShopRules.strength(weapon, "C")
			for _, tier in MergeRules.TIERS do
				t.equal(
					ShopRules.strength(weapon, tier),
					plain,
					weapon .. " hits harder at " .. tier
				)
			end
		end
		for weapon, stats in WeaponStats.weapons do
			t.equal(ShopRules.merges(weapon), stats.earned ~= true, weapon)
		end
		t.isTrue(ShopRules.merges("TwigBow"))
		t.isTrue(ShopRules.strength("TwigBow", "S") > ShopRules.strength("TwigBow", "C"))
		t.isTrue(ShopRules.merges(nil), "no weapon is the class's own, which merges")
	end)

	--[[ Earned weapons are the golden ones, plus the rewards that say where
	     they come from (`howEarned`: Endless room 100, the season pass;
	     owner, 2026-11-19). A golden one says its class level instead. ]]
	t.test("only the golden weapons and the named rewards are marked earned", function()
		local golden: { [string]: boolean } = {}
		for _, weapon in ClassLevels.weapons do
			golden[weapon] = true
		end
		for weapon, stats in WeaponStats.weapons do
			local reward = stats.howEarned ~= nil
			t.equal(stats.earned == true, golden[weapon] == true or reward, weapon)
			t.isFalse(golden[weapon] == true and reward, `{weapon} is golden and a reward`)
		end
	end)
end
