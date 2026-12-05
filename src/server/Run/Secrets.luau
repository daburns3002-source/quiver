--!strict
--[[
	The run's four secrets (`Config/Secrets`): the cracked rock, the hidden
	chest, the gold rush and the Golden Bloblin.

	Stepped by `Main`'s loop just before `RoomController.step`, so it stands
	still whenever the run does (a card screen, a boss's banner), and read
	off `RoomController.phase`: a fight beginning rolls its secrets
	(`SecretRules.roll`, nothing in the tutorial, the sandbox or a boss's
	fight), and half a second in, once its enemies are in, puts down a rock
	or a chest and starts a gold rush; a fight won lets the Golden Bloblin
	out and pays the gold rush.

	The rock, the chest and the Bloblin are enemies of their own
	(`EnemyConfig.secret`), so a hit, its flash and a death are the enemy
	manager's as ever. What this adds is what one breaking pays: told apart
	from a room being cleared away by the enemy folder it was spawned into
	(`EnemyManager.init` makes a new one for each room). What each pays goes
	to everyone in the run, as kill coins do: coins through
	`RunSession.payEarned` (flying from where it broke), gems through the
	wallet, and each player's first find through `Data/Secrets`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arena = require(script.Parent.Parent.Arena.Arena)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local CurrentStage = require(ReplicatedStorage.Shared.Util.CurrentStage)
local DataSecrets = require(script.Parent.Parent.Data.Secrets)
local EnemyDesigns = require(ReplicatedStorage.Shared.Config.EnemyDesigns)
local EnemyManager = require(script.Parent.Parent.Enemies.EnemyManager)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Rewards = require(script.Parent.Parent.Data.Rewards)
local RoomController = require(script.Parent.RoomController)
local RunSession = require(script.Parent.RunSession)
local SecretRules = require(ReplicatedStorage.Shared.Util.SecretRules)
local SecretsConfig = require(ReplicatedStorage.Shared.Config.Secrets)
local Wallet = require(script.Parent.Parent.Data.Wallet)

local log = Log.forTag("Secrets")

local fx = Remotes.event(Remotes.SecretFx)
local toast = Remotes.event(Remotes.RewardToast)

type Kind = "Rock" | "Chest" | "Bloblin"

type Prop = {
	kind: Kind,
	model: Model,
	--[[ The enemy folder it was spawned into: gone from a different one,
	     its room was cleared away; from the same one, it broke. ]]
	folder: Instance?,
	--[[ Where it last stood. ]]
	at: Vector3,
	--[[ The Bloblin's seconds left to run. ]]
	left: number,
}

local Secrets = {}

local random = Random.new()
local lastState = "Lobby"
local lastProgress = 0
local roll: SecretRules.Roll? = nil
--[[ Seconds (of a running world) until this fight's secrets go down. ]]
local placeIn: number? = nil
local bossFight = false
local props: { Prop } = {}
--[[ This fight's gold rush: the enemies made gold, counted, and each
     tinted part's own colour and its gold. ]]
type Rush = {
	seen: { [Model]: boolean },
	kills: number,
	parts: { [BasePart]: { own: Color3, gold: Color3 } },
}
local rush: Rush? = nil
--[[ Studio's "force": kinds put into the next fight whatever it rolls. ]]
local forced: { [string]: boolean } = {}

local PLACE_AFTER = 0.5

--[[ The enemies standing in this room's folder, arriving ones too. ]]
local function standing(): { Model }
	local out = {}
	local folder = EnemyManager.folder()
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") then
				table.insert(out, child)
			end
		end
	end
	return out
end

local function bossHere(): boolean
	for _, model in standing() do
		if EnemyManager.isBoss(model) then
			return true
		end
	end
	return false
end

--[[ Everything this fight put down is taken away, without paying. ]]
local function reset()
	for _, prop in props do
		if prop.model.Parent then
			EnemyManager.removeSecret(prop.model)
		end
	end
	table.clear(props)
	rush = nil
	roll = nil
	placeIn = nil
	bossFight = false
end

--[[ A spot on the open floor: clear of cover by `clear`, `fromPlayers`
     studs from every player at least, and clear of the spawn, the door
     and the room's enemies. Nil if none of a few tries is. ]]
local function openSpot(config: Balance.EnemyConfig, clear: number, fromPlayers: number): Vector3?
	local half = Arena.halfSize()
	local spawnAt = Balance.Arena.spawnPosition
	local door = Balance.Run.doorOffset
	local others = standing()
	for _ = 1, 40 do
		local x = random:NextNumber(-half.X + 4, half.X - 4)
		local z = random:NextNumber(-half.Y + 9, half.Y - 10)
		local point = Vector3.new(x, config.hitboxSize.Y / 2, z)
		local flat = Vector2.new(x, z)
		local ok = Arena.isClear(point, clear)
			and (flat - Vector2.new(spawnAt.X, spawnAt.Z)).Magnitude > 10
			and (flat - door).Magnitude > 8
		if ok then
			for _, session in RunSession.all() do
				local root = session.root
				if
					root
					and (Vector2.new(root.Position.X, root.Position.Z) - flat).Magnitude
						< fromPlayers
				then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, model in others do
				local pivot = model:GetPivot().Position
				if (Vector2.new(pivot.X, pivot.Z) - flat).Magnitude < 5 then
					ok = false
					break
				end
			end
		end
		if ok then
			return point
		end
	end
	return nil
end

local function put(kind: Kind, config: Balance.EnemyConfig, at: Vector3, yaw: number)
	local model = EnemyManager.spawn(config, nil, at)
	if not model then
		return
	end
	model:PivotTo(CFrame.new(at) * CFrame.Angles(0, yaw, 0))
	--[[ A rock or a chest is solid to walk into; the Bloblin, like every
	     enemy, is not. ]]
	local hitbox = model.PrimaryPart
	if hitbox and kind ~= "Bloblin" then
		hitbox.CanCollide = true
	end
	local spawnedIn: Instance? = EnemyManager.folder()
	table.insert(props, {
		kind = kind,
		model = model,
		folder = spawnedIn,
		at = at,
		left = SecretsConfig.bloblinEscape,
	})
	log.info("a secret %s at %.0f, %.0f", kind, at.X, at.Z)
end

local function putRock()
	local config = SecretsConfig.rock
	local at = openSpot(config, SecretsConfig.rockClear, 6)
	if at then
		put("Rock", config, at, random:NextInteger(0, 3) * math.pi / 2)
	end
end

--[[ Against a side wall, in from it by `chestIn`, part way along it,
     facing into the room. ]]
local function putChest()
	local config = SecretsConfig.chest
	local half = Arena.halfSize()
	local side = if random:NextNumber() < 0.5 then -1 else 1
	for _ = 1, 12 do
		local along = random:NextNumber(SecretsConfig.chestAlong.Min, SecretsConfig.chestAlong.Max)
		local x = side * (half.X - SecretsConfig.chestIn)
		local z = along * (half.Y - 4)
		local at = Vector3.new(x, config.hitboxSize.Y / 2, z)
		if Arena.isClear(at, 1.3) then
			-- its front (-Z as built) turned to face the room's middle
			put("Chest", config, at, if side < 0 then -math.pi / 2 else math.pi / 2)
			return
		end
	end
end

local function goldOver(going: Rush, model: Model)
	local tint = SecretsConfig.rushTint
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute(EnemyDesigns.TintTag) then
			local gold = part.Color:Lerp(tint, SecretsConfig.rushMix)
			going.parts[part] = { own = part.Color, gold = gold }
			part.Color = gold
		end
	end
	model:SetAttribute("GoldRush", true)
end

--[[ Each enemy of a gold rush's fight, as it appears (splits too). ]]
local function watchRush()
	local going = rush
	if not going then
		return
	end
	for _, model in standing() do
		if going.seen[model] or EnemyManager.isBoss(model) then
			continue
		end
		local secret = false
		for _, prop in props do
			secret = secret or prop.model == model
		end
		if secret then
			continue
		end
		going.seen[model] = true
		going.kills += 1
		goldOver(going, model)
	end
	--[[ A wind-up's tell ends by putting the design's colours back
	     (`EnemyModel.restore`): gold again, whenever a part is its own. ]]
	for part, colours in going.parts do
		if not part.Parent then
			going.parts[part] = nil
		elseif part.Color == colours.own then
			part.Color = colours.gold
		end
	end
end

local function findAll(key: string)
	for _, session in RunSession.all() do
		DataSecrets.found(session.player, key)
	end
end

--[[ A chest's coins and gems for everyone, coins flying from `at`. ]]
local function payChest(prize: { clearShare: number, gems: number }, at: Vector3, words: string)
	local coins = SecretRules.prizeCoins(RunSession.areaPay().clearCoins, prize.clearShare)
	for _, session in RunSession.all() do
		RunSession.payEarned(session, coins, at)
		Wallet.addGems(session.player, prize.gems, "Secret")
		toast:FireClient(session.player, words, prize.gems)
	end
end

local function broke(prop: Prop)
	if prop.kind == "Rock" then
		fx:FireAllClients("Rock", prop.at)
		findAll("CrackedRock")
		payChest(SecretsConfig.rockPrize, prop.at, "TREASURE IN THE ROCK!")
	elseif prop.kind == "Chest" then
		fx:FireAllClients("Chest", prop.at)
		findAll("HiddenChest")
		payChest(SecretsConfig.chestPrize, prop.at, "HIDDEN TREASURE!")
	else
		fx:FireAllClients("Caught", prop.at)
		findAll("GoldenBloblin")
		for _, session in RunSession.all() do
			Wallet.addGems(session.player, SecretsConfig.bloblinGems, "Secret", "GoldenBloblin")
			toast:FireClient(session.player, "GOLDEN BLOBLIN CAUGHT!", SecretsConfig.bloblinGems)
		end
	end
	log.info("the secret %s broke", prop.kind)
end

local function watchProps(deltaTime: number)
	local folder = EnemyManager.folder()
	for index = #props, 1, -1 do
		local prop = props[index]
		if not prop.model.Parent then
			table.remove(props, index)
			if folder == prop.folder then
				broke(prop)
			end
			continue
		end
		if prop.kind ~= "Bloblin" then
			continue
		end
		prop.at = EnemyManager.positions()[prop.model] or prop.model:GetPivot().Position
		prop.left -= deltaTime
		if prop.left <= 0 then
			table.remove(props, index)
			EnemyManager.removeSecret(prop.model)
			fx:FireAllClients("Escaped", prop.at)
			log.info("the Golden Bloblin got away")
		end
	end
end

local function begin(real: boolean)
	reset()
	local stage = CurrentStage.config()
	local eligible = real and SecretRules.eligible(stage.mode, stage.tutorial, false)
	local rolled = SecretRules.roll(random, eligible)
	local mine: SecretRules.Roll = {
		rock = rolled.rock or (real and forced.Rock == true),
		chest = rolled.chest or (real and forced.Chest == true),
		rush = rolled.rush or (real and forced.Rush == true),
		bloblin = rolled.bloblin or (real and forced.Bloblin == true),
	}
	table.clear(forced)
	roll = mine
	placeIn = PLACE_AFTER
end

--[[ Half a second in, with the fight's enemies in: none in a boss's. ]]
local function place()
	local rolled = roll
	if not rolled then
		return
	end
	if bossHere() then
		bossFight = true
		return
	end
	if rolled.rock then
		putRock()
	elseif rolled.chest then
		putChest()
	end
	if rolled.rush then
		rush = { seen = {}, kills = 0, parts = {} }
		watchRush()
		fx:FireAllClients("Rush", Vector3.zero)
		for _, session in RunSession.all() do
			Rewards.say(session.player, "GOLD RUSH!")
		end
	end
end

local function won()
	local going = rush
	if going then
		rush = nil
		local extra = SecretRules.rushExtra(going.kills, RunSession.areaPay().killCoins)
		for _, session in RunSession.all() do
			RunSession.payEarned(session, extra)
		end
		findAll("GoldRush")
		log.info("a gold rush of %d kills paid %d more coins each", going.kills, extra)
	end
	local rolled = roll
	if rolled and rolled.bloblin and not bossFight and placeIn == nil then
		local at = openSpot(SecretsConfig.bloblin, 2, 9)
		if at then
			put("Bloblin", SecretsConfig.bloblin, at, random:NextNumber(0, 2 * math.pi))
			fx:FireAllClients("Bloblin", at)
		end
	end
end

function Secrets.step(deltaTime: number)
	local state, progress, real = RoomController.phase()
	if state == "Fighting" and (lastState ~= "Fighting" or progress ~= lastProgress) then
		begin(real)
	elseif lastState == "Fighting" and state == "Cleared" then
		won()
	end
	lastState, lastProgress = state, progress

	if state == "Lobby" or state == "Dead" or state == "Complete" then
		if #props > 0 or roll then
			reset()
		end
		return
	end

	local waiting = placeIn
	if waiting then
		waiting -= deltaTime
		if waiting <= 0 then
			placeIn = nil
			place()
		else
			placeIn = waiting
		end
	end
	watchRush()
	watchProps(deltaTime)
end

function Secrets.start()
	DataSecrets.force = function(kind: string)
		forced[kind] = true
		log.info("the next fight holds a %s", kind)
	end
end

return Secrets
