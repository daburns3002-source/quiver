--!strict
--[[
	The FREE CHEST's rules (`Config/FreeChest`, `Data/FreeChest`,
	`UI/RobuxStore`): once a player, for liking the game, favouriting it and
	joining the owner's community. Pure, so `tests/FreeChestRules.spec` pins
	it.

	Of the three, only the community can be checked by the server, and a
	like cannot be seen at all (`Config/FreeChest` says what Roblox allows).
	So the chest opens for a player whose favourite prompt was accepted and
	who the server finds in the community; the like is asked for in words.
]]

local FreeChest = require(script.Parent.Parent.Config.FreeChest)

local FreeChestRules = {}

--[[ What the save keeps: Roblox's favourite prompt was accepted, and the
     chest was opened. ]]
export type State = { favourite: boolean, claimed: boolean }

function FreeChestRules.empty(): State
	return { favourite = false, claimed = false }
end

--[[ A stored state, cleaned: only its yes flags are kept. ]]
function FreeChestRules.read(raw: unknown): State
	local out = FreeChestRules.empty()
	if type(raw) == "table" then
		local stored = raw :: { [string]: unknown }
		out.favourite = stored.favourite == true
		out.claimed = stored.claimed == true
	end
	return out
end

--[[ Whether the chest is in the game: the owner's community is set. `id`
     is `Config/FreeChest.communityId` unless a test names another. ]]
function FreeChestRules.on(id: number?): boolean
	local community = if id ~= nil then id else FreeChest.communityId
	return community == community and community > 0 and community % 1 == 0
end

--[[ Whether the STORE shows it: in the game, and not yet opened. ]]
function FreeChestRules.shown(state: State?, id: number?): boolean
	return FreeChestRules.on(id) and not (state ~= nil and state.claimed)
end

--[[ Whether it may be opened: shown, favourited, and in the community
     (`member` is the server's own finding when the server asks). ]]
function FreeChestRules.ready(state: State?, member: boolean, id: number?): boolean
	return FreeChestRules.shown(state, id) and state ~= nil and state.favourite and member
end

--[[ Whether `groups`, as `GroupService:GetGroupsAsync` answers, holds the
     community `id`. Anything else is not a member. ]]
function FreeChestRules.member(groups: unknown, id: number): boolean
	if type(groups) ~= "table" then
		return false
	end
	for _, group in groups :: { unknown } do
		if type(group) == "table" and (group :: { [string]: unknown }).Id == id then
			return true
		end
	end
	return false
end

return table.freeze(FreeChestRules)
