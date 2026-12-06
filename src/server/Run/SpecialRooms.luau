--!strict
--[[
	Special rooms in a run (`Config/SpecialRooms`): which fight of this
	level is swapped (`plan`), the room's model and what stepping on its pad
	does (`enter`, `step`), the vault's chest (`cleared`), and the curse the
	altar or the wheel leaves on the fights after (`fightStarting`).

	`Run/RoomController` calls in; nothing here moves the run on by itself.
	It only asks it to wait (`busy`, `holding`) while a wheel turns or a
	skill it owes has not been dealt.

	Everything paid is paid by the server as it happens: coins through
	`RunSession.payEarned` and gems through `Data/Wallet`, both into the
	saved profile, so a disconnect a second later loses nothing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local CurrentStage = require(ReplicatedStorage.Shared.Util.CurrentStage)
local EnemyManager = require(script.Parent.Parent.Enemies.EnemyManager)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Rewards = require(script.Parent.Parent.Data.Rewards)
local RunSession = require(script.Parent.RunSession)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialRooms)
local SpecialRoomProp = require(script.Parent.SpecialRoomProp)
local SpecialRoomRules = require(ReplicatedStorage.Shared.Util.SpecialRoomRules)
local Wallet = require(script.Parent.Parent.Data.Wallet)

local log = Log.forTag("SpecialRooms")

type Kind = SpecialConfig.Kind

type Spin = {
	player: Player,
	result: string,
	endsAt: number,
}

type Active = {
	kind: Kind,
	prop: SpecialRoomProp.Prop,
	--[[ When the next wave comes whether or not anyone has used it: a
	     Waves level's wheel, and the altar in any level. ]]
	deadline: number?,
	--[[ Who has spun the wheel. ]]
	used: { [Player]: boolean },
	--[[ The altar's curse has been taken, or the vault's chest opened. ]]
	done: boolean,
	spin: Spin?,
}

type Curse = { fights: number, rewardScale: number }

local SpecialRooms = {}

local random = Random.new()
--[[ This run's special room, if its level has one. ]]
local planned: SpecialRoomRules.Plan? = nil
local active: Active? = nil
--[[ A skill hand owed to a player, by where it came from, dealt as soon as
     no other hand is open in front of them. ]]
local owed: { [Player]: string } = {}
--[[ The curse waiting on the next fights. ]]
local curse: Curse? = nil
local cursedNow = false

local function payFor(): SpecialConfig.Pay
	local area = CurrentStage.config().area
	return (area and SpecialConfig.pay[area]) or SpecialConfig.pay.MossyGlade
end

local function setCurse(on: boolean, rewardScale: number)
	cursedNow = on
	local scale = SpecialConfig.curse
	EnemyManager.setCurse(if on then scale.health else 1, if on then scale.damage else 1)
	RunSession.setRewardScale(rewardScale)
	workspace:SetAttribute("Cursed", if on then true else nil)
end

--[[ Lays a curse on the next `fights` fights, at `rewardScale` times their
     coins and XP. A curse already waiting keeps the longer and the richer
     of the two. ]]
local function layCurse(fights: number, rewardScale: number)
	local current = curse
	if current then
		current.fights = math.max(current.fights, fights)
		current.rewardScale = math.max(current.rewardScale, rewardScale)
	else
		curse = { fights = fights, rewardScale = rewardScale }
	end
end

--[[ Forgets everything: a new stage starts clean, its curse lifted. ]]
local function reset()
	if active and active.prop.model.Parent then
		active.prop.model:Destroy()
	end
	active = nil
	planned = nil
	table.clear(owed)
	curse = nil
	setCurse(false, 1)
end

--[[
	Decides this run's special room in `stage` (`total` places, of which
	`isFight` says which are plain fights), and lifts any curse left from
	the last stage. In Studio the Workspace attributes `SpecialRoomKind`
	("Vault", "Wheel" or "Altar") and `SpecialRoomAt` (a place) force one,
	and `SpecialWheelResult` ("Card", "Coins", "Gems" or "Curse") what the
	wheel gives, for testing.
]]
function SpecialRooms.plan(stage: Balance.StageConfig, total: number, isFight: (number) -> boolean)
	reset()
	local kind: Kind? = nil
	local at: number? = nil
	if RunService:IsStudio() then
		local wanted = workspace:GetAttribute("SpecialRoomKind")
		if type(wanted) == "string" and table.find(SpecialConfig.kinds, wanted :: Kind) then
			kind = wanted :: Kind
		end
		local place = workspace:GetAttribute("SpecialRoomAt")
		if type(place) == "number" then
			at = place
		end
	end
	planned = SpecialRoomRules.plan(stage, total, isFight, random, kind, at)
	local plan = planned
	if plan then
		log.info("%s: a %s at %d of %d", stage.name, plan.kind, plan.at, total)
	end
end

--[[ The special room at place `position` of this run, if it is one. ]]
function SpecialRooms.kindAt(position: number): Kind?
	local plan = planned
	if plan and plan.at == position then
		return plan.kind
	end
	return nil
end

--[[ What the HUD calls place `position`: the special room's name, or
     `name` marked cursed while a curse is on its fight. ]]
function SpecialRooms.decorate(position: number, name: string): string
	local kind = SpecialRooms.kindAt(position)
	if kind then
		return SpecialConfig.names[kind]
	end
	return if cursedNow then `Cursed {name}` else name
end

--[[ Where in the arena the model stands: beside the line from the spawn to
     the exit, as the Angel does, on whichever side has room for it and
     its pad. ]]
local function spotFor(obstacles: { Balance.Obstacle }): Vector3
	local aside = Balance.encounterLane + 4.5
	local spawn = Balance.Arena.spawnPosition
	local function clear(point: Vector3, radius: number): boolean
		for _, obstacle in obstacles do
			local dx = math.max(math.abs(obstacle.offset.X - point.X) - obstacle.size.X / 2, 0)
			local dz = math.max(math.abs(obstacle.offset.Y - point.Z) - obstacle.size.Z / 2, 0)
			if dx * dx + dz * dz < radius * radius then
				return false
			end
		end
		return true
	end
	for _, z in { 0, -5, 5 } do
		for _, x in { aside, -aside } do
			local at = Vector3.new(x, 0, z)
			local toward = Vector3.new(spawn.X - x, 0, spawn.Z - z).Unit
			local padAt = at + toward * -SpecialConfig.pad.offset.Z
			if clear(at, 4.2) and clear(padAt, 2.6) then
				return at
			end
		end
	end
	return Vector3.new(aside, 0, 0)
end

--[[ Builds the special room `kind` into the arena standing: its model, and
     in a Waves level (`waves`) the clock the next wave waits on. ]]
function SpecialRooms.enter(
	kind: Kind,
	obstacles: { Balance.Obstacle },
	waves: boolean,
	now: number
)
	SpecialRooms.leave()
	local arena = workspace:FindFirstChild("Arena")
	if not arena then
		return
	end
	local at = spotFor(obstacles)
	local prop = SpecialRoomProp.build(arena, kind, at, Balance.Arena.spawnPosition - at)
	active = {
		kind = kind,
		prop = prop,
		deadline = if kind == "Altar"
			then now + SpecialConfig.altar.seconds
			elseif waves and kind == "Wheel" then now + SpecialConfig.waveWait
			else nil,
		used = {},
		done = false,
		spin = nil,
	}
	log.info("built the %s at %s", kind, tostring(at))
end

--[[ The room is being left: its model goes (a Waves level keeps its arena,
     so nothing else would take it down), and the last fight's curse is
     off. A curse still owed waits for the next fight (`fightStarting`). ]]
function SpecialRooms.leave()
	local current = active
	if current and current.prop.model.Parent then
		current.prop.model:Destroy()
	end
	active = nil
	if cursedNow then
		setCurse(false, 1)
	end
end

--[[ The vault's fight: its guard alone, the toughest of what the room
     would have fought, made elite. Anything else fights as it was. ]]
function SpecialRooms.fight(
	position: number,
	count: number,
	roster: { Balance.EnemyConfig }
): ({ Balance.EnemyConfig }, number, boolean)
	if SpecialRooms.kindAt(position) == "Vault" then
		local guard = SpecialRoomRules.guard(roster)
		if guard then
			return { guard }, 1, true
		end
	end
	return roster, count, false
end

--[[ A fight is about to spawn `roster`: the curse waiting, if any, falls
     on it. A boss is tuned by hand, so the curse lifts rather than fall on
     a boss fight. ]]
function SpecialRooms.fightStarting(roster: { Balance.EnemyConfig })
	local current = curse
	if not current then
		setCurse(false, 1)
		return
	end
	for _, config in roster do
		if config.boss ~= nil then
			curse = nil
			setCurse(false, 1)
			return
		end
	end
	current.fights -= 1
	if current.fights <= 0 then
		curse = nil
	end
	setCurse(true, current.rewardScale)
	log.info("this fight is cursed (rewards x%g)", current.rewardScale)
end

--[[ Tells every player in the run. ]]
local function sayToAll(line: string)
	for _, session in RunSession.all() do
		Rewards.say(session.player, line)
	end
end

local function payGems(session: RunSession.Session, gems: number)
	Wallet.addGems(session.player, gems, "SpecialRoom")
	session.stageGems += gems
end

--[[ A fight was won. In the vault, the chest opens and pays everyone:
     coins, gems, and a skill to choose. ]]
function SpecialRooms.cleared()
	local current = active
	if not current or current.kind ~= "Vault" or current.done then
		return
	end
	current.done = true
	SpecialRoomProp.open(current.prop)
	SpecialRoomProp.say(current.prop, "The chest is open!")
	local pay = payFor()
	local from = SpecialRoomProp.centre(current.prop)
	for _, session in RunSession.all() do
		RunSession.payEarned(session, pay.vaultCoins, from)
		payGems(session, pay.vaultGems)
		Rewards.say(session.player, `TREASURE! +{pay.vaultGems} gems and a free skill`)
		owed[session.player] = "Vault"
	end
	log.info("the vault's chest opened")
end

local RESULT_WORDS: { [string]: string } = {
	Card = "A free skill!",
	Coins = "Coins!",
	Gems = "Gems!",
	Curse = "Cursed! The next 2 fights are harder",
}

--[[ The wheel has stopped: `spin`'s player gets what it landed on. ]]
local function resolve(current: Active, spin: Spin)
	local session = RunSession.get(spin.player)
	SpecialRoomProp.say(current.prop, RESULT_WORDS[spin.result])
	if not session then
		return
	end
	local pay = payFor()
	if spin.result == "Card" then
		owed[spin.player] = "Wheel"
		Rewards.say(spin.player, "FORTUNE! A free skill")
	elseif spin.result == "Coins" then
		RunSession.payEarned(session, pay.wheelCoins, SpecialRoomProp.centre(current.prop))
		Rewards.say(spin.player, "FORTUNE! Coins")
	elseif spin.result == "Gems" then
		payGems(session, pay.wheelGems)
		Rewards.say(spin.player, `FORTUNE! +{pay.wheelGems} gems`)
	else
		layCurse(SpecialConfig.wheel.curseFights, 1)
		sayToAll("CURSED! The next 2 fights are harder")
	end
	log.info("%s spun the wheel: %s", spin.player.Name, spin.result)
end

--[[ Everyone alive has had what the room offers: the wheel spun by each,
     the altar's curse taken. ]]
local function allDone(current: Active): boolean
	if current.kind == "Altar" or current.kind == "Vault" then
		return current.done
	end
	for _, session in RunSession.all() do
		if session.alive and not current.used[session.player] then
			return false
		end
	end
	return true
end

local function onPad(current: Active, now: number)
	local padAt = current.prop.padAt
	if not padAt or current.spin then
		return
	end
	local reach = SpecialConfig.pad.radius
	for _, session in RunSession.all() do
		local body = session.root
		if session.alive and body then
			local flat = Vector2.new(body.Position.X - padAt.X, body.Position.Z - padAt.Z)
			if flat.Magnitude <= reach then
				if current.kind == "Wheel" and not current.used[session.player] then
					current.used[session.player] = true
					local wheel = SpecialConfig.wheel
					local result = SpecialRoomRules.roll(random)
					-- Studio's test attribute picks the result
					local forced = workspace:GetAttribute("SpecialWheelResult")
					if
						RunService:IsStudio()
						and type(forced) == "string"
						and wheel.weights[forced] ~= nil
					then
						result = forced
					end
					local slice = SpecialRoomRules.sliceFor(result, random)
					local target = SpecialRoomRules.spinTo(
						slice,
						#wheel.slices,
						wheel.turns,
						current.prop.angle
					)
					SpecialRoomProp.spin(current.prop, target, wheel.spinSeconds)
					SpecialRoomProp.say(current.prop, "Spinning...")
					current.spin = {
						player = session.player,
						result = result,
						endsAt = now + wheel.spinSeconds + 0.3,
					}
					return
				elseif current.kind == "Altar" and not current.done then
					current.done = true
					local altar = SpecialConfig.altar
					layCurse(altar.curseFights, altar.rewardScale)
					SpecialRoomProp.flare(current.prop)
					SpecialRoomProp.say(current.prop, "Cursed! Next fight: 2x coins and XP")
					sayToAll("CURSED! The next fight is harder: 2x coins and XP")
					log.info("%s took the altar's curse", session.player.Name)
					return
				end
			end
		end
	end
end

--[[ Every frame the world is not held: hands owed, the wheel stopping,
     pads stepped on, and a Waves level's clock. ]]
function SpecialRooms.step(now: number)
	for player, source in owed do
		local session = RunSession.get(player)
		if not session or not session.alive then
			owed[player] = nil
		elseif session.loadout.offer == nil then
			owed[player] = nil
			RunSession.offerGift(session, source, SpecialConfig.cards)
		end
	end

	local current = active
	if not current then
		return
	end
	if not current.prop.model.Parent then
		active = nil
		return
	end

	local spin = current.spin
	if spin and now >= spin.endsAt then
		current.spin = nil
		resolve(current, spin)
	end

	onPad(current, now)

	if current.prop.pad and allDone(current) and not current.spin then
		SpecialRoomProp.spend(current.prop)
		current.prop.pad = nil
		current.prop.padAt = nil
	end

	local deadline = current.deadline
	if deadline then
		if allDone(current) and not current.spin then
			deadline = math.min(deadline, now + SpecialConfig.doneWait)
			current.deadline = deadline
			SpecialRoomProp.tick(current.prop, nil)
		elseif current.prop.pad and not current.spin then
			local left = math.max(0, math.ceil(deadline - now))
			if current.kind == "Altar" then
				-- its own clock over the sign counts down
				SpecialRoomProp.tick(current.prop, left)
			else
				SpecialRoomProp.say(current.prop, `{SpecialConfig.signs[current.kind][2]} ({left})`)
			end
		end
	end
end

--[[ Whether the altar's time is up (`SpecialConfig.altar.seconds`): a Rooms
     level then goes on to its next room without waiting at the door, as a
     Waves level goes on to its next wave (`holding`). ]]
function SpecialRooms.timeUp(now: number): boolean
	local current = active
	return current ~= nil
		and current.kind == "Altar"
		and current.deadline ~= nil
		and now >= current.deadline
		and not SpecialRooms.busy()
end

--[[ Whether the run must wait before the next room: a wheel is turning, or
     a skill is owed and not yet dealt. ]]
function SpecialRooms.busy(): boolean
	local current = active
	return (current ~= nil and current.spin ~= nil) or next(owed) ~= nil
end

--[[ Whether a Waves level's special wave is still waiting for its players. ]]
function SpecialRooms.holding(now: number): boolean
	if SpecialRooms.busy() then
		return true
	end
	local current = active
	return current ~= nil and current.deadline ~= nil and now < current.deadline
end

return SpecialRooms
