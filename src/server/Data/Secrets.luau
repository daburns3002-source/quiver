--!strict
--[[
	Finding the secrets (`Config/Secrets`): the save's found set
	(`SaveSchema.secrets`, version 32), the first find's gems and SECRET
	FOUND! toast, the daily ones' day (`secretDays`), and for finding every
	one the SECRET KEEPER title (worn at once) and the Lost Keys trail.

	The server decides every find: `Run/Secrets` and `Run/LobbySecrets` see
	them happen in the world, and `Data/Codes` sees the carved code typed.
	Marked and saved before anything is paid, so nothing pays twice. A
	profile that holds every secret and lacks the prize (a find made while
	a save could not be written) is given it as it loads.

	Studio: `Remotes.DebugSecret:FireServer("find", key)` finds one,
	`("reset")` forgets them all and the days, and `("force", kind)` puts a
	"Rock", "Chest", "Rush" or "Bloblin" in the next fight (`Run/Secrets`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Inbound = require(script.Parent.Parent.Net.Inbound)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Rewards = require(script.Parent.Rewards)
local Season = require(script.Parent.Season)
local SeasonConfig = require(ReplicatedStorage.Shared.Config.Season)
local SecretRules = require(ReplicatedStorage.Shared.Util.SecretRules)
local SecretsConfig = require(ReplicatedStorage.Shared.Config.Secrets)
local Wallet = require(script.Parent.Wallet)

local log = Log.forTag("Secrets")

local toast = Remotes.event(Remotes.RewardToast)

local Secrets = {}

--[[ Set by `Run/Secrets`: what the Studio switch "force" asks of it. ]]
Secrets.force = nil :: ((kind: string) -> ())?

--[[ The prize for every secret: the title, worn at once, and the trail.
     Each given only where it is missing, so it can be called again. ]]
local function crown(player: Player)
	local profile = PlayerData.get(player)
	if not profile or not SecretRules.all(profile.secrets) then
		return
	end
	local title = SecretsConfig.title
	if SeasonConfig.titles[title] and not profile.titles[title] then
		profile.titles[title] = true
		profile.title = title
		player:SetAttribute(Season.TITLE, title)
		PlayerData.touch(player)
		toast:FireClient(player, "EVERY SECRET FOUND! YOU ARE A SECRET KEEPER", 0)
		log.info("%s has found every secret", player.Name)
	end
	Wallet.grantTrail(player, SecretsConfig.trail)
	Wallet.send(player)
end

--[[ `player` has found `key`: marked and saved, then its first find's
     gems and the toast with the count, then the prize if it was the last.
     Returns whether it was new. ]]
function Secrets.found(player: Player, key: string): boolean
	local profile = PlayerData.get(player)
	if not profile or not SecretRules.isKey(key) or profile.secrets[key] then
		return false
	end
	profile.secrets[key] = true
	PlayerData.touch(player)
	local secret = (SecretsConfig.secrets :: any)[key] :: SecretsConfig.Secret
	local gems = SecretsConfig.firstFind
	Wallet.addGems(player, gems, "Secret", key)
	toast:FireClient(
		player,
		string.format(
			"SECRET FOUND! %s (%d/%d)",
			secret.name,
			SecretRules.count(profile.secrets),
			#SecretsConfig.order
		),
		gems
	)
	log.info("%s found the secret %s", player.Name, key)
	crown(player)
	Wallet.send(player)
	return true
end

--[[ A daily secret's turn: true, and today marked, if it has not paid
     today; false if it has. ]]
function Secrets.daily(player: Player, key: string): boolean
	local profile = PlayerData.get(player)
	if not profile then
		return false
	end
	local today = Rewards.today(player)
	if not SecretRules.dailyOpen(profile.secretDays[key], today) then
		return false
	end
	profile.secretDays[key] = today
	PlayerData.touch(player)
	return true
end

--[[ Whether `player` has found `key`. ]]
function Secrets.has(player: Player, key: string): boolean
	local profile = PlayerData.get(player)
	return profile ~= nil and profile.secrets[key] == true
end

function Secrets.start()
	PlayerData.onLoaded(crown)
	Inbound.debug(Remotes.DebugSecret, function(player: Player, action: unknown, value: unknown)
		local profile = PlayerData.get(player)
		if not profile then
			return
		end
		if action == "find" and type(value) == "string" then
			Secrets.found(player, value)
		elseif action == "reset" then
			profile.secrets = {}
			profile.secretDays = {}
			PlayerData.touch(player)
			Wallet.send(player)
		elseif action == "force" and type(value) == "string" then
			local force = Secrets.force
			if force then
				force(value)
			end
		end
	end)
end

return Secrets
