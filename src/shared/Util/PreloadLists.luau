--!strict
--[[
	Which pictures a client fetches before a screen can show them (owner,
	2026-12-05: "make sure everything loads correctly before displaying and
	there is no missing models or textures").

	A picture shows blank until it has been fetched, and a fetch only starts
	when something asks: a preloader with the id in its list, or the screen
	drawing it, which is the blank. Seven config modules' pictures were in
	nobody's list (the lobby bar's gift and badges, the store's passes, the
	trails, the bosses' icons on the portal screens, the pets' aura, the
	lobby's sky and the pulse under its pads), so each came in a moment
	after its screen.

	This is the lobby's list, and the rule that keeps it whole:
	`tests/PreloadLists.spec` walks every module in `Config` and fails on a
	picture that is neither in this list nor in a module `elsewhere` names
	a preloader for. A new config module with pictures either goes into
	`lobbyModules` or names who fetches it.

	Pure: config in, ids out. The fetching is `Client/Preload`'s.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config

local PreloadLists = {}

--[[ The keys a model's pieces are named by: a mesh is no picture (asked for
     as one it only errors), and a model's own texture comes with the
     instance wearing it (`Preload.fetchInstances`). ]]
local MODEL_KEYS: { [string]: boolean } = { mesh = true, meshId = true, textureId = true }

local function isAssetId(value: any): boolean
	return type(value) == "string" and string.find(value, "^rbxassetid://%d") ~= nil
end

--[[ Every picture's id inside `value`, walking tables in a steady order
     (lists as they stand, then keys by name), each once. Ids under a
     model's keys are left out. ]]
function PreloadLists.pictures(value: any): { string }
	local out: { string } = {}
	local seen: { [any]: boolean } = {}
	local function walk(inner: any)
		if isAssetId(inner) then
			if not seen[inner] then
				seen[inner] = true
				table.insert(out, inner)
			end
			return
		end
		if type(inner) ~= "table" or seen[inner] then
			return
		end
		seen[inner] = true
		local count = #inner
		for index = 1, count do
			walk(inner[index])
		end
		local keys: { string } = {}
		for key in inner do
			if type(key) == "string" and not MODEL_KEYS[key] then
				table.insert(keys, key)
			end
		end
		table.sort(keys)
		for _, key in keys do
			walk(inner[key])
		end
	end
	walk(value)
	return out
end

--[[ The config modules of the lobby's list, most important first: the
     order they are fetched in, and the order a device's warm budget is
     spent in (`DeviceTiers.warmLobbyImages`, `Fx/LobbyPreload`). The first
     `FIRST` are what the lobby shows the moment it is on screen: its bar's
     gift and badges, and the portals, sky and pads of the lobby itself. ]]
PreloadLists.lobbyModules = table.freeze({
	"HookAssets",
	"BossBadges",
	"Lobby",
	"GearUiAssets",
	"HatchUiAssets",
	"OptcAssets",
	"ShopAssets",
	"GearAssets",
	"Dex",
	"NewEnemies",
	"LoadingScreen",
	"RobuxStore",
	"Trails",
	"BossBanners",
	"PetAuras",
	"EndScreenAssets",
	"ClassSelect",
})
local FIRST = 3

--[[ Config modules whose ids are fetched by somebody else, and by whom. ]]
PreloadLists.elsewhere = table.freeze({
	-- every class's cards from the story on, and a class's own kept drawn
	CardAssets = "UI/Cards/CardPreload",
	-- the story's frames, for a player who is shown it
	Story = "UI/StoryCutscene",
	-- a beat's pictures behind the Victory that owes it
	StoryBeats = "UI/StoryBeat",
	-- an area cutscene's frames, behind the Victory or the loading screen
	-- that owes it (`StoryCutscene.preload`)
	AreaCutscenes = "UI/StoryCutscene",
	-- sounds, loaded as sounds at start
	Sounds = "Fx/SoundFx",
	Music = "Fx/MusicFx",
	-- the Angel's mesh, built by the server
	AngelDesign = "Run/AngelProp",
} :: { [string]: string })

local function module(name: string): any
	local found = Config:FindFirstChild(name)
	if not found or not found:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require :: any, found)
	return if ok then value else nil
end

local lobbyList: { string }? = nil
local lobbyFirst = 0

--[[ Every picture the lobby and its screens can show, most important
     first, and how many of them lead it as the lobby's first frame: a
     loading screen holds for those (`Fx/LobbyPreload.await`), and the rest
     come in behind the lobby, each screen waiting for its own as it opens
     (`UI/Chunky.hold`). The eggs' and chests' own textures lead: a reveal's
     model is plain grey without them. Frozen: a caller that adds to it
     copies it. ]]
function PreloadLists.lobby(): ({ string }, number)
	if lobbyList then
		return lobbyList, lobbyFirst
	end
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	local function take(list: { string })
		for _, id in list do
			if not seen[id] then
				seen[id] = true
				table.insert(out, id)
			end
		end
	end
	local gear = module("GearAssets")
	take(PreloadLists.pictures(if type(gear) == "table" then gear.models else nil))
	for index, name in PreloadLists.lobbyModules do
		take(PreloadLists.pictures(module(name)))
		if index == FIRST then
			lobbyFirst = #out
		end
	end
	table.freeze(out)
	lobbyList = out
	return out, lobbyFirst
end

return PreloadLists
