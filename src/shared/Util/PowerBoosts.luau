--!strict
--[[
	What a player carries into every run on top of their weapon (owner,
	2026-12-04): the class's level, "there should be tangible upgrades every
	level of the classes", and the pets in their slots, "pets should give hp
	also".

	- Each class level past 1 adds `ClassLevels.perLevel` to that class's
	  damage and max health (level 10: +27% of each).
	- Each pet in a slot adds max health by its rarity
	  (`PetCombat.health`), times its merge tier (`MergeRules.petScale`).

	`Run/RunSession` applies these to the run, the Gear screen's plate
	shows them and the class plate says what each level gave. Pure, so
	`tests/PowerBoosts.spec` pins it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClassLevelRules = require(script.Parent.ClassLevelRules)
local ClassLevels = require(ReplicatedStorage.Shared.Config.ClassLevels)
local MergeRules = require(script.Parent.MergeRules)
local PetCombat = require(ReplicatedStorage.Shared.Config.PetCombat)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)

local PowerBoosts = {}

--[[ Shares on top of the run's own numbers: 0.12 is +12%. ]]
export type Boost = { damage: number, health: number }

--[[ The part of a profile this reads. ]]
export type Source = {
	classLevels: ClassLevelRules.Levels?,
	equippedPets: { [number]: string }?,
	tiers: { pets: { [string]: MergeRules.Counts }, weapons: { [string]: MergeRules.Counts } }?,
}

--[[ What a class at `level` adds: its damage and health shares. ]]
function PowerBoosts.classLevel(level: number): Boost
	local past = math.max(0, math.floor(level) - 1)
	return {
		damage = past * ClassLevels.perLevel.damage,
		health = past * ClassLevels.perLevel.health,
	}
end

--[[ The max health share the pets in `slots` add, at their merge tiers. ]]
function PowerBoosts.petHealth(
	slots: { [number]: string }?,
	tiers: { [string]: MergeRules.Counts }?
): number
	local total = 0
	local list: { [number]: string } = slots or {}
	for _, key in list do
		local pet = Pets[key]
		local share = if pet then PetCombat.health[pet.rarity] else nil
		if share then
			local tier = MergeRules.best(if tiers then tiers[key] else nil) or "C"
			total += share * (MergeRules.petScale[tier] or 1)
		end
	end
	return total
end

--[[ Everything a player playing `class` carries in. Nothing for no profile. ]]
function PowerBoosts.of(profile: Source?, class: string): Boost
	if not profile then
		return { damage = 0, health = 0 }
	end
	local level = ClassLevelRules.standing(profile.classLevels, class).level
	local byLevel = PowerBoosts.classLevel(level)
	local tiers = profile.tiers
	return {
		damage = byLevel.damage,
		health = byLevel.health
			+ PowerBoosts.petHealth(profile.equippedPets, if tiers then tiers.pets else nil),
	}
end

--[[ What one level, `level`, added over the one before it, as the class
     plate says it on a level up: "+3% ATK  +3% HP". ]]
function PowerBoosts.levelWords(level: number): string
	return PowerBoosts.gainWords(level - 1, level)
end

--[[ The same for every level from `from` (not counted) up to `to`: a run
     that reached two levels says "+6% ATK  +6% HP" on its level-up card. ]]
function PowerBoosts.gainWords(from: number, to: number): string
	local now, before = PowerBoosts.classLevel(to), PowerBoosts.classLevel(from)
	local function pct(share: number): string
		return `+{math.round(share * 100)}%`
	end
	return `{pct(now.damage - before.damage)} ATK  {pct(now.health - before.health)} HP`
end

return PowerBoosts
