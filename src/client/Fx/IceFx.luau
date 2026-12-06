--!strict
--[[
	Frostpeak Pass's ice and snow, drawn in cubes (docs/FROSTPEAK-PASS.md):
	a patch of ice a stomp leaves on the floor, a snowball lobbed onto its
	mark and the burst it lands in, and the flakes that drift off a chilled
	player. Told by `Fx/TelegraphRenderer` ("IceRing", "Lob", "SnowBurst");
	the chill is read off each player's `ChilledUntil` (`RunSession.chill`).

	Drawn only here, on the client: nothing collides or answers a raycast.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Device = require(script.Parent.Parent.Device)

local IceFx = {}

local SNOW = Color3.fromRGB(246, 250, 255)
IceFx.SNOW = SNOW
--[[ A pet's slick: frost white with a mint cast, so it is not taken for
     the ice a player slides on. ]]
IceFx.SLICK = Color3.fromRGB(206, 250, 236)
local RIM = Color3.fromRGB(226, 246, 255)

local function cube(parent: Instance, size: Vector3, colour: Color3, neon: boolean?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = colour
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function disc(parent: Instance, at: Vector3, diameter: number, colour: Color3): Part
	local part = cube(parent, Vector3.new(0.12, diameter, diameter), colour)
	part.Shape = Enum.PartType.Cylinder
	part.CFrame = CFrame.new(at.X, 0.07, at.Z) * CFrame.Angles(0, 0, math.rad(90))
	return part
end

--[[ How many loose cubes an effect may throw on this device. ]]
local function share(count: number): number
	return math.max(2, math.floor(count * Device.tier().bossFxShare + 0.5))
end

--[[ White cubes thrown out from `at` and up, fading: a snowball landing,
     and the crack of a stomp. ]]
function IceFx.burst(parent: Instance, at: Vector3, radius: number, colour: Color3?)
	local count = share(10)
	for index = 1, count do
		local angle = index / count * 2 * math.pi
		local size = 0.5 + (index % 3) * 0.25
		local chip = cube(parent, Vector3.one * size, colour or SNOW)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		chip.Position = Vector3.new(at.X, 0.5, at.Z) + out * radius * 0.25
		TweenService
			:Create(chip, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = Vector3.new(at.X, 1.4, at.Z) + out * radius * 0.9,
				Size = Vector3.one * size * 0.3,
				Transparency = 1,
			})
			:Play()
		Debris:AddItem(chip, 0.5)
	end
end

--[[ A patch of ice `radius` round `at` for `seconds`: a pale blue sheet on
     the floor with a bright rim, there at once and thinning away over its
     last second. `quiet` leaves out the burst of chips (a snowball's trail
     is many patches in a row). ]]
function IceFx.patch(
	parent: Instance,
	at: Vector3,
	radius: number,
	seconds: number,
	quiet: boolean?,
	colour: Color3?
)
	local tint = colour or Balance.Ice.color
	local sheet = disc(parent, at, radius * 2, tint)
	sheet.Name = "IcePatch"
	sheet.Material = Enum.Material.Glass
	sheet.Transparency = 0.25
	local rim = disc(parent, Vector3.new(at.X, 0, at.Z), radius * 2 + 0.5, RIM)
	rim.Name = "IcePatchRim"
	rim.Size = Vector3.new(0.08, radius * 2 + 0.5, radius * 2 + 0.5)
	rim.Transparency = 0.55
	local fade = math.min(1, seconds * 0.5)
	task.delay(math.max(0, seconds - fade), function()
		for _, part in { sheet, rim } do
			if part.Parent then
				TweenService:Create(part, TweenInfo.new(fade), { Transparency = 1 }):Play()
			end
		end
	end)
	Debris:AddItem(sheet, seconds + 0.05)
	Debris:AddItem(rim, seconds + 0.05)
	if not quiet then
		IceFx.burst(parent, at, radius, tint)
	end
end

--[[ Rimeheart's snowball: a white cube rolling from `from` down `lane` (the
     whole way, not a unit vector) over `seconds`, growing from `width`
     across to `grown`, tumbling as it goes and shedding snow. ]]
function IceFx.roll(
	parent: Instance,
	from: Vector3,
	lane: Vector3,
	seconds: number,
	width: number,
	grown: number
)
	if seconds <= 0 then
		return
	end
	local ball = cube(parent, Vector3.one * width, SNOW)
	ball.Name = "RimeSnowball"
	local along = if lane.Magnitude > 1e-3 then lane.Unit else Vector3.zAxis
	local side = Vector3.new(-along.Z, 0, along.X)
	local began = os.clock()
	local shed = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - began) / seconds, 0, 1)
		local size = width + (grown - width) * t
		local at = Vector3.new(from.X, size / 2, from.Z) + Vector3.new(lane.X, 0, lane.Z) * t
		ball.Size = Vector3.one * size
		ball.CFrame = CFrame.new(at) * CFrame.fromAxisAngle(side, t * lane.Magnitude / 2)
		if t - shed > 0.08 then
			shed = t
			local puff = cube(parent, Vector3.one * 0.7, SNOW)
			puff.Position = at - along * size * 0.4 + side * (math.random() - 0.5) * size
			TweenService:Create(puff, TweenInfo.new(0.4), {
				Position = puff.Position + Vector3.new(0, 1.5, 0),
				Transparency = 1,
			}):Play()
			Debris:AddItem(puff, 0.45)
		end
		if t >= 1 then
			connection:Disconnect()
			ball:Destroy()
		end
	end)
	Debris:AddItem(ball, seconds + 0.5)
end

--[[ An icicle falling onto its ring at `at` over `seconds` (the ring's own
     warning is the slam's): a tall pale-blue spike with a bright core,
     point down, from high over the room. ]]
function IceFx.icicle(parent: Instance, at: Vector3, seconds: number, radius: number)
	local tall = math.clamp(radius * 1.6, 4, 8)
	local spike = cube(parent, Vector3.new(radius * 0.55, tall, radius * 0.55), Balance.Ice.color)
	spike.Name = "Icicle"
	spike.Material = Enum.Material.Glass
	spike.Transparency = 0.1
	local tip = cube(parent, Vector3.new(radius * 0.3, tall * 0.4, radius * 0.3), RIM, true)
	local top = 34
	local function place(height: number)
		spike.Position = Vector3.new(at.X, height + tall / 2, at.Z)
		tip.Position = Vector3.new(at.X, height - tall * 0.1, at.Z)
	end
	place(top)
	local began = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - began) / seconds, 0, 1)
		-- it hangs, then drops: most of the fall is in the last third
		place(top * (1 - t * t * t))
		if t >= 1 then
			connection:Disconnect()
			spike:Destroy()
			tip:Destroy()
		end
	end)
	Debris:AddItem(spike, seconds + 0.5)
	Debris:AddItem(tip, seconds + 0.5)
end

--[[ Rimeheart's heart is open (`HeartOpen` on his model, `RimeMoves.open`):
     his whole body is lit pale blue for as long as it is, so the window to
     hit him is seen. ]]
local function heartGlow()
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then
		return
	end
	for _, model in enemies:GetChildren() do
		local open = model:GetAttribute("HeartOpen") == true
		local glow = model:FindFirstChild("HeartOpen")
		if open and not glow then
			local highlight = Instance.new("Highlight")
			highlight.Name = "HeartOpen"
			highlight.FillColor = Balance.Ice.color
			highlight.FillTransparency = 0.55
			highlight.OutlineColor = RIM
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.Parent = model
		elseif glow and not open then
			glow:Destroy()
		end
	end
end

--[[ A snowball thrown from `from` along `offset` (to its mark on the
     floor), `seconds` in the air, as big as the mark asks. It arcs up and
     comes down turning. ]]
function IceFx.lob(
	parent: Instance,
	from: Vector3,
	offset: Vector3,
	seconds: number,
	radius: number,
	colour: Color3?
)
	local size = math.clamp(radius * 0.55, 1.2, 3.2)
	local ball = cube(parent, Vector3.one * size, colour or SNOW, colour ~= nil)
	ball.Name = "Snowball"
	local to = Vector3.new(from.X + offset.X, size / 2, from.Z + offset.Z)
	local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local height = math.clamp(flat * 0.35, 4, 9)
	local began = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - began) / seconds, 0, 1)
		local at = from:Lerp(to, t) + Vector3.new(0, math.sin(t * math.pi) * height, 0)
		ball.CFrame = CFrame.new(at) * CFrame.Angles(t * 9, t * 5, 0)
		if t >= 1 then
			connection:Disconnect()
			ball:Destroy()
		end
	end)
	Debris:AddItem(ball, seconds + 0.5)
end

--[[ Flakes drifting up off every chilled player, a few a second. ]]
local function chillFlakes(parent: Instance)
	local now = Workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local untilTime = player:GetAttribute("ChilledUntil")
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			type(untilTime) ~= "number"
			or untilTime <= now
			or not root
			or not root:IsA("BasePart")
		then
			continue
		end
		local angle = math.random() * 2 * math.pi
		local flake = cube(parent, Vector3.one * 0.35, Balance.Chill.color, true)
		flake.Position = root.Position
			+ Vector3.new(math.cos(angle) * 1.2, -1.5, math.sin(angle) * 1.2)
		TweenService:Create(flake, TweenInfo.new(0.6, Enum.EasingStyle.Sine), {
			Position = flake.Position + Vector3.new(0, 3, 0),
			Transparency = 1,
			Size = Vector3.one * 0.12,
		}):Play()
		Debris:AddItem(flake, 0.65)
	end
end

function IceFx.start(parent: Instance)
	task.spawn(function()
		while parent.Parent do
			chillFlakes(parent)
			heartGlow()
			task.wait(0.18)
		end
	end)
end

return IceFx
