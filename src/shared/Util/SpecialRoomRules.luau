--!strict
--[[
	The arithmetic of special rooms (`Config/SpecialRooms`): which fight of a
	level is swapped and for what, what a wheel's spin lands on, and how far
	the wheel turns to show it. Pure, so it is tested without a running
	game; `Run/SpecialRooms` does the rest.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local SpecialRooms = require(ReplicatedStorage.Shared.Config.SpecialRooms)

export type Plan = { at: number, kind: SpecialRooms.Kind }

local SpecialRoomRules = {}

--[[ How likely `stage` is to have a special room this run: its area's
     chance, for a campaign level only. The tutorial, Endless and the
     stages behind no level never have one. ]]
function SpecialRoomRules.chance(stage: Balance.StageConfig): number
	if stage.tutorial or stage.mode == "Endless" or stage.level == nil then
		return 0
	end
	local area = stage.area
	return if area then SpecialRooms.chance[area] or 0 else 0
end

--[[ The places in a level of `total` that may be swapped: plain fights
     (`isFight`), from `SpecialRooms.earliest` on, and not the last
     `lastFromEnd` rooms. ]]
function SpecialRoomRules.slots(total: number, isFight: (number) -> boolean): { number }
	local out: { number } = {}
	for at = SpecialRooms.earliest, total - SpecialRooms.lastFromEnd do
		if isFight(at) then
			table.insert(out, at)
		end
	end
	return out
end

--[[ This run's special room in `stage`, if it has one: a slot and a kind,
     both drawn evenly. `kind` and `at` force them (Studio's test
     attributes); a forced place that is no slot is ignored. ]]
function SpecialRoomRules.plan(
	stage: Balance.StageConfig,
	total: number,
	isFight: (number) -> boolean,
	random: Random,
	kind: SpecialRooms.Kind?,
	at: number?
): Plan?
	local slots = SpecialRoomRules.slots(total, isFight)
	if #slots == 0 then
		return nil
	end
	local forced = kind ~= nil or at ~= nil
	if not forced and random:NextNumber() >= SpecialRoomRules.chance(stage) then
		return nil
	end
	local place = slots[random:NextInteger(1, #slots)]
	if at and table.find(slots, at) then
		place = at
	end
	local kinds = SpecialRooms.kinds
	return { at = place, kind = kind or kinds[random:NextInteger(1, #kinds)] }
end

--[[ What a wheel's spin gives, by `SpecialRooms.wheel.weights`. ]]
function SpecialRoomRules.roll(random: Random): string
	local weights = SpecialRooms.wheel.weights
	local order = { "Card", "Coins", "Gems", "Curse" }
	local total = 0
	for _, slice in order do
		total += weights[slice]
	end
	local roll = random:NextNumber() * total
	for _, slice in order do
		roll -= weights[slice]
		if roll < 0 then
			return slice
		end
	end
	return order[#order]
end

--[[ Which of the wheel's slices shows `result`: one of those that do,
     drawn evenly, so the wheel does not always stop at the same place. ]]
function SpecialRoomRules.sliceFor(result: string, random: Random): number
	local matches: { number } = {}
	for index, slice in SpecialRooms.wheel.slices do
		if slice == result then
			table.insert(matches, index)
		end
	end
	return matches[random:NextInteger(1, #matches)]
end

--[[ The angle of a point (`x`, `y`) on the disc, clockwise from the top as
     seen from the front (the -Z side), in [0, 2pi). Seen from there, the
     disc's +X is on the left. ]]
function SpecialRoomRules.angleOf(x: number, y: number): number
	return math.atan2(-x, y) % (2 * math.pi)
end

--[[ Which slice (1-based) of `count` the disc point (`x`, `y`) is in, the
     first starting at the top and going clockwise. ]]
function SpecialRoomRules.sliceAt(x: number, y: number, count: number): number
	local share = 2 * math.pi / count
	return math.floor(SpecialRoomRules.angleOf(x, y) / share) % count + 1
end

--[[ The middle of slice `index` of `count`, clockwise from the top. ]]
function SpecialRoomRules.middleOf(index: number, count: number): number
	return (index - 0.5) * 2 * math.pi / count
end

--[[ How far the disc's hub turns about its own +Z to stop with slice
     `index` under the pointer at the top, from where it stands now
     (`current`, radians): `turns` whole turns and the rest, always
     forwards. A turn about +Z carries a point clockwise as seen from the
     front, so a slice's middle at `a` comes to `a + angle`. ]]
function SpecialRoomRules.spinTo(
	index: number,
	count: number,
	turns: number,
	current: number
): number
	local tau = 2 * math.pi
	local rest = (-SpecialRoomRules.middleOf(index, count) - current) % tau
	return current + turns * tau + rest
end

--[[ The vault's guard: the toughest of a fight's roster that is not a
     boss, by health. ]]
function SpecialRoomRules.guard(roster: { Balance.EnemyConfig }): Balance.EnemyConfig?
	local best: Balance.EnemyConfig? = nil
	for _, config in roster do
		if config.boss == nil and (best == nil or config.health > best.health) then
			best = config
		end
	end
	return best
end

return SpecialRoomRules
