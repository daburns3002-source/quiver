--!strict
--[[
	Loads uploaded meshes into MeshPart templates, all at once.

	CreateMeshPartAsync yields while it fetches. Asked for one mesh at a time,
	the server spent about 10 seconds at boot on Level 1's 47 meshes before it
	built the first room (owner, 2026-10-22: "why when i start the playtest
	it takes like 10 seconds to load everything"). Every request is started
	together and waited on together, so boot takes about as long as the
	slowest single mesh.

	One cache for the whole server (2026-11-29, `docs/PERFORMANCE.md`): a
	mesh is fetched once however many callers ask, a caller asking for one
	already on its way waits for that fetch, and what a caller asks for first
	is fetched first. So a run's own server can ask for its stage's meshes
	before anything else (`Run/StageAssets`) and leave the other 3,000 to the
	background. Templates are shared: clone one, never change or parent it.

	A fetch that fails is tried again (`Shared/Util/Retry`, 2026-12-05): one
	network hiccup used to leave a model built without that piece for as
	long as the server lived with it. Only a mesh that fails every try is
	warned about and left out.

	Every template is drawn at its true shape (`RenderFidelity.Precise`,
	2026-12-07). Left to `Automatic`, Roblox draws a rougher copy of a mesh
	whenever the graphics quality is under its top level, which is every
	phone: the blocks of a voxel model move against each other, so a slate
	tile's four slabs no longer line up, a bridge's ropes wobble and
	pieces poke into their neighbours, and it changes as the camera travels
	(owner, on a real phone: "there is still major clipping on the arena
	and outer arena"; docs/FIXES.md). The triangle count is the same either
	way (93,500 in a Cliffs room at quality 1, 6, 12 and 21), so nothing is
	saved by the rough copy. `tools/check.sh` keeps `Automatic` out.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Util.Log)
local Retry = require(ReplicatedStorage.Shared.Util.Retry)

local log = Log.forTag("MeshTemplates")

local MeshTemplates = {}

--[[ A mesh asked for: its template once `done` (nil if the fetch failed),
     and who is waiting on it until then. ]]
type Entry = { template: MeshPart?, done: boolean, waiters: { () -> () } }

--[[ By mesh id, and apart for a mesh wanted with its true shape (`precise`):
     the two are different parts. ]]
local entries: { [string]: Entry } = {}

--[[ How many fetches have been started, for the tests and the boot log. ]]
local started = 0

local function request(id: string, precise: boolean): Entry
	local key = if precise then id .. "|precise" else id
	local existing = entries[key]
	if existing then
		return existing
	end
	local entry: Entry = { template = nil, done = false, waiters = {} }
	entries[key] = entry
	started += 1
	task.spawn(function()
		local problem: any = nil
		local came, tries = Retry.run(function(): boolean
			local ok, result = pcall(function()
				return AssetService:CreateMeshPartAsync(id, {
					CollisionFidelity = if precise
						then Enum.CollisionFidelity.PreciseConvexDecomposition
						else Enum.CollisionFidelity.Box,
					RenderFidelity = Enum.RenderFidelity.Precise,
				})
			end)
			if ok and result then
				entry.template = result
				return true
			end
			problem = result
			return false
		end, Retry.mesh)
		if came then
			if tries > 1 then
				log.info("mesh %s loaded on try %d", id, tries)
			end
		else
			log.warn("mesh %s did not load in %d tries: %s", id, tries, tostring(problem))
			-- not kept: whoever asks next tries again
			if entries[key] == entry then
				entries[key] = nil
			end
		end
		entry.done = true
		local waiters = entry.waiters
		entry.waiters = {}
		for _, resume in waiters do
			resume()
		end
	end)
	return entry
end

--[[ A template for every id in `ids`, keyed by id. A mesh that fails to
     load is warned about and left out; callers fall back without it. Its
     collision is its bounding box, or its true shape for an id in
     `precise` (a piece players walk on, like the lobby's campfire paving). ]]
function MeshTemplates.load(
	ids: { string },
	precise: { [string]: boolean }?
): { [string]: MeshPart }
	local wanted: { [string]: Entry } = {}
	for _, id in ids do
		if not wanted[id] then
			wanted[id] = request(id, precise ~= nil and precise[id] == true)
		end
	end

	local pending = 0
	local current = coroutine.running()
	local waiting = false
	for _, entry in wanted do
		if not entry.done then
			pending += 1
			table.insert(entry.waiters, function()
				pending -= 1
				if pending == 0 and waiting then
					task.spawn(current)
				end
			end)
		end
	end
	if pending > 0 then
		waiting = true
		coroutine.yield()
	end

	local templates: { [string]: MeshPart } = {}
	for id, entry in wanted do
		local template = entry.template
		if template then
			templates[id] = template
		end
	end
	return templates
end

--[[ How many meshes have been asked for since the server started. ]]
function MeshTemplates.started(): number
	return started
end

return MeshTemplates
