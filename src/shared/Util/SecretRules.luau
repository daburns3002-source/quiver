--!strict
--[[
	The secrets' rules (`Config/Secrets`), pure so `tests/Secrets.spec`
	runs them: which fights may hold one and what each fight rolls, the
	found set's count, the daily ones' day, the fountain's laps, where a
	hit lands against the hidden chest, and a gold rush's coins.
]]

local Secrets = require(script.Parent.Parent.Config.Secrets)

local SecretRules = {}

export type Roll = {
	rock: boolean,
	chest: boolean,
	rush: boolean,
	bloblin: boolean,
}

local NONE: Roll = table.freeze({ rock = false, chest = false, rush = false, bloblin = false })

--[[ Whether `key` is a secret. ]]
function SecretRules.isKey(key: unknown): boolean
	return type(key) == "string" and (Secrets.secrets :: any)[key] ~= nil
end

--[[ How many of the secrets the found set holds. ]]
function SecretRules.count(found: { [string]: boolean }): number
	local n = 0
	for _, key in Secrets.order do
		if found[key] then
			n += 1
		end
	end
	return n
end

--[[ Whether every secret is found. ]]
function SecretRules.all(found: { [string]: boolean }): boolean
	return SecretRules.count(found) >= #Secrets.order
end

--[[ Whether a fight may hold a run's secrets: a campaign level's (not the
     tutorial's) or an Endless floor, and not a boss's fight. ]]
function SecretRules.eligible(mode: string?, tutorial: boolean?, boss: boolean): boolean
	if tutorial or boss then
		return false
	end
	return mode == "Rooms" or mode == "Waves" or mode == "Endless"
end

--[[ A fight's secrets, from `random` (the run's): a rock or a chest, never
     both, and the gold rush and the Golden Bloblin each on its own. An
     ineligible fight rolls nothing, and draws no numbers. ]]
function SecretRules.roll(random: Random, eligible: boolean): Roll
	if not eligible then
		return NONE
	end
	local chances = Secrets.chances
	local prop = random:NextNumber()
	return {
		rock = prop < chances.rock,
		chest = prop >= chances.rock and prop < chances.rock + chances.chest,
		rush = random:NextNumber() < chances.rush,
		bloblin = random:NextNumber() < chances.bloblin,
	}
end

--[[ Whether a daily secret pays today: not yet paid on `today`. ]]
function SecretRules.dailyOpen(lastDay: number?, today: number): boolean
	return (lastDay or 0) < today
end

--[[ The turn, radians, from one angle round the fountain to the next,
     the short way: what a lap adds up. ]]
function SecretRules.turn(from: number, to: number): number
	local delta = (to - from) % (2 * math.pi)
	if delta > math.pi then
		delta -= 2 * math.pi
	end
	return delta
end

--[[ Whether a run of turns adds up to the wish's laps, either way. ]]
function SecretRules.wished(total: number): boolean
	return math.abs(total) >= Secrets.lobby.wishLaps * 2 * math.pi
end

--[[ Whether a hit at `hit` (X, Z) on the wall counts against the hidden
     chest at `chest` (X, Z) behind it: within `reach` of the chest along
     the wall, and at the wall (no further from the chest than `out` and a
     stud past the wall's thickness). ]]
function SecretRules.hitsChest(hit: Vector2, chest: Vector2, reach: number, out: number): boolean
	return (hit - chest).Magnitude <= math.sqrt(reach * reach + (out + 2) * (out + 2))
end

--[[ A gold rush's coins as the fight is won: the rest of `rushCoins` times
     each kill's coins (each kill paid its own as it fell). ]]
function SecretRules.rushExtra(kills: number, killCoins: number): number
	return math.max(0, kills) * killCoins * math.max(0, Secrets.rushCoins - 1)
end

--[[ A chest's coins: its share of the area's clear coins, whole. ]]
function SecretRules.prizeCoins(clearCoins: number, share: number): number
	return math.floor(clearCoins * share + 0.5)
end

return SecretRules
