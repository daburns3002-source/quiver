--!strict
--[[
	The loading screen (owner, 2026-10-26: "i need a loading screen created
	so it doesnt show the player when there is supposed to be a cutscene";
	then "have codex make another loading screen ... with one of the tips").

	Runs from ReplicatedFirst, so a cover is up in the first frame on join,
	before the rest of the game has arrived, Roblox's own loading screen
	removed. Once the game's shared modules are in, one of Codex's spotlight
	screens goes over it (`Config/LoadingScreen` `spotlights`), chosen from
	the spotlit enemies the player has met (`Util/LoadingPick`, from their
	save if it comes in time).

	The cover (owner, 2026-12-04: "there is another loading screen that is
	just black with orange text, fix that one and make it look better") is
	the UI's midnight cyan: a navy sky lit from below, the title's gold
	ARROW over BORNE with a breathing cyan glow behind it, motes rising and
	a glowing bar. It is drawn here in code, with the colours copied,
	since none of the game's modules has arrived on the first frame. The
	same cover is the trip between servers and the wait to leave a run.

	A spotlight is a finished picture: backdrop, enemy, title and line are
	painted into it, so this draws only the live furniture over it — one of
	the tips (`Config/LoadingTips`) and a bar that fills.

	Four of them exist (owner, 2026-10-31: "the 4 new ones should be the
	only ones in the game so far"). Until 2026-10-31 an entry without one
	fell back to a shared piece of art with the picture, name and line
	composed over it; that path is gone, and an enemy with no spotlight is
	simply not shown.

	It lifts when the client has its intro up (`Main.client` sets the
	player's `ClientReady`), and says so if that takes too long.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local player = Players.LocalPlayer

--[[ Seconds before the screen says loading is taking long. ]]
local SLOW = 45

--[[ Midnight cyan, the UI's own (`Config/UiPalette`: panelTop,
     panelBottom, edge, trough, glow, barFill, ink, inkSoft), and the
     title's logo gold (`Config/TitleScene.logo`). Copied: this runs before
     either module has arrived. ]]
local NAVY_TOP = Color3.fromHex("#1C3561")
local NAVY_MID = Color3.fromHex("#0E1B36")
local NAVY_DEEP = Color3.fromHex("#08142B")
local TROUGH = Color3.fromHex("#050C1C")
local CYAN = Color3.fromHex("#53D8FF")
local CYAN_FILL = Color3.fromHex("#5FD6FF")
local CYAN_PALE = Color3.fromHex("#C4F1FF")
local INK = Color3.fromHex("#EAF6FF")
local INK_SOFT = Color3.fromHex("#A9CBE3")
local GOLD = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFBE6")),
	ColorSequenceKeypoint.new(0.08, Color3.fromHex("#FFFBE6")),
	ColorSequenceKeypoint.new(0.55, Color3.fromHex("#FFE49C")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#E6AE48")),
})
local GOLD_GLOW = Color3.fromHex("#FFCE6E")
local OUTLINE = Color3.fromHex("#03080D")
local MOTE_COLOURS = { CYAN, CYAN, CYAN_PALE, Color3.fromHex("#FFE49C") }
--[[ `Config/GearAssets.fx.glow`, a white round glow, tinted here (the
     rays picture went blocky at this size). ]]
local GLOW_PICTURE = "rbxassetid://72053512669132"
local MOTES = 26

--[[ The pet parade (owner, 2026-12-04, picking "B" of the cover's
     options): pets hop left to right along a glowing path across the
     foot of the screen, the player's own once their save is in
     (`Util/LoadingParade`). The path's height down the screen; a pet's
     size, a share of the screen's height but never more than this share
     of its width; seconds for one to cross; how high a hop goes, in pet
     sizes; and when the still picture of the trip is taken. ]]
local PATH_Y = 0.92
local PET_TALL = 0.115
local PET_WIDE = 0.13
local WALK = 12.8
local HOP = 0.16
local STILL_AT = 3.3

--[[ The cover's middle is drawn at this size in its own pixels, then
     scaled to fit the screen (`fit`): words past 100 would stop growing
     without a UIScale over them. ]]
local DESIGN = Vector2.new(480, 300)
--[[ How much of the screen's height, and of its width, the middle may
     fill. ]]
local FILL_TALL = 0.8
local FILL_WIDE = 0.92

type Mote = {
	image: ImageLabel,
	x: number,
	speed: number,
	phase: number,
	sway: number,
	alpha: number,
}

type Walker = {
	pet: ImageLabel,
	shadow: ImageLabel,
	hop: number,
	offset: number,
}

type Cover = {
	gui: ScreenGui,
	back: Frame,
	content: Frame,
	scale: UIScale,
	bloom: ImageLabel,
	glow: ImageLabel,
	haze: ImageLabel,
	logo: Frame,
	shines: { UIGradient },
	bar: Frame,
	fill: Frame,
	shimmer: UIGradient,
	head: ImageLabel,
	loading: TextLabel,
	note: TextLabel,
	motes: { Mote },
	parade: Frame,
	walkers: { Walker },
	side: number,
	still: boolean,
}

local function frame(parent: Instance, name: string, z: number): Frame
	local item = Instance.new("Frame")
	item.Name = name
	item.BackgroundTransparency = 1
	item.BorderSizePixel = 0
	item.ZIndex = z
	item.Parent = parent
	return item
end

local function picture(
	parent: Instance,
	name: string,
	image: string,
	colour: Color3,
	clear: number
): ImageLabel
	local item = Instance.new("ImageLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Image = image
	item.ImageColor3 = colour
	item.ImageTransparency = clear
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Parent = parent
	return item
end

--[[ Centred at (x, y) in the middle's own pixels, w by h of them. ]]
local function place(item: GuiObject, x: number, y: number, w: number, h: number)
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.fromOffset(x, y)
	item.Size = UDim2.fromOffset(w, h)
end

local function words(
	parent: Instance,
	name: string,
	text: string,
	size: number,
	colour: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextSize = size
	label.TextColor3 = colour
	label.Parent = parent
	return label
end

local function stroke(parent: Instance, colour: Color3, thick: number, clear: number)
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	edge.LineJoinMode = Enum.LineJoinMode.Round
	edge.Color = colour
	edge.Thickness = thick
	edge.Transparency = clear
	edge.Parent = parent
end

local function corner(parent: Instance, radius: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, radius)
	round.Parent = parent
end

--[[ A band of light this wide and this solid, crossing as its Offset runs
     from -1 to 1. ]]
local function band(parent: Instance, wide: number, solid: number, tilt: number): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = tilt
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - wide, 1),
		NumberSequenceKeypoint.new(0.5, 1 - solid),
		NumberSequenceKeypoint.new(0.5 + wide, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = parent
	return gradient
end

local function newCover(name: string): Cover
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- the sky: navy, darkest at the foot, with a cyan light rising from below
	local back = frame(gui, "Back", 1)
	back.BackgroundTransparency = 0
	back.BackgroundColor3 = Color3.new(1, 1, 1)
	back.Size = UDim2.fromScale(1, 1)
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, NAVY_TOP),
		ColorSequenceKeypoint.new(0.55, NAVY_MID),
		ColorSequenceKeypoint.new(1, NAVY_DEEP),
	})
	sky.Parent = back
	local horizon = frame(back, "Horizon", 1)
	horizon.BackgroundTransparency = 0
	horizon.BackgroundColor3 = CYAN
	horizon.AnchorPoint = Vector2.new(0, 1)
	horizon.Position = UDim2.fromScale(0, 1)
	horizon.Size = UDim2.fromScale(1, 0.45)
	local rise = Instance.new("UIGradient")
	rise.Rotation = 90
	rise.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.82),
	})
	rise.Parent = horizon

	-- motes over the whole screen, rising (`animate`)
	local field = frame(back, "Motes", 1)
	field.Size = UDim2.fromScale(1, 1)
	local motes: { Mote } = {}
	for _ = 1, MOTES do
		local size = 0.012 + math.random() * 0.018
		local image =
			picture(field, "Mote", GLOW_PICTURE, MOTE_COLOURS[math.random(1, #MOTE_COLOURS)], 1)
		image.SizeConstraint = Enum.SizeConstraint.RelativeYY
		image.Size = UDim2.fromScale(size, size)
		table.insert(motes, {
			image = image,
			x = math.random(),
			speed = 1 / (9 + math.random() * 8),
			phase = math.random(),
			sway = 0.006 + math.random() * 0.014,
			alpha = 0.15 + math.random() * 0.35,
		})
	end

	-- the parade's path across the foot of the screen; its pets come with
	-- the game's modules (`paradeWith`)
	local parade = frame(back, "Parade", 1)
	parade.Size = UDim2.fromScale(1, 1)
	parade.Visible = false
	local path = frame(parade, "Path", 1)
	path.BackgroundTransparency = 0
	path.BackgroundColor3 = CYAN_PALE
	path.AnchorPoint = Vector2.new(0.5, 0.5)
	path.Position = UDim2.fromScale(0.5, PATH_Y)
	path.Size = UDim2.fromScale(0.92, 0.004)
	local along = Instance.new("UIGradient")
	along.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	along.Parent = path
	local pathGlow = picture(parade, "PathGlow", GLOW_PICTURE, CYAN, 0.72)
	pathGlow.Position = UDim2.fromScale(0.5, PATH_Y)
	pathGlow.Size = UDim2.fromScale(0.9, 0.04)

	-- the middle, drawn at DESIGN and scaled to the screen (`fit`)
	local content = frame(back, "Content", 1)
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y)
	local scale = Instance.new("UIScale")
	scale.Parent = content
	local middle = DESIGN.X / 2

	-- behind the logo: a wide breathing cyan bloom, a cyan glow and a gold
	-- haze
	local bloom = picture(content, "Bloom", GLOW_PICTURE, CYAN, 0.86)
	place(bloom, middle, 100, 470, 330)
	local glow = picture(content, "Glow", GLOW_PICTURE, CYAN, 0.72)
	place(glow, middle, 95, 330, 250)
	local haze = picture(content, "Haze", GLOW_PICTURE, GOLD_GLOW, 0.84)
	place(haze, middle, 88, 250, 120)

	--[[ The logo as the title draws it (`UI/TitleScene`): ARROW over BORNE,
	     pale gold top to bottom, a thick near-black outline with a hard
	     shadow under it and a soft gold glow round it, and now and then a
	     band of light across the gold. Its own frame, so it can bob. ]]
	local logo = frame(content, "Logo", 1)
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.5)
	logo.Size = UDim2.fromScale(1, 1)
	local lines = {
		{ text = "ARROW", size = 44, y = 60 },
		{ text = "BORNE", size = 78, y = 106 },
	}
	local OUTLINE_THICK = 3.6
	local function layer(
		line: { text: string, size: number, y: number },
		kind: string,
		colour: Color3,
		drop: number
	)
		local label = words(logo, kind .. line.text, line.text, line.size, colour)
		place(label, middle, line.y + drop, DESIGN.X, line.size)
		return label
	end
	for _, ring in { 5, 2.5 } do
		for _, line in lines do
			local soft = layer(line, "Glow", GOLD_GLOW, 0)
			soft.TextTransparency = 0.94
			stroke(soft, GOLD_GLOW, OUTLINE_THICK + ring, 0.88)
		end
	end
	for _, line in lines do
		stroke(layer(line, "Shadow", OUTLINE, 4), OUTLINE, OUTLINE_THICK, 0)
	end
	for _, line in lines do
		stroke(layer(line, "Outline", OUTLINE, 0), OUTLINE, OUTLINE_THICK, 0)
	end
	local shines: { UIGradient } = {}
	for _, line in lines do
		local gold = Instance.new("UIGradient")
		gold.Rotation = 90
		gold.Color = GOLD
		gold.Parent = layer(line, "Face", Color3.new(1, 1, 1), 0)
		table.insert(shines, band(layer(line, "Shine", Color3.new(1, 1, 1), 0), 0.08, 0.65, 16))
	end

	-- a streak of cyan light under the words
	local streak = frame(content, "Streak", 1)
	streak.BackgroundTransparency = 0
	streak.BackgroundColor3 = CYAN_PALE
	place(streak, middle, 150, 230, 2.5)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = streak
	local streakGlow = picture(content, "StreakGlow", GLOW_PICTURE, CYAN, 0.75)
	place(streakGlow, middle, 150, 240, 24)

	-- the bar: a dark trough with a cyan edge, a shimmering fill and a
	-- glowing head
	local underGlow = picture(content, "BarGlow", GLOW_PICTURE, CYAN, 0.86)
	place(underGlow, middle, 200, 300, 56)
	local bar = frame(content, "Bar", 1)
	bar.BackgroundTransparency = 0
	bar.BackgroundColor3 = TROUGH
	place(bar, middle, 200, 214, 16)
	corner(bar, 8)
	stroke(bar, CYAN, 1.5, 0.2)
	local inset = Instance.new("UIPadding")
	inset.PaddingTop = UDim.new(0, 3)
	inset.PaddingBottom = UDim.new(0, 3)
	inset.PaddingLeft = UDim.new(0, 3)
	inset.PaddingRight = UDim.new(0, 3)
	inset.Parent = bar
	local fill = frame(bar, "Fill", 1)
	fill.BackgroundTransparency = 0
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.Size = UDim2.fromScale(0, 1)
	corner(fill, 5)
	local light = Instance.new("UIGradient")
	light.Rotation = 90
	light.Color = ColorSequence.new(CYAN_PALE, CYAN_FILL)
	light.Parent = fill
	local sheen = frame(fill, "Shimmer", 1)
	sheen.BackgroundTransparency = 0
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.Size = UDim2.fromScale(1, 1)
	corner(sheen, 5)
	local shimmer = band(sheen, 0.12, 0.6, 0)
	local head = picture(fill, "Head", GLOW_PICTURE, CYAN_PALE, 0.3)
	head.Position = UDim2.fromScale(1, 0.5)
	head.Size = UDim2.fromOffset(34, 34)

	local loading = words(content, "Loading", "LOADING", 20, INK)
	place(loading, middle, 232, 200, 24)
	loading.RichText = true
	stroke(loading, NAVY_DEEP, 2, 0)

	local note = words(back, "Note", "", 18, INK_SOFT)
	note.AnchorPoint = Vector2.new(0.5, 1)
	note.Position = UDim2.fromScale(0.5, 0.97)
	note.Size = UDim2.fromScale(0.8, 0.03)
	note.TextScaled = true
	note.ZIndex = 5

	return {
		gui = gui,
		back = back,
		content = content,
		scale = scale,
		bloom = bloom,
		glow = glow,
		haze = haze,
		logo = logo,
		shines = shines,
		bar = bar,
		fill = fill,
		shimmer = shimmer,
		head = head,
		loading = loading,
		note = note,
		motes = motes,
		parade = parade,
		walkers = {},
		side = 0,
		still = false,
	}
end

--[[ LOADING with this many of its three dots showing; the rest are there
     but clear, so the word stays still. ]]
local function dotted(shown: number): string
	return `LOADING{string.rep(".", shown)}<font transparency="1">{string.rep(".", 3 - shown)}</font>`
end

local function viewport(): Vector2
	local camera = workspace.CurrentCamera
	if camera and camera.ViewportSize.X > 1 then
		return camera.ViewportSize
	end
	return Vector2.new(1280, 720)
end

--[[ The parade at time `t`: each pet its share of the way across, the
     line spread evenly, hopping (squashed as it lands, stretched in the
     air) or, in the still picture, standing with one mid-hop. ]]
local function walk(cover: Cover, t: number, moving: boolean)
	local count = #cover.walkers
	local side = cover.side
	for index, walker in cover.walkers do
		local x = -0.08 + ((t / WALK + (index - 1) / count) % 1) * 1.16
		local phase = if moving
			then (t / walker.hop + walker.offset) % 1
			elseif index == 2 then 0.5
			else 0
		local up = math.sin(phase * math.pi)
		local land = math.cos(phase * 2 * math.pi)
		walker.pet.Position = UDim2.new(x, 0, PATH_Y, -side * (0.03 + HOP * up))
		walker.pet.Size = UDim2.fromOffset(side * (1 + 0.05 * land), side * (1 - 0.06 * land))
		walker.shadow.Position = UDim2.fromScale(x, PATH_Y)
		walker.shadow.Size = UDim2.fromOffset(side * (0.7 - 0.15 * up), side * 0.2)
		walker.shadow.ImageTransparency = 0.5 + 0.25 * up
	end
end

--[[ The middle at the size the screen allows, and the parade's pets. ]]
local function fit(cover: Cover)
	local size = viewport()
	cover.scale.Scale = math.min(size.Y * FILL_TALL / DESIGN.Y, size.X * FILL_WIDE / DESIGN.X)
	cover.side = math.min(size.Y * PET_TALL, size.X * PET_WIDE)
	if cover.still then
		walk(cover, STILL_AT, false)
	end
end

--[[ These pictures walk the cover's path, in this order. ]]
local function paradeWith(cover: Cover, pictures: { string })
	for _, walker in cover.walkers do
		walker.pet:Destroy()
		walker.shadow:Destroy()
	end
	table.clear(cover.walkers)
	for _, image in pictures do
		local shadow = picture(cover.parade, "Shadow", GLOW_PICTURE, Color3.new(0, 0, 0), 0.5)
		local pet = picture(cover.parade, "Pet", image, Color3.new(1, 1, 1), 0)
		pet.AnchorPoint = Vector2.new(0.5, 1)
		table.insert(cover.walkers, {
			pet = pet,
			shadow = shadow,
			hop = 0.5 + math.random() * 0.16,
			offset = math.random(),
		})
	end
	cover.parade.Visible = #cover.walkers > 0
	fit(cover)
end

--[[ The cover as one still picture, for the trip between servers, where
     nothing of the game's runs. ]]
local function still(cover: Cover)
	cover.still = true
	walk(cover, STILL_AT, false)
	cover.bar.Visible = false
	cover.loading.Text = dotted(3)
	cover.loading.Position += UDim2.fromOffset(0, -26)
	for _, mote in cover.motes do
		mote.image.Position = UDim2.fromScale(mote.x, 0.1 + math.random() * 0.85)
		mote.image.ImageTransparency = mote.alpha
	end
end

--[[ Sets the cover moving; `progress` gives the bar's share. Returns the
     call that stops it. ]]
local function animate(cover: Cover, progress: () -> number): () -> ()
	local started = os.clock()
	local connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		cover.bloom.Size =
			UDim2.fromOffset(470 + math.sin(t * 0.9) * 24, 330 + math.sin(t * 0.9) * 16)
		cover.glow.ImageTransparency = 0.72 + 0.06 * math.sin(t * 1.7)
		cover.haze.ImageTransparency = 0.84 + 0.05 * math.sin(t * 1.3 + 1)
		cover.logo.Position = UDim2.new(0.5, 0, 0.5, math.sin(t * 1.3) * 2.5)
		-- a band of light across the gold every few seconds
		local phase = (t - 1.2) % 5.5
		local across = if t > 1.2 and phase < 0.9 then -1 + 2 * phase / 0.9 else -1
		for _, shine in cover.shines do
			shine.Offset = Vector2.new(across, 0)
		end
		cover.fill.Size = UDim2.fromScale(math.clamp(progress(), 0, 1), 1)
		cover.shimmer.Offset = Vector2.new(-1 + (t * 0.7 % 1) * 2, 0)
		cover.head.ImageTransparency = 0.3 + 0.15 * math.sin(t * 5)
		cover.loading.Text = dotted(math.floor(t * 2.5) % 4)
		for _, mote in cover.motes do
			local y = 1.06 - ((t * mote.speed + mote.phase) % 1.12)
			local x = mote.x + math.sin(t * 0.9 + mote.phase * 6.28) * mote.sway
			mote.image.Position = UDim2.fromScale(x, y)
			local show = math.clamp(y / 0.2, 0, 1) * math.clamp((1.06 - y) / 0.12, 0, 1)
			mote.image.ImageTransparency = 1 - (1 - mote.alpha) * show
		end
		walk(cover, t, true)
	end)
	return function()
		connection:Disconnect()
	end
end

local cover = newCover("LoadingScreen")
local gui = cover.gui
--[[ Set once the join cover has given way (to the spotlight, or gone):
     the parade leaves it alone from then on. ]]
local coverParked = false

--[[ Every trip between servers (a run starting, a run back to the lobby)
     shows this cover rather than Roblox's own teleport screen, which looked
     like the game starting over (owner, 2026-11-20: "the game keeps
     restarting"). The far side's loading screen opens on the same cover,
     so the trip reads as one loading screen. Its own copy, kept for as long
     as this client is here and still, since nothing runs in it on the way.
     The trip to the tutorial carries the whole loading screen instead
     (`carryAlong`, below). ]]
local travel = newCover("TravelScreen")
still(travel)
local teleportGui = travel.gui
local function setTeleportGui(screen: ScreenGui)
	teleportGui = screen
	pcall(function()
		TeleportService:SetTeleportGui(screen)
	end)
end
setTeleportGui(travel.gui)

--[[ A run's own server builds no lobby (`Main` on the server, 2026-11-29):
     when its run ends it sends the party back and sets the Workspace's
     `Leaving`, and this same cover goes up at once, so the wait for the
     trip reads as the trip. It comes down only if the trip failed and the
     lobby there stands in after all (`Run/Party.standIn`). ]]
local leaving = newCover("LeavingScreen")
local stopLeaving: (() -> ())? = nil
local function showLeaving()
	local on = workspace:GetAttribute("Leaving") == true
	leaving.gui.Parent = if on then player:FindFirstChild("PlayerGui") else nil
	local stop = stopLeaving
	if on and not stop then
		local since = os.clock()
		stopLeaving = animate(leaving, function()
			return 0.9 * (1 - math.exp(-(os.clock() - since) / 4))
		end)
	elseif not on and stop then
		stop()
		stopLeaving = nil
	end
end
workspace:GetAttributeChangedSignal("Leaving"):Connect(showLeaving)

--[[ Each cover's middle fits the screen, as it is and when it changes. ]]
local function refit()
	fit(cover)
	fit(travel)
	fit(leaving)
	if teleportGui == travel.gui then
		setTeleportGui(travel.gui)
	end
end
local watching: RBXScriptConnection? = nil
local function watchCamera()
	if watching then
		watching:Disconnect()
	end
	local camera = workspace.CurrentCamera
	watching = if camera
		then camera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
		else nil
	refit()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local fill: Frame? = nil

--[[ The player's save, if it arrives within `wait` seconds. ]]
local function awaitProfile(wait: number): any
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local changed = remotes and remotes:FindFirstChild("ProfileChanged")
	if not changed or not changed:IsA("RemoteEvent") then
		return nil
	end
	local profile = nil
	local connection = changed.OnClientEvent:Connect(function(next)
		if type(next) == "table" then
			profile = next
		end
	end)
	local deadline = os.clock() + wait
	while profile == nil and os.clock() < deadline do
		task.wait(0.1)
	end
	connection:Disconnect()
	return profile
end

type Box = { x: number, y: number, w: number, h: number }

--[[ The designed screen, once the game's modules have arrived. ]]
local function build()
	local shared = ReplicatedStorage:WaitForChild("Shared", 30)
	if not shared or not gui.Parent then
		return
	end
	-- arrived before they are required, so the plain paths below are safe
	shared:WaitForChild("Config"):WaitForChild("LoadingScreen")
	shared:WaitForChild("Config"):WaitForChild("LoadingTips")
	shared:WaitForChild("Config"):WaitForChild("UiPalette")
	shared:WaitForChild("Util"):WaitForChild("TipPlate")
	shared:WaitForChild("Util"):WaitForChild("LoadingPick")
	shared:WaitForChild("Util"):WaitForChild("SpotlightArt")
	shared:WaitForChild("Util"):WaitForChild("LoadingMotion")
	local LoadingScreen = require(ReplicatedStorage.Shared.Config.LoadingScreen)
	local LoadingTips = require(ReplicatedStorage.Shared.Config.LoadingTips)
	local LoadingMotion = require(ReplicatedStorage.Shared.Util.LoadingMotion)
	local LoadingPick = require(ReplicatedStorage.Shared.Util.LoadingPick)
	local SpotlightArt = require(ReplicatedStorage.Shared.Util.SpotlightArt)
	local TipPlate = require(ReplicatedStorage.Shared.Util.TipPlate)

	-- what the player has met, from their save if it comes in time
	local profile = awaitProfile(LoadingScreen.profileWait)
	local ok, pool = pcall(LoadingPick.pool, profile)
	if not ok then
		pool = LoadingPick.pool(nil)
	end
	if not gui.Parent then
		return
	end

	--[[ Only Codex's spotlights are shown (owner, 2026-10-31: "the old
	     loading screens need to be removed, the 4 new ones should be the
	     only ones in the game so far"), so what the player has met is
	     narrowed to the entries that have one. Each is a finished picture
	     — backdrop, enemy, title and line already painted in — which is why
	     the composed window that used to draw those over the shared art is
	     gone with them.

	     None met leaves `entry` nil and the screen is the bar and a tip on
	     the cover's sky. That is a real state only if every spotlit enemy
	     is benched, since the tutorial meets the Mossy Glade's. ]]
	local spotlit: { LoadingPick.Entry } = {}
	for _, candidate in pool do
		if LoadingScreen.spotlights[candidate.name] then
			table.insert(spotlit, candidate)
		end
	end
	local entry = if #spotlit > 0 then spotlit[math.random(1, #spotlit)] else nil

	--[[ Upright on a phone held portrait, where that spotlight has an
	     upright picture (owner, 2026-11-05: "make new loading screens for
	     mobile"). ]]
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(16, 9)
	local layout, art = LoadingScreen.pick(view, if entry then entry.name else "")
	local size: Vector2 = layout.size
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.BackgroundTransparency = 1
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
	screen.Size = UDim2.fromScale(1, 1)
	screen.ZIndex = 2
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = size.X / size.Y
	aspect.Parent = screen
	screen.Parent = cover.back

	local function put(item: GuiObject, box: Box)
		item.Position = UDim2.fromScale(box.x / size.X, box.y / size.Y)
		item.Size = UDim2.fromScale(box.w / size.X, box.h / size.Y)
	end

	-- the picture, in a frame that pushes in and drifts (`Util/LoadingMotion`)
	local holder = LoadingMotion.holder(screen, 2)
	if art then
		SpotlightArt.draw(holder, art, 2, size, LoadingScreen.tileOverlap, layout.columns)
	end
	-- the cover's logo and bar give way; its sky and motes stay round the
	-- picture's edges
	cover.content.Visible = false
	coverParked = true
	cover.parade.Visible = false

	-- one of the tips, on its plate rather than on the picture, and another
	-- every few seconds
	local tipAt = math.random(1, #LoadingTips)
	local plate = TipPlate.draw(screen, size, layout.tip, LoadingTips[tipAt], 3)
	local function nextTip(): GuiObject?
		if #LoadingTips < 2 then
			return nil
		end
		tipAt = tipAt % #LoadingTips + 1
		plate:Destroy()
		plate = TipPlate.draw(screen, size, layout.tip, LoadingTips[tipAt], 3)
		return plate
	end

	-- the bar
	local trough = Instance.new("Frame")
	trough.Name = "Bar"
	trough.BackgroundTransparency = if art then 1 else 0
	trough.BackgroundColor3 = Color3.fromRGB(24, 32, 26)
	trough.BorderSizePixel = 0
	put(trough, layout.bar)
	trough.ZIndex = 3
	-- with the picture, on the trough painted into it
	trough.Parent = holder
	local bar = Instance.new("Frame")
	bar.Name = "Fill"
	bar.BackgroundColor3 = LoadingScreen.barFill
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(0, 1)
	bar.ZIndex = 4
	bar.Parent = trough
	fill = bar
	LoadingMotion.start(holder, bar, 2, nextTip)
end

task.spawn(build)

--[[ The parade's pets, once the game's modules are in, and again whenever
     the save changes which pets it shows (`Util/LoadingParade`): on every
     cover still up, and on the trip's, whose pictures are fetched ahead so
     its still picture has them. ]]
local function parade()
	local shared = ReplicatedStorage:WaitForChild("Shared", 60)
	if not shared then
		return
	end
	shared:WaitForChild("Util"):WaitForChild("ItemIcons")
	shared:WaitForChild("Config"):WaitForChild("Pets")
	shared:WaitForChild("Util"):WaitForChild("LoadingParade")
	local ItemIcons = require(ReplicatedStorage.Shared.Util.ItemIcons)
	local LoadingParade = require(ReplicatedStorage.Shared.Util.LoadingParade)
	local Pets = require(ReplicatedStorage.Shared.Config.Pets)
	local shown: string? = nil
	local function show(profile: any)
		local ok, keys = pcall(LoadingParade.pick, profile, Pets, ItemIcons.pet)
		if not ok or table.concat(keys, ",") == shown then
			return
		end
		shown = table.concat(keys, ",")
		local images: { string } = {}
		for _, key in keys do
			table.insert(images, ItemIcons.pet(key))
		end
		paradeWith(travel, images)
		paradeWith(leaving, images)
		if not coverParked then
			paradeWith(cover, images)
		end
		if teleportGui == travel.gui then
			setTeleportGui(travel.gui)
		end
		--[[ On labels in no screen: `PreloadAsync` loads what an instance
		     shows, and given a bare id fetches nothing (measured
		     2026-12-05, `Client/Preload`). ]]
		task.spawn(function()
			local holders: { Instance } = {}
			for _, image in images do
				local holder = Instance.new("ImageLabel")
				holder.Image = image
				table.insert(holders, holder)
			end
			pcall(function()
				ContentProvider:PreloadAsync(holders)
			end)
			for _, holder in holders do
				holder:Destroy()
			end
		end)
	end
	show(nil)
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)
	local changed = remotes and remotes:WaitForChild("ProfileChanged", 60)
	if changed and changed:IsA("RemoteEvent") then
		changed.OnClientEvent:Connect(function(latest)
			if type(latest) == "table" then
				show(latest)
			end
		end)
	end
end
task.spawn(parade)

--[[ Sent to the tutorial's server on join (`Run/Party.ROUTE`): this screen
     goes along, so the trip reads as the same loading screen. ]]
local function carryAlong()
	if player:GetAttribute("JoinRoute") == "Tutorial" then
		setTeleportGui(gui)
	end
end
player:GetAttributeChangedSignal("JoinRoute"):Connect(carryAlong)
carryAlong()

local started = os.clock()
local progress = 0
local stopCover = animate(cover, function()
	return progress
end)
local connection: RBXScriptConnection
connection = RunService.RenderStepped:Connect(function()
	local elapsed = os.clock() - started
	local ready = player:GetAttribute("ClientReady") == true
	-- creeps toward the end while loading, full once ready
	progress = if ready then 1 else 0.9 * (1 - math.exp(-elapsed / 6))
	local bar = fill
	if bar then
		bar.Size = UDim2.fromScale(progress, 1)
	end
	if elapsed > SLOW and not ready then
		cover.note.Text = "TAKING A WHILE... IF IT STAYS HERE, REJOIN"
	end
	if ready then
		connection:Disconnect()
		task.delay(0.25, function()
			stopCover()
			coverParked = true
			gui:Destroy()
		end)
	end
end)
