--!strict
--[[
	Builds every upgrade effect the owner imported (`Config/ImportedModels/Fx*`,
	from tools/imports_to_luau.py) once, as models in
	ReplicatedStorage.UpgradeEffects, for `Fx/Upgrades/UpgradeFx` to copy.

	Each part is rebuilt from its mesh id the way enemy meshes are
	(`Util/MeshTemplates`), at the size and place the import gave it, so
	`Fx/ModelAnimator` can play the effect's own clips on a copy. The effects
	were merged for phones before import (assets/models/effects/
	optimise_effect.py), so an effect is a handful of parts.

	Built in the background: the run does not wait on 600 mesh fetches, and an
	effect asked for before its model arrives is simply not drawn. A run's
	own server builds the pieces its party's pets strike with first
	(`buildFor`, from `Run/StageAssets`: a pet's first strike is seconds into
	the first room) and the rest, the cards' and the bosses', once that room
	is under way (2026-11-29, `docs/PERFORMANCE.md`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Util.Log)
local MeshTemplates = require(script.Parent.Parent.Util.MeshTemplates)

local log = Log.forTag("UpgradeEffects")

local UpgradeEffects = {}

local FOLDER = "UpgradeEffects"
--[[ The ImportedModels modules that are effects. ]]
local PREFIX = "Fx"

type PartSpec = {
	name: string,
	meshId: string,
	textureId: string,
	color: { number },
	material: string,
	transparency: number,
	size: { number },
	cframe: { number },
}

--[[ The folder, once the first effect is built, and each effect asked for:
     being built, or built. ]]
local out: Folder? = nil
local state: { [string]: "building" | "built" } = {}

local function spec(key: string): { PartSpec }?
	if string.sub(key, 1, #PREFIX) ~= PREFIX then
		return nil
	end
	local folder = ReplicatedStorage.Shared.Config:FindFirstChild("ImportedModels")
	local module = folder and folder:FindFirstChild(key)
	if module and module:IsA("ModuleScript") then
		return (require :: any)(module)
	end
	return nil
end

local function allKeys(): { string }
	local keys: { string } = {}
	local folder = ReplicatedStorage.Shared.Config:FindFirstChild("ImportedModels")
	if folder then
		for _, module in folder:GetChildren() do
			if module:IsA("ModuleScript") and string.sub(module.Name, 1, #PREFIX) == PREFIX then
				table.insert(keys, module.Name)
			end
		end
	end
	return keys
end

local function make(key: string, parts: { PartSpec }, templates: { [string]: MeshPart }): Model?
	local model = Instance.new("Model")
	model.Name = key
	-- the clip data's name; a copy is tagged for ModelAnimator, never this
	model:SetAttribute("ModelClips", key)
	for _, p in parts do
		local template = templates[p.meshId]
		if not template then
			continue
		end
		local part = template:Clone()
		part.Name = p.name
		part.Size = Vector3.new(p.size[1], p.size[2], p.size[3])
		local c = p.cframe
		part.CFrame =
			CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
		part.Color = Color3.new(p.color[1], p.color[2], p.color[3])
		part.Material = (Enum.Material :: any)[p.material] or Enum.Material.SmoothPlastic
		part.Transparency = p.transparency
		if p.textureId ~= "" then
			part.TextureID = p.textureId
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		-- an effect's shadow is a second dark shape for the eye to read
		part.CastShadow = false
		part.Parent = model
	end
	if #model:GetChildren() == 0 then
		return nil
	end
	model.WorldPivot = CFrame.new()
	-- how many parts a client must have before it copies the effect
	model:SetAttribute("Parts", #model:GetChildren())
	return model
end

--[[ Builds the effects named `keys` that nobody has asked for yet. The
     first build fills the folder before clients see it; a later one adds
     to a folder they already have, an effect or two a frame, so a run never
     takes sixty models in one frame. Yields while the meshes are fetched. ]]
local function buildKeys(keys: { string })
	local todo: { [string]: { PartSpec } } = {}
	local ids: { string } = {}
	for _, key in keys do
		if state[key] == nil then
			local parts = spec(key)
			if parts then
				state[key] = "building"
				todo[key] = parts
				for _, p in parts do
					table.insert(ids, p.meshId)
				end
			end
		end
	end
	if next(todo) == nil then
		return
	end
	local templates = MeshTemplates.load(ids)

	local existing = out
	local fresh = existing == nil
	local folder: Folder = existing or Instance.new("Folder")
	if fresh then
		folder.Name = FOLDER
		out = folder
	end
	local count = 0
	for key, parts in todo do
		local model = make(key, parts, templates)
		if model then
			model.Parent = folder
		end
		state[key] = "built"
		folder:SetAttribute("Effects", #folder:GetChildren())
		count += 1
		if not fresh and count % 2 == 0 then
			task.wait()
		end
	end
	if fresh then
		folder.Parent = ReplicatedStorage
	end
	log.info("built %d upgrade effects", count)
end

local started = false

--[[ Starts building every effect not built yet, in the background. ]]
function UpgradeEffects.start()
	if not started then
		started = true
		task.spawn(buildKeys, allKeys())
	end
end

--[[ Builds the effects named `keys` now, ahead of the rest, and waits until
     they stand in the folder, `seconds` at most. A name that is no effect
     is passed over. Yields. ]]
function UpgradeEffects.buildFor(keys: { string }, seconds: number?)
	buildKeys(keys)
	local deadline = os.clock() + (seconds or 20)
	while os.clock() < deadline do
		local waiting = false
		for _, key in keys do
			if state[key] == "building" then
				waiting = true
			end
		end
		if not waiting then
			return
		end
		task.wait(0.05)
	end
end

return UpgradeEffects
