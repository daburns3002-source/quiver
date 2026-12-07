--!strict
--[[
	The sound of a skin being unlocked (owner, 2026-12-06: "anytime a skin
	is unlocked even if it's not a chest or egg, it should still play the
	sound as if it was opened"). A weapon or a pet that comes any other way
	(a class level's golden weapon, a reward, a prize, a code, a purchase)
	sounds as its chest or egg would have: the opening, then the new item's
	chime where the burst would be, and the rare sound for the rarities that
	get one (`Config/Reveal.rare`). `Fx/UnlockSound` plays it; pure here so
	`tests/UnlockSounds.spec` holds it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Reveal = require(ReplicatedStorage.Shared.Config.Reveal)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)

local UnlockSounds = {}

export type Kind = "weapon" | "pet"
export type Cue = { sound: string, at: number }
export type Item = { kind: Kind, key: string }

--[[ The rarity of a weapon or pet, nil for one the game does not know. ]]
function UnlockSounds.rarity(kind: Kind, key: string): string?
	if kind == "weapon" then
		local stats = WeaponStats.weapons[key]
		return if stats then stats.rarity else nil
	end
	local pet = Pets[key]
	return if pet then pet.rarity else nil
end

--[[ What plays, and how many seconds in: the chest's or egg's own opening
     sound at once, and at its burst (`soundBurst` later) the new item's
     chime and, for a rare one, its rarity's sound. ]]
function UnlockSounds.cues(kind: Kind, key: string): { Cue }
	local burst = if kind == "weapon" then Reveal.crate.soundBurst else Reveal.egg.soundBurst
	local cues: { Cue } = {
		{ sound = if kind == "weapon" then "crate_open" else "egg_hatch", at = 0 },
		{ sound = "new_item", at = burst },
	}
	local rarity = UnlockSounds.rarity(kind, key)
	if rarity and Reveal.rare[rarity] then
		table.insert(cues, {
			sound = if rarity == "Mythic" then "mythic_reveal" else "reveal_rare",
			at = burst,
		})
	end
	return cues
end

--[[ The weapons and pets in `now` that `before` did not have: a profile's
     `weapons` (true when held) and `pets` (how many). Sorted, so the same
     change always gives the same first item. ]]
function UnlockSounds.fresh(
	before: { weapons: { [string]: any }, pets: { [string]: any } },
	now: { weapons: { [string]: any }?, pets: { [string]: any }? }
): { Item }
	local out: { Item } = {}
	local weapons: { [string]: any } = now.weapons or {}
	local pets: { [string]: any } = now.pets or {}
	for key, has in weapons do
		if has and not before.weapons[key] then
			table.insert(out, { kind = "weapon" :: Kind, key = key })
		end
	end
	for key, count in pets do
		local had = before.pets[key]
		if (type(count) ~= "number" or count > 0) and (had == nil or had == 0 or had == false) then
			table.insert(out, { kind = "pet" :: Kind, key = key })
		end
	end
	table.sort(out, function(a, b)
		if a.kind ~= b.kind then
			return a.kind > b.kind
		end
		return a.key < b.key
	end)
	return out
end

--[[ Every weapon and pet named anywhere in `value` (a run's summary, a
     class level's gain): the ones a screen is about to show with a reveal
     of its own. Looks for "weapon" and "pet" keys, a few tables deep. ]]
function UnlockSounds.named(value: unknown, depth: number?): { string }
	local out: { string } = {}
	local left = depth or 6
	if type(value) ~= "table" or left <= 0 then
		return out
	end
	for key, inner in value :: { [any]: any } do
		if (key == "weapon" or key == "pet") and type(inner) == "string" then
			table.insert(out, inner)
		elseif type(inner) == "table" then
			for _, found in UnlockSounds.named(inner, left - 1) do
				table.insert(out, found)
			end
		end
	end
	return out
end

return UnlockSounds
