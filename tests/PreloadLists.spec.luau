--!strict
--[[
	Every picture has a preloader (`Util/PreloadLists`; owner, 2026-12-05:
	"make sure everything loads correctly before displaying and there is no
	missing models or textures").

	A picture is blank until fetched, and it is only fetched ahead if some
	list names it. Seven config modules' pictures were in no list when this
	was written. The first test walks every module in `Config`, so a new one
	with pictures fails here until it is in the lobby's list or names its
	own preloader in `elsewhere`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PreloadLists = require(ReplicatedStorage.Shared.Util.PreloadLists)
local TestRunner = require(script.Parent.TestRunner)

local Config = ReplicatedStorage.Shared.Config

return function(t: TestRunner.Helper)
	t.test("every picture in a config module is in a preload list", function()
		local listed: { [string]: boolean } = {}
		for _, id in PreloadLists.lobby() do
			listed[id] = true
		end
		local modules, pictures = 0, 0
		for _, child in Config:GetChildren() do
			if not child:IsA("ModuleScript") or PreloadLists.elsewhere[child.Name] then
				continue
			end
			local ok, value = pcall(require :: any, child)
			if not ok then
				continue
			end
			local ids = PreloadLists.pictures(value)
			if #ids > 0 then
				modules += 1
			end
			local missing: string? = nil
			local count = 0
			for _, id in ids do
				pictures += 1
				if not listed[id] then
					count += 1
					missing = missing or id
				end
			end
			t.isTrue(
				count == 0,
				`Config/{child.Name}: {count} pictures in no preload list, the first {missing}`
			)
		end
		t.isTrue(modules >= 15, `only {modules} modules with pictures were read`)
		t.isTrue(pictures > 400, `only {pictures} pictures were read`)
	end)

	t.test("the lists name modules that are there", function()
		for _, name in PreloadLists.lobbyModules do
			local found = Config:FindFirstChild(name)
			t.isTrue(found ~= nil and found:IsA("ModuleScript"), `no Config/{name}`)
			t.isNil(PreloadLists.elsewhere[name], `{name} is in both lists`)
		end
		for name in PreloadLists.elsewhere do
			local found = Config:FindFirstChild(name)
			t.isTrue(found ~= nil and found:IsA("ModuleScript"), `no Config/{name}`)
		end
	end)

	t.test("the lobby's list has each picture once, the reveals' textures first", function()
		local list, leading = PreloadLists.lobby()
		--[[ What a loading screen holds the lobby for: a handful, not the
		     whole list, which is ten seconds of fetching. ]]
		t.isTrue(leading > 0 and leading < 120, `{leading} pictures lead the list`)
		local seen: { [string]: boolean } = {}
		for _, id in list do
			t.isTrue(not seen[id], `{id} is listed twice`)
			seen[id] = true
		end
		local GearAssets = require(Config.GearAssets) :: any
		local first = PreloadLists.pictures(GearAssets.models)
		t.isTrue(#first > 0, "the eggs and chests have textures")
		for index, id in first do
			t.equal(list[index], id)
		end
		t.isTrue(leading > #first, "the lobby's own pictures lead it too")
		local Lobby = require(Config.Lobby) :: any
		for _, id in PreloadLists.pictures(Lobby) do
			local at = table.find(list, id)
			t.isTrue(at ~= nil and at <= leading, `the lobby's {id} is not in its first frame's`)
		end
		-- the same list every time: its order is the warm budget's
		t.isTrue((PreloadLists.lobby()) == list, "the list is built once")
	end)

	t.test("a model's pieces are no pictures, and the walk is steady", function()
		local value = {
			icon = "rbxassetid://3",
			mesh = "rbxassetid://90",
			meshId = "rbxassetid://91",
			textureId = "rbxassetid://92",
			name = "not an id",
			inner = { "rbxassetid://1", "rbxassetid://2", { texture = "rbxassetid://4" } } :: { any },
			again = "rbxassetid://3",
			size = 7,
		}
		local ids = PreloadLists.pictures(value)
		-- keys by name: again (3), icon (3 again, skipped), inner (1, 2, 4)
		t.equal(
			table.concat(ids, " "),
			"rbxassetid://3 rbxassetid://1 rbxassetid://2 rbxassetid://4"
		)
		t.equal(#PreloadLists.pictures(nil), 0)
		t.equal(#PreloadLists.pictures("rbxassetid://"), 0)
		-- a table that holds itself is walked once
		local loop: { [string]: any } = { picture = "rbxassetid://5" }
		loop.self = loop
		t.equal(#PreloadLists.pictures(loop), 1)
	end)
end
