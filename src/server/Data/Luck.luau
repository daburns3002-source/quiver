--!strict
--[[
	A player's own lucky opens, on the server (`Util/LuckRules`, the save's
	`luckOpens`; the FREE CHEST gives ten, `Data/FreeChest`). The rolls ask
	here what luck the next egg or chest is rolled at and say when one was
	used: `Data/Hatchery` for every egg, `Data/Shop` and `Data/EndlessPrizes`
	for every chest. The count is the player's `LuckOpens` attribute too,
	which the odds on screen are drawn from.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LuckRules = require(ReplicatedStorage.Shared.Util.LuckRules)

local PlayerData = require(script.Parent.PlayerData)

local Luck = {}

--[[ The lucky opens `player` has left. ]]
function Luck.opens(player: Player): number
	local profile = PlayerData.get(player)
	return if profile then LuckRules.read(profile.luckOpens) else 0
end

local function publish(player: Player)
	local opens = Luck.opens(player)
	player:SetAttribute(LuckRules.ATTRIBUTE, if opens > 0 then opens else nil)
end

--[[ `more` lucky opens for `player`, saved. ]]
function Luck.add(player: Player, more: number)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	profile.luckOpens = LuckRules.add(profile.luckOpens, more)
	PlayerData.touch(player)
	publish(player)
end

--[[ One was used: an egg or a chest was rolled at the player's luck. ]]
function Luck.spend(player: Player)
	local profile = PlayerData.get(player)
	if not profile or LuckRules.read(profile.luckOpens) <= 0 then
		return
	end
	profile.luckOpens = LuckRules.spend(profile.luckOpens)
	PlayerData.touch(player)
	publish(player)
end

function Luck.start()
	PlayerData.onLoaded(publish)
end

return Luck
