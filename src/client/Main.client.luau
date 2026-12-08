--!strict
--[[
	Client entry point.

	Wires input, camera, prediction and feedback. Nothing here is authoritative:
	every remote below is server→client, and the only thing the client decides
	is what to draw.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local ArcanistBuildFx = require(script.Parent.Fx.Upgrades.ArcanistBuildFx)
local ArcanistFx = require(script.Parent.Fx.Upgrades.ArcanistFx)
local AreaLoading = require(script.Parent.UI.AreaLoading)
local AreaScreen = require(script.Parent.UI.AreaScreen)
local AssassinFx = require(script.Parent.Fx.Upgrades.AssassinFx)
local BadgeCase = require(script.Parent.UI.BadgeCase)
local Balance = require(Shared.Config.Balance)
local BoardYou = require(script.Parent.UI.BoardYou)
local BoostBanner = require(script.Parent.UI.BoostBanner)
local BossBanner = require(script.Parent.UI.BossBanner)
local BossBar = require(script.Parent.UI.BossBar)
local BurnFx = require(script.Parent.Fx.BurnFx)
local CardIdeasFx = require(script.Parent.Fx.Upgrades.CardIdeasFx)
local CardPreload = require(script.Parent.UI.Cards.CardPreload)
local ClassCardFx = require(script.Parent.Fx.Upgrades.ClassCardFx)
local ClassScreen = require(script.Parent.UI.ClassScreen)
local Classes = require(Shared.Config.Classes)
local CliffFallFx = require(script.Parent.Fx.CliffFallFx)
local CoinDrops = require(script.Parent.Fx.CoinDrops)
local CombatMarkers = require(script.Parent.Fx.CombatMarkers)
local ControlMenu = require(script.Parent.UI.ControlMenu)
local CoopHud = require(script.Parent.UI.CoopHud)
local DaggerFx = require(script.Parent.Fx.Upgrades.DaggerFx)
local DashBar = require(script.Parent.UI.DashBar)
local DevKeys = require(script.Parent.DevKeys)
local Device = require(script.Parent.Device)
local DexScreen = require(script.Parent.UI.DexScreen)
local DoorPointer = require(script.Parent.Fx.DoorPointer)
local DraftScreen = require(script.Parent.UI.Cards.DraftScreen)
local EggScreen = require(script.Parent.UI.EggScreen)
local EndScreen = require(script.Parent.UI.EndScreen)
local EndlessCheckpoint = require(script.Parent.UI.EndlessCheckpoint)
local EndlessGuide = require(script.Parent.UI.EndlessGuide)
local EndlessPointer = require(script.Parent.Fx.EndlessPointer)
local EndlessPrize = require(script.Parent.UI.EndlessPrize)
local EnemyHealthBars = require(script.Parent.Fx.EnemyHealthBars)
local EnemyRig = require(script.Parent.Fx.EnemyRig)
local EnemySounds = require(script.Parent.Fx.EnemySounds)
local EvolutionFx = require(script.Parent.Fx.Upgrades.EvolutionFx)
local FavouritePrompt = require(script.Parent.UI.FavouritePrompt)
local FirstTips = require(script.Parent.UI.FirstTips)
local Footsteps = require(script.Parent.Fx.Footsteps)
local ForestAmbience = require(script.Parent.Fx.ForestAmbience)
local FxEvents = require(script.Parent.Fx.Upgrades.FxEvents)
local Game = require(Shared.Config.Game)
local GearScreen = require(script.Parent.UI.GearScreen)
local Haptics = require(script.Parent.Fx.Haptics)
local HatcheryPointer = require(script.Parent.Fx.HatcheryPointer)
local HealthBar = require(script.Parent.UI.HealthBar)
local HitFeedback = require(script.Parent.Fx.HitFeedback)
local HitSquash = require(script.Parent.Fx.HitSquash)
local IceFx = require(script.Parent.Fx.IceFx)
local IceSlide = require(script.Parent.Input.IceSlide)
local IdleClock = require(script.Parent.UI.IdleClock)
local IntroCutscene = require(script.Parent.UI.IntroCutscene)
local LevelUpNotice = require(script.Parent.UI.LevelUpNotice)
local LobbyHud = require(script.Parent.UI.LobbyHud)
local LobbyMotes = require(script.Parent.Fx.LobbyMotes)
local LobbyPreload = require(script.Parent.Fx.LobbyPreload)
local LocalFiring = require(script.Parent.Combat.LocalFiring)
local Log = require(Shared.Util.Log)
local ModelAnimator = require(script.Parent.Fx.ModelAnimator)
local MoveController = require(script.Parent.Input.MoveController)
local MusicFx = require(script.Parent.Fx.MusicFx)
local NameTags = require(script.Parent.UI.NameTags)
local NewEnemyScreen = require(script.Parent.UI.NewEnemyScreen)
local NotifyPrompt = require(script.Parent.UI.NotifyPrompt)
local PadFocus = require(script.Parent.UI.PadFocus)
local PartyAsk = require(script.Parent.UI.PartyAsk)
local PartyScreen = require(script.Parent.UI.PartyScreen)
local PetPreview = require(script.Parent.Fx.PetPreview)
local PickupFx = require(script.Parent.Fx.PickupFx)
local PlayerStats = require(script.Parent.PlayerStats)
local PlayerTrails = require(script.Parent.Fx.PlayerTrails)
local PlaytimeButton = require(script.Parent.UI.PlaytimeButton)
local PortalLocks = require(script.Parent.Fx.PortalLocks)
local PortalScreen = require(script.Parent.UI.PortalScreen)
local PortalVortex = require(script.Parent.Fx.PortalVortex)
local ProjectileRenderer = require(script.Parent.Fx.ProjectileRenderer)
local PurchaseFx = require(script.Parent.UI.PurchaseFx)
local RangerBuildFx = require(script.Parent.Fx.Upgrades.RangerBuildFx)
local RangerFx = require(script.Parent.Fx.Upgrades.RangerFx)
local Remotes = require(Shared.Net.Remotes)
local Reveal = require(script.Parent.UI.Reveal)
local ReviveFx = require(script.Parent.Fx.ReviveFx)
local RewardPick = require(script.Parent.UI.RewardPick)
local RewardsScreen = require(script.Parent.UI.RewardsScreen)
local RobuxOffer = require(script.Parent.UI.RobuxOffer)
local RobuxStore = require(script.Parent.UI.RobuxStore)
local RoomPreload = require(script.Parent.Fx.RoomPreload)
local RoomSign = require(script.Parent.UI.RoomSign)
local RootHoldFx = require(script.Parent.Fx.RootHoldFx)
local RunBanner = require(script.Parent.UI.RunBanner)
local RunHudRules = require(Shared.Util.RunHudRules)
local RunPaused = require(script.Parent.RunPaused)
local SandboxMenu = require(script.Parent.UI.SandboxMenu)
local SecretsFx = require(script.Parent.Fx.SecretsFx)
local SettingsScreen = require(script.Parent.UI.SettingsScreen)
local SharedFx = require(script.Parent.Fx.Upgrades.SharedFx)
local ShopScreen = require(script.Parent.UI.ShopScreen)
local ShotDrift = require(script.Parent.Fx.ShotDrift)
local Shoutout = require(script.Parent.UI.Shoutout)
local Shove = require(script.Parent.Input.Shove)
local SkillBar = require(script.Parent.UI.Cards.SkillBar)
local SlimeHop = require(script.Parent.Fx.SlimeHop)
local SlimeResidue = require(script.Parent.Fx.SlimeResidue)
local SmoothMotion = require(script.Parent.Fx.SmoothMotion)
local SoulFireFx = require(script.Parent.Fx.Upgrades.SoulFireFx)
local SoulstoneShop = require(script.Parent.UI.SoulstoneShop)
local SoundFx = require(script.Parent.Fx.SoundFx)
local StationScreen = require(script.Parent.UI.StationScreen)
local StoryBeat = require(script.Parent.UI.StoryBeat)
local StoryCutscene = require(script.Parent.UI.StoryCutscene)
local TelegraphRenderer = require(script.Parent.Fx.TelegraphRenderer)
local ThornwoodFx = require(script.Parent.Fx.Upgrades.ThornwoodFx)
local TopDownCamera = require(script.Parent.Camera.TopDownCamera)
local TournamentPrize = require(script.Parent.UI.TournamentPrize)
local TutorialPrompts = require(script.Parent.UI.TutorialPrompts)
local TutorialSkip = require(script.Parent.UI.TutorialSkip)
local TvSafe = require(script.Parent.UI.TvSafe)
local Types = require(Shared.Types)
local UnlockSound = require(script.Parent.Fx.UnlockSound)
local UpgradeFx = require(script.Parent.Fx.Upgrades.UpgradeFx)
local VictoryChests = require(script.Parent.UI.VictoryChests)
local VitalFx = require(script.Parent.Fx.Upgrades.VitalFx)
local WardenBuildFx = require(script.Parent.Fx.Upgrades.WardenBuildFx)
local WardenFx = require(script.Parent.Fx.Upgrades.WardenFx)
local WaveTwoFx = require(script.Parent.Fx.Upgrades.WaveTwoFx)
local WeaponGlow = require(script.Parent.Fx.WeaponGlow)
local WeaponPose = require(script.Parent.Fx.WeaponPose)
local WeaponPreload = require(script.Parent.Fx.WeaponPreload)
local Weapons = require(Shared.Config.Weapons)
local WindGustFx = require(script.Parent.Fx.WindGustFx)

type ShotEvent = Types.ShotEvent

local log = Log.forTag("Client")
local player = Players.LocalPlayer

log.info("%s v%s client starting on tier %s", Game.Name, Game.Version, Device.tier().name)

--[[ The server lights the scene for everyone; a device whose tier cannot
     afford a full-screen bloom turns its own copy off. ]]
task.spawn(function()
	local bloom = Lighting:WaitForChild("ArenaBloom", 10)
	if bloom and bloom:IsA("BloomEffect") then
		bloom.Enabled = Device.tier().enableBloom
	end
	--[[ The lobby's wide glow: the server turns it on and off with the
	     lobby, so a low tier has to keep turning its own copy off. ]]
	local glow = Lighting:WaitForChild("Bloom", 10)
	if glow and glow:IsA("BloomEffect") and not Device.tier().enableBloom then
		glow.Enabled = false
		glow:GetPropertyChangedSignal("Enabled"):Connect(function()
			if glow.Enabled then
				glow.Enabled = false
			end
		end)
	end
end)

--[[ Shadows: the place casts them for everyone; the lowest tier turns its
     own copy off (the server never sets `GlobalShadows`, but if it ever
     does, this keeps a phone's off). ]]
if not Device.tier().enableShadows then
	Lighting.GlobalShadows = false
	Lighting:GetPropertyChangedSignal("GlobalShadows"):Connect(function()
		if Lighting.GlobalShadows then
			Lighting.GlobalShadows = false
		end
	end)
end

--[[
	Health lives on the run session, not the Humanoid, so the built-in bar would
	show a meaningless number.
]]
local function hideDefaultHealthGui()
	local attempts = 0

	while attempts < 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end)

		if ok then
			return
		end

		attempts += 1
		task.wait(0.2)
	end

	log.warn("could not hide the default health GUI")
end

task.spawn(hideDefaultHealthGui)

--[[ Roblox's own Reset Character is off. Mid-run it brought a fresh body,
     at full health until 2026-11-28 (the server now keeps the health it had,
     `RunSession.bindCharacter`), dropped wherever Roblox spawns one, and
     nothing in the game needs it (found by the speedrunner pass). `SetCore`
     throws until the core scripts have registered it, hence the tries. ]]
task.spawn(function()
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCore("ResetButtonCallback", false)
		end)
		if ok then
			return
		end
		task.wait(0.5)
	end
end)

local function currentRoot(): BasePart?
	local character = player.Character
	if not character then
		return nil
	end

	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

--[[ The intro cutscene first, so its black screen is up before anything
     else draws. BEGIN ADVENTURE plays the story cutscene (`UI/StoryCutscene`),
     and only its end lets the run in: the run's music and the first room's
     sign wait, and the server keeps the player on the title until
     `Remotes.IntroBegin`. If either cutscene cannot start, the run is let go
     at once rather than held for ever. ]]
local function beginRun()
	MusicFx.setQuiet(false)
	RoomSign.setWaiting(false)
	Remotes.event(Remotes.IntroBegin):FireServer()
end
local function playStory()
	-- for the onboarding funnel (`Data/Analytics`)
	Remotes.event(Remotes.FunnelStep):FireServer("Story")
	-- the cards' images, once the title has given the story's frames their turn
	CardPreload.start()
	local ok, problem = pcall(function()
		StoryCutscene.start(beginRun)
	end)
	if not ok then
		log.warn("story cutscene failed to start: %s", tostring(problem))
		StoryCutscene.stop()
		beginRun()
	end
end
--[[ What follows the loading screen, as the server decides it from the
     saved profile (`Run/Party.ROUTE`, Fable's loop review, 2026-11-11): a
     player owed the tutorial is sent to its server behind this loading
     screen and sees the title and the story there (`story` in the teleport
     data); a returning player sees the title and skips the story. ]]
local ROUTE_WAIT = 12
local TRAVEL_WAIT = 30
local function sentHere(): string?
	local ok, data = pcall(function()
		return TeleportService:GetLocalPlayerTeleportData()
	end)
	if ok and type(data) == "table" and (data :: any).story == true then
		return if (data :: any).seen == true then "Lobby" else "Story"
	end
	return nil
end
local function awaitRoute(): string
	local sent = sentHere()
	if sent then
		return sent
	end
	local deadline = os.clock() + ROUTE_WAIT
	while player:GetAttribute("JoinRoute") == nil and os.clock() < deadline do
		task.wait(0.1)
	end
	-- on its way to the tutorial: the loading screen stays until it lands,
	-- or the title plays here if the trip never goes
	deadline = os.clock() + TRAVEL_WAIT
	while player:GetAttribute("JoinRoute") == "Tutorial" and os.clock() < deadline do
		task.wait(0.25)
	end
	local route = player:GetAttribute("JoinRoute")
	return if route == "Lobby" then "Lobby" else "Story"
end
local function startIntro(story: boolean)
	if story then
		StoryCutscene.preload()
	end
	local ok, problem = pcall(function()
		IntroCutscene.start(if story
			then playStory
			else function()
				CardPreload.start()
				beginRun()
				-- the title fades onto the lobby only once the lobby is in
				AreaLoading.lobby()
			end)
	end)
	if ok then
		-- the title is up, for the onboarding funnel (`Data/Analytics`)
		Remotes.event(Remotes.FunnelStep):FireServer("Title")
	end
	if not ok then
		log.warn("intro cutscene failed to start: %s", tostring(problem))
		IntroCutscene.stop()
		CardPreload.start()
		beginRun()
	end
end

-- before the join screen lifts, so a run server's cover follows it at once
AreaLoading.start()

--[[ Sent to a run's own server (a level started from the lobby, or the
     tutorial after the title): the server still has to load this save and
     build the first room, about 20 s live, and until then this player stood
     on a bare green plane under the run's HUD (the owner's live playtest,
     2026-11-25). The loading screen holds until the run is under way, or
     `RUN_ARRIVAL_WAIT` at most, short of the screen's own "TAKING A WHILE"
     line. A trip back to the lobby holds the same way until the server has
     put this player in the lobby (`RunSession.ARRIVED`): it stood about 8 s
     on that green plane too, under the run's HUD (the same playtest). ]]
local RUN_ARRIVAL_WAIT = 40
--[[ The longest the screen then holds for the lobby's own content: its
     pictures, its models and its screens (`Fx/LobbyPreload.await`; owner,
     2026-12-05: "make sure everything loads correctly before displaying"). ]]
local LOBBY_CONTENT_WAIT = 12
local function sentToRun(): boolean
	-- as the server says it (`Main` on the server; Studio's `DevRunServer` too)
	if Workspace:GetAttribute("RunServer") == true then
		return true
	end
	local ok, data = pcall(function()
		return TeleportService:GetLocalPlayerTeleportData()
	end)
	return ok
		and type(data) == "table"
		and ((data :: any).portal ~= nil or (data :: any).tutorial ~= nil)
end

if IntroCutscene.skipped() then
	CardPreload.start()
	task.spawn(function()
		local deadline = os.clock() + RUN_ARRIVAL_WAIT
		while os.clock() < deadline do
			-- asked every time: the server's word may come a frame after this starts
			local toRun = sentToRun()
			if toRun and Workspace:GetAttribute("InLobby") == false then
				break
			end
			if not toRun and player:GetAttribute("Arrived") == true then
				-- in the lobby: shown once it is in (a run's cover is `UI/AreaLoading`'s)
				LobbyPreload.await(LOBBY_CONTENT_WAIT)
				break
			end
			task.wait(0.2)
		end
		-- a level's hold, which drew no screen of its own under this one
		while AreaLoading.busy() and os.clock() < deadline do
			task.wait(0.05)
		end
		-- the loading screen can lift (`first/Loading`)
		player:SetAttribute("ClientReady", true)
	end)
else
	MusicFx.setQuiet(true)
	RoomSign.setWaiting(true)
	--[[ Held as on the title from this frame, not from when the route is
	     known: until then nothing that waits for the arrival may open (the
	     class screen did, under the loading screen, and stayed up into the
	     tutorial; `docs/FIXES.md`). ]]
	RunPaused.setTitle(true)
	task.spawn(function()
		startIntro(awaitRoute() == "Story")
		--[[ The intro is up: the loading screen can lift (`first/Loading`). ]]
		player:SetAttribute("ClientReady", true)
	end)
end

NameTags.start()
-- co-op: the party line, downed players, the teammate arrow
CoopHud.start()
HealthBar.start()
DashBar.start()
--[[ Leaving Victory plays the story beat the win owes first, and then the
     next area's cutscene (`UI/StoryBeat`). ]]
EndScreen.start(function()
	-- NEXT LEVEL and TRY AGAIN are never answered with an offer
	StoryBeat.after(function()
		Remotes.event(Remotes.RunRestart):FireServer()
	end)
end, function()
	StoryBeat.after(function()
		-- the starter pack's one offer, on the way back to the lobby
		RobuxOffer.after(function()
			Remotes.event(Remotes.RunLobby):FireServer()
		end)
	end)
end)
RunBanner.start()
RoomSign.start()
ProjectileRenderer.start(Workspace)
HitFeedback.start(Workspace)
SmoothMotion.start()
HitSquash.start(Workspace)
EnemySounds.start(Workspace)
SlimeHop.start(Workspace)
SlimeResidue.start(Workspace)
EnemyRig.start(Workspace)
ModelAnimator.start()
UpgradeFx.start()
MusicFx.start()
--[[ The egg's and chest's models are fetched now, not when one is
     opened: a reveal has to be on screen the frame it is asked for. ]]
Reveal.preloadModels()
LobbyPreload.start()
SharedFx.start()
CoinDrops.start()
VitalFx.start()
RangerFx.start()
WardenFx.start()
WeaponGlow.start()
ArcanistFx.start(Workspace)
SoulFireFx.start(Workspace)
-- the class upgrades of 2026-10-27, drawn big
RangerBuildFx.start()
ArcanistBuildFx.start()
WardenBuildFx.start()
ClassCardFx.start()
AssassinFx.start()
ThornwoodFx.start()
WaveTwoFx.start()
CardIdeasFx.start()
-- the themed sets' daggers' own effects (2026-11-18)
DaggerFx.start()
-- the card evolutions' own looks (docs/EVOLUTIONS.md, 2026-12-05)
EvolutionFx.start()
ForestAmbience.start()
Footsteps.start()
LobbyMotes.start()
-- the secrets' moments, sparkles and the SECRETS tablet (`Config/Secrets`)
SecretsFx.start()
-- a skin unlocked any other way than a chest or egg still sounds opened
UnlockSound.start(function()
	return Reveal.busy() or VictoryChests.busy()
end)
-- every player's trail (`Config/Trails`)
PlayerTrails.start()
-- the way to the first egg, while it is affordable and no pet is owned
HatcheryPointer.start()
-- the way out of a cleared room, while its gate is open
DoorPointer.start()
PortalVortex.start()
-- a portal this player has not opened: blacked out under a padlock
PortalLocks.start()
StationScreen.onProfile(PortalLocks.setProfile)
RoomPreload.start()
-- the texture of the weapon each player holds or will hold, always ready
WeaponPreload.start()
BurnFx.start()
RootHoldFx.start()
EnemyHealthBars.start()
BossBar.start()
BossBanner.start()
NewEnemyScreen.start()
EndlessCheckpoint.start()
EndlessPrize.start()
TournamentPrize.start()
RewardPick.start()
SoulstoneShop.start()
RobuxStore.start()
RobuxOffer.start()
-- the burst every purchase plays, once the server says it went through
PurchaseFx.start()
-- where a gamepad's selection may stand, on every screen (console pass, 2026-12-01)
PadFocus.start()
-- on a television the corner pieces come in from the edge
TvSafe.start()
SettingsScreen.start()
-- hatch shout-outs and the once-ever favourite prompt (2026-11-18)
Shoutout.start()
FavouritePrompt.start()
TutorialPrompts.start()
TutorialSkip.start()
-- a tip the first time each new thing is met, once ever (`Config/Tips`)
-- the Endless guide's card and its gold path, which `FirstTips` opens
EndlessGuide.start()
EndlessPointer.start()
FirstTips.start()
PickupFx.start(Workspace)
CombatMarkers.start(Workspace)
TelegraphRenderer.start(Workspace)
IceFx.start(Workspace)
--[[ Frostpeak Pass's ice (`Input/IceSlide`): the room's own floor is the
     arena's `Ice` attribute, read whenever a room is put up or stamped. ]]
do
	local function follow(arena: Instance)
		IceSlide.setRoom(arena:GetAttribute("Ice") :: string?)
		arena:GetAttributeChangedSignal("Ice"):Connect(function()
			if arena.Parent == Workspace then
				IceSlide.setRoom(arena:GetAttribute("Ice") :: string?)
			end
		end)
	end
	Workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "Arena" and child:IsA("Folder") then
			follow(child)
		end
	end)
	local standing = Workspace:FindFirstChild("Arena")
	if standing and standing:IsA("Folder") then
		follow(standing)
	end
end
TopDownCamera.start(currentRoot)
LocalFiring.start()
WeaponPose.start(function()
	return LocalFiring.currentTarget() ~= nil
end)
LocalFiring.onFired(WeaponPose.release)
LocalFiring.onFired(function()
	local class = Classes[player:GetAttribute("Class") :: string? or "Ranger"] or Classes.Ranger
	local recorded = player:GetAttribute("Weapon")
	local weapon = (
		(Weapons :: any)[if type(recorded) == "string" then recorded else class.weapon]
		or (Weapons :: any)[class.weapon]
	) :: Weapons.Weapon
	--[[ After `WeaponPose.release`, registered first, so the combo has
	     already moved on to the blow this is. ]]
	local blow = weapon.comboSounds and weapon.comboSounds[WeaponPose.comboIndex()]
	SoundFx.play(blow or weapon.fireSound)
end)
SoundFx.preload()
MoveController.start()

if not MoveController.hasSupportedInput() then
	log.warn("no keyboard or gamepad: this device has no movement input yet")
end

player.CharacterAdded:Connect(function()
	TopDownCamera.reset()
	LocalFiring.reset()
	--[[ The server rebuilds the enemy folder between rooms, so both raycast
	     filters have to be rebuilt against the new instances. ]]
	ProjectileRenderer.refreshFilters()
end)

Workspace.ChildAdded:Connect(function(child)
	if child.Name == "Enemies" or child.Name == "Arena" then
		ProjectileRenderer.refreshFilters()
	end
end)

Remotes.event(Remotes.ShotFired).OnClientEvent:Connect(function(event: ShotEvent)
	--[[
		The local player's own volleys are drawn by prediction the moment they
		happen. Drawing the server's copy too would double every arrow. Only
		player volleys carry a real shooterId, so the faction check keeps an
		enemy volley from ever matching a UserId of 0.

		`predicted` separates "you already drew this" from "the server
		invented this on your behalf". A chain shot off a kill belongs to the
		player and carries their id, but no client saw it coming — skipping it
		on ownership alone would make the one ability that fires free arrows
		fire invisible ones.
	]]
	--[[ Chain Lightning's arc is lightning between two bodies, not a shot in
	     flight: the server still flies it, and only the bolt is drawn. ]]
	if event.arc then
		local spec = event.specs[1]
		FxEvents.arc:fire(
			event.origin,
			event.direction,
			event.from,
			event.to,
			if spec then spec.speed else Balance.Projectile.arcSpeed
		)
		return
	end

	if event.faction == "Player" and event.shooterId == player.UserId and event.predicted then
		--[[ Thrown away, but measured first: this is the only place the
		     server's own origin and aim for a volley the client drew itself
		     ever reach the client (`Fx/ShotDrift`). ]]
		ShotDrift.server(event.origin, event.direction)
		--[[ Unless this client never drew it: then it is drawn here, so no
		     damage lands without its arrow (`LocalFiring.serverVolley`). ]]
		if LocalFiring.serverVolley(event.direction) then
			return
		end
	end

	ProjectileRenderer.spawnVolley(
		event.faction,
		event.origin,
		event.direction,
		event.specs,
		0,
		event.from,
		event.look
	)
end)

Remotes.event(Remotes.EnemyTelegraph).OnClientEvent:Connect(TelegraphRenderer.onTelegraph)
Remotes.event(Remotes.EnemyTelegraph).OnClientEvent:Connect(EnemySounds.onTelegraph)
Remotes.event(Remotes.EnemyHit).OnClientEvent:Connect(HitFeedback.onEnemyHit)
Remotes.event(Remotes.EnemyDied).OnClientEvent:Connect(HitFeedback.onEnemyDied)
Remotes.event(Remotes.EnemyHit).OnClientEvent:Connect(SlimeResidue.onEnemyHit)
Remotes.event(Remotes.EnemyDied).OnClientEvent:Connect(SlimeResidue.onEnemyDied)
Remotes.event(Remotes.EnemyHit).OnClientEvent:Connect(function()
	SoundFx.play("enemy_hit")
end)
Remotes.event(Remotes.EnemyDied).OnClientEvent:Connect(function()
	SoundFx.play("enemy_death")
end)
Remotes.event(Remotes.PlayerDamaged).OnClientEvent:Connect(function()
	SoundFx.play("player_hurt")
	Haptics.play("hit")
end)
Remotes.event(Remotes.Explosion).OnClientEvent:Connect(HitFeedback.onExplosion)
Remotes.event(Remotes.PlayerDodged).OnClientEvent:Connect(HitFeedback.onPlayerDodged)
--[[ A boss's hit moving this player: pushed, or held still by a grab. ]]
Remotes.event(Remotes.PlayerShoved).OnClientEvent:Connect(function(direction, distance)
	if typeof(direction) == "Vector3" and type(distance) == "number" then
		Shove.push(os.clock(), direction, distance)
	end
end)
--[[ Pushed over a Windswept Cliffs edge (`Arena/CliffFalls`). ]]
-- a Wind Tunnel gust's streaks, before it pushes (`Arena/WindGusts`)
Remotes.event(Remotes.WindGust).OnClientEvent:Connect(function(direction, warn)
	if typeof(direction) == "Vector3" and type(warn) == "number" then
		WindGustFx.show(direction, warn)
		EnemySounds.onWindGust(warn)
	end
end)
-- a stomp left a patch of ice (`Arena/IcePatches`); `IceFx` draws it
Remotes.event(Remotes.IcePatch).OnClientEvent:Connect(function(at, radius, seconds)
	if typeof(at) == "Vector3" and type(radius) == "number" and type(seconds) == "number" then
		IceSlide.addPatch(os.clock(), at, radius, seconds)
	end
end)
Remotes.event(Remotes.PlayerFell).OnClientEvent:Connect(function(who, landing)
	if typeof(who) == "Instance" and who:IsA("Player") and typeof(landing) == "Vector3" then
		CliffFallFx.onFell(who, landing)
		EnemySounds.onFell(who)
	end
end)
Remotes.event(Remotes.PlayerGrabbed).OnClientEvent:Connect(function(seconds)
	if type(seconds) == "number" then
		Shove.hold(os.clock(), seconds)
	end
end)
Remotes.event(Remotes.PlayerDragged).OnClientEvent
	:Connect(function(mouth, facing, reach, halfAngle, pull, seconds)
		if
			typeof(mouth) == "Vector3"
			and typeof(facing) == "Vector3"
			and type(reach) == "number"
			and type(halfAngle) == "number"
			and type(pull) == "number"
			and type(seconds) == "number"
		then
			Shove.drag(os.clock(), mouth, facing, reach, halfAngle, pull, seconds)
		end
	end)
Remotes.event(Remotes.PickupDropped).OnClientEvent:Connect(PickupFx.onDropped)
Remotes.event(Remotes.PickupsTaken).OnClientEvent:Connect(PickupFx.onTaken)
Remotes.event(Remotes.PickupsCleared).OnClientEvent:Connect(PickupFx.onCleared)
Remotes.event(Remotes.PlayerRevived).OnClientEvent:Connect(ReviveFx.onRevived)
Remotes.event(Remotes.PlayerDamaged).OnClientEvent:Connect(HitFeedback.onPlayerDamaged)
Remotes.event(Remotes.HealthChanged).OnClientEvent:Connect(HealthBar.update)
Remotes.event(Remotes.RunStateChanged).OnClientEvent
	:Connect(function(index, total, state, name, unit)
		RunBanner.onRunStateChanged(index, total, state, name, unit)
		RoomSign.onRunStateChanged(index, total, state, name, unit)
		TutorialPrompts.onRunStateChanged(index, total, state)
		TutorialSkip.onRunStateChanged(state)
		ControlMenu.onRunStateChanged(index, total, state)
		EndlessPrize.onRunStateChanged(state)
		RobuxOffer.onRunStateChanged(state)

		--[[ The end screen belongs to the run that ended, so it clears the
		     moment the next one starts fighting. ]]
		if state == "Fighting" or state == "Lobby" then
			EndScreen.hide()
		elseif state == "Cleared" and unit ~= "Wave" then
			--[[ With the doors, which start to swing once the clear's
			     own beat has passed (`Arena/ExitGate`). Only a Rooms stage
			     has an exit to open. ]]
			task.delay(Balance.Run.clearPause, SoundFx.play, "gate_open")
		end
	end)

Remotes.event(Remotes.RunSummary).OnClientEvent:Connect(function(summary)
	-- what the end screen reveals itself needs no unlock sound from the profile
	UnlockSound.cover(summary)
	StoryBeat.owe(summary.story, summary.cutscene)
	RobuxOffer.owe(summary.starter)
	EndScreen.show(summary)
	--[[ DEFEAT's revive, once the screen has landed (`Config/RobuxStore`). ]]
	if not summary.won and summary.revive then
		task.delay(1.2, RobuxOffer.revive, summary.revive)
	end
end)

--[[ Prediction inputs only — move speed and dash cooldown. Nothing that
     decides an outcome arrives here. ]]
Remotes.event(Remotes.PlayerStats).OnClientEvent:Connect(function(stats)
	PlayerStats.set(stats)

	--[[
		The authoritative end of a draft.

		The server sends this on every grant and on every run reset, so it is
		the one signal that means "the world is running again" regardless of
		how the choice was made. Resuming on the card button alone tied the
		player's ability to shoot to a UI callback — miss that click once, for
		any reason, and prediction stays frozen for the rest of the run while
		the server fires arrows nobody can see.
	]]
	RunPaused.set(false)
end)

--[[
	The draft.

	The screen reports an index and nothing else, and the server validates even
	that against the offer it is holding. Hiding on send rather than waiting
	for a confirmation is deliberate: the run is paused behind this, and a
	screen that lingered for a round trip would feel like the tap was missed.
	A rejected choice simply leaves the offer open and the server re-sends it.
]]
SkillBar.start()
-- On screen through the whole run, not only under the draft.
SkillBar.toCombat()
DevKeys.start()
-- Studio only: the playtest sandbox's SANDBOX tab (also the O key)
SandboxMenu.start()
-- the Blacksmith's weapon shop, and the wallet, in the lobby
ClassScreen.start()
ShopScreen.start()
EggScreen.start()
GearScreen.start()
DexScreen.start()
-- the login calendar, quests and starter list, and each board's YOU row
RewardsScreen.start()
PlaytimeButton.start()
-- the notifications' opt-in, asked once the REWARDS screen is put away
NotifyPrompt.start()
-- a class level reached with no end screen to say so (a run left for the lobby)
LevelUpNotice.start()
-- the lobby party: PARTY, its panel and news line, and the invite prompt
PartyScreen.start()
PartyAsk.start()
-- the BADGES case: a badge for each boss beaten, under REWARDS
BadgeCase.start()
BoardYou.start()
-- the pets in this player's two slots, at heel
PetPreview.follow()
-- a lit portal's screen and its level selector, in the lobby
PortalScreen.start()
AreaScreen.start()
-- the lobby's pills, PLAY, and the fight HUD put away there
LobbyHud.start()
-- the live boosts over the lobby, and the owner's LIVE switch (docs/LIVE-EVENTS.md)
BoostBanner.start()

DraftScreen.start(function(index: number)
	DraftScreen.hide()
	RunPaused.set(false)
	SoundFx.play("card_pick")
	Remotes.event(Remotes.AbilityChosen):FireServer(index)
end, function()
	--[[ Asks only. The server decides whether a reroll is left and sends the
	     new hand as an ordinary offer. ]]
	Remotes.event(Remotes.AbilityReroll):FireServer()
end)

Remotes.event(Remotes.AbilityOffer).OnClientEvent
	:Connect(function(offer: { string }, level: number, source: string?, rerolls: number?)
		--[[ Paused alongside the server, which stops the run for a draft. Without
	     this the prediction draws volleys across a frozen room that the server
	     never fired. ]]
		--[[ A reroll re-sends the offer to an open draft; the chime is for
		     the draft opening. ]]
		if not RunPaused.get() then
			SoundFx.play("level_up")
		end
		RunPaused.set(true)
		DraftScreen.show(offer, level, source, rerolls)
		TutorialPrompts.onOffer()
		if RunHudRules.draftReroll(source, rerolls) then
			FirstTips.show("Reroll")
		end
	end)

--[[ Co-op's idle clock (`Shared/Util/IdlePick`): its line, and the server's
     word that it has picked for this player. The screen it answered shuts
     as it would on the player's own pick; nothing is sent back. ]]
IdleClock.start()
Remotes.event(Remotes.IdlePick).OnClientEvent:Connect(function(kind: unknown, name: unknown)
	if kind == "Card" then
		DraftScreen.hide()
		RunPaused.set(false)
	elseif kind == "Gift" then
		EndlessCheckpoint.close()
	else
		return
	end
	SoundFx.play("card_pick")
	IdleClock.picked(if type(name) == "string" then name else "")
end)

Remotes.event(Remotes.XpChanged).OnClientEvent:Connect(RunBanner.onXpChanged)

--[[ A death ends the draft with it. Without this a card screen owed by the
     run that just ended would still be up when the next one starts, pausing a
     room the player cannot see. ]]
player.CharacterRemoving:Connect(function()
	DraftScreen.hide()
	RunPaused.set(false)
	PlayerStats.reset()
end)

--[[ So does the lobby. A run left from under its cards kept them drawn
     over the lobby, LEVEL UP! and all (seen 2026-12-01: the tutorial skipped
     while its opening hand was up). A pointer cannot do that, the cards
     take its clicks, but nothing should rely on it. ]]
Workspace:GetAttributeChangedSignal("InLobby"):Connect(function()
	if Workspace:GetAttribute("InLobby") == true then
		DraftScreen.hide()
		RunPaused.set(false)
	end
end)

log.info("client ready")
