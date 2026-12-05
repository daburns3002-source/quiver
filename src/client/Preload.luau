--!strict
--[[
	One place for "fetch this content before it is needed".

	There were three unrelated preloaders before this (`Fx/RoomPreload`,
	`UI/Cards/CardPreload`, `UI/StoryCutscene`) and each had grown its own copy
	of the same three things: a set of ids already asked for, a `pcall` round
	`ContentProvider:PreloadAsync`, and the warm-label trick below. They are all
	here now, so a fix lands once.

	Two different jobs, which are easy to confuse:

	- **Fetching** (`fetch`, `await`) downloads and decodes an asset.
	  `ContentProvider:PreloadAsync` does this whether or not anything is
	  drawing it, and blocks until it is done — so it is always called off the
	  frame, and `await` is the one that may be waited on, because it carries a
	  deadline. There is no way to cancel it, so a slow network shows up as
	  `await` returning false, never as a hang.

	- **Warming** (`warm`, `cool`) keeps an asset in video memory. Roblox only
	  holds the decoded texture for an image something is *drawing*, so a
	  fetched image can still cost a hitch on first use. A warm image sits in a
	  2-pixel, 99%-transparent label on a screen of its own, which draws it
	  without showing it. That costs VRAM, so warm sets are bounded by the
	  caller (`Config/DeviceTiers`) and dropped with `cool` once past.

	A fetch that fails is asked for again (`Shared/Util/Retry`, 2026-12-05).
	`PreloadAsync` reports each asset's own outcome, which nothing here used
	to read: an id was marked fetched the moment it was asked for, so one
	network hiccup left that picture blank for the whole session. Now what
	failed is tried again in the background, and an id that never comes is
	forgotten, so whoever wants it next asks afresh.

	Content only: nothing here decides what is drawn, and nothing gameplay
	reads it.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Log = require(ReplicatedStorage.Shared.Util.Log)
local Retry = require(ReplicatedStorage.Shared.Util.Retry)

local log = Log.forTag("Preload")

local Preload = {}

--[[ Every id `fetch` has already asked for, so a second caller wanting the
     same arena or the same card icon asks for nothing again. ]]
local fetched: { [string]: boolean } = {}

--[[ The warm sets by name, each its screen and the label holding each id. A
     set is one caller's business ("Story", "Cards"), so one can be cooled
     without disturbing another. ]]
type WarmSet = { gui: ScreenGui, labels: { [string]: ImageLabel } }
local warmSets: { [string]: WarmSet } = {}

--[[ Whether `value` is an asset id this module can fetch. Config modules hold
     plenty of other strings (names, words, colours' keys) and handing one to
     `PreloadAsync` is an error, not a no-op. ]]
local function isAssetId(value: any): boolean
	return type(value) == "string" and string.find(value, "^rbxassetid://") ~= nil
end

--[[ Every asset id inside `value`, walking tables, in no particular order.
     `skip` is a table not to descend into, for a caller that handles part of
     its config itself (`CardPreload` and its icons). ]]
function Preload.idsIn(value: any, skip: any?): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	local function walk(inner: any)
		if isAssetId(inner) then
			if not seen[inner] then
				seen[inner] = true
				table.insert(out, inner)
			end
		elseif type(inner) == "table" and inner ~= skip then
			for _, nested in inner :: { [any]: any } do
				walk(nested)
			end
		end
	end
	walk(value)
	return out
end

--[[ The ids of `list` not already asked for, marked as asked. Separate from
     `fetch` so a caller can count what is actually new before deciding to
     spend a frame on it. ]]
local function unfetched(list: { string }): { string }
	local out: { string } = {}
	for _, id in list do
		if isAssetId(id) and not fetched[id] then
			fetched[id] = true
			table.insert(out, id)
		end
	end
	return out
end

--[[ What `PreloadAsync` is handed for `list`: each instance as it is, and
     each id on an image label of its own that is in no screen.

     **A bare id fetches nothing.** `PreloadAsync` loads what an instance
     shows; given an id as a string it answers Failure at once and asks the
     network for nothing (measured in Studio, 2026-12-05: 55 pictures never
     shown, asked for by id, "failed" in 0.06 s, and three seconds later
     took the 1.2 s of pictures never asked for at all; on labels they came
     in as Success). Every fetch by id here, the lobby's 428 pictures, the
     cards, a room's textures, the story's frames, had been doing nothing:
     a picture was only fetched as it was first drawn. Every id this module
     is given is a picture or a texture, so a label is the right holder. ]]
local function holders(list: { any }): ({ Instance }, { Instance })
	local asked: { Instance } = {}
	local made: { Instance } = {}
	for _, item in list do
		if typeof(item) == "Instance" then
			table.insert(asked, item)
		elseif isAssetId(item) then
			local label = Instance.new("ImageLabel")
			label.Image = item
			table.insert(asked, label)
			table.insert(made, label)
		end
	end
	return asked, made
end

--[[ One `PreloadAsync` of `list` (ids, or instances whose content Roblox
     finds): what it could not fetch, as content ids, and the error if the
     call itself threw. ]]
local function load(list: { any }): ({ string }, string?)
	local failed: { string } = {}
	local asked, made = holders(list)
	local ok, problem = pcall(function()
		ContentProvider:PreloadAsync(asked, function(id: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success and isAssetId(id) then
				table.insert(failed, id)
			end
		end)
	end)
	for _, label in made do
		label:Destroy()
	end
	return failed, if ok then nil else tostring(problem)
end

--[[ `holders`, for a spec: how many instances a list becomes, and how many
     of them were made for ids. ]]
function Preload.holdersFor(list: { any }): (number, number)
	local asked, made = holders(list)
	for _, label in made do
		label:Destroy()
	end
	return #asked, #made
end

--[[ Asks again, in a task of its own, for what a fetch could not get
     (`Retry.content`). What never comes is forgotten, so the next caller to
     want it asks afresh, and is said once. ]]
local function again(failed: { string })
	if #failed == 0 then
		return
	end
	task.spawn(function()
		local left = failed
		local came, tries = Retry.run(
			function(): boolean
				left = (load(left))
				return #left == 0
			end,
			Retry.content,
			function(seconds: number)
				task.wait(seconds)
			end
		)
		if came then
			log.info("%d assets loaded after %d more tries", #failed, tries)
			return
		end
		for _, id in left do
			fetched[id] = nil
		end
		log.warn("%d assets did not load in %d more tries, the first %s", #left, tries, left[1])
	end)
end

--[[ Downloads and decodes every id of `list` not already asked for. Blocks
     until Roblox is done, so this belongs in a spawned task or inside
     `await`; returns how many were new.

	 Instances may be passed too (an arena model, whose meshes and textures
	 Roblox walks for itself) by handing them straight to `fetchInstances`. ]]
function Preload.fetch(list: { string }): number
	local todo = unfetched(list)
	if #todo == 0 then
		return 0
	end
	local failed, problem = load(todo)
	if problem then
		log.warn("%d assets did not load: %s", #todo, problem)
	end
	again(failed)
	return #todo
end

--[[ The same for instances, whose own content Roblox finds (an arena model's
     meshes and textures). Not deduplicated: an instance is asked for once by
     whoever parked it. ]]
function Preload.fetchInstances(list: { Instance })
	if #list == 0 then
		return
	end
	local failed, problem = load(list)
	if problem then
		log.warn("%d instances did not load: %s", #list, problem)
	end
	again(failed)
end

--[[ Fetches `list` in a task of its own, and runs `done` with how many were
     new once it is in. For everything that must not hold up a frame. ]]
function Preload.fetchAsync(list: { string }, done: ((number) -> ())?)
	task.spawn(function()
		local count = Preload.fetch(list)
		if done then
			done(count)
		end
	end)
end

--[[ Fetches `list` and waits up to `seconds` for it. True when it is all in,
     false when the deadline passed first — the fetch carries on in the
     background either way, because `PreloadAsync` cannot be called off.

	 This is the only way anything here may be waited on: a caller that blocks
	 on a bare `fetch` blocks for as long as the network takes, which on a
	 phone is unbounded. ]]
function Preload.await(list: { string }, seconds: number): boolean
	local todo = unfetched(list)
	if #todo == 0 then
		return true
	end
	local finished = false
	task.spawn(function()
		local failed, problem = load(todo)
		if problem then
			log.warn("%d assets did not load: %s", #todo, problem)
		end
		again(failed)
		finished = true
	end)
	local deadline = os.clock() + seconds
	while not finished and os.clock() < deadline do
		task.wait(0.05)
	end
	if not finished then
		log.info("%d assets still loading after %.1f s", #todo, seconds)
	end
	return finished
end

--[[ `await`, for instances: fetches what `list` shows (a room, a character,
     a whole screen built and not yet opened) and waits up to `seconds` for
     it. True when it is all in; the fetch carries on past the deadline. For
     a loading screen to hold on (`UI/AreaLoading`, `Fx/LobbyPreload`). ]]
function Preload.awaitInstances(list: { Instance }, seconds: number): boolean
	if #list == 0 then
		return true
	end
	local finished = false
	task.spawn(function()
		Preload.fetchInstances(list)
		finished = true
	end)
	local deadline = os.clock() + seconds
	while not finished and os.clock() < deadline do
		task.wait(0.05)
	end
	if not finished then
		log.info("%d instances still loading after %.1f s", #list, seconds)
	end
	return finished
end

--[[ How many pictures `root` shows (itself and everything under it) that
     are not in yet: never asked for, or still on their way. One that
     failed is not counted, since no wait brings it. Asked of Roblox, so it
     is true whoever fetched them; costs no network and no frame.
     Thumbnails and Roblox's own built-in pictures are not counted. ]]
function Preload.pending(root: Instance): number
	local count = 0
	local seen: { [string]: boolean } = {}
	local function look(item: Instance)
		if not (item:IsA("ImageLabel") or item:IsA("ImageButton")) then
			return
		end
		local id = item.Image
		if seen[id] or not isAssetId(id) then
			return
		end
		seen[id] = true
		local ok, status = pcall(function()
			return ContentProvider:GetAssetFetchStatus(id)
		end)
		if
			ok
			and (status == Enum.AssetFetchStatus.None or status == Enum.AssetFetchStatus.Loading)
		then
			count += 1
		end
	end
	look(root)
	for _, item in root:GetDescendants() do
		look(item)
	end
	return count
end

--[[ Every screen built so far, the ones waiting to be opened among them:
     what a loading screen fetches so the first frame under it is whole.
     The warm sets are left out: they are this module's own, drawn already,
     and 600 of them cost two seconds to ask about again. ]]
function Preload.screens(): { Instance }
	local out: { Instance } = {}
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	for _, child in if gui then gui:GetChildren() else {} do
		if string.sub(child.Name, 1, 5) ~= "Warm_" then
			table.insert(out, child)
		end
	end
	return out
end

--[[ `fetch`, a few at a time with a breath between, for a long list that
     must not crowd out what the game asks for meanwhile (a run's next room,
     `Fx/RoomPreload`). Yields until the list is through; returns how many
     were new. `go`, if given, is asked before each lot and ends it early. ]]
function Preload.trickle(list: { string }, lot: number, pause: number, go: (() -> boolean)?): number
	local count = 0
	local from = 1
	while from <= #list do
		if go and not go() then
			break
		end
		local to = math.min(from + lot - 1, #list)
		local new = Preload.fetch(table.move(list, from, to, 1, {}) :: { string })
		count += new
		from = to + 1
		if new > 0 then
			task.wait(pause)
		end
	end
	return count
end

--[[ The screen a warm set's labels live on, made on first use. Its own
     ScreenGui, under everything, so cooling a set cannot take anything else
     with it. ]]
local function warmGui(name: string): WarmSet
	local set = warmSets[name]
	if set then
		return set
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = `Warm_{name}`
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -100
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local made: WarmSet = { gui = gui, labels = {} }
	warmSets[name] = made
	return made
end

--[[ Keeps every id of `list` drawn, out of sight, in the set called `name`.
     Already-warm ids are left alone, so this may be called every frame with a
     moving window. ]]
function Preload.warm(name: string, list: { string })
	if #list == 0 then
		return
	end
	local set = warmGui(name)
	for _, id in list do
		if not isAssetId(id) or set.labels[id] then
			continue
		end
		local image = Instance.new("ImageLabel")
		image.Name = "Warm"
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Size = UDim2.fromOffset(2, 2)
		image.ImageTransparency = 0.99
		image.Image = id
		image.Parent = set.gui
		set.labels[id] = image
	end
end

--[[ Drops the warm labels for `list` from the set called `name`, freeing their
     video memory. The ids stay fetched, so warming one again is free of the
     network. ]]
function Preload.cool(name: string, list: { string })
	local set = warmSets[name]
	if not set then
		return
	end
	for _, id in list do
		local label = set.labels[id]
		if label then
			label:Destroy()
			set.labels[id] = nil
		end
	end
end

--[[ Draws each model for a few frames, out of sight, one after another, so its
     meshes and textures are built before a screen first stands it up. Fetching
     only downloads a model parked in ReplicatedStorage; nothing has drawn it.
     Yields for as long as that takes, so it belongs in a task of its own. ]]
function Preload.drawModels(models: { Model })
	local gui = Instance.new("ScreenGui")
	gui.Name = "Warm_Models"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -100
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.ImageTransparency = 0.99
	view.Size = UDim2.fromOffset(64, 64)
	view.Parent = gui
	local camera = Instance.new("Camera")
	camera.Parent = view
	view.CurrentCamera = camera
	for _, model in models do
		local copy = model:Clone()
		local box, size = copy:GetBoundingBox()
		camera.CFrame =
			CFrame.lookAt(box.Position + Vector3.new(0, 0, size.Magnitude * 2), box.Position)
		copy.Parent = view
		for _ = 1, 3 do
			RunService.RenderStepped:Wait()
		end
		copy:Destroy()
	end
	gui:Destroy()
end

--[[ Drops a whole warm set and its screen. ]]
function Preload.coolAll(name: string)
	local set = warmSets[name]
	if not set then
		return
	end
	set.gui:Destroy()
	warmSets[name] = nil
end

return Preload
