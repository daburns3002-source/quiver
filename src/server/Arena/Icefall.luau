--!strict
--[[
	Frostpeak Pass's Icefall rooms (docs/FROSTPEAK-PASS.md, Levels: from
	6-6 on, one fight in three, `Balance.RoomConfig.icefall`). Every
	`Balance.Icefall.every` seconds of the fight `count` icicles fall: one
	on a living player, the rest on spots round the room. Each is a ring on
	the floor for `warn` seconds first (`Remotes.EnemyTelegraph`
	"IcicleTell", drawn as Rimeheart's are), then it lands and hurts whoever
	is still inside it. Enemies are not hurt.

	`Run/RoomController` starts it as a room goes live, steps it while the
	fight is on and stops it when the room is cleared away, as it does the
	Windswept Cliffs' gusts (`Arena/WindGusts`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arena = require(script.Parent.Arena)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RunSession = require(script.Parent.Parent.Run.RunSession)

local Icefall = {}

local telegraph = Remotes.event(Remotes.EnemyTelegraph)

--[[ Studs a player's body reaches out from its centre. ]]
local PLAYER_REACH = 1

type Falling = { at: Vector3, landsAt: number }

local on = false
local nextAt = 0
local falling: { Falling } = {}
local random = Random.new()

--[[ A room goes live at `now`: icicles if it is an Icefall room. ]]
function Icefall.start(icefall: boolean, now: number)
	on = icefall
	nextAt = now + Balance.Icefall.every
	table.clear(falling)
end

function Icefall.stop()
	on = false
	table.clear(falling)
end

--[[ How many icicles are in the air (for the specs). ]]
function Icefall.pending(): number
	return #falling
end

--[[ Where a volley of `count` lands: the first on `target`, the rest on
     spots inside the room at least two rings apart from each other and
     from it. Pure, for the spec. ]]
function Icefall.spots(
	count: number,
	target: Vector3?,
	half: Vector2,
	radius: number,
	rng: Random
): { Vector3 }
	local out: { Vector3 } = {}
	if target then
		table.insert(out, Vector3.new(target.X, 0, target.Z))
	end
	local tries = 0
	while #out < count and tries < 200 do
		tries += 1
		local spot = Vector3.new(
			rng:NextNumber(-half.X + radius, half.X - radius),
			0,
			rng:NextNumber(-half.Y + radius, half.Y - radius)
		)
		local clear = true
		for _, other in out do
			if (other - spot).Magnitude < radius * 2 then
				clear = false
				break
			end
		end
		if clear then
			table.insert(out, spot)
		end
	end
	return out
end

function Icefall.step(now: number, fighting: boolean)
	if not on then
		return
	end
	local config = Balance.Icefall

	for index = #falling, 1, -1 do
		local icicle = falling[index]
		if now < icicle.landsAt then
			continue
		end
		table.remove(falling, index)
		telegraph:FireAllClients(
			icicle.at,
			Vector3.zAxis,
			Balance.Telegraph.shockDuration,
			"Icicle",
			config.radius
		)
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local away =
				Vector3.new(root.Position.X - icicle.at.X, 0, root.Position.Z - icicle.at.Z)
			if away.Magnitude <= config.radius + PLAYER_REACH then
				RunSession.applyDamage(session, config.damage)
			end
		end
	end

	--[[ Held while the fight is not on (a card being picked, the room
	     cleared): nothing is marked for a player who cannot move. What is
	     already falling still lands; its ring was a fair warning. ]]
	if not fighting or RunSession.anyChoosing() then
		nextAt = math.max(nextAt, now + config.warn)
		return
	end
	if now < nextAt then
		return
	end
	nextAt = now + config.every

	local living: { Vector3 } = {}
	for _, session in RunSession.all() do
		if session.alive and session.root then
			table.insert(living, session.root.Position)
		end
	end
	local target = if #living > 0 then living[random:NextInteger(1, #living)] else nil
	for _, spot in Icefall.spots(config.count, target, Arena.halfSize(), config.radius, random) do
		table.insert(falling, { at = spot, landsAt = now + config.warn })
		telegraph:FireAllClients(spot, Vector3.zAxis, config.warn, "IcicleTell", config.radius)
	end
end

return Icefall
