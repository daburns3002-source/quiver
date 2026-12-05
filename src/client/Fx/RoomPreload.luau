--!strict
--[[
	Loads the next room while this one is played (owner, 2026-10-26: "next
	rooms need to preload while playing current room (very important) this
	will help a lot with stuttering and load times").

	The server builds the next room mid-fight and parks it in
	`ReplicatedStorage.NextArena` (`Arena.prepare`), so its parts reach this
	client during the fight and walking through the door only moves them into
	Workspace. Here everything they draw is fetched as they arrive: the
	arena's meshes and textures, and for the enemies the room brings (its
	`Roster` attribute) their meshes, their NEW ENEMY! picture and sheet, a
	boss's banner icon and the boss music. Sounds are all loaded at join
	(`SoundFx.preload`), and enemies animate from data, with no animation
	assets to fetch.

	Content only: nothing is drawn or kept that the next room would not hold
	anyway, so a phone carries no more than that room's own content, a
	little earlier.

	The server's effect models are fetched here too, as they arrive
	(`watchEffects`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BossBanners = require(ReplicatedStorage.Shared.Config.BossBanners)
local EnemyDesigns = require(ReplicatedStorage.Shared.Config.EnemyDesigns)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Music = require(ReplicatedStorage.Shared.Config.Music)
local NewEnemies = require(ReplicatedStorage.Shared.Config.NewEnemies)

local Preload = require(script.Parent.Parent.Preload)

local log = Log.forTag("RoomPreload")

local RoomPreload = {}

local function importedRows(model: string): { any }
	local folder = ReplicatedStorage.Shared.Config:FindFirstChild("ImportedModels")
	local module = folder and folder:FindFirstChild(model)
	if not module or not module:IsA("ModuleScript") then
		return {}
	end
	local ok, rows = pcall(require :: any, module)
	return if ok and type(rows) == "table" then rows else {}
end

--[[ Every enemy config by its `displayName`, for the bosses' titles. ]]
local function configsByName(): { [string]: Balance.EnemyConfig }
	local out: { [string]: Balance.EnemyConfig } = {}
	for _, config in Balance.Enemies :: any do
		if type(config) == "table" and type(config.displayName) == "string" then
			out[config.displayName] = config
		end
	end
	return out
end

--[[ The content ids an enemy kind draws, by `EnemyConfig.displayName`. ]]
function RoomPreload.enemyContent(
	name: string,
	configs: { [string]: Balance.EnemyConfig }?
): { string }
	local list: { string } = {}
	local seen: { [string]: boolean } = {}
	--[[ A texture worn as a stored SurfaceAppearance (`Enemies/EnemyModel`)
	     is no picture `PreloadAsync` can fetch: it only logged "No asset
	     content representation found". The part wearing it loads it. ]]
	local surfaces = ReplicatedStorage:FindFirstChild("EnemySurfaces")
	local function put(id: any)
		if type(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			local digits = string.match(id, "%d+")
			if surfaces and digits and surfaces:FindFirstChild(digits) then
				return
			end
			table.insert(list, id)
		end
	end

	--[[ Textures and pictures only. `PreloadAsync` takes a bare id as an image,
	     so a mesh id only ever logged "Asset type does not match requested type"
	     and fetched nothing. A mesh is fetched with the instance that holds it. ]]
	local design = (EnemyDesigns :: any)[name]
	if type(design) == "table" then
		for _, spec in design do
			if type(spec) == "table" then
				put(spec.textureId)
			end
		end
	end
	local imported = (EnemyDesigns.Imported :: any)[name]
	if type(imported) == "table" and type(imported.model) == "string" then
		for _, row in importedRows(imported.model) do
			put(row.textureId)
		end
	end

	local met = (NewEnemies.enemies :: any)[name]
	if met then
		put(met.picture)
		local sheet = (NewEnemies.sheets :: any)[met.area]
		if sheet then
			put(sheet.top)
			put(sheet.bottom)
		end
	end

	local config = (configs or configsByName())[name]
	local boss = config and config.boss
	if boss then
		local banner = (BossBanners.bosses :: any)[boss.title]
		put(banner and banner.icon)
	end
	return list
end

--[[ A boss's music, as sounds: `PreloadAsync` takes a bare id as an image, so
     the track must go as an instance or it is not fetched at all, and its
     intro is timed to the banner. ]]
local function bossSounds(): { Instance }
	local sounds: { Instance } = {}
	for _, track in Music.playlists.Boss do
		local sound = Instance.new("Sound")
		sound.SoundId = track.id
		table.insert(sounds, sound)
	end
	return sounds
end

--[[ Waits for the parked room to have fully arrived, so what is fetched is the
     whole of it and not the first few parts. Bounded: a room that never
     finishes arriving is fetched as it stands. ]]
local ARRIVAL_LIMIT = 10

local function arrived(arena: Instance)
	local want = arena:GetAttribute("Parts")
	if type(want) ~= "number" then
		return
	end
	local deadline = os.clock() + ARRIVAL_LIMIT
	while #arena:GetDescendants() < want and os.clock() < deadline do
		task.wait(0.05)
	end
end

local function load(arena: Instance)
	local began = os.clock()
	local ids: { string } = {}
	local hasBoss = false
	local configs = configsByName()
	local roster = arena:GetAttribute("Roster")
	if type(roster) == "string" then
		for name in string.gmatch(roster, "[^,]+") do
			for _, id in RoomPreload.enemyContent(name, configs) do
				table.insert(ids, id)
			end
			local config = configs[name]
			hasBoss = hasBoss or (config ~= nil and config.boss ~= nil)
		end
	end

	--[[ Deduplication is `Preload`'s: a room of the same enemies as the last
	     one asks the network for nothing again, and so does anything else
	     that has already fetched the same mesh. ]]
	task.spawn(function()
		arrived(arena)
		-- the arena's own meshes and textures, then the enemies'
		Preload.fetchInstances({ arena })
		if hasBoss then
			Preload.fetchInstances(bossSounds())
		end
		local count = Preload.fetch(ids)
		log.info("next room loaded in %.2f s (%d new enemy assets)", os.clock() - began, count)
		arena:SetAttribute("PreloadedIn", os.clock() - began)
	end)
end

--[[ Yields until the room parked in `NextArena` is fetched, up to `limit`
     seconds. False when it was not in time; the room, when there is one. ]]
function RoomPreload.awaitNext(limit: number): (boolean, Instance?)
	local deadline = os.clock() + limit
	local last: Instance? = nil
	while os.clock() < deadline do
		local park = ReplicatedStorage:FindFirstChild("NextArena")
		for _, arena in if park then park:GetChildren() else {} do
			last = arena
			if arena:GetAttribute("PreloadedIn") ~= nil then
				return true, arena
			end
		end
		task.wait(0.05)
	end
	return false, last
end

--[[ The effect models the server builds for clients to copy
     (`ReplicatedStorage.UpgradeEffects`: the pets' strikes first, then the
     cards' and the bosses'), fetched as they arrive, a lot at a time. A
     copy made for a first strike used to start its fetch then, so the first
     Meteor or pet shot of a session was drawn after it had landed. ]]
local EFFECTS = "UpgradeEffects"
local EFFECT_LOT = 0.5

local function watchEffects(folder: Instance)
	local waiting: { Instance } = {}
	local draining = false
	local function add(child: Instance)
		table.insert(waiting, child)
		if draining then
			return
		end
		draining = true
		task.spawn(function()
			while #waiting > 0 do
				task.wait(EFFECT_LOT)
				local lot = waiting
				waiting = {}
				Preload.fetchInstances(lot)
			end
			draining = false
		end)
	end
	for _, child in folder:GetChildren() do
		add(child)
	end
	folder.ChildAdded:Connect(add)
end

function RoomPreload.start()
	local function watch(park: Instance)
		if park.Name == EFFECTS then
			watchEffects(park)
			return
		end
		if park.Name ~= "NextArena" then
			return
		end
		for _, child in park:GetChildren() do
			load(child)
		end
		park.ChildAdded:Connect(load)
	end
	for _, child in ReplicatedStorage:GetChildren() do
		watch(child)
	end
	ReplicatedStorage.ChildAdded:Connect(watch)
end

return RoomPreload
