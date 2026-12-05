--!strict
--[[
	The Daily Run being played, read the same on both sides: the day and its
	twist, published on Workspace by the server's `Run/RoomController` as a
	daily stage starts (`Config/Daily.dayAttribute`, `twistAttribute`) and
	taken off when the run ends. Nothing else sets them, and nothing a
	client sends does (non-negotiable 2).

	Every twist asks here and nowhere else: `DailyTwist.is("Giants")`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Daily = require(ReplicatedStorage.Shared.Config.Daily)
local DailyRules = require(ReplicatedStorage.Shared.Util.DailyRules)

local DailyTwist = {}

--[[ The twist's key, nil outside a daily run. ]]
function DailyTwist.key(): string?
	local key = Workspace:GetAttribute(Daily.twistAttribute)
	return if type(key) == "string" then key else nil
end

--[[ Whether the run being played has twist `key`. ]]
function DailyTwist.is(key: string): boolean
	return DailyTwist.key() == key
end

--[[ The day the run being played is, nil outside a daily run. ]]
function DailyTwist.day(): number?
	local day = Workspace:GetAttribute(Daily.dayAttribute)
	return if type(day) == "number" and day == math.floor(day) then day else nil
end

--[[ FAST FORWARD's pace, 1 on any other run. ]]
function DailyTwist.pace(): number
	return if DailyTwist.is("Fast") then Daily.fast else 1
end

--[[ Stage `index` as it is played: a daily stage with the rooms of the day
     published (today's before one is), any other as `Balance` has it. ]]
function DailyTwist.stage(index: number): Balance.StageConfig?
	local day = DailyTwist.day() or DailyRules.day(os.time())
	return DailyRules.config(day, index, Balance.Stages, Balance.Rooms)
end

return DailyTwist
