--!strict
--[[
	A player's own lucky opens (`Config/FreeChest`, the save's `luckOpens`;
	owner, 2026-12-07: "double luck for the next 10 eggs and chests"). While
	a player has some, each egg hatched or chest opened by chance is rolled
	at double luck and uses one. An egg or chest that is not left to chance
	(the hundredth's sure Mythic, `Util/Pity`; a prize's guaranteed rarity)
	uses none.

	- **Eggs** already have luck (`Util/LiveBoosts`: the weekend, the
	  owner's event, a Server Luck). A lucky open adds to whatever is
	  running, as boosts do with each other, and is not held under their
	  cap: it is the player's own, and always worth having.
	- **Chests** have no other luck: a lucky open is exactly `luck` times
	  the Legendary and Mythic shares (`Util/ShopRules.roll`).

	The server publishes the count as the player's `LuckOpens` attribute,
	which the odds on screen are drawn from. Pure, so `tests/LuckRules.spec`
	pins it.
]]

local FreeChest = require(script.Parent.Parent.Config.FreeChest)

local LuckRules = {}

LuckRules.ATTRIBUTE = "LuckOpens"
--[[ The most a save holds: a guard, far over anything the game gives. ]]
LuckRules.MOST = 9999

--[[ A stored or published count, cleaned: a whole number from 0. ]]
function LuckRules.read(raw: unknown): number
	if type(raw) ~= "number" or raw ~= raw then
		return 0
	end
	return math.clamp(math.floor(raw), 0, LuckRules.MOST)
end

--[[ `have` with `more` added. ]]
function LuckRules.add(have: number, more: number): number
	return LuckRules.read(LuckRules.read(have) + LuckRules.read(more))
end

--[[ `have` with one used. ]]
function LuckRules.spend(have: number): number
	return math.max(0, LuckRules.read(have) - 1)
end

--[[ The luck the next egg is rolled at, with `running` from the boosts. ]]
function LuckRules.egg(running: number, opens: number): number
	return if opens > 0 then running + (FreeChest.luck - 1) else running
end

--[[ The luck the next chest is rolled at. ]]
function LuckRules.crate(opens: number): number
	return if opens > 0 then FreeChest.luck else 1
end

--[[ What the screens say while some are left: "2x LUCK: 7 LEFT". ]]
function LuckRules.words(opens: number): string?
	if opens <= 0 then
		return nil
	end
	return `{FreeChest.luck}x LUCK: {opens} LEFT`
end

return table.freeze(LuckRules)
