--!strict
--[[
	The Soulstone shop, server side (`Config/SoulstoneShop`,
	`Util/SoulstoneShopRules`; owner, 2026-11-11): eggs and crates for
	Soulstones, the Endless currency; since 2026-12-02 every themed set's
	weapon too, one each (owner: "the soulstones shop should also have a
	weapon skin line").

	`Remotes.SoulstoneBuy` is a request and nothing more. Everything in it
	comes from the client, so everything is checked here against the same
	rules the screen drew from: the offer exists for this player (the egg is
	open to them, the crate has weapons for the class they play), the count
	is one a press may buy, and the Soulstones are there, taken whole or not
	at all (`Wallet.pay`). What comes out is rolled here, as a bought egg or
	crate is (`Data/Hatchery.grantMany`, `Data/EndlessPrizes.crates`), and
	the client is only told what it was (`Remotes.EndlessPrize`, floor 0).
	Asks are spaced `GAP` apart a player, as the hatchery's are.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Inbound = require(script.Parent.Parent.Net.Inbound)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SoulstoneShopRules = require(ReplicatedStorage.Shared.Util.SoulstoneShopRules)

local EndlessPrizes = require(script.Parent.EndlessPrizes)
local Hatchery = require(script.Parent.Hatchery)
local PlayerData = require(script.Parent.PlayerData)
local RunSession = require(script.Parent.Parent.Run.RunSession)
local Wallet = require(script.Parent.Wallet)

local log = Log.forTag("SoulstoneShop")

local SoulstoneShop = {}

local GAP = 0.35
local lastAsk: { [Player]: number } = {}

local function buy(player: Player, kind: unknown, key: unknown, count: unknown)
	local now = os.clock()
	if now - (lastAsk[player] or -math.huge) < GAP then
		return
	end
	lastAsk[player] = now
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	local session = RunSession.get(player)
	local class = if session then session.loadout.class else nil
	local offer = SoulstoneShopRules.find(profile.bossesBeaten, class, kind, key)
	if not offer or not SoulstoneShopRules.countAllowed(count, offer.kind) then
		return
	end
	local n = count :: number
	-- a set's weapon is sold once, as the Blacksmith sells it
	local setWeapon = if offer.kind == "Set" then offer.weapon else nil
	if offer.kind == "Set" and (not setWeapon or Wallet.owns(player, setWeapon)) then
		return
	end
	if
		not Wallet.pay(player, { soulstones = offer.price * n }, nil, "SoulstoneShop", offer.name)
	then
		return
	end
	local pets, weapons = {}, {}
	if offer.kind == "Egg" then
		pets = Hatchery.grantMany(player, offer.key, n)
	elseif setWeapon then
		weapons = { { weapon = setWeapon, new = Wallet.grantWeapon(player, setWeapon) } }
		local takeUp = EndlessPrizes.takeUp
		if takeUp then
			takeUp(player, { setWeapon })
		end
	else
		weapons = EndlessPrizes.crates(player, tonumber(offer.key) or 1, n)
	end
	log.info("%s bought %d %s for %d Soulstones", player.Name, n, offer.name, offer.price * n)
	Remotes.event(Remotes.EndlessPrize):FireClient(player, 0, `{n} x {offer.name}`, pets, weapons)
end

function SoulstoneShop.start()
	Inbound.on(Remotes.SoulstoneBuy, buy)
	-- Studio only: Soulstones to test the shop with
	Inbound.debug(Remotes.DebugSoulstones, function(player, amount)
		local profile = PlayerData.get(player)
		if not RunService:IsStudio() or not profile then
			return
		end
		if type(amount) == "number" and amount == amount then
			profile.soulstones += math.clamp(math.floor(amount), 0, 100000)
			PlayerData.touch(player)
			Wallet.send(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastAsk[player] = nil
	end)
end

return SoulstoneShop
