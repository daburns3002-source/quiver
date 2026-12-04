--!strict
--[[
	The guaranteed Mythic (owner, 2026-10-28: "we are going to add a
	guaranteed mythic on the player's 100th roll of any chest or egg").
	Each crate and each egg keeps its own count of rolls since its last
	Mythic (`SaveSchema` `pity`, by crate place as text and by egg key);
	the roll that would make it `EVERY` is one of that crate's or egg's
	Mythics whatever the dice say, and any Mythic, lucky or forced, sets it
	back to 0. Once all crates shared one count, so 99 cheap Mossy Glade
	crates made the 100th, a Frostpeak one, a sure Frostpeak Mythic (found
	2026-12-04, the skin-unlock list; owner: "do all of that"). Pure, so
	`tests/Pity.spec` pins it.
]]

local Pity = {}

--[[ The roll that is always a Mythic. ]]
Pity.EVERY = 100

--[[ Whether the next roll is forced, with `count` rolls since the last
     Mythic already made. ]]
function Pity.forced(count: number): boolean
	return count + 1 >= Pity.EVERY
end

--[[ The rolls made since the last Mythic of crate or egg `key`, from a
     profile's counts for that kind (`SaveSchema` `pity.crates` or
     `pity.eggs`); 0 for one never rolled. ]]
function Pity.since(counts: { [string]: number }?, key: string): number
	return if counts then counts[key] or 0 else 0
end

--[[ The count after a roll: 0 after a Mythic, one more otherwise. ]]
function Pity.after(count: number, mythic: boolean): number
	return if mythic then 0 else count + 1
end

--[[ The Mythics of a pool (crate or egg entries, by their `rarity`). ]]
function Pity.mythics<T>(pool: { T }): { T }
	local out: { T } = {}
	for _, entry in pool do
		if (entry :: any).rarity == "Mythic" then
			table.insert(out, entry)
		end
	end
	return out
end

return Pity
