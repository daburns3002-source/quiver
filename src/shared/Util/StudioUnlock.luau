--!strict
--[[
	Studio only: a profile with everything unlocked, for a playtest (owner,
	2026-12-04: "unlock everything so i can playtest"). Tick the Workspace
	attribute `UnlockAll` in Studio before pressing Play and the server
	applies this to the profile it loads (`Server/Data/PlayerData`), only
	ever under `RunService:IsStudio()`, so a live server never runs it
	whatever the attribute says.

	Everything means: every area's boss and every level beaten, every
	weapon, pet and trail held (one copy, merge tier C), every class at the
	golden weapon's level, the tutorial done, and a pile of coins, gems,
	Soulstones and boss items. It only ever adds: nothing held is lowered.
	Pure, so `tests/StudioUnlock.spec` pins it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local ClassLevels = require(ReplicatedStorage.Shared.Config.ClassLevels)
local ClassList = require(script.Parent.ClassList)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local EndlessGuide = require(ReplicatedStorage.Shared.Config.EndlessGuide)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local SaveSchema = require(script.Parent.SaveSchema)
local Trails = require(ReplicatedStorage.Shared.Config.Trails)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)

local StudioUnlock = {}

--[[ The Workspace attribute that asks for it. ]]
StudioUnlock.ATTRIBUTE = "UnlockAll"

StudioUnlock.COINS = 10000000
StudioUnlock.GEMS = 1000000
StudioUnlock.SOULSTONES = 1000000
StudioUnlock.ITEMS = 999

--[[ Unlocks everything in `profile`, in place. ]]
function StudioUnlock.apply(profile: SaveSchema.Profile)
	for area in Economy.areas do
		profile.bossesBeaten[area] = true
	end
	for _, stage in Balance.Stages do
		if stage.level then
			profile.levelsBeaten[stage.level] = true
		end
	end
	for weapon in WeaponStats.weapons do
		profile.weapons[weapon] = true
		if not profile.tiers.weapons[weapon] then
			profile.tiers.weapons[weapon] = { C = 1 }
		end
	end
	for pet in Pets do
		if (profile.pets[pet] or 0) < 1 then
			profile.pets[pet] = 1
			profile.tiers.pets[pet] = { C = 1 }
		end
	end
	for trail in Trails.trails do
		profile.trails[trail] = true
	end
	for item in Economy.items do
		profile.items[item] = math.max(profile.items[item] or 0, StudioUnlock.ITEMS)
	end
	profile.coins = math.max(profile.coins, StudioUnlock.COINS)
	profile.gems = math.max(profile.gems, StudioUnlock.GEMS)
	profile.soulstones = math.max(profile.soulstones, StudioUnlock.SOULSTONES)
	for _, class in ClassList.all() do
		local standing = profile.classLevels[class]
		if not standing or standing.level < ClassLevels.weaponLevel then
			profile.classLevels[class] = { level = ClassLevels.weaponLevel, xp = 0 }
		end
	end
	profile.tutorialDone = true
	--[[ The Endless guide is a card that waits for a press, owed by the
	     first boss this has just marked beaten: a playtest profile has read
	     it, or it would come up on every Play. ]]
	profile.tipsSeen[EndlessGuide.tip] = true
	--[[ Class select likewise: Studio keeps no profile, so it came up on
	     every Play (owner, 2026-12-09: "choose class needs to not show up
	     once the player clicks it once"). A playtest profile has chosen. ]]
	if profile.look == nil then
		profile.look = SaveSchema.LOOKS[1]
	end
end

return StudioUnlock
