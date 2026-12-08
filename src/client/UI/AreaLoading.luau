--!strict
--[[
	The loading screen into a level (owner, 2026-11-08: "use one of the
	loading screens until the first rooms models and textures are loaded in.
	the new enemy cards are part of that as well").

	The server parks the first room and fires `AreaLoading`
	(`Run/Party`). `Fx/RoomPreload` fetches it, its enemies' meshes and textures
	and their NEW ENEMY! cards; this holds a screen over all that, says
	`AreaLoaded`, and lifts once the run has really started.

	**Every level, and everything in its first frame** (owner, 2026-12-05:
	"make sure everything loads correctly before displaying and there is no
	missing models or textures"). This was an area's first level only, so
	1-2 to 1-10, the tutorial and NEXT LEVEL showed their room as it loaded;
	and it waited for the room and its enemies alone, so the player's pets,
	the weapon in hand and the run's own HUD came in after it lifted. Now
	the server asks before every stage it starts, and this also fetches the
	party as it will be drawn (`party`) before it says `AreaLoaded`.

	The lobby after the title is held the same way (`lobby`): the title's
	BEGIN ADVENTURE fades to this cover, not to a lobby still arriving, when
	`Fx/LobbyPreload` is not through yet.

	When the server names an area with it, this player has not seen that
	area's cutscene (`Config/AreaCutscenes`): it plays over the loading
	screen while the room loads behind it (`UI/StoryCutscene.playArea`), and
	`AreaLoaded` says it was watched once it ends or is skipped.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ClassScreen = require(script.Parent.ClassScreen)
local CutsceneRules = require(ReplicatedStorage.Shared.Util.CutsceneRules)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local LobbyPreload = require(script.Parent.Parent.Fx.LobbyPreload)
local Preload = require(script.Parent.Parent.Preload)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RoomPreload = require(script.Parent.Parent.Fx.RoomPreload)
local StoryCutscene = require(script.Parent.StoryCutscene)

--[[ The bar's fill, the longest this waits for the room, the longest it then
     waits for the run to start, and the beat the room gets to draw. ]]
local BAR_SECONDS = 6
local FETCH_LIMIT = 18
local START_LIMIT = 6
local SETTLE = 0.35
--[[ The longest a pet's parts are waited for before it is fetched as it
     stands, and the longest the lobby is held after the title. ]]
local PET_ARRIVAL = 3
local LOBBY_LIMIT = 10
--[[ Over everything in a run; after the title, under it (110,
     `UI/IntroCutscene`), so the title fades onto the cover. ]]
local ORDER = 900
local ORDER_UNDER_TITLE = 108

local AreaLoading = {}

local function cover(order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "AreaLoading"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ClassScreen.loadingCover(gui, BAR_SECONDS)
	return gui
end

--[[ This player's pets as the server built them (`ReplicatedStorage.PetPreview`,
     which `Fx/PetPreview` copies to their heel), once every part of each
     has arrived, or as they stand after `PET_ARRIVAL`. ]]
local function pets(): { Instance }
	local out: { Instance } = {}
	local folder = ReplicatedStorage:FindFirstChild("PetPreview")
	if not folder then
		return out
	end
	local player = Players.LocalPlayer
	for _, attribute in Eggs.slots do
		local key = player:GetAttribute(attribute)
		local model = if type(key) == "string" then folder:FindFirstChild(key) else nil
		if model then
			table.insert(out, model)
		end
	end
	local deadline = os.clock() + PET_ARRIVAL
	while os.clock() < deadline do
		local whole = true
		for _, model in out do
			local parts = model:GetAttribute("Parts")
			if type(parts) == "number" and #model:GetChildren() < parts then
				whole = false
			end
		end
		if whole then
			break
		end
		task.wait(0.1)
	end
	return out
end

--[[ What the first frame of a run draws besides its room: every character
     here (the avatar, and the weapon in its hand), this player's pets, and
     the screens built so far, the run's HUD among them. Roblox finds what
     each instance shows. ]]
local function party(): { Instance }
	local list: { Instance } = pets()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			table.insert(list, character)
		end
	end
	for _, screen in Preload.screens() do
		table.insert(list, screen)
	end
	return list
end

--[[ How many holds are running (`busy`). ]]
local holds = 0

--[[ Whether a level's hold is running. On arrival in a run's server the
     join's own loading screen is still up (`first/Loading`), so this draws
     no second one under it, and that one stays until this is through
     (`Main.client`): before, the join's lifted first and this one's
     spotlight flashed for a moment between it and the room. ]]
function AreaLoading.busy(): boolean
	return holds > 0
end

local function show(area: unknown)
	holds += 1
	local player = Players.LocalPlayer
	local gui = if player:GetAttribute("ClientReady") == true then cover(ORDER) else nil
	local began = os.clock()
	local fromLobby = Workspace:GetAttribute("InLobby") == true

	local partyIn = false
	task.spawn(function()
		Preload.fetchInstances(party())
		partyIn = true
	end)
	--[[ The area's cutscene, when the server names the area: over the cover
	     while the room and the party come down behind it. ]]
	local cutscene = CutsceneRules.of(area)
	local watched = false
	local over = true
	if cutscene and not StoryCutscene.playing() then
		over = false
		watched = true
		StoryCutscene.playArea(cutscene, function()
			over = true
		end)
	end
	local _, arena = RoomPreload.awaitNext(FETCH_LIMIT)
	while not partyIn and os.clock() - began < FETCH_LIMIT do
		task.wait(0.05)
	end
	while not over do
		task.wait(0.05)
	end
	Remotes.event(Remotes.AreaLoaded):FireServer(watched)

	--[[ Lifts once the run has really started: out of the lobby, and the
	     room this waited for moved from its park into the Workspace (a
	     level started from a Victory is never in the lobby, so the lobby
	     alone would lift this before the room was swapped in). Or once
	     somebody has taken the party to the lobby instead. ]]
	local deadline = os.clock() + START_LIMIT
	while os.clock() < deadline do
		local inLobby = Workspace:GetAttribute("InLobby") == true
		local parent = if arena then arena.Parent else nil
		local parked = parent ~= nil and parent.Name == "NextArena"
		if (not inLobby and not parked) or (inLobby and not fromLobby) then
			break
		end
		task.wait(0.05)
	end
	task.wait(SETTLE)
	if gui then
		gui:Destroy()
	end
	holds -= 1
end

--[[ The title's BEGIN ADVENTURE into the lobby: nothing where the lobby is
     in already, as it nearly always is by the press; otherwise this cover
     until it is, `LOBBY_LIMIT` at most. ]]
function AreaLoading.lobby()
	if LobbyPreload.ready() then
		return
	end
	task.spawn(function()
		local gui = cover(ORDER_UNDER_TITLE)
		LobbyPreload.await(LOBBY_LIMIT)
		task.wait(SETTLE)
		gui:Destroy()
	end)
end

function AreaLoading.start()
	Remotes.event(Remotes.AreaLoading).OnClientEvent:Connect(function(area: unknown)
		task.spawn(show, area)
	end)
end

return AreaLoading
