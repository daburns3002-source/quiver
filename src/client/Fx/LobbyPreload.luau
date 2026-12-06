--!strict
--[[
	The lobby's pictures and models, ready as soon as the player is in it
	(owner, 2026-11-08: "preloading as soon as the player gets in the lobby so
	there are no stutters or times where the models are not textured").

	Three steps, because a download alone still leaves a screen blank the first
	time it opens (`Preload`, fetching and warming):
	- every shop, gear, hatchery and dex picture is fetched;
	- the most important of them are kept drawn while in the lobby, as many as
	  the device affords (`DeviceTiers.warmLobbyImages`), and dropped for a run;
	- every pet and weapon the screens stand up in a viewport is fetched, then
	  drawn once out of sight.

	The eggs' and chests' own meshes are `UI/Reveal.preloadModels`, which runs at
	start. Content only, in tasks of their own, so nothing here can hold up a
	frame.

	**The lobby is shown once it is in** (owner, 2026-12-05: "make sure
	everything loads correctly before displaying"). All of the above ran
	behind a lobby already on screen, so a screen opened in the first seconds
	had blank pictures and the palace came in piece by piece. `await` is what
	a loading screen holds on now (`Main.client`): the lobby as the server
	built it, every screen already built and waiting to open, and the
	pictures of the lobby's first frame, each fetched, or `seconds` at most.
	The list is `Util/PreloadLists.lobby`, held whole by its spec; all of
	it took 9.5 s in Studio, too long to hold every arrival for, so the rest
	goes on behind the lobby and a screen opened before its own pictures are
	in waits for those (`UI/Chunky.hold`). The preview models are not waited
	for: 251 of them, and the screens that stand one up show the player's
	own, which the world has already drawn.

	Never on a run's own server (the Workspace's `RunServer`, `Main` on the
	server): it says `InLobby` until its run starts, and this fetched the
	lobby's 428 pictures and drew its 251 models there while the first room
	was trying to load (2026-11-29, `docs/PERFORMANCE.md`). Only a lobby that
	has to stand in there (`Run/Party.standIn`) is loaded for.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Device = require(script.Parent.Parent.Device)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Preload = require(script.Parent.Parent.Preload)
local PreloadLists = require(ReplicatedStorage.Shared.Util.PreloadLists)

local log = Log.forTag("LobbyPreload")

--[[ The server builds the previews one by one: a folder counts as whole once it
     has stopped growing for this long, or after `FOLDER_LIMIT`. ]]
local FOLDER_QUIET = 2
local FOLDER_LIMIT = 40
local WARM = "Lobby"

local LobbyPreload = {}

--[[ The lobby as the server built it has stopped arriving once it has not
     grown for `WORLD_QUIET`; it is waited for `WORLD_LIMIT` at most. ]]
local WORLD_QUIET = 0.5
local WORLD_LIMIT = 6
--[[ A run's own server: the same pictures, since its end screen, its chests
     and its drops show them, fetched `RUN_LOT` at a time once the first room
     has had `RUN_DELAY` seconds on screen, so they never crowd its loading. ]]
local RUN_DELAY = 8
local RUN_LOT = 24
local RUN_PAUSE = 0.4

--[[ Whether the lobby's first pictures (`PreloadLists.lobby`'s leading
     ones) have been through their fetch, and the lobby and the screens
     through theirs. ]]
local firstIn = false
local worldIn = false
local started = false

--[[ A preview folder once the server has finished filling it. ]]
local function settled(name: string): Instance?
	local folder = ReplicatedStorage:WaitForChild(name, FOLDER_LIMIT)
	if not folder then
		return nil
	end
	local deadline = os.clock() + FOLDER_LIMIT
	local count, changed = -1, os.clock()
	while os.clock() < deadline and os.clock() - changed < FOLDER_QUIET do
		local now = #folder:GetChildren()
		if now ~= count then
			count, changed = now, os.clock()
		end
		task.wait(0.25)
	end
	return folder
end

local function onRunServer(): boolean
	return Workspace:GetAttribute("RunServer") == true
end

--[[ Whether this client stands in a lobby that is loaded for: never a run's
     own server before its run, which only says `InLobby` until that starts. ]]
local function inLobby(): boolean
	if Workspace:GetAttribute("InLobby") ~= true then
		return false
	end
	return not onRunServer() or Workspace:FindFirstChild("Lobby") ~= nil
end

--[[ The lobby's models and the screens built so far, fetched: Roblox finds
     what each instance draws. ]]
local function world()
	local list: { Instance } = {}
	-- a lobby's own server always has one; it may not have reached here yet
	local lobby = Workspace:WaitForChild("Lobby", WORLD_LIMIT)
	if lobby then
		local deadline = os.clock() + WORLD_LIMIT
		local count, changed = -1, os.clock()
		while os.clock() < deadline and os.clock() - changed < WORLD_QUIET do
			local now = #lobby:GetDescendants()
			if now ~= count then
				count, changed = now, os.clock()
			end
			task.wait(0.1)
		end
		table.insert(list, lobby)
	end
	for _, screen in Preload.screens() do
		table.insert(list, screen)
	end
	local began = os.clock()
	Preload.fetchInstances(list)
	worldIn = true
	log.info("the lobby and %d screens in %.1f s", #list - 1, os.clock() - began)
end

--[[ Whether the lobby can be shown: its models, its screens and the
     pictures of its first frame are in. True where there is no lobby to
     show. The rest of its pictures (about 460, ten seconds of fetching in
     Studio, too long to hold every arrival for) come in behind it, and a
     screen opened before its own are in waits for them (`UI/Chunky.hold`). ]]
function LobbyPreload.ready(): boolean
	return not inLobby() or (firstIn and worldIn)
end

--[[ Yields until the lobby can be shown, `seconds` at most; whether it was
     in time. What is not in by then goes on loading behind the lobby. ]]
function LobbyPreload.await(seconds: number): boolean
	local began = os.clock()
	while os.clock() - began < seconds do
		if LobbyPreload.ready() then
			log.info("the lobby is in, %.1f s after it was waited for", os.clock() - began)
			return true
		end
		task.wait(0.05)
	end
	log.info("the lobby is shown before it is all in (%.0f s)", seconds)
	return false
end

function LobbyPreload.start()
	local list, first = PreloadLists.lobby()
	local wanted = table.clone(list)
	local function warm()
		local room = math.min(Device.tier().warmLobbyImages, #wanted)
		Preload.warm(WARM, table.move(wanted, 1, room, 1, {}) :: { string })
	end
	local function previews()
		--[[ Not on the lowest tier (`DeviceTiers.warmPreviews`): there each
		     model's textures load when a screen first shows it. ]]
		if not Device.tier().warmPreviews then
			log.info("preview models left to their screens on this tier")
			return
		end
		local folders: { Instance } = {}
		local models: { Model } = {}
		local textures: { [string]: boolean } = {}
		for _, name in { "PetPreview", "WeaponPreview" } do
			local folder = settled(name)
			if folder then
				table.insert(folders, folder)
				for _, child in folder:GetChildren() do
					if child:IsA("Model") then
						table.insert(models, child)
					end
				end
				for _, part in folder:GetDescendants() do
					if part:IsA("MeshPart") and part.TextureID ~= "" then
						textures[part.TextureID] = true
					end
				end
			end
		end
		Preload.fetchInstances(folders)
		for id in textures do
			table.insert(wanted, id)
		end
		if inLobby() then
			warm()
		end
		Preload.drawModels(models)
		log.info("%d preview models fetched and drawn", #models)
	end
	local running = false
	local function refresh()
		if not inLobby() then
			Preload.coolAll(WARM)
			--[[ A run's own server, its run under way: the pictures, slowly. ]]
			if onRunServer() and Workspace:GetAttribute("InLobby") == false and not running then
				running = true
				task.delay(RUN_DELAY, function()
					local began = os.clock()
					local count = Preload.trickle(wanted, RUN_LOT, RUN_PAUSE)
					log.info("%d pictures in %.1f s, behind the run", count, os.clock() - began)
				end)
			end
			return
		end
		warm()
		if not started then
			started = true
			--[[ In turn, what is seen soonest first: Roblox fetches what it is
			     asked for in the order it is asked, and all of this at once
			     put the first frame's pictures behind 251 preview models
			     (measured in Studio, 2026-12-05: 5.6 s for the first 36
			     pictures, then 0.8 s for the other 428). ]]
			task.spawn(function()
				local began = os.clock()
				task.spawn(world)
				local count = Preload.fetch(table.move(wanted, 1, first, 1, {}) :: { string })
				firstIn = true
				log.info("the first %d pictures in %.1f s", count, os.clock() - began)
				while not worldIn do
					task.wait(0.05)
				end
				count = Preload.fetch(wanted)
				log.info("%d more pictures in %.1f s", count, os.clock() - began)
				previews()
			end)
		end
	end
	Workspace:GetAttributeChangedSignal("InLobby"):Connect(refresh)
	Workspace:GetAttributeChangedSignal("RunServer"):Connect(refresh)
	Workspace.ChildAdded:Connect(function(child)
		if child.Name == "Lobby" then
			refresh()
		end
	end)
	refresh()
end

return LobbyPreload
