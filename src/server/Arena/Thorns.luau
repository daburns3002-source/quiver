--!strict
--[[
	Cover that hurts to touch (owner, 2026-12-05: "the terrain should do dmg
	in thorn wood"): in a room whose arena has `thorns`
	(`Config/ArenaModels`, Thornwood's), a player within `reach` of a cover
	box (`Arena.touchingCover`) takes `damage`, at most once every `every`
	seconds, while the fight is on. Through `RunSession.applyDamage`, so a
	dodge, a guard or the first levels' breath after a hit still count.
	Enemies are not hurt.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaModels = require(ReplicatedStorage.Shared.Config.ArenaModels)

local Arena = require(script.Parent.Arena)
local RunSession = require(script.Parent.Parent.Run.RunSession)

local Thorns = {}

local spec: ArenaModels.Thorns? = nil
--[[ When each player may be pricked again. ]]
local nextHurt: { [Player]: number } = {}

--[[ A room is built on `arena` (its `RoomConfig.arena`). ]]
function Thorns.start(arena: string?)
	local model = if arena then (ArenaModels :: any)[arena] else nil
	spec = if model then model.thorns else nil
	table.clear(nextHurt)
end

function Thorns.stop()
	spec = nil
	table.clear(nextHurt)
end

--[[ Every frame of the room: whoever touches the brambles is pricked. Held
     while the fight is not on, or a card is being picked. ]]
function Thorns.step(now: number, fighting: boolean)
	local config = spec
	if not config or not fighting or RunSession.anyChoosing() then
		return
	end
	for _, session in RunSession.all() do
		local root = session.root
		if
			session.alive
			and root
			and now >= (nextHurt[session.player] or 0)
			and Arena.touchingCover(Vector2.new(root.Position.X, root.Position.Z), config.reach)
		then
			nextHurt[session.player] = now + config.every
			RunSession.applyDamage(session, config.damage)
		end
	end
end

return Thorns
