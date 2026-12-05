--!strict
--[[
	Card evolutions (docs/EVOLUTIONS.md; the owner's pick of eight, 2026-12-05).

	An evolved card names its pair in `Ability.evolvesFrom`. Holding the
	first at its cap and the second at any level makes it ready, and the
	next hand deals it (`Run/Loadout`). Taking it takes the pair out of the
	loadout; from then on it counts as both at their cap (`expand`, read by
	`AbilityEffects` on both sides and by the client's `UpgradeFx.level`)
	plus its own effect, keyed on its own id.

	Pure: counts in, answers out, the same on the server and the client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Config.Abilities)

type Ability = Abilities.Ability
export type Counts = { [string]: number }

local Evolutions = {}

--[[ Every evolved card, in the order `Config/Abilities` lists them. ]]
local all: { Ability } = {}
--[[ A card's id to the evolutions that take it in. ]]
local absorbers: { [string]: { string } } = {}
for _, ability in Abilities.all do
	local from = ability.evolvesFrom
	if from then
		table.insert(all, ability)
		for _, parent in from do
			local list = absorbers[parent] or {}
			absorbers[parent] = list
			table.insert(list, ability.id)
		end
	end
end
Evolutions.all = all

--[[ Whether `id` is an evolved card. ]]
function Evolutions.is(id: string): boolean
	local ability = Abilities.byId[id]
	return ability ~= nil and ability.evolvesFrom ~= nil
end

--[[ Whether `evolution`'s pair is held as it asks: the first at its cap,
     the second at any level. ]]
function Evolutions.pairHeld(counts: Counts, evolution: Ability): boolean
	local from = evolution.evolvesFrom
	if not from then
		return false
	end
	local first = Abilities.byId[from[1]]
	return first ~= nil and (counts[from[1]] or 0) >= #first.levels and (counts[from[2]] or 0) >= 1
end

--[[ The evolution held that took `id` in, if any: `id` is never dealt
     again while it is held. ]]
function Evolutions.absorbedBy(counts: Counts, id: string): string?
	local by = absorbers[id]
	if not by then
		return nil
	end
	for _, evolution in by do
		if (counts[evolution] or 0) > 0 then
			return evolution
		end
	end
	return nil
end

--[[ The level `id` counts as: its own, or its cap while an evolution that
     took it in is held. ]]
function Evolutions.level(counts: Counts, id: string): number
	local own = counts[id] or 0
	if Evolutions.absorbedBy(counts, id) then
		return math.max(own, #Abilities.byId[id].levels)
	end
	return own
end

--[[ `counts` with every held evolution's pair at its cap: the same table
     when no evolution is held, a fresh one when one is. ]]
function Evolutions.expand(counts: Counts): Counts
	local out: Counts? = nil
	for _, evolution in all do
		if (counts[evolution.id] or 0) <= 0 then
			continue
		end
		local grown: Counts = out or table.clone(counts)
		out = grown
		for _, parent in evolution.evolvesFrom :: { string } do
			grown[parent] = math.max(grown[parent] or 0, #Abilities.byId[parent].levels)
		end
	end
	return out or counts
end

return Evolutions
