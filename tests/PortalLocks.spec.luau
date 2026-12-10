--!strict
--[[
	Locked portals (owner, 2026-11-29: "the portals should all have a lock on
	them and be blacked out until they are unlocked by the player"):

	- which portals are locked for a given progress (`Util/PlayPortal.locked`),
	  on made-up portals and on the game's own, a new player's being every one
	  but the first area's;
	- a portal that stands lit is one the server would start, and a locked one
	  it refuses (`Run/Lobby.levelOpen`), for every portal at every step of
	  the campaign;
	- the look (`Fx/PortalLocks`): a locked doorway is dark, its vortex and
	  light off, under one lock picture, the one the area list uses; its name
	  sign is left; opened again it is exactly as it was built; an arch with
	  no levels is drawn the same way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local LevelUnlocks = require(ReplicatedStorage.Shared.Util.LevelUnlocks)
local Lobby = require(ServerScriptService.Server.Run.Lobby)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local PlayPortal = require(ReplicatedStorage.Shared.Util.PlayPortal)
local PortalLocks =
	require((StarterPlayer :: any).StarterPlayerScripts.Client.Fx.PortalLocks) :: any
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local TestRunner = require(script.Parent.TestRunner)

type Progress = { beaten: LevelUnlocks.Beaten, bosses: { [string]: boolean } }

--[[ The campaign a step at a time, as a player goes through it: nothing,
     then each area's last level and boss in turn. ]]
local STEPS: { { level: string, boss: string } } = {
	{ level = "1-5", boss = "MossyGlade" },
	{ level = "2-5", boss = "Thornwood" },
	{ level = "3-7", boss = "DrownedVillage" },
	{ level = "4-7", boss = "BogheartCaverns" },
	{ level = "5-10", boss = "WindsweptCliffs" },
	{ level = "6-10", boss = "FrostpeakPass" },
}

local function after(steps: number): Progress
	local progress: Progress = { beaten = {}, bosses = {} }
	for step = 1, steps do
		progress.beaten[STEPS[step].level] = true
		progress.bosses[STEPS[step].boss] = true
	end
	return progress
end

local function indexOf(name: string): number
	for index, portal in LobbyConfig.portals do
		if portal.name == name then
			return index
		end
	end
	error(`no portal named {name}`)
end

--[[ A doorway as `Run/Lobby` builds an imported one: a textured frame, the
     vortex's plane with its picture and light, and the name sign. ]]
local function doorway(): (Model, MeshPart, Part, SurfaceGui, PointLight, Part)
	local model = Instance.new("Model")
	model.Name = "Portal_2"
	local frame = Instance.new("MeshPart")
	frame.Name = "Frame"
	frame.Color = Color3.new(1, 1, 1)
	frame.TextureID = "rbxassetid://1"
	frame.Parent = model
	local plane = Instance.new("Part")
	plane.Name = "Vortex"
	plane.Size = Vector3.new(7, 8, 0.2)
	plane.Transparency = 1
	plane.Parent = model
	local gui = Instance.new("SurfaceGui")
	gui.Parent = plane
	local light = Instance.new("PointLight")
	light.Parent = plane
	local sign = Instance.new("Part")
	sign.Name = "Sign"
	sign.Color = Color3.fromRGB(70, 34, 112)
	sign.Parent = model
	return model, frame, plane, gui, light, sign
end

local function count(model: Instance, name: string): number
	local found = 0
	for _, item in model:GetDescendants() do
		if item.Name == name then
			found += 1
		end
	end
	return found
end

return function(t: TestRunner.Helper)
	t.test("locked: no levels, or levels not opened yet", function()
		local portals: { PlayPortal.Portal } = {
			{ name = "First", levels = { 1, 2 } },
			{ name = "Second", levels = { 3 }, atLaunch = { requires = "1-2" } },
			{ name = "Third", levels = { 4 }, atLaunch = { boss = "Second" } },
			{ name = "Not built" },
			{ name = "Gated", levels = { 9 }, requires = "1-1" },
		}
		local new = PlayPortal.locked(portals, {}, {}, true)
		t.equal(#new, #portals)
		t.isFalse(new[1], "the first area was locked")
		t.isTrue(new[2] and new[3] and new[4] and new[5], "a new player had more than one open")
		-- with no profile at all, as with an empty one
		local none = PlayPortal.locked(portals, nil, nil, true)
		t.isFalse(none[1], "the first area was locked with no profile")
		t.isTrue(none[2] and none[3] and none[4] and none[5], "no profile opened a portal")
		-- each opens on what it waits for, and on nothing else
		local level = PlayPortal.locked(portals, { ["1-2"] = true }, {}, true)
		t.isFalse(level[2], "a beaten level did not open its portal")
		t.isTrue(level[3], "a level opened a portal that waits on a boss")
		local boss = PlayPortal.locked(portals, {}, { Second = true }, true)
		t.isFalse(boss[3], "a beaten boss did not open its portal")
		t.isTrue(boss[2], "a boss opened a portal that waits on a level")
		t.isFalse(PlayPortal.locked(portals, { ["1-1"] = true }, {}, true)[5])
		-- an area not in the game stays locked whatever is beaten
		local all = PlayPortal.locked(
			portals,
			{ ["1-1"] = true, ["1-2"] = true },
			{ Second = true },
			true
		)
		t.isTrue(all[4], "an arch with no levels opened")
		-- the launch switch off: only a portal's own `requires` holds
		local playtest = PlayPortal.locked(portals, {}, {}, false)
		t.isFalse(playtest[2] or playtest[3], "a launch gate held with the switch off")
		t.isTrue(playtest[4] and playtest[5], "an unbuilt or gated portal opened")
	end)

	t.test("a new player's lobby: every portal locked but Mossy Glade's and Endless's", function()
		local list = PlayPortal.locked(LobbyConfig.portals, {}, {}, true)
		t.equal(#list, #LobbyConfig.portals)
		for index, portal in LobbyConfig.portals do
			t.equal(list[index], index ~= 1 and portal.name ~= "Endless", `{portal.name}`)
		end
	end)

	t.test("each area's boss lights the next portal; Endless is open from the start", function()
		local order = {
			"Mossy Glade",
			"Thornwood",
			"Drowned Village",
			"Bogheart Caverns",
			"Windswept Cliffs",
			"Frostpeak Pass",
		}
		local endless = indexOf("Endless")
		-- from a new player (no area done) to every area done
		for reached = 1, #STEPS + 1 do
			local steps = reached - 1
			local progress = after(steps)
			local list =
				PlayPortal.locked(LobbyConfig.portals, progress.beaten, progress.bosses, true)
			for place, name in order do
				-- area `place` is open once the `place - 1` areas before it are done
				t.equal(list[indexOf(name)], place > steps + 1, `{name} after {steps} areas`)
			end
			-- open from the first join (owner, 2026-12-09)
			t.equal(list[endless], false, `Endless after {steps} areas`)
			for index, portal in LobbyConfig.portals do
				if not portal.levels then
					t.isTrue(list[index], `{portal.name} is not in the game yet`)
				end
			end
		end
	end)

	t.test("a lit portal is one the server starts; a locked one it refuses", function()
		-- from a new player (no area done) to every area done
		for reached = 1, #STEPS + 1 do
			local steps = reached - 1
			local progress = after(steps)
			for _, locks in { true, false } do
				local list =
					PlayPortal.locked(LobbyConfig.portals, progress.beaten, progress.bosses, locks)
				for index, portal in LobbyConfig.portals do
					local stage = Lobby.levelOpen(index, 1, progress.beaten, progress.bosses, locks)
					t.equal(
						stage == nil,
						list[index],
						`{portal.name} after {steps} areas, locks {locks}`
					)
				end
			end
		end
	end)

	t.test("a locked doorway is dark, its vortex and light off, under one lock", function()
		local model, frame, plane, gui, light, sign = doorway()
		local style = LobbyConfig.portalLocked
		local portal = LobbyConfig.portals[indexOf("Thornwood")]
		PortalLocks.lock(model, portal)
		t.isTrue(PortalLocks.isLocked(model), "not locked")
		t.equal(frame.Color, style.frame)
		t.equal(frame.TextureID, "")
		t.isFalse(gui.Enabled, "the vortex still shows")
		t.isFalse(light.Enabled, "the light is still on")
		t.equal(plane.Transparency, 1)
		t.equal(sign.Color, Color3.fromRGB(70, 34, 112), "the name sign was darkened")
		t.equal(count(model, "LockPicture"), 1)
		t.equal(count(model, "Dark"), 1)
		-- the lock is the game's lock picture, in front of the doorway's face
		local lock = model:FindFirstChild("LockPicture", true) :: Part
		local image = lock:FindFirstChildWhichIsA("ImageLabel", true) :: ImageLabel
		t.equal(image.Image, ShopAssets.lock)
		t.equal((image.Parent :: SurfaceGui).LightInfluence, 0)
		local spec = LobbyConfig.portalModels["Thornwood"]
		t.isTrue(
			plane.CFrame:PointToObjectSpace(lock.Position).Z
				> spec.size.Z / 2 - LobbyConfig.portalVortex.forward,
			"the lock hangs inside the doorway"
		)
		t.isTrue(style.lock <= LobbyConfig.portalVortex.size.X, "the lock is wider than the door")
		-- asked again, as pieces arrive: nothing twice, a late piece darkened
		local late = Instance.new("MeshPart")
		late.Name = "Frame"
		late.Color = Color3.new(1, 1, 1)
		late.TextureID = "rbxassetid://2"
		late.Parent = model
		PortalLocks.lock(model, portal)
		t.equal(count(model, "LockPicture"), 1)
		t.equal(count(model, "Dark"), 1)
		t.equal(late.TextureID, "")
		model:Destroy()
	end)

	t.test("opened, a doorway is exactly as it was built", function()
		local model, frame, _plane, gui, light = doorway()
		PortalLocks.lock(model, LobbyConfig.portals[indexOf("Thornwood")])
		PortalLocks.lock(model, LobbyConfig.portals[indexOf("Thornwood")])
		PortalLocks.unlock(model)
		t.isFalse(PortalLocks.isLocked(model), "still locked")
		t.equal(frame.Color, Color3.new(1, 1, 1))
		t.equal(frame.TextureID, "rbxassetid://1")
		t.isTrue(gui.Enabled, "the vortex stayed off")
		t.isTrue(light.Enabled, "the light stayed off")
		t.equal(count(model, "LockPicture"), 0)
		t.equal(count(model, "Dark"), 0)
		t.equal(#model:GetChildren(), 3)
		model:Destroy()
	end)

	t.test("an arch with no levels: dark, the block padlock put away for the picture", function()
		local model = Instance.new("Model")
		model.Name = "Portal_7"
		local mouth = Instance.new("Part")
		mouth.Name = "Mouth"
		mouth.Size = Vector3.new(11, 7.5, 0.3)
		mouth.Color = LobbyConfig.archDark
		mouth.Parent = model
		local stone = Instance.new("Part")
		stone.Name = "Stone"
		stone.Color = LobbyConfig.colours.stoneShade
		stone.Parent = model
		local hung = Instance.new("Part")
		hung.Name = "Lock"
		hung.Color = LobbyConfig.colours.gold
		hung.Parent = model
		PortalLocks.lock(model, { name = "Ember Mines" })
		t.equal(stone.Color, LobbyConfig.portalLocked.frame)
		t.equal(mouth.Color, LobbyConfig.portalLocked.door)
		t.equal(hung.Transparency, 1, "the block padlock still shows under the picture")
		t.equal(count(model, "LockPicture"), 1)
		t.equal(count(model, "Dark"), 0)
		PortalLocks.unlock(model)
		t.equal(stone.Color, LobbyConfig.colours.stoneShade)
		t.equal(hung.Transparency, 0)
		t.equal(count(model, "LockPicture"), 0)
		model:Destroy()
	end)
end
