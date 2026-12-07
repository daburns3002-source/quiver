--!strict
--[[
	The sound of a skin unlocked without a chest or egg (`Util/UnlockSounds`;
	owner, 2026-12-06: "it should still play the sound as if it was
	opened"): the opening sound, the new item's chime at the burst, the rare
	sound for a rare one; and which items of a profile are new.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Reveal = require(ReplicatedStorage.Shared.Config.Reveal)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local TestRunner = require(script.Parent.TestRunner)
local UnlockSounds = require(ReplicatedStorage.Shared.Util.UnlockSounds)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)

return function(t: TestRunner.Helper)
	t.test("a weapon sounds like its chest, a pet like its egg", function()
		local weapon = UnlockSounds.cues("weapon", "TwigBow")
		t.equal(weapon[1].sound, "crate_open")
		t.equal(weapon[1].at, 0)
		t.equal(weapon[2].sound, "new_item")
		t.equal(weapon[2].at, Reveal.crate.soundBurst)
		local pet = UnlockSounds.cues("pet", "Mosslet")
		t.equal(pet[1].sound, "egg_hatch")
		t.equal(pet[2].at, Reveal.egg.soundBurst)
		t.equal(#pet, 2, "a Common has no rare sound")
	end)

	t.test("every weapon and pet has its sounds, and every sound exists", function()
		local function check(kind: UnlockSounds.Kind, key: string, rarity: string)
			local cues = UnlockSounds.cues(kind, key)
			t.equal(UnlockSounds.rarity(kind, key), rarity, key)
			t.equal(#cues, if Reveal.rare[rarity] then 3 else 2, key)
			for _, cue in cues do
				t.notNil((Sounds :: any)[cue.sound], `{key}: no sound named {cue.sound}`)
			end
			if rarity == "Mythic" then
				t.equal(cues[3].sound, "mythic_reveal", key)
			elseif Reveal.rare[rarity] then
				t.equal(cues[3].sound, "reveal_rare", key)
			end
		end
		for key, stats in WeaponStats.weapons do
			check("weapon", key, stats.rarity)
		end
		for key, pet in Pets do
			check("pet", key, pet.rarity)
		end
	end)

	t.test("only what the profile did not hold before is new", function()
		local before = { weapons = { TwigBow = true }, pets = { Mosslet = 2, Babacorn = 0 } }
		local same =
			UnlockSounds.fresh(before, { weapons = { TwigBow = true }, pets = { Mosslet = 3 } })
		t.equal(#same, 0, "another copy of a pet is not an unlock")
		local fresh = UnlockSounds.fresh(before, {
			weapons = { TwigBow = true, AcornBow = true },
			pets = { Mosslet = 2, Babacorn = 1 },
		})
		t.equal(#fresh, 2)
		t.equal(fresh[1].kind, "weapon")
		t.equal(fresh[1].key, "AcornBow")
		t.equal(fresh[2].kind, "pet")
		t.equal(fresh[2].key, "Babacorn")
		t.equal(#UnlockSounds.fresh(before, {}), 0, "a profile with nothing in it")
	end)

	t.test("a screen's own reveals are found wherever the summary keeps them", function()
		local named = UnlockSounds.named({
			egg = { key = "MossyEgg", pet = "Mosslet", new = true },
			classXp = {
				weapon = "GoldenBow",
				prizes = {
					{ kind = "Crate", key = 1, results = { { weapon = "AcornBow", new = true } } },
				},
			},
			kills = 12,
		})
		table.sort(named)
		t.equal(table.concat(named, ","), "AcornBow,GoldenBow,Mosslet")
		t.equal(#UnlockSounds.named(nil), 0)
		t.equal(#UnlockSounds.named("GoldenBow"), 0)
	end)
end
