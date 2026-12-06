--!strict
--[[
	The models of the special rooms (`Config/SpecialRooms`): the fortune
	wheel, the cursed altar and the treasure vault's chest and coins, all
	blocks, with the pad a player steps on and the sign over it.

	Built into the arena folder, as the Angel is (`Run/AngelProp`), so the
	next room tears it down with everything else. What moves -- the wheel's
	disc, the chest's lid, the altar's flame -- is welded to one anchored
	root, and only the root moves.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SpecialRoomRules = require(ReplicatedStorage.Shared.Util.SpecialRoomRules)
local SpecialRooms = require(ReplicatedStorage.Shared.Config.SpecialRooms)

export type Prop = {
	kind: SpecialRooms.Kind,
	model: Model,
	--[[ The floor point it stands on, facing whoever walked in. ]]
	base: CFrame,
	--[[ Where a player stands to use it: the wheel's and the altar's. ]]
	pad: BasePart?,
	padAt: Vector3?,
	title: TextLabel,
	line: TextLabel,
	--[[ The wheel's disc, and the angle it stands at now. ]]
	hub: BasePart?,
	angle: number,
	--[[ The chest's lid, hinged at the back. ]]
	lid: BasePart?,
	light: PointLight?,
	--[[ The altar's countdown: the seconds left, over its sign. ]]
	clock: TextLabel?,
}

local SpecialRoomProp = {}

local CREAM = Color3.fromRGB(255, 244, 222)
local BROWN = Color3.fromRGB(94, 60, 34)
local ORANGE = Color3.fromRGB(232, 120, 40)
local SPENT = Color3.fromRGB(120, 116, 110)

local function part(name: string, size: Vector3, color: Color3, glow: boolean?): Part
	local block = Instance.new("Part")
	block.Name = name
	block.Size = size
	block.Color = color
	block.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	block.Anchored = true
	block.CanCollide = false
	block.CanQuery = false
	block.CanTouch = false
	block.CastShadow = not glow
	block.TopSurface = Enum.SurfaceType.Smooth
	block.BottomSurface = Enum.SurfaceType.Smooth
	return block
end

--[[ An invisible anchored root that the blocks of one moving piece are
     welded to. ]]
local function root(name: string, at: CFrame, parent: Instance): Part
	local hub = part(name, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1))
	hub.Transparency = 1
	hub.CFrame = at
	-- drawn at the screen's frame rate on each client (`Fx/SmoothMotion`)
	CollectionService:AddTag(hub, "SmoothMotion")
	hub.Parent = parent
	return hub
end

local function weld(to: BasePart, block: BasePart)
	block.Anchored = false
	local joint = Instance.new("WeldConstraint")
	joint.Part0 = to
	joint.Part1 = block
	joint.Parent = block
end

--[[ Static blocks, anchored where `base` puts them. ]]
local function blocks(model: Model, base: CFrame, list: { SpecialRooms.Block }, prefix: string)
	for index, spec in list do
		local block = part(`{prefix}{index}`, spec.size, spec.color, spec.glow)
		block.CFrame = base * CFrame.new(spec.offset)
		block.Parent = model
	end
end

--[[ Blocks welded to `hub`, placed where `base` puts them first. ]]
local function welded(
	model: Model,
	hub: BasePart,
	base: CFrame,
	list: { SpecialRooms.Block },
	prefix: string
)
	for index, spec in list do
		local block = part(`{prefix}{index}`, spec.size, spec.color, spec.glow)
		block.CFrame = base * CFrame.new(spec.offset)
		block.Parent = model
		weld(hub, block)
	end
end

--[[ The wheel's disc: a voxel circle of cells, each the colour of the
     slice its middle falls in, inside a wooden rim, round a cream hub. ]]
local function disc(model: Model, hub: BasePart)
	local wheel = SpecialRooms.wheel
	local cell = wheel.cell
	local half = math.floor(wheel.radius / cell)
	local slices = wheel.slices
	for i = -half, half - 1 do
		for j = -half, half - 1 do
			local x = (i + 0.5) * cell
			local y = (j + 0.5) * cell
			local out = math.sqrt(x * x + y * y)
			if out <= wheel.radius - cell * 0.35 then
				local color: Color3
				if out > wheel.radius - wheel.rim then
					color = wheel.rimColor
				elseif out < cell * 1.2 then
					color = wheel.hubColor
				else
					color = wheel.colors[slices[SpecialRoomRules.sliceAt(x, y, #slices)]]
				end
				local block = part("Cell", Vector3.new(cell, cell, wheel.thickness), color)
				block.CFrame = hub.CFrame * CFrame.new(x, y, 0)
				block.Parent = model
				weld(hub, block)
			end
		end
	end
end

--[[ Where the wheel's disc stands at rest: over its hub point, leaning
     back to face the camera. It turns about its own Z from here. ]]
local function discFrame(base: CFrame): CFrame
	local wheel = SpecialRooms.wheel
	return base * CFrame.new(wheel.hub) * CFrame.Angles(math.rad(wheel.lean), 0, 0)
end

local function sign(model: Model, base: CFrame, kind: SpecialRooms.Kind): (TextLabel, TextLabel)
	local anchor = part("Sign", Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1))
	anchor.Transparency = 1
	anchor.CFrame = base * CFrame.new(SpecialRooms.signOffset)
	anchor.Parent = model

	local board = Instance.new("BillboardGui")
	board.Name = "Sign"
	board.Size = UDim2.fromScale(12, 3)
	board.LightInfluence = 0
	board.MaxDistance = 250
	board.Parent = anchor

	local panel = Instance.new("Frame")
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = CREAM
	panel.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = BROWN
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = panel

	local words = SpecialRooms.signs[kind]
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.05, 0.06)
	title.Size = UDim2.fromScale(0.9, 0.5)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = ORANGE
	title.Text = words[1]
	title.Parent = panel

	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromScale(0.05, 0.56)
	line.Size = UDim2.fromScale(0.9, 0.36)
	line.Font = Enum.Font.FredokaOne
	line.TextScaled = true
	line.TextColor3 = BROWN
	line.Text = words[2]
	line.Parent = panel

	return title, line
end

--[[ The altar's countdown (owner, 2026-12-05: "make the cursed alter have
     a 10 second timer above it until it disappears and the next room or
     wave starts"): a round clock in the curse's purple over the sign, its
     seconds in big white figures, empty until `tick` sets it. ]]
local function clock(model: Model, base: CFrame): TextLabel
	local anchor = part("Clock", Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1))
	anchor.Transparency = 1
	anchor.CFrame = base * CFrame.new(SpecialRooms.signOffset + SpecialRooms.altar.clockLift)
	anchor.Parent = model

	local board = Instance.new("BillboardGui")
	board.Name = "Clock"
	board.Size = UDim2.fromScale(3.4, 3.4)
	board.LightInfluence = 0
	board.MaxDistance = 250
	board.Enabled = false
	board.Parent = anchor

	local face = Instance.new("Frame")
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = SpecialRooms.altar.pad
	face.Parent = board
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = face
	local ring = Instance.new("UIStroke")
	ring.Color = CREAM
	ring.Thickness = 4
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Parent = face

	local figure = Instance.new("TextLabel")
	figure.Name = "Seconds"
	figure.BackgroundTransparency = 1
	figure.AnchorPoint = Vector2.new(0.5, 0.5)
	figure.Position = UDim2.fromScale(0.5, 0.52)
	figure.Size = UDim2.fromScale(0.7, 0.7)
	figure.Font = Enum.Font.FredokaOne
	figure.TextScaled = true
	figure.TextColor3 = Color3.new(1, 1, 1)
	figure.TextStrokeColor3 = BROWN
	figure.TextStrokeTransparency = 0
	figure.Text = ""
	figure.Parent = face
	return figure
end

local function pad(model: Model, base: CFrame, color: Color3): (Part, Vector3)
	local spec = SpecialRooms.pad
	local block = part("Pad", spec.size, color, true)
	block.Transparency = 0.15
	block.CFrame = base * CFrame.new(spec.offset)
	block.Parent = model
	return block, block.Position
end

--[[ Builds `kind` over `at` (a point on the floor), facing `look` on the
     flat, into `parent`. ]]
function SpecialRoomProp.build(
	parent: Instance,
	kind: SpecialRooms.Kind,
	at: Vector3,
	look: Vector3
): Prop
	local model = Instance.new("Model")
	model.Name = `Special{kind}`

	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(0, 0, 1)
	end
	local base = CFrame.lookAt(at, at + flat.Unit)

	local title, line = sign(model, base, kind)
	local prop: Prop = {
		kind = kind,
		model = model,
		base = base,
		title = title,
		line = line,
		angle = 0,
	}

	if kind == "Wheel" then
		local wheel = SpecialRooms.wheel
		blocks(model, base, wheel.blocks, "Stand")
		local rest = discFrame(base)
		blocks(model, rest, wheel.axle, "Axle")
		local hub = root("Hub", rest, model)
		disc(model, hub)
		-- the hub's cap, proud of the disc's face
		local cap = part("Cap", Vector3.new(1.1, 1.1, 0.3), wheel.hubColor)
		cap.CFrame = hub.CFrame * CFrame.new(0, 0, -(wheel.thickness / 2 + 0.15))
		cap.Parent = model
		weld(hub, cap)
		prop.hub = hub
		prop.pad, prop.padAt = pad(model, base, wheel.pad)
	elseif kind == "Altar" then
		local altar = SpecialRooms.altar
		blocks(model, base, altar.blocks, "Altar")
		--[[ The flame flickers: a slow rise and fall of its root. ]]
		local flame = root("Flame", base, model)
		welded(model, flame, base, altar.flame, "Flame")
		TweenService:Create(
			flame,
			TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ CFrame = base * CFrame.new(0, 0.3, 0) }
		):Play()
		local light = Instance.new("PointLight")
		light.Color = altar.light
		light.Range = 14
		light.Brightness = 1.5
		light.Shadows = false
		light.Parent = flame
		prop.light = light
		prop.pad, prop.padAt = pad(model, base, altar.pad)
		prop.clock = clock(model, base)
	else
		local vault = SpecialRooms.vault
		blocks(model, base, vault.blocks, "Vault")
		local lid = root("Lid", base * CFrame.new(vault.hinge), model)
		welded(model, lid, base, vault.lid, "Lid")
		local light = Instance.new("PointLight")
		light.Color = vault.light
		light.Range = 12
		light.Brightness = 0
		light.Shadows = false
		light.Parent = lid
		prop.lid = lid
		prop.light = light
	end

	model.Parent = parent
	return prop
end

--[[ Turns the wheel's disc to `target` radians over `seconds`, slowing
     onto it. Through a NumberValue rather than a CFrame tween, which would
     take the short way round and never spin a whole turn. ]]
function SpecialRoomProp.spin(prop: Prop, target: number, seconds: number)
	local hub = prop.hub
	if not hub then
		return
	end
	local rest = discFrame(prop.base)
	local value = Instance.new("NumberValue")
	value.Value = prop.angle
	value.Changed:Connect(function(angle: number)
		if hub.Parent then
			hub.CFrame = rest * CFrame.Angles(0, 0, angle)
		end
	end)
	local tween = TweenService:Create(
		value,
		TweenInfo.new(seconds, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Value = target }
	)
	tween.Completed:Connect(function()
		value:Destroy()
	end)
	tween:Play()
	prop.angle = target
end

--[[ Swings the chest's lid open and lights the treasure inside. ]]
function SpecialRoomProp.open(prop: Prop)
	local lid = prop.lid
	if not lid then
		return
	end
	local vault = SpecialRooms.vault
	TweenService:Create(lid, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		CFrame = prop.base
			* CFrame.new(vault.hinge)
			* CFrame.Angles(math.rad(vault.openDegrees), 0, 0),
	}):Play()
	local light = prop.light
	if light then
		TweenService:Create(light, TweenInfo.new(0.6), { Brightness = 3 }):Play()
	end
end

--[[ The altar's flame flares as its curse is taken. ]]
function SpecialRoomProp.flare(prop: Prop)
	local light = prop.light
	if not light then
		return
	end
	light.Brightness = 8
	light.Range = 26
	TweenService:Create(light, TweenInfo.new(1.4), { Brightness = 1.5, Range = 14 }):Play()
end

--[[ The pad has been used up: it stops glowing. ]]
function SpecialRoomProp.spend(prop: Prop)
	local block = prop.pad
	if block then
		block.Material = Enum.Material.SmoothPlastic
		block.Color = SPENT
		block.Transparency = 0.3
	end
end

--[[ What the sign's second line says. ]]
function SpecialRoomProp.say(prop: Prop, words: string)
	prop.line.Text = words
end

--[[ The altar's clock shows `seconds`, or goes when that is nil. ]]
function SpecialRoomProp.tick(prop: Prop, seconds: number?)
	local figure = prop.clock
	if not figure then
		return
	end
	local board = figure:FindFirstAncestorOfClass("BillboardGui")
	if board then
		board.Enabled = seconds ~= nil
	end
	figure.Text = if seconds then tostring(seconds) else ""
end

--[[ The point a reward flies from: the chest, or the wheel's hub. ]]
function SpecialRoomProp.centre(prop: Prop): Vector3
	if prop.kind == "Vault" then
		return (prop.base * CFrame.new(SpecialRooms.vault.hinge)).Position
	end
	return discFrame(prop.base).Position
end

return SpecialRoomProp
