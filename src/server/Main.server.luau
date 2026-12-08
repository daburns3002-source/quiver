--!strict
--[[
	Server entry point.

	Builds the Phase 1 room, binds a run session per player, and drives the
	three systems from one loop so their order is explicit rather than emergent:

		enemies move and swing
		players fire
		projectiles travel and resolve

	Projectiles step last so a shot fired this frame starts from where the
	player actually is, and an enemy that moved this frame is where the raycast
	expects it.
]]

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

--[[ Whatever a publish from Studio left saved in Workspace goes before the
     game builds its own world (`Util/WorldSweep`): previews and imports
     posed at the origin stood in the middle of every arena (2026-11-20). ]]
do
	local WorldSweep = require(script.Parent.Util.WorldSweep)
	local removed = WorldSweep.sweep(Workspace)
	if #removed > 0 then
		warn(
			string.format(
				"[WorldSweep] removed %d saved Workspace instances: %s",
				#removed,
				table.concat(removed, ", ", 1, math.min(#removed, 12))
			)
		)
	end
	--[[ In a live server only the repo's own scripts and Roblox's
	     (`WorldSweep.ROBLOX_OWN`: footsteps, camera, animations) run: a test
	     autopilot or any other script left in Studio when it was published
	     goes before a player joins. Studio keeps its test scripts. ]]
	if not RunService:IsStudio() then
		local StarterPlayer = game:GetService("StarterPlayer")
		local scripts = WorldSweep.only({
			[game:GetService("ServerScriptService")] = { Server = true, ServerPackages = true },
			[StarterPlayer:WaitForChild("StarterPlayerScripts")] = { Client = true },
			[StarterPlayer:WaitForChild("StarterCharacterScripts")] = {},
			[game:GetService("StarterGui")] = {},
			[game:GetService("ReplicatedFirst")] = { Loading = true },
		})
		if #scripts > 0 then
			warn("[WorldSweep] removed scripts left in the place: " .. table.concat(scripts, ", "))
		end
	end
end

--[[ Every remote, before anything else loads or builds: a client waits only
     so long for one, and the lobby's meshes keep a fresh live server busy
     for longer than that (`Net/Remotes.createAll`). ]]
require(ReplicatedStorage.Shared.Net.Remotes).createAll()

local Abilities = require(ReplicatedStorage.Shared.Config.Abilities)
local Analytics = require(script.Parent.Data.Analytics)
local AreaStrikes = require(script.Parent.Combat.AreaStrikes)
local Arena = require(script.Parent.Arena.Arena)
local AssassinUpgrades = require(script.Parent.Combat.AssassinUpgrades)
local Atmosphere = require(script.Parent.Arena.Atmosphere)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Boosts = require(script.Parent.Data.Boosts)
local Burning = require(script.Parent.Combat.Burning)
local ClassList = require(ReplicatedStorage.Shared.Util.ClassList)
local ClassUpgrades = require(script.Parent.Combat.ClassUpgrades)
local Classes = require(ReplicatedStorage.Shared.Config.Classes)
local Codes = require(script.Parent.Data.Codes)
local DailyRun = require(script.Parent.Run.DailyRun)
local DashCut = require(ReplicatedStorage.Shared.Combat.DashCut)
local EndlessLeaderboard = require(script.Parent.Run.EndlessLeaderboard)
local EnemyFiring = require(script.Parent.Combat.EnemyFiring)
local EnemyManager = require(script.Parent.Enemies.EnemyManager)
local EnemyModel = require(script.Parent.Enemies.EnemyModel)
local Favourite = require(script.Parent.Data.Favourite)
local FiringSystem = require(script.Parent.Combat.FiringSystem)
local FreeChest = require(script.Parent.Data.FreeChest)
local Game = require(ReplicatedStorage.Shared.Config.Game)
local Hatchery = require(script.Parent.Data.Hatchery)
local HeldWeapon = require(script.Parent.Combat.HeldWeapon)
local Inbound = require(script.Parent.Net.Inbound)
local Invites = require(script.Parent.Data.Invites)
local LastPicks = require(script.Parent.Data.LastPicks)
local LevelUnlocks = require(ReplicatedStorage.Shared.Util.LevelUnlocks)
local LikeGoal = require(script.Parent.Data.LikeGoal)
local Lobby = require(script.Parent.Run.Lobby)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Luck = require(script.Parent.Data.Luck)
local MeleeSystem = require(script.Parent.Combat.MeleeSystem)
local Notify = require(script.Parent.Data.Notify)
local Party = require(script.Parent.Run.Party)
local Passes = require(script.Parent.Data.Passes)
local PetCombat = require(script.Parent.Combat.PetCombat)
local PetCombatConfig = require(ReplicatedStorage.Shared.Config.PetCombat)
local PetPreview = require(script.Parent.Dev.PetPreview)
local PlayPortal = require(ReplicatedStorage.Shared.Util.PlayPortal)
local PlayerData = require(script.Parent.Data.PlayerData)
local PlayerSettings = require(script.Parent.Data.Settings)
local Policy = require(script.Parent.Data.Policy)
local Premium = require(script.Parent.Data.Premium)
local ProjectileSystem = require(script.Parent.Combat.ProjectileSystem)
local Purchases = require(script.Parent.Data.Purchases)
local QuestChest = require(script.Parent.Data.QuestChest)
local Remotes = require(game:GetService("ReplicatedStorage").Shared.Net.Remotes)
local Rewards = require(script.Parent.Data.Rewards)
local RoomController = require(script.Parent.Run.RoomController)
local RunSecrets = require(script.Parent.Run.Secrets)
local RunSession = require(script.Parent.Run.RunSession)
local Sandbox = require(ReplicatedStorage.Shared.Config.Sandbox)
local Season = require(script.Parent.Data.Season)
local Secrets = require(script.Parent.Data.Secrets)
local Shoutouts = require(script.Parent.Data.Shoutouts)
local SoulLink = require(script.Parent.Combat.SoulLink)
local SoulstoneShop = require(script.Parent.Data.SoulstoneShop)
local StageAssets = require(script.Parent.Run.StageAssets)
local StoryLeaderboard = require(script.Parent.Run.StoryLeaderboard)
local TipRules = require(ReplicatedStorage.Shared.Util.TipRules)
local TrailsServer = require(script.Parent.Data.Trails)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local UpgradeEffects = require(script.Parent.Fx.UpgradeEffects)
local VictoryChests = require(script.Parent.Run.VictoryChests)
local Wallet = require(script.Parent.Data.Wallet)
local WeaponShop = require(script.Parent.Data.Shop)
local WeeklyTournament = require(script.Parent.Run.WeeklyTournament)

local log = Log.forTag("Server")

--[[ Seconds BEGIN ADVENTURE's end waits for a profile still loading, to
     know whether the tutorial is owed. ]]
local PROFILE_WAIT = 8

log.info("%s v%s booting", Game.Name, Game.Version)

--[[ Saved data first, so a profile is loading while everything else boots;
     each player is told their wallet once it is in. ]]
PlayerData.onLoaded(Wallet.send)
-- a golden weapon a saved class level has earned and the profile lacks
PlayerData.onLoaded(function(player)
	Wallet.settleClassWeapons(player)
end)
PlayerData.start()
Analytics.start()
Policy.start()
Boosts.start()
WeaponShop.start()
Hatchery.start()
SoulstoneShop.start()
PlayerSettings.start()
LastPicks.start()
Rewards.start()
-- the experience notifications: the opt-in question, and the queue
Notify.start()
QuestChest.start()
Premium.start()
Invites.start()
-- the season pass: its XP hears Rewards.note (`Config/Season`)
Season.start()
-- the CODES box, the favourite prompt and the hatch shout-outs (2026-11-18)
Codes.start()
-- the secrets' finds and Studio switch, and the run's four (`Config/Secrets`)
Secrets.start()
RunSecrets.start()
LikeGoal.start()
Favourite.start()
-- the FREE CHEST and the lucky opens it gives (`Config/FreeChest`)
Luck.start()
FreeChest.start()
Shoutouts.start()
VictoryChests.start()
TrailsServer.start()
--[[ Robux: passes checked as players join, receipts granted once
     (`Config/RobuxStore`). The revive is the run's to apply. ]]
Passes.start()
Purchases.revive = {
	can = RoomController.canRevive,
	early = RoomController.reviveEarly,
	apply = RoomController.revive,
	hold = RoomController.holdForRevive,
	release = RoomController.releaseRevive,
}
Purchases.start()
--[[ The pets' models, for every player's pets at heel (`Fx/PetPreview`),
     are built with the rest of what this server fetches, below. ]]

--[[
	Where Roblox drops a character on join and on respawn.

	Reads the same `spawnPosition` the run controller uses when it moves
	players into a new room, so arriving and advancing put you in the same
	place. Two sources of truth for "the start of a room" would drift the first
	time either moved.
]]
local function buildSpawn(parent: Instance)
	local existing = parent:FindFirstChild("ArenaSpawn")
	if existing then
		existing:Destroy()
	end

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "ArenaSpawn"
	spawnLocation.Size = Vector3.new(8, 1, 8)
	spawnLocation.Position = Balance.Arena.spawnPosition
	spawnLocation.Anchored = true
	spawnLocation.CanCollide = false
	spawnLocation.CastShadow = false
	spawnLocation.Transparency = 1
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Parent = parent
end

buildSpawn(workspace)

--[[
	The first player into a new server arrives while it is still loading its
	meshes and building the lobby, and their body spawns on the arena's spawn
	pad, over nothing. It fell for as long as that took (to y -480 in a
	2026-11-11 Studio playtest, 20 studs short of the height Roblox destroys
	a fallen body at) before `onCharacterAdded` could put it in the lobby.
	So until then every body is held where it spawned.
]]
local held: { BasePart } = {}
local holding = true
local function holdWhileLoading(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if holding and root and root:IsA("BasePart") then
		root.Anchored = true
		table.insert(held, root)
	end
end
local function watchArrival(player: Player)
	player.CharacterAdded:Connect(holdWhileLoading)
	if player.Character then
		task.spawn(holdWhileLoading, player.Character)
	end
end
local arrivals = Players.PlayerAdded:Connect(watchArrival)
for _, player in Players:GetPlayers() do
	watchArrival(player)
end

--[[ A hit taken charges Counter Strike (`Combat/ClassUpgrades`) and
     empties the Token Daggers' Combo Counter (`Combat/AssassinUpgrades`). ]]
RunSession.onHurt = function(session)
	ClassUpgrades.onHurt(session)
	AssassinUpgrades.onHurt(session)
end
--[[ Thornfall's arrows, Prismatic Burst's shards, Vengeful Spirit's sword and
     Time Dilation's field all rise out of an enemy this player killed. ]]
RunSession.onKillAt = ClassUpgrades.onKillAt
-- where a shot of a player's own volley landed (Pin Down, Siphon, Rune Circle ...)
ProjectileSystem.onPlayerHit = ClassUpgrades.onShotLanded

--[[ The run controller owns the arena now: it builds a room on entry, so
     there is nothing to build here. ]]
RunSession.onDeath = function()
	RoomController.onPlayerDied()
end

RunSession.onRevive = function(_session, position: Vector3)
	ProjectileSystem.clearEnemyShotsNear(position, Balance.Revive.clearRadius)
end

RunSession.onShellBlock = PetCombat.shellBlocked

Atmosphere.apply()

--[[
	What this server fetches, and in what order (2026-11-29,
	`docs/PERFORMANCE.md`; owner: "only load in necessary items so everything
	runs and loads faster"). Every server used to fetch all of the game's
	3,228 meshes and build the lobby before it let anyone in, whatever it was
	for. Now, with one cache behind every fetch (`Util/MeshTemplates`):

	- **The lobby's server** builds the lobby and lets players in. The pets,
	  the weapons and their previews, the cards' effects, and the enemies and
	  arenas it only needs if a run is played here (Studio, a tutorial that
	  could not travel) come in the background; a stage started here waits for
	  its own (`Run/StageAssets`, from `Party`).
	- **A run's own server** (`Party.isRunServer`) builds no lobby and waits
	  for nothing at boot. `Run/StageAssets` fetches its stage's arena and
	  enemies, its party's pets and the pieces they strike with as soon as
	  the party's level is known, and a hand fetches its own weapon
	  (`HeldWeapon.equip`); the cards' effects and the other stages' enemies
	  and arenas, for NEXT LEVEL, follow once that first stage is ready.
	  What only the lobby's screens show (every pet, every weapon's preview)
	  and the lobby itself are built there only if the trip back fails
	  (`Party.standIn`).
]]
local runServer = Party.isRunServer()
--[[ Told to every client: a run's server has no lobby to load for
     (`Fx/LobbyPreload`) and holds the loading screen until the run starts
     (`Main.client`). ]]
Workspace:SetAttribute("RunServer", if runServer then true else nil)
--[[ What the lobby's screens stand up: every pet (`Fx/PetPreview`, the gear
     screen), and every weapon and skin as a preview for the gear screen. ]]
local function buildPreviews()
	task.spawn(PetPreview.build)
	task.spawn(function()
		HeldWeapon.preload()
		HeldWeapon.buildPreviews()
	end)
end
--[[ Uploaded enemy and arena meshes, every stage's. ]]
local function fetchStages()
	EnemyModel.preload()
	Arena.preload()
end
if runServer then
	task.spawn(function()
		--[[ After the first stage's own meshes, or once it is plain no stage
		     is coming (the leader never arrived). ]]
		local deadline = os.clock() + 60
		while not StageAssets.ensured() and os.clock() < deadline do
			task.wait(0.25)
		end
		--[[ The cards' and bosses' effects first: the first hand is drawn
		     once the first room is cleared. The party's pets' are in already
		     (`Run/StageAssets`). ]]
		UpgradeEffects.start()
		fetchStages()
		-- fetched, not built: a lobby that has to stand in is then built at once
		Lobby.preload()
	end)
else
	-- The lobby, where players arrive after BEGIN ADVENTURE.
	Lobby.build(workspace)
	-- The upgrade cards' effects, built in the background for clients to copy.
	UpgradeEffects.start()
	buildPreviews()
	task.spawn(fetchStages)
end
RoomController.start()
-- a party's run server waits for its party (`Run/Party`)
Party.init()
-- The FARTHEST ADVENTURER board's store (`Run/StoryLeaderboard`).
StoryLeaderboard.start()
-- The HIGHEST ENDLESS FLOOR REACHED board's store (`Run/EndlessLeaderboard`).
EndlessLeaderboard.start()
-- The weekly tournament's scores and prizes (`Run/WeeklyTournament`).
WeeklyTournament.start()
-- The Daily Run's scores and prize (`Run/DailyRun`).
DailyRun.start()
--[[ The lobby's two boards, written on its faces: as the lobby is built,
     which on a run's own server is only if it has to stand in. Two and no
     more (owner, 2026-12-06: "only 2 leaderboards"): the weekly tournament
     and the Daily Run keep their stores and their prizes, with no board. ]]
local function attachBoards()
	-- written on the lobby's board, each area named as its portal is
	local face = Lobby.leaderboardFace()
	if face then
		local areaNames: { [number]: string } = {}
		for _, portal in LobbyConfig.portals do
			local levels: { number } = portal.levels or {}
			for _, stage in levels do
				if portal.name then
					-- an area of several levels names the level too
					local level = Balance.Stages[stage] and Balance.Stages[stage].level
					areaNames[stage] = if level and #levels > 1
						then `{portal.name} {level}`
						else portal.name
				end
			end
		end
		StoryLeaderboard.attach(face, areaNames)
	end
	local endless = Lobby.endlessLeaderboardFace()
	if endless then
		EndlessLeaderboard.attach(endless)
	end
end
if not runServer then
	attachBoards()
end

--[[ The weapon in the player's hand: the one `RunSession.applyLoadout`
     recorded, which a drafted card can change (the Dual Bows Mythic), or
     the class's own before any loadout has been applied. ]]
local function weaponFor(player: Player): string
	local recorded = player:GetAttribute("Weapon")
	if type(recorded) == "string" then
		return recorded
	end
	local session = RunSession.get(player)
	return Classes[if session then session.loadout.class else "Ranger"].weapon
end

--[[ The weapon in hand during a run, nothing in the lobby (owner,
     2026-10-25); and jumping in the lobby only (2026-10-26,
     `RunSession.allowJump`). Called whenever either can change. The
     player always wears their own avatar: the class armour sets were
     scrapped (owner, 2026-11-13: "scrap the models on the player
     entirely"). ]]
local function refreshWeapon(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local session = RunSession.get(player)
	if session then
		RunSession.allowJump(session, RoomController.inLobby())
	end
	if RoomController.inLobby() then
		HeldWeapon.unequip(character)
	else
		HeldWeapon.equip(character, weaponFor(player))
	end
end

--[[ Players never block each other (`docs/COOP.md`): every part of every
     character, the class body's too, is in a group that does not collide
     with itself. ]]
local PLAYERS_GROUP = "Players"
PhysicsService:RegisterCollisionGroup(PLAYERS_GROUP)
PhysicsService:CollisionGroupSetCollidable(PLAYERS_GROUP, PLAYERS_GROUP, false)

local function joinPlayersGroup(part: Instance)
	if part:IsA("BasePart") then
		part.CollisionGroup = PLAYERS_GROUP
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local session = RunSession.get(player) or RunSession.create(player)
	for _, part in character:GetDescendants() do
		joinPlayersGroup(part)
	end
	character.DescendantAdded:Connect(joinPlayersGroup)
	RunSession.bindCharacter(session, character)
	refreshWeapon(player)
	--[[ In the lobby, a new body appears on the arrival circle, behind the title
	     screen too. Left where it spawned, over the arena that is not built yet,
	     it fell into the void and died over and over until BEGIN ADVENTURE. ]]
	if RoomController.inLobby() then
		task.defer(Lobby.place, character)
	end
	--[[ Enemy projectiles raycast against player characters, so the filter has
	     to learn about each new body. Without this a respawned player is
	     invisible to every enemy shot. ]]
	ProjectileSystem.refreshFilters()
end

--[[ What comes after a fresh join's loading screen (Fable's loop review,
     2026-11-11, approved): a player who owes the tutorial is sent to its
     server at once, behind this loading screen, and sees the title and the
     story there; one who has beaten 1-1 sees the title and skips the story.
     Told to the client as `Party.ROUTE`; until then it holds its loading
     screen. A profile that never loads owes the tutorial. ]]
local function tutorialOwed(player: Player): (boolean, boolean)
	local deadline = os.clock() + PROFILE_WAIT
	while not PlayerData.get(player) and player.Parent and os.clock() < deadline do
		task.wait(0.25)
	end
	local profile = PlayerData.get(player)
	local beaten = if profile then profile.levelsBeaten else nil
	--[[ Studio's `Sandbox.forceTutorial` plays it even when the profile says
	     it is done, so a playtest can have the tutorial and the unlocked
	     areas at once (`Config/Sandbox`). Never honoured in a live server. ]]
	local forced = RunService:IsStudio() and Sandbox.forceTutorial == true
	return forced or LevelUnlocks.tutorialOwed(beaten, Tutorial.untilBeaten), forced
end

local function routeJoin(player: Player)
	local owed, forced = tutorialOwed(player)
	if not player.Parent then
		return
	end
	--[[ The story is for a first visit: whoever has won the tutorial before
	     (and so anyone who has beaten 1-1) has seen it. Studio's forced
	     tutorial is the owner's run-through from the intro, story and all. ]]
	local profile = PlayerData.get(player)
	--[[ No profile after the wait is nearly always a returning player whose
	     last server is still letting go of their save, not a new one (a new
	     player has no record to wait on). Sent to the tutorial's server
	     they sat through the story and its rooms again (found 2026-11-28,
	     the bored-player pass). The title here instead: BEGIN ADVENTURE
	     asks again, with the profile in by then (`IntroBegin`). ]]
	if owed and not forced and profile == nil then
		player:SetAttribute(Party.ROUTE, "Lobby")
		return
	end
	local seen = not forced and (not owed or (profile ~= nil and profile.tutorialDone))
	if owed and Party.canTravel() and RoomController.inLobby() then
		player:SetAttribute(Party.ROUTE, "Tutorial")
		Party.startTutorial(player, Balance.tutorialStage, true, seen)
	else
		player:SetAttribute(Party.ROUTE, if seen then "Lobby" else "Story")
	end
end

local function onPlayerAdded(player: Player)
	local session = RunSession.create(player)

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)

	player.CharacterRemoving:Connect(function()
		RunSession.unbindCharacter(session)
	end)

	--[[ A drafted card (the Dual Bows Mythic) or a class change can swap
	     the weapon mid-run. ]]
	player:GetAttributeChangedSignal("Weapon"):Connect(function()
		refreshWeapon(player)
	end)

	if player.Character then
		onCharacterAdded(player, player.Character)
	end

	if session.atTitle and not Party.isRunServer() then
		task.spawn(routeJoin, player)
	elseif not Party.isRunServer() then
		-- back from a run, or Studio's `SkipIntro`: in the lobby from the start
		RunSession.arrive(session)
	end
end

for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)

--[[ Everyone who arrived while the server loaded goes to the lobby now,
     and is let go there. ]]
local function release()
	if not holding then
		return
	end
	holding = false
	arrivals:Disconnect()
	task.defer(function()
		for _, root in held do
			local character = root.Parent
			if character and character:IsA("Model") and RoomController.inLobby() then
				Lobby.place(character)
			end
			root.Anchored = false
		end
		table.clear(held)
	end)
end
if runServer then
	--[[ A run's own server has no lobby to stand in: its party stays held on
	     the spawn pad, behind the loading screen, until the first room is
	     under it (`RoomController` puts every body at the room's start as it
	     builds one). ]]
	local started: RBXScriptConnection
	started = workspace:GetAttributeChangedSignal("InLobby"):Connect(function()
		if workspace:GetAttribute("InLobby") == false then
			started:Disconnect()
			release()
		end
	end)
	--[[ The trip back to the lobby failed, or no run could start: the lobby
	     is built here after all, and everyone put in it (`Run/Party`). ]]
	local standing = false
	Party.standIn = function()
		if not standing then
			standing = true
			Lobby.build(workspace)
			attachBoards()
			buildPreviews()
		end
		release()
		for _, session in RunSession.all() do
			local character = session.character
			if character and RoomController.inLobby() then
				Lobby.place(character)
			end
		end
	end
else
	release()
end

-- into the lobby and out of it: the weapon goes away and comes back, and the
-- golden hour comes and goes with it
local function lobbyLight()
	Atmosphere.lobby(if workspace:GetAttribute("InLobby") == true then LobbyConfig.light else nil)
end
lobbyLight()
workspace:GetAttributeChangedSignal("InLobby"):Connect(function()
	lobbyLight()
	for _, player in Players:GetPlayers() do
		refreshWeapon(player)
	end
end)

--[[
	The client picks a card.

	The only thing it is trusted with is an index into an offer this server
	sent it moments ago, and `Loadout.choose` checks even that. Anything else
	arriving here — a string, a float, an index out of range, a choice with no
	offer open — changes nothing.
]]
Inbound.on(Remotes.AbilityChosen, function(player, index)
	if typeof(index) ~= "number" then
		return
	end

	local session = RunSession.get(player)
	if not session then
		return
	end

	RunSession.chooseAbility(session, index)
end)

--[[ The client asks for a redeal. It sends nothing else: whether there is a
     hand to redeal and a reroll to spend is the server's to decide. ]]
--[[ Testing only: the next hand includes a Mythic. Honoured only when the
     game is running in Studio, so nothing a live client sends can use it. ]]
local FORCEABLE = { Mythic = true, Legendary = true }

Inbound.debug(Remotes.DebugForceMythic, function(player, rarity)
	if not RunService:IsStudio() then
		return
	end
	local wanted = if typeof(rarity) == "string" and FORCEABLE[rarity] then rarity else "Mythic"
	local session = RunSession.get(player)
	if session then
		session.loadout.forceRarity = wanted
		log.info("%s queued a %s for the next hand (Studio)", player.Name, wanted)
	end
end)

--[[ Testing only: switch class, the order fixed so the key cycles. Honoured
     only in Studio, like the Mythic key. The run's drafted skills stay; a
     skill the new class cannot be dealt keeps working if already held.
     Every class there is, one still locked on class select too: this key
     is how a class is played while it is being built. ]]
local CLASS_ORDER = ClassList.all()

Inbound.debug(Remotes.DebugNextClass, function(player)
	if not RunService:IsStudio() then
		return
	end
	local session = RunSession.get(player)
	if not session then
		return
	end
	local at = table.find(CLASS_ORDER, session.loadout.class) or 0
	local class = CLASS_ORDER[at % #CLASS_ORDER + 1]
	session.loadout.class = class
	-- the class's own weapon, not one the sandbox put in hand
	session.loadout.weapon = nil
	RunSession.applyLoadout(session)
	log.info("%s is now a %s (Studio)", player.Name, class)
end)

--[[ Testing only: one more level of a named card, within its levels.
     Honoured only in Studio, like the keys above. ]]
Inbound.debug(Remotes.DebugGrant, function(player, id)
	if not RunService:IsStudio() or typeof(id) ~= "string" then
		return
	end
	local session = RunSession.get(player)
	local ability = Abilities.byId[id]
	if not session or not ability then
		return
	end
	local counts = session.loadout.counts
	counts[id] = math.min((counts[id] or 0) + 1, #ability.levels)
	RunSession.applyLoadout(session)
	log.info("%s was granted %s (Studio)", player.Name, id)
end)

--[[ Testing only: straight into a room. Honoured only in Studio. ]]
Inbound.debug(Remotes.DebugRoom, function(player, position)
	if not RunService:IsStudio() or type(position) ~= "number" or not RunSession.get(player) then
		return
	end
	RoomController.debugEnterRoom(math.floor(position))
	log.info("%s jumped to room %d (Studio)", player.Name, math.floor(position))
end)

--[[ Testing only: a killing blow past every save (Second Wind, a pet's
     revive, a shield), for co-op's downed and revive. Studio only. ]]
Inbound.debug(Remotes.DebugDown, function(player)
	local session = RunSession.get(player)
	if not RunService:IsStudio() or not session then
		return
	end
	session.invulnerableUntil = 0
	session.guardUntil = 0
	session.dodgeChance = 0
	session.petGuard = false
	session.petCoat = 0
	session.petShelterUntil = 0
	session.secondWindUsed = true
	session.petReviveUsed = true
	session.revivesLeft = 0
	RunSession.applyDamage(session, session.maxHealth * 100)
	log.info("%s took a killing blow (Studio)", player.Name)
end)

Inbound.debug(Remotes.DebugSpawnEnemy, function(_player, name)
	if not RunService:IsStudio() or type(name) ~= "string" then
		return
	end
	--[[ `Benched` too: an enemy that is built but has no room yet (the
	     Lancer, the Hollow Fisherman) can still be fought in Studio. ]]
	local config = (Balance.Enemies :: any)[name] or (Balance.Benched :: any)[name]
	if config then
		EnemyManager.spawn(config)
	end
end)

--[[ Testing only: build the imported pets so the client can preview them
     following the player. Honoured only in Studio. ]]
Inbound.debug(Remotes.DebugPetPreview, function(player)
	if not RunService:IsStudio() then
		return
	end
	local count = PetPreview.build()
	log.info("%s previews %d pets (Studio)", player.Name, count)
end)

--[[ Testing only: the playtest sandbox (`Config/Sandbox`). In, the room
     becomes training dummies; out, the stage starts again. Honoured only in
     Studio. ]]
Inbound.debug(Remotes.DebugSandbox, function(player, on)
	if not RunService:IsStudio() or type(on) ~= "boolean" or not RunSession.get(player) then
		return
	end
	if on then
		local dummy =
			table.clone((Balance.Enemies :: any)[Sandbox.dummy.archetype]) :: Balance.EnemyConfig
		dummy.dummy = true
		dummy.health = Sandbox.dummy.health
		dummy.xpReward = 0
		RoomController.enterSandbox(dummy, Sandbox.dummy.spots)
	else
		RoomController.leaveSandbox()
	end
	log.info("%s %s the sandbox (Studio)", player.Name, if on then "entered" else "left")
end)

--[[ Testing only: hold a weapon from the sandbox's list, as its class.
     Honoured only in Studio. ]]
--[[ Testing only: the pet at heel in a run (`Config/PetCombat`), as the
     sandbox picks it, until Phase 6 brings equipping. Honoured only in
     Studio. ]]
Inbound.debug(Remotes.DebugPet, function(player, key)
	if not RunService:IsStudio() then
		return
	end
	if key == nil or (type(key) == "string" and PetCombatConfig.pets[key]) then
		player:SetAttribute("Pet", key)
		log.info("%s has %s at heel (Studio)", player.Name, tostring(key))
	end
end)

Inbound.debug(Remotes.DebugWeapon, function(player, name)
	if not RunService:IsStudio() or type(name) ~= "string" then
		return
	end
	local session = RunSession.get(player)
	if not session then
		return
	end
	for _, entry in Sandbox.weapons do
		if entry.weapon == name then
			session.loadout.class = entry.class
			session.loadout.weapon = entry.weapon
			RunSession.applyLoadout(session)
			log.info("%s holds the %s as a %s (Studio)", player.Name, name, entry.class)
			return
		end
	end
end)

--[[
	Earthbreaker (the Warden's Mythic): a dash ends in a leap and a slam
	where he comes down, and the ground there erupts for a while. Shield
	Throw (his Rare): the dash throws a shield (`ClassUpgrades.onDash`).
	Shadow Dash (the Assassin's own): the dash cuts what it passes through
	(`MeleeSystem.dash`). Only for a session holding either card or playing
	such a class, and no sooner than the dash's own cooldown allows (less a
	little for the trip), so a client cannot fire slams, shields or cuts at
	will. Where he lands is his character's, as
	every position is.
]]
Inbound.on(Remotes.DashStarted, function(player, heading)
	local session = RunSession.get(player)
	local root = session and session.root
	if not session or not root or not session.alive then
		return
	end
	local class = Classes[session.loadout.class]
	local cuts = class ~= nil and class.dash ~= nil
	--[[ Bull Rush rides the same dash, and the same gate: any of these is
	     reason enough to accept this, none is reason to accept two. ]]
	if
		session.earthbreaker <= 0
		and session.upgrades.shieldThrow <= 0
		and session.melee.bullRush <= 0
		and not cuts
	then
		return
	end
	local now = os.clock()
	local dash = Balance.Player.dash
	if now - session.lastDashAt < DashCut.cooldown(session.loadout.class) * 0.8 then
		return
	end
	session.lastDashAt = now
	ClassUpgrades.onDash(session, root, now)
	--[[ Bull Rush: for the dash's length he runs down what he passes
	     through (`Combat/ClassUpgrades`). ]]
	ClassUpgrades.beginRush(session, now)
	--[[ A class whose dash cuts (the Assassin's Shadow Dash). ]]
	MeleeSystem.dash(session, root, now, DashCut.heading(heading))
	if session.earthbreaker <= 0 then
		return
	end
	local quake = Balance.Player.earthbreaker
	local damage = session.damage
	AreaStrikes.strike({
		owner = player,
		at = root.Position,
		follow = root,
		radius = quake.slamRadius,
		damage = damage * quake.slamDamage,
		delay = dash.duration + quake.leap,
		now = now,
		impact = "GroundSlam",
		landed = function(at: Vector3)
			AreaStrikes.zone(
				player,
				at,
				quake.crackRadius,
				damage * quake.crackDamage,
				quake.crackEvery,
				quake.crackDuration,
				os.clock(),
				"Cracks"
			)
		end,
	})
end)

Inbound.on(Remotes.AbilityReroll, function(player)
	local session = RunSession.get(player)
	if session then
		RunSession.reroll(session)
	end
end)

--[[ The end screen's button. Only a player in the run may ask, and
     `requestRestart` ignores the request unless the run is over. ]]
Inbound.on(Remotes.RunRestart, function(player)
	if RunSession.get(player) then
		RoomController.requestRestart()
	end
end)

--[[ BACK TO LOBBY, from the HUD mid-room or an end screen. Only a player in
     the run may ask, and `requestLobby` refuses unless there is a run to
     leave. Nothing is credited: leaving is giving up, not winning. ]]
Inbound.on(Remotes.RunLobby, function(player)
	if RunSession.get(player) and RoomController.requestLobby() then
		-- a starter offer owed on their Victory was shown on the way out
		Purchases.starterAnswered(player)
	end
end)

--[[ A story beat watched or skipped (`Config/StoryBeats`); `Wallet.sawStory`
     keeps it only for a boss this player has beaten. ]]
Inbound.on(Remotes.StorySeen, function(player, area)
	Wallet.sawStory(player, area)
end)

--[[ An area's cutscene watched or skipped after the boss before it
     (`Config/AreaCutscenes`); kept only for a boss this player has beaten. ]]
Inbound.on(Remotes.CutsceneSeen, function(player, area)
	Wallet.sawCutsceneAfterBoss(player, area)
end)

--[[ The title or the story on this player's screen, for the onboarding
     funnel (`Data/Analytics`): only from a player still on the title, and
     only a step a client can see (`Analytics.clientStep`). ]]
Inbound.on(Remotes.FunnelStep, function(player, step)
	local session = RunSession.get(player)
	if session and session.atTitle then
		Analytics.clientStep(player, step)
	end
end)

--[[ A screen opened on this player's screen, for the recurring funnels
     (`Analytics.opened` takes only an `AnalyticsRules.SCREENS` name). ]]
Inbound.on(Remotes.ScreenOpened, Analytics.opened)

--[[ A first-time tip shown (`Config/Tips`); kept once, for a tip only.
     In a run, a `hold` tip never seen before holds it until OK
     (`TipClosed`); every other tip holds nothing (`TipRules.holds`). ]]
Inbound.on(Remotes.TipSeen, function(player, key)
	local fresh = Wallet.sawTip(player, key)
	local session = RunSession.get(player)
	if fresh and session and TipRules.holds(key) and Workspace:GetAttribute("InLobby") ~= true then
		RunSession.holdForTip(session)
	end
end)

--[[ OK on a first-time tip: the run goes on. ]]
Inbound.on(Remotes.TipClosed, function(player)
	local session = RunSession.get(player)
	if session then
		RunSession.tipClosed(session)
	end
end)

--[[ The intro's BEGIN ADVENTURE: this player has left the title screen.
     It can only clear the hold, never set one, so a repeat changes nothing. ]]
Inbound.on(Remotes.IntroBegin, function(player)
	local session = RunSession.get(player)
	--[[ Off the title and the story cutscene and into the tutorial
	     (`Config/Tutorial`), which is won into the lobby. Only a player who
	     was still on the title starts it, so a repeat, or a client in the
	     lobby, cannot pull everyone back into it. ]]
	if not session or not session.atTitle then
		return
	end
	RunSession.leaveTitle(session)
	--[[ On the tutorial's own server (sent there on join, `Party`), leaving
	     the title is all it takes: the run server starts the stage. ]]
	if not RoomController.inLobby() or Party.isRunServer() then
		return
	end
	--[[ The tutorial only until the player has beaten Mossy Glade 1-1
	     (owner, 2026-10-26: "the tutorial should play until they have beaten
	     the first level of mossy glade"); after that, straight to the lobby.
	     Their profile is normally in long before the story ends
	     (`tutorialOwed`). ]]
	local owed = tutorialOwed(player)
	if not RoomController.inLobby() or not player.Parent then
		return
	end
	if owed then
		Party.startTutorial(player, Balance.tutorialStage)
	else
		local character = player.Character
		if character then
			Lobby.place(character)
		end
		-- only now, with the tutorial ruled out, do they stand in the lobby
		RunSession.arrive(session)
		log.info("%s has beaten %s: no tutorial", player.Name, Tutorial.untilBeaten)
	end
end)

--[[ PLAY on an area's level screen (`UI/PortalScreen`), reached by walking
     into that area's portal or from the lobby's PLAY button
     (`UI/AreaScreen`): which portal and which of its levels. The server
     decides: only in the lobby, off the title, and only an area and a level
     this player's saved profile has open (`Lobby.levelOpen`). Where the
     player stands no longer gates the start (owner, 2026-11-14: PLAY's
     screen starts the run itself); it decides only who comes along
     (`PlayPortal.alone`). With `hard` true, the level on hard: refused
     unless its area's boss is beaten and the hard level before it won on
     hard (`Lobby.hardOpen`, `Util/HardRules`). ]]
Inbound.on(Remotes.PortalStart, function(player, index, level, hard)
	local session = RunSession.get(player)
	local root = session and session.root
	if not session or session.atTitle or not root or not RoomController.inLobby() then
		return
	end
	local profile = PlayerData.get(player)
	local beaten = if profile then profile.levelsBeaten else nil
	local bosses = if profile then profile.bossesBeaten else nil
	local onHard = hard == true
	local stage = if onHard
		then Lobby.hardOpen(
			index,
			level,
			beaten,
			bosses,
			if profile then profile.hardBeaten else nil
		)
		else Lobby.levelOpen(index, level, beaten, bosses)
	if stage then
		--[[ Standing in that portal: with whoever else stands there
		     (`Run/Party`). From PLAY's screen: alone. ]]
		local standing = Lobby.portalAt(root.Position, LobbyConfig.startSlack)
		Party.start(
			player,
			index :: number,
			level :: number,
			stage,
			PlayPortal.alone(standing, index :: number),
			onHard
		)
	end
end)

--[[ DAILY RUN on the PLAY screen (`UI/AreaScreen`): today's Daily Run,
     alone. The server decides: only in the lobby, off the title, and only
     for a player whose save has it open (`DailyRun.open`: the Endless
     portal's gate). The day, its stage and its twist are the server's
     (`Run/Party.startDaily`). ]]
Inbound.on(Remotes.DailyStart, function(player)
	local session = RunSession.get(player)
	if not session or session.atTitle or not session.root or not RoomController.inLobby() then
		return
	end
	if DailyRun.open(player) then
		Party.startDaily(player)
	end
end)

--[[ A pick at an Endless checkpoint, or 0 to bank and leave. Everything
     about it is checked by `RoomController.endlessPick`, which only
     honours a checkpoint it opened itself (`docs/ENDLESS.md`). ]]
Inbound.on(Remotes.EndlessPick, function(player, choice)
	RoomController.endlessPick(player, choice)
end)

--[[ TAKE IT on the reward pick panel: only the weapon is sent, and only a
     weapon of a set the server owes this player a pick of is given
     (`Wallet.pickReward`, `Util/RewardPickRules`). ]]
Inbound.on(Remotes.RewardPick, function(player, weapon)
	Wallet.pickReward(player, weapon)
end)

--[[ Which portal's screen each player has open (`Remotes.PortalOpen`), so
     it is sent only as they step in or out. ]]
local portalShown: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player)
	portalShown[player] = nil
end)

--[[ GOT IT! on a NEW ENEMY! screen. Only clears a screen the server opened. ]]
Inbound.on(Remotes.NewEnemySeen, function(player, kind)
	local session = RunSession.get(player)
	if session then
		RunSession.metEnemy(session, kind)
	end
end)

--[[ MENU's LEAVE THE RUN? panel opened or shut. ]]
Inbound.on(Remotes.RunMenu, function(player, open)
	local session = RunSession.get(player)
	if session then
		RunSession.setInMenu(session, open)
	end
end)

--[[ Whether last frame's step was skipped because the world was held. The
     first frame it runs again, every attack starts over
     (`RunSession.resumeAttacks`). ]]
local wasHeld = false

RunService.Heartbeat:Connect(function(deltaTime: number)
	local now = os.clock()

	--[[ Co-op: a card screen or an Endless checkpoint left open is answered
	     for its player once the idle clock runs out, so one player away
	     from the keyboard cannot hold the run for good (`Util/IdlePick`).
	     Ahead of the holds below, which are what it ends. ]]
	RunSession.stepIdlePicks(now)
	RoomController.stepIdlePicks(now)

	--[[ The world holds still while a card screen is up. A draft read under
	     fire is not a choice, and a player who takes damage while reading one
	     will stop reading them. ]]
	if RunSession.anyChoosing() then
		wasHeld = true
		return
	end

	--[[ And while a boss's entry banner plays: nobody moves or attacks until
	     it has gone (`EnemyManager.introHolding`). ]]
	if EnemyManager.introHolding(now) then
		wasHeld = true
		return
	end

	--[[ And while anyone is still on the intro's title screen
	     (`UI/IntroCutscene`): the run starts on BEGIN ADVENTURE. Not in the
	     lobby, where nothing fights anyway: there one player sitting on the
	     title stopped every other player's portal screen from opening (found
	     2026-11-28, the bored-player pass). ]]
	if not RoomController.inLobby() and RunSession.anyAtTitle() then
		wasHeld = true
		return
	end

	--[[ In the lobby: nothing fights; stepping into an active portal opens
	     its screen, whose START asks for the run (`Remotes.PortalStart`;
	     owner, 2026-10-26: "need screen for portal entry with the level
	     selector"), and stepping out closes it. ]]
	if RoomController.inLobby() then
		for player, session in RunSession.all() do
			local root = session.root
			local index = if root and not session.atTitle
				then Lobby.portalAt(root.Position)
				else nil
			local shown = index or 0
			if portalShown[player] ~= shown then
				portalShown[player] = shown
				-- read by the other players' portal screens, for the party
				player:SetAttribute("Portal", if shown ~= 0 then shown else nil)
				Remotes.event(Remotes.PortalOpen):FireClient(player, shown)
			end
		end
		wasHeld = true
		return
	end
	-- out of the lobby, every portal screen is shut
	if next(portalShown) then
		for player, shown in portalShown do
			if shown ~= 0 then
				player:SetAttribute("Portal", nil)
				Remotes.event(Remotes.PortalOpen):FireClient(player, 0)
			end
		end
		table.clear(portalShown)
	end

	--[[ And while anyone reads a NEW ENEMY! screen, until GOT IT!
	     (`Config/NewEnemies`). ]]
	if RunSession.anyMeeting() then
		wasHeld = true
		return
	end

	--[[ And while anyone reads a first-time tip, until OK (`Config/Tips`). ]]
	if RunSession.anyReadingTip() then
		wasHeld = true
		return
	end

	--[[ And while anyone has MENU's LEAVE THE RUN? panel open (owner,
	     2026-11-05): nobody should take hits while reading it. ]]
	if RunSession.anyInMenu() then
		wasHeld = true
		return
	end

	--[[ And at an Endless checkpoint, until every living player has picked
	     (`docs/ENDLESS.md`): the beat after a boss floor has no fight in it,
	     so nothing should be moving or firing behind its screen. ]]
	if RoomController.atCheckpoint() then
		wasHeld = true
		return
	end

	--[[ And behind the end screen, which now waits for its button rather
	     than a 2.5 s timer. A character respawns after five seconds; left
	     running, the arena killed it again behind the screen, every time. ]]
	if RoomController.isOver() then
		wasHeld = true
		return
	end

	if wasHeld then
		wasHeld = false
		RunSession.resumeAttacks(now)
		MeleeSystem.resume()
	end

	EnemyManager.step(deltaTime, now)
	--[[ Straight after the enemies decide, so a volley never waits a frame
	     between its telegraph ending and the projectiles existing. ]]
	EnemyFiring.step(now)
	FiringSystem.step(deltaTime, now)
	MeleeSystem.step(now)
	--[[ The pets' attacks (`Config/PetCombat`). ]]
	PetCombat.step(deltaTime, now)
	ProjectileSystem.step(deltaTime, now)
	--[[ After projectiles, so a burn lit this frame does not tick in it. ]]
	Burning.step(now)
	--[[ Soul Chain's fireball landing on each enemy it leaps to. ]]
	SoulLink.step(now)
	--[[ Meteors landing and cracked ground erupting (the Mythics). ]]
	AreaStrikes.step(now)
	--[[ The class upgrades: black holes dragging, the phoenix's fire, the
	     Arcane Turret's crystal. ]]
	ClassUpgrades.step(deltaTime, now)
	AssassinUpgrades.step(deltaTime, now)
	--[[ After projectiles, because a hit's knockback moves its enemy and can
	     push it into another. Overlaps are resolved once everything that can
	     move a body this frame has done so. ]]
	EnemyManager.resolveOverlaps()
	--[[ Crystals and hearts are taken by walking over them, so after
	     everything that moves the player this frame. ]]
	RunSession.pickUpFloor()
	--[[ And credited as they arrive, which may level the player up. ]]
	RunSession.landXp(now)
	--[[ Mending. ]]
	RunSession.regenerate(deltaTime, now)
	--[[ Co-op: revives filling, bleed-outs running down, and a wipe when
	     nobody is left standing (`Shared/Util/Coop`). ]]
	RunSession.stepDowned(deltaTime, now)

	--[[ The run's secrets (`Run/Secrets`): what this fight holds, and what
	     broke or got away, read off the room before it moves on. ]]
	RunSecrets.step(deltaTime)
	--[[ Last, so a room is only ever declared clear after everything that
	     could still kill something has had its turn this frame. ]]
	RoomController.step(now)
end)

log.info("ready")
