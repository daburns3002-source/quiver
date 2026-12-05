--!strict
--[[
	Life on a loading screen (owner, 2026-12-04: "fix the loading screens,
	they need to be more alive instead of static"). Both loading screens
	use it: the one on join (`first/Loading`) and the cover before a level
	(`UI/ClassScreen.loadingCover`).

	- The picture pushes in slowly and drifts, so it never sits still.
	- Motes of light rise over it, swaying, warm and cool.
	- A shine sweeps across it every few seconds.
	- The bar's fill shimmers, with a glowing head at its front.
	- The tip changes every few seconds, sliding in.

	The screen draws its picture into `LoadingMotion.holder` and hands that
	to `LoadingMotion.start`. Everything stops when the screen goes. Needs
	nothing but its config, so `first/Loading` can require it from
	ReplicatedFirst.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LoadingScreen = require(script.Parent.Parent.Config.LoadingScreen)

local LoadingMotion = {}

local MOTES = 26
--[[ The picture pushes in from `PUSH_FROM` to `PUSH_TO` over `PUSH_SECONDS`
     about `ANCHOR_Y`, the bar's line, so the bar painted into the picture
     stays where the live bar is; it drifts by `DRIFT` across, a sliver of
     that up and down, never past its spare edge. ]]
local PUSH_FROM = 1.02
local PUSH_TO = 1.06
local PUSH_SECONDS = 16
local ANCHOR_Y = 0.86
local DRIFT = 0.008
--[[ A shine every `SHINE_EVERY` seconds, taking `SHINE_SECONDS` to cross. ]]
local SHINE_EVERY = 4.5
local SHINE_SECONDS = 1.3
local TIP_EVERY = 6
local WARM = Color3.fromRGB(255, 226, 150)
local COOL = Color3.fromRGB(150, 230, 255)

--[[ A frame over the whole `screen` to draw the picture into, so it can
     push in; the screen clips it. ]]
function LoadingMotion.holder(screen: GuiObject, z: number): Frame
	screen.ClipsDescendants = true
	local holder = Instance.new("Frame")
	holder.Name = "Drift"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, ANCHOR_Y)
	holder.Position = UDim2.fromScale(0.5, ANCHOR_Y)
	holder.Size = UDim2.fromScale(PUSH_FROM, PUSH_FROM)
	holder.ZIndex = z
	holder.Parent = screen
	return holder
end

local function band(at: number, strength: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(math.max(0.001, at - 0.08), 1),
		NumberSequenceKeypoint.new(at, 1 - strength),
		NumberSequenceKeypoint.new(math.min(0.999, at + 0.08), 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

--[[ Starts it all on `holder` (the picture's frame), with the bar's `fill`
     when there is one, drawn at `z` (the picture's own). `nextTip`, when
     given, draws a fresh tip and returns its plate, to slide in. ]]
function LoadingMotion.start(holder: Frame, fill: Frame?, z: number, nextTip: (() -> GuiObject?)?)
	local random = Random.new()
	-- over the picture: above it in a gui that orders siblings, level with it
	-- (and drawn after it) in one that orders everything at once
	local gui = holder:FindFirstAncestorWhichIsA("ScreenGui")
	local over = if gui and gui.ZIndexBehavior == Enum.ZIndexBehavior.Sibling then z + 1 else z

	-- motes of light, rising and swaying
	local motes = {}
	for i = 1, MOTES do
		local label = Instance.new("ImageLabel")
		label.Name = "Mote"
		label.BackgroundTransparency = 1
		label.Image = LoadingScreen.mote
		label.ImageColor3 = if i % 3 == 0 then WARM else COOL
		label.ImageTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		local size = random:NextNumber(0.014, 0.034)
		label.Size = UDim2.fromScale(size, size)
		label.ZIndex = over
		local square = Instance.new("UIAspectRatioConstraint")
		square.DominantAxis = Enum.DominantAxis.Width
		square.Parent = label
		label.Parent = holder
		table.insert(motes, {
			label = label,
			x = random:NextNumber(0.03, 0.97),
			speed = random:NextNumber(0.035, 0.08),
			phase = random:NextNumber(0, 1.3),
			sway = random:NextNumber(0.006, 0.02),
			alpha = random:NextNumber(0.6, 0.95),
		})
	end

	-- the shine across the picture
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = over
	shine.Parent = holder
	local sweep = Instance.new("UIGradient")
	sweep.Rotation = 20
	sweep.Transparency = band(0.5, 0.22)
	sweep.Offset = Vector2.new(-1.5, 0)
	sweep.Parent = shine

	-- the bar: a shimmer through the fill and a glow at its front
	local shimmer: UIGradient? = nil
	local head: ImageLabel? = nil
	if fill then
		local gloss = Instance.new("Frame")
		gloss.Name = "Shimmer"
		gloss.BackgroundColor3 = Color3.new(1, 1, 1)
		gloss.BorderSizePixel = 0
		gloss.Size = UDim2.fromScale(1, 1)
		gloss.ZIndex = fill.ZIndex + 1
		gloss.Parent = fill
		local corner = fill:FindFirstChildOfClass("UICorner")
		if corner then
			corner:Clone().Parent = gloss
		end
		local g = Instance.new("UIGradient")
		g.Transparency = band(0.5, 0.45)
		g.Parent = gloss
		shimmer = g
		local glow = Instance.new("ImageLabel")
		glow.Name = "Head"
		glow.BackgroundTransparency = 1
		glow.Image = LoadingScreen.mote
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(1, 0.5)
		glow.Size = UDim2.fromScale(1, 3)
		glow.ZIndex = fill.ZIndex + 2
		local square = Instance.new("UIAspectRatioConstraint")
		square.DominantAxis = Enum.DominantAxis.Height
		square.Parent = glow
		glow.Parent = fill
		head = glow
	end

	local started = os.clock()
	local lastTip = started
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if not holder.Parent then
			connection:Disconnect()
			return
		end
		local t = os.clock() - started
		-- the picture pushes in and drifts
		local push = PUSH_FROM + (PUSH_TO - PUSH_FROM) * math.min(t / PUSH_SECONDS, 1)
		holder.Size = UDim2.fromScale(push, push)
		holder.Position = UDim2.fromScale(
			0.5 + math.sin(t * 0.23) * DRIFT,
			ANCHOR_Y + math.cos(t * 0.19) * DRIFT * 0.25
		)
		-- motes rise from below the screen and fade in and out
		for _, mote in motes do
			local y = 1.08 - ((t * mote.speed + mote.phase) % 1.3)
			local x = mote.x + math.sin(t * 0.9 + mote.phase * 7) * mote.sway
			mote.label.Position = UDim2.fromScale(x, y)
			local fade = math.clamp(math.min((1.08 - y) / 0.25, (y + 0.2) / 0.3), 0, 1)
			mote.label.ImageTransparency = 1 - fade * mote.alpha
		end
		-- the shine
		local into = t % SHINE_EVERY
		sweep.Offset =
			Vector2.new(if into < SHINE_SECONDS then -1.5 + 3 * into / SHINE_SECONDS else 1.5, 0)
		-- the bar
		if shimmer then
			shimmer.Offset = Vector2.new((t * 0.8) % 2 - 1, 0)
		end
		if head then
			head.ImageTransparency = 0.3 + 0.2 * math.sin(t * 6)
			head.Visible = fill ~= nil and fill.Size.X.Scale > 0.02
		end
		-- a new tip now and then, sliding in
		if nextTip and os.clock() - lastTip >= TIP_EVERY then
			lastTip = os.clock()
			local plate = nextTip()
			if plate then
				local rest = plate.Position
				plate.Position = rest + UDim2.fromScale(0, 0.04)
				TweenService:Create(
					plate,
					TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{
						Position = rest,
					}
				):Play()
			end
		end
	end)
end

return LoadingMotion
