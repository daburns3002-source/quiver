--!strict
--[[
	The FREE CHEST's two steps that Roblox has a prompt for (`Config/FreeChest`,
	`UI/RobuxStore`, `Data/FreeChest`): favouriting the game and joining the
	owner's community. A like has no prompt and cannot be seen, so there is
	no step for it here; the chest asks for it in words.

	- **Favourite**: `AvatarEditorService:PromptSetFavorite` for this
	  experience, as `UI/FavouritePrompt` shows it. Whenever Roblox says a
	  favourite prompt was accepted, from here or from that one, the server
	  is told (`Remotes.FreeChestFavourite`).
	- **Join**: `GroupService:PromptJoinAsync`, Roblox's own join prompt.
	  What this client last learned of the player's membership is `member`,
	  which only draws the step as done: the server asks Roblox itself
	  before the chest opens.
]]

local AvatarEditorService = game:GetService("AvatarEditorService")
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.FreeChest)
local FreeChestRules = require(ReplicatedStorage.Shared.Util.FreeChestRules)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local log = Log.forTag("FreeChestSteps")

local FreeChestSteps = {}

local member = false
local looking = false
local joining = false
--[[ The STORE's redraw, for when a step is found done. ]]
local changed: (() -> ())? = nil

local function learn(now: boolean)
	if member ~= now then
		member = now
		local redraw = changed
		if redraw then
			redraw()
		end
	end
end

--[[ Whether this client has seen the player in the community. ]]
function FreeChestSteps.member(): boolean
	return member
end

--[[ The server looked and did not find them: the step is to do again. ]]
function FreeChestSteps.notMember()
	learn(false)
end

--[[ Opens Roblox's favourite prompt for this experience. ]]
function FreeChestSteps.favourite()
	local shown, err = pcall(function()
		AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
	end)
	if not shown then
		log.warn("the favourite prompt did not open: %s", tostring(err))
	end
end

--[[ Opens Roblox's prompt to join the community. ]]
function FreeChestSteps.join()
	if joining or not FreeChestRules.on() then
		return
	end
	joining = true
	task.spawn(function()
		local ok, result = pcall(function()
			return (GroupService :: any):PromptJoinAsync(Config.communityId)
		end)
		joining = false
		if not ok then
			log.warn("the join prompt did not open: %s", tostring(result))
		elseif
			result == Enum.GroupMembershipStatus.Joined
			or result == Enum.GroupMembershipStatus.AlreadyMember
		then
			learn(true)
		end
	end)
end

--[[ Asks Roblox whether the player is in the community already, when the
     STORE opens. ]]
function FreeChestSteps.look()
	if looking or member or not FreeChestRules.on() then
		return
	end
	looking = true
	task.spawn(function()
		local player: any = Players.LocalPlayer
		local ok, isIn = pcall(function()
			return player:IsInGroupAsync(Config.communityId)
		end)
		if not ok then
			-- an engine from before the Async name
			ok, isIn = pcall(function()
				return player:IsInGroup(Config.communityId)
			end)
		end
		looking = false
		if ok and isIn == true then
			learn(true)
		end
	end)
end

function FreeChestSteps.start(onChange: () -> ())
	changed = onChange
	AvatarEditorService.PromptSetFavoriteCompleted:Connect(function(result)
		if result == Enum.AvatarPromptResult.Success and FreeChestRules.on() then
			Remotes.event(Remotes.FreeChestFavourite):FireServer()
		end
	end)
end

return FreeChestSteps
