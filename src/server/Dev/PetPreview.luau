--!strict
--[[
	Builds the pets the owner imported (`Config/PetModels`, from
	tools/imports_to_luau.py) as models in ReplicatedStorage.PetPreview (since
	2026-10-26, when eggs made pets real; before that only Studio's P key
	did), so `Fx/PetPreview` can set each player's equipped pets following
	them. Nothing here touches a run.

	The lobby's server builds every pet as it boots, in the background
	(`build`). A run's own server builds only the pets its party has out,
	before its first room (`buildFor`, from `Run/StageAssets`), and the rest
	only if a lobby has to stand in there (2026-11-29,
	`docs/PERFORMANCE.md`).

	Each part is rebuilt from its mesh id the way enemy meshes are
	(`Util/MeshTemplates`), at the size and place the import gave it, so
	`Fx/ModelAnimator` can play the model's own clips on it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureGlow = require(ReplicatedStorage.Shared.Config.CreatureGlow)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local MeshTemplates = require(script.Parent.Parent.Util.MeshTemplates)

local log = Log.forTag("PetPreview")

local PetPreview = {}

local FOLDER = "PetPreview"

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

--[[ The folder, once the first pet is built, and each pet asked for: being
     built, or built. ]]
local out: Folder? = nil
local state: { [string]: "building" | "built" } = {}

local function spec(key: string): { PartSpec }?
	local folder = ReplicatedStorage.Shared.Config:FindFirstChild("PetModels")
	local module = folder and folder:FindFirstChild(key)
	if module and module:IsA("ModuleScript") then
		return (require :: any)(module)
	end
	return nil
end

local function allKeys(): { string }
	local keys: { string } = {}
	local folder = ReplicatedStorage.Shared.Config:FindFirstChild("PetModels")
	if folder then
		for _, module in folder:GetChildren() do
			if module:IsA("ModuleScript") then
				table.insert(keys, module.Name)
			end
		end
	end
	return keys
end

local function make(key: string, parts: { PartSpec }, templates: { [string]: MeshPart }): Model?
	local model = Instance.new("Model")
	model.Name = key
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
		part.Material = (Enum.Material :: any)[p.material] or Enum.Material.SmoothPlastic
		-- a glowing (Neon) part a step dimmer (`Config/CreatureGlow`)
		part.Color =
			CreatureGlow.colour(Color3.new(p.color[1], p.color[2], p.color[3]), part.Material)
		part.Transparency = p.transparency
		if p.textureId ~= "" then
			part.TextureID = p.textureId
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = true
		part.Parent = model
	end
	if #model:GetChildren() == 0 then
		return nil
	end
	-- built at its pivot's place: the origin
	model.WorldPivot = CFrame.new()
	-- how many parts a client must have before it copies the pet:
	-- a model this size replicates over several frames
	model:SetAttribute("Parts", #model:GetChildren())
	return model
end

--[[ Builds the pets named `keys` that nobody has asked for yet. The first
     build fills the folder before clients see it; a later one adds to a
     folder they already have, a pet or two a frame, so a run never takes
     fifty models in one frame. Yields while the meshes are fetched. ]]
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
		--[[ How many pets a client must have before it copies them all
		     (`Fx/PetPreview`). ]]
		folder:SetAttribute("Pets", #folder:GetChildren())
		count += 1
		if not fresh and count % 2 == 0 then
			task.wait()
		end
	end
	if fresh then
		folder.Parent = ReplicatedStorage
	end
	log.info("built %d preview pets", count)
end

--[[ Builds every imported pet once; later calls do nothing. Returns how
     many pets the folder holds. ]]
function PetPreview.build(): number
	buildKeys(allKeys())
	local folder = out
	return if folder then #folder:GetChildren() else 0
end

--[[ Builds the pets named `keys` now, ahead of the rest, and waits until
     they stand in the folder: the pets a run's party has out, asked for
     before its first room (`Run/StageAssets`). A key with no model is
     passed over. Yields, for `seconds` at most. ]]
function PetPreview.buildFor(keys: { string }, seconds: number?)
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

return PetPreview
