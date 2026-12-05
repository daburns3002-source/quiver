--!strict
--[[
	The evolutions' own looks (docs/EVOLUTIONS.md; `Combat/ClassUpgrades`,
	`MeleeSystem`, `ProjectileSystem` and `AssassinUpgrades` decide every
	hit). The rest are drawn where their pair is: Sunfire Phoenix by
	`RangerBuildFx`, Earthsplitter's crack by `WardenFx`, Blade Halo's flung
	daggers by `AssassinFx`, Event Horizon by Black Hole's own look at its
	bigger reach.

	- Starburst Volley: every blast throws gold rays out in a star.
	- Deep Freeze: a frozen enemy stands in a block of ice (`FrozenUntil`),
	  which shatters as it thaws.
	- Steel Tempest: a ring of steel flashes out as the swords leave.
	- Hemorrhage: a red burst where the bleed is torn open.
	- Guillotine: a blade of light falls on the enemy it finishes.

	The Legendary ones mostly draw as their Legendary does, more of it
	(the server sends the bigger rain, the second ghost, the wider field);
	Twin Turrets' second crystal is `ArcanistBuildFx`'s.

	Presentation only.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SoundFx = require(script.Parent.Parent.SoundFx)
local UpgradeFx = require(script.Parent.UpgradeFx)
local Voxel = require(script.Parent.Voxel)

local EvolutionFx = {}

local GOLD = { Color3.fromRGB(255, 214, 72), Color3.fromRGB(255, 245, 190) }
local ICE = Color3.fromRGB(170, 225, 255)
local ICE_DEEP = Color3.fromRGB(110, 180, 245)
local STEEL = { Color3.fromRGB(225, 232, 240), Color3.fromRGB(255, 90, 90) }
local BLOOD =
	{ Color3.fromRGB(200, 16, 40), Color3.fromRGB(255, 70, 80), Color3.fromRGB(120, 0, 20) }

--[[ Starburst Volley: eight gold rays out of a blast, as far as it reaches. ]]
local function onExplosion(centre: Vector3, radius: number)
	if UpgradeFx.level("StarburstVolley") <= 0 then
		return
	end
	local rays = 8
	local parts: { Part } = {}
	for index = 1, rays do
		local ray = Voxel.cube(Vector3.new(0.35, 0.35, 1), GOLD[index % 2 + 1], true)
		table.insert(parts, ray)
	end
	local at = UpgradeFx.floor(centre, 1)
	local turn = math.random() * math.pi
	Voxel.flash(at, radius * 0.8, GOLD[1], 0.25)
	Voxel.run(0.35, function(t)
		local ease = 1 - (1 - t) ^ 2
		for index, ray in parts do
			local angle = turn + index / rays * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local length = radius * 1.2 * ease
			ray.Size = Vector3.new(0.35, 0.35, math.max(0.2, length * (1 - t * 0.6)))
			ray.CFrame = CFrame.lookAt(at + out * (length * 0.5 + 0.4), at + out * (length + 1))
			ray.Transparency = t ^ 2
		end
		return nil
	end, function()
		for _, ray in parts do
			ray:Destroy()
		end
	end)
end

--[[ Deep Freeze: the ice round every frozen enemy, on everyone's screen. ]]
type Block = { parts: { Part }, untilTime: number, size: Vector3 }
local blocks: { [Model]: Block } = {}

local function shatter(model: Model, block: Block)
	blocks[model] = nil
	local at = if #block.parts > 0 then block.parts[1].Position else nil
	for _, part in block.parts do
		part:Destroy()
	end
	if at then
		Voxel.burst(at, 8, { ICE, ICE_DEEP, Color3.new(1, 1, 1) }, 9, 0.5, 0.4, 6)
	end
end

local function freeze(model: Model, untilTime: number)
	local size = model:GetExtentsSize()
	local box = Vector3.new(
		math.clamp(size.X * 1.1, 2, 8),
		math.clamp(size.Y * 1.05, 2, 8),
		math.clamp(size.Z * 1.1, 2, 8)
	)
	local body = Voxel.cube(box, ICE, false)
	body.Material = Enum.Material.Ice
	body.Transparency = 0.45
	body.Reflectance = 0.15
	local glint = Voxel.cube(Vector3.new(box.X * 0.9, 0.25, box.Z * 0.9), Color3.new(1, 1, 1), true)
	glint.Transparency = 0.5
	Voxel.light(body, ICE, 8, 1.2)
	blocks[model] = { parts = { body, glint }, untilTime = untilTime, size = box }
	Voxel.burst(model:GetPivot().Position, 6, { ICE, Color3.new(1, 1, 1) }, 6, 0.35, 0.35, 5)
	SoundFx.play("fx_icicle")
end

local function pollFrozen()
	local now = Workspace:GetServerTimeNow()
	for model, block in blocks do
		if not model.Parent or now >= block.untilTime then
			shatter(model, block)
		end
	end
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then
		return
	end
	for _, model in enemies:GetChildren() do
		if not model:IsA("Model") then
			continue
		end
		local frozen = model:GetAttribute("FrozenUntil")
		if type(frozen) ~= "number" or frozen <= now then
			continue
		end
		local block = blocks[model]
		if block then
			block.untilTime = frozen
		else
			freeze(model, frozen)
		end
	end
end

local function blocksStep()
	for model, block in blocks do
		if not model.Parent then
			continue
		end
		local base = model:GetPivot().Position
		local centre = Vector3.new(base.X, block.size.Y / 2, base.Z)
		block.parts[1].CFrame = CFrame.new(centre)
		block.parts[2].CFrame = CFrame.new(centre + Vector3.new(0, block.size.Y / 2, 0))
	end
end

--[[ Steel Tempest: a ring of steel and ruby flashing out round the spin. ]]
local function onTempest(at: Vector3)
	local centre = UpgradeFx.floor(at, 0)
	Voxel.ring(centre, 7, STEEL, 0.4, 1.2)
	Voxel.flash(UpgradeFx.floor(at, 1.5), 4, STEEL[1], 0.2)
	SoundFx.play("fx_blade_storm")
end

--[[ Guillotine: a blade of light falls on the one finished. ]]
local function onGuillotine(at: Vector3)
	local blade = Voxel.cube(Vector3.new(0.4, 6, 2.2), STEEL[1], true)
	local ground = Vector3.new(at.X, 0, at.Z)
	Voxel.run(0.35, function(t)
		local drop = 1 - (1 - math.min(t / 0.4, 1)) ^ 3
		blade.CFrame = CFrame.new(ground + Vector3.new(0, 9 - drop * 6, 0))
		blade.Transparency = math.clamp((t - 0.5) / 0.5, 0, 1)
		return nil
	end, function()
		blade:Destroy()
	end)
	Voxel.burst(Vector3.new(at.X, 1.5, at.Z), 10, { STEEL[1], BLOOD[1] }, 9, 0.5, 0.4, 6)
	Voxel.ring(ground, 3, STEEL, 0.3, 0.3)
	SoundFx.play("fx_guard_break")
end

--[[ Hemorrhage: the bleed torn open, a red burst bigger the more it held. ]]
local function onHemorrhage(at: Vector3, burst: number)
	local over = Vector3.new(at.X, 2, at.Z)
	local size = math.clamp(burst / 40, 1, 3)
	Voxel.flash(over, 2.5 * size, BLOOD[1], 0.25)
	Voxel.burst(over, math.round(10 * size), BLOOD, 10 * size, 0.6, 0.45, 8)
	Voxel.ring(Vector3.new(at.X, 0, at.Z), 3 * size, BLOOD, 0.35, 0.3)
	SoundFx.play("fx_backstab")
end

function EvolutionFx.start()
	Remotes.event(Remotes.Explosion).OnClientEvent:Connect(onExplosion)
	Remotes.event(Remotes.UpgradeFx).OnClientEvent
		:Connect(function(kind: string, _owner: Player, ...)
			local a, b = ...
			if kind == "SteelTempest" then
				if typeof(a) == "Vector3" then
					onTempest(a)
				end
			elseif kind == "Guillotine" then
				if typeof(a) == "Vector3" then
					onGuillotine(a)
				end
			elseif kind == "Hemorrhage" then
				if typeof(a) == "Vector3" and type(b) == "number" then
					onHemorrhage(a, b)
				end
			end
		end)
	local sinceLastPoll = 0
	RunService.RenderStepped:Connect(function(deltaTime: number)
		sinceLastPoll += deltaTime
		if sinceLastPoll >= 0.1 then
			sinceLastPoll = 0
			pollFrozen()
		end
		blocksStep()
	end)
end

return EvolutionFx
