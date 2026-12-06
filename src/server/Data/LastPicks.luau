--!strict
--[[
	The egg and the crate a player last stepped the EGGS and CHESTS screens
	to (owner, 2026-12-05: "the eggs and chests need to also save which one
	the player was on last so it didn't reset"), kept in the save
	(`SaveSchema.lastPicks`): every run is its own server, so a screen that
	only remembered for the session opened on the first egg after each trip.

	`Remotes.PickRemember` asks for it: "egg" and a key, or "crate" and a
	place. Both come from the client, so both are cleaned
	(`SaveSchema.readPicks`) and anything else is dropped. Nothing here
	touches the game: the screens only open there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EggRules = require(ReplicatedStorage.Shared.Util.EggRules)
local Inbound = require(script.Parent.Parent.Net.Inbound)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)

local PlayerData = require(script.Parent.PlayerData)

local LastPicks = {}

local function remember(player: Player, kind: unknown, value: unknown)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	if kind == "egg" then
		local clean = SaveSchema.readPicks({ egg = value }).egg
		if clean and EggRules.find(clean) and profile.lastPicks.egg ~= clean then
			profile.lastPicks.egg = clean
			PlayerData.touch(player)
		end
	elseif kind == "crate" then
		local clean = SaveSchema.readPicks({ crate = value }).crate
		if clean and profile.lastPicks.crate ~= clean then
			profile.lastPicks.crate = clean
			PlayerData.touch(player)
		end
	end
end

function LastPicks.start()
	Inbound.on(Remotes.PickRemember, remember)
end

return LastPicks
