--!strict
--[[
	First-time tips (`Config/Tips`; owner, 2026-11-13: "there should be a
	tutorial for everything new that the player has not done yet. if they
	have already seen that certain tutorial tip then dont play it anymore").

	`FirstTips.show(key)` is all a screen calls: the lobby's stations as each
	opens (`UI/StationScreen`), the portal, the Soulstone shop, a boss once
	its banner has gone, a draft with a redeal, a lost run, an Endless
	checkpoint. What the profile itself says is new (a first pet, a weapon
	beyond the starters, three of a tier to merge, the first gems or boss
	item) is asked here in the lobby, and a first area past Mossy Glade in a
	run.

	One tip is not a plate: the Endless guide (`Config/EndlessGuide`), asked
	in the lobby once King Bloblin has fallen and before anything else the
	profile says is new. When its turn comes `UI/EndlessGuide`'s three-page
	card opens instead, no other tip shows while it is up, and the gold
	path to the gate starts as it closes (`Fx/EndlessPointer`).

	Whether one may show is `Util/TipRules.due`, the one rule: never seen in
	the save, not shown yet this visit. Once a tip is on screen the server
	is told (`Remotes.TipSeen`) and keeps it, so it never shows again.

	Since 2026-11-14 a tip is up for `Tips.showFor` seconds and goes by
	itself, holding nothing and taking no keys (owner, after the kid
	playtest: "Build top 5"); its OK only sends it away sooner. What follows
	is a `hold` tip (`TipRules.holds`: class select's and REROLL's), which
	still holds everything until OK (owner, 2026-11-13: "they should be in
	the outer arena area so it doesnt block the arena, and also pause the
	game and have an ok button to dismiss the tip and resume the game. make
	sure the music quiets as well while its paused"): its card stands
	beside the arena, in the side margin a landscape screen has or above or
	below it on an upright phone, clear of the run HUD (`Util/ArenaMargin`,
	since 2026-11-19), on the loading tip's
	plate (`TipPlate.card`) with a green OK. While it is up the client is
	paused (`RunPaused.setTip`), the server holds the run
	(`RunSession.anyReadingTip`, `Tips.holdMax` at most) and the music is
	down (`MusicFx.setTip`). OK, Return, Enter or a gamepad's A closes it,
	so a probe clears it with a synthetic Return. One shows at a time. It
	waits while the title, the story, a story beat, an area's loading
	screen, a boss banner, NEW ENEMY!, MENU's panel, a hatch or class
	select (for every tip but its own) is up, and in the tutorial, which
	teaches by its own prompts; one asked for in a moment that cannot show
	it is let go after `Tips.patience` and asked again the next time that
	thing happens. After a tip has gone the next waits `Tips.gap` seconds of
	quiet (`TipRules.spaced`; owner, 2026-11-14: "there needs to be spacing
	between them"), except a `hold` tip, whose screen is waiting for it.

	A lobby screen asks with its `Spot` (`FirstTips.header`): the tip then
	stands over that screen's title bar (`TipRules.over`), clear of its tabs
	and buttons, and is let go the moment the screen shuts, waiting or
	showing (seen 2026-11-14: the portal's tip came up after its level had
	started). What the profile says is new waits while a station is open.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ArenaMargin = require(ReplicatedStorage.Shared.Util.ArenaMargin)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local CurrentStage = require(ReplicatedStorage.Shared.Util.CurrentStage)
local MergeRules = require(ReplicatedStorage.Shared.Util.MergeRules)
local PromptText = require(ReplicatedStorage.Shared.Util.PromptText)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local TipPlate = require(ReplicatedStorage.Shared.Util.TipPlate)
local TipRules = require(ReplicatedStorage.Shared.Util.TipRules)
local Tips = require(ReplicatedStorage.Shared.Config.Tips)
local UiPalette = require(ReplicatedStorage.Shared.Config.UiPalette)

local Chunky = require(script.Parent.Chunky)
local EndlessGuide = require(script.Parent.EndlessGuide)
local EndlessGuideConfig = require(ReplicatedStorage.Shared.Config.EndlessGuide)
local EndlessGuideRules = require(ReplicatedStorage.Shared.Util.EndlessGuideRules)
local EndlessPointer = require(script.Parent.Parent.Fx.EndlessPointer)
local MusicFx = require(script.Parent.Parent.Fx.MusicFx)
local PadFocus = require(script.Parent.PadFocus)
local Reveal = require(script.Parent.Reveal)
local RunMargin = require(script.Parent.RunMargin)
local RunPaused = require(script.Parent.Parent.RunPaused)
local SoundFx = require(script.Parent.Parent.Fx.SoundFx)

local FirstTips = {}

--[[ The screen a tip explains: whether it is still open, and its title bar
     to stand over (nil: no bar, the tip stands under the top HUD). ]]
export type Spot = () -> (boolean, GuiObject?)

--[[ Seconds between looks at what the profile and the stage say is new. ]]
local LOOK_EVERY = 1
--[[ Above the station screens (115), a hatch (180) and class select
     (200), for its own tip; under an area's loading screen (900). The
     title and the story are as high, but no tip shows while they are up. ]]
local DISPLAY_ORDER = 205
--[[ The OK button's size on the card, in points: a thumb's 48 tall. ]]
local OK_WIDTH = 150
local OK_HEIGHT = 48
--[[ Seconds after a tip closes that its key press is still its own. ]]
local KEY_GRACE = 0.3
--[[ Seconds a tip with a `Spot` waits after it is asked for: its screen
     pops in over 0.28 s (`Chunky.pop`), and a header measured in the
     middle of that is not where it comes to rest (seen in Studio,
     2026-11-15: Gear's tip stood 65 px low, over the tabs). ]]
local SETTLE = 0.4
--[[ Seconds between looks at whether a tip's screen is still open. ]]
local SPOT_EVERY = 0.25

--[[ Screens that own the whole view while they exist in PlayerGui. ]]
local COVERS = { "IntroCutscene", "StoryCutscene", "StoryBeat", "AreaLoading" }

--[[ The save's `tipsSeen`, nil until the profile has come. ]]
local seen: { [string]: boolean }? = nil
local latest: SaveSchema.Profile? = nil
--[[ Shown this visit, ahead of the server's answer. ]]
local shown: { [string]: boolean } = {}
--[[ `ambient`: asked for by `look` from what the profile says is new,
     again every second until it shows, so it gives way to a tip a screen
     has just asked for and loses nothing by it. ]]
type Waiting = {
	key: string,
	asked: number,
	ambient: boolean,
	spot: Spot?,
	--[[ Where its screen's header stood at the last look, and whether that
	     was where it stood the look before (`settled`). ]]
	looked: boolean?,
	barAt: Vector2?,
	barSize: Vector2?,
	still: boolean?,
}
local queue: { Waiting } = {}
local current: GuiObject? = nil
--[[ The Endless guide's card is up (`UI/EndlessGuide`): no tip shows. ]]
local guideUp = false
local currentSpot: Spot? = nil
--[[ Where the tip showing stands round the arena in a run, nil elsewhere:
     one above or below it rides on its end wall as the camera follows. ]]
local currentForm: ArenaMargin.Form? = nil
--[[ Whether the tip showing is a `hold` one: the run held, the keys its. ]]
local currentHolds = false
local currentKey: string? = nil
-- when the last tip was closed, for `takesKeys`
local closedAt = -math.huge
--[[ Gamepad and Enter navigation: what was selected before the tip took
     the selection for its OK, given back after; and the watch that keeps
     it on OK while the tip is up (a screen under it, the portal's START,
     selects its own button just after asking for the tip). ]]
local restoreSelection: GuiObject? = nil
local selectionWatch: RBXScriptConnection? = nil
--[[ When the last tip went (`os.clock`), for the quiet between tips. ]]
local lastGone = -math.huge
local gui: ScreenGui? = nil
--[[ Whether this pass looks at the screens the tips explain (every
     `SPOT_EVERY`, not every frame: a look searches the screen for its
     header). ]]
local spotCheck = false
local sinceSpot = 0

--[[ The starters every profile holds, so a weapon beyond them is new. ]]
local starters = SaveSchema.default().weapons
local firstArea = Balance.Stages[Balance.campaign[1]].area

local function reducedMotion(): boolean
	local ok, on = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and on == true
end

local function inTutorial(): boolean
	return Workspace:GetAttribute("InLobby") ~= true
		and CurrentStage.index() == Balance.tutorialStage
end

--[[ Whether something else owns the screen, so tip `key` waits. Class
     select owns it for every tip but its own. ]]
local function covered(key: string): boolean
	local player = Players.LocalPlayer
	local playerGui = player:FindFirstChild("PlayerGui")
	if not playerGui or RunPaused.covered() or Reveal.busy() or inTutorial() then
		return true
	end
	if (player:GetAttribute("ClassSelecting") == true) ~= (key == "ClassSelect") then
		return true
	end
	for _, name in COVERS do
		if playerGui:FindFirstChild(name) then
			return true
		end
	end
	return false
end

--[[ Where a tip's card stands during a run: outside the arena, beside it
     in a landscape screen's margin or above or below it on an upright phone
     (`Util/ArenaMargin`; owner, 2026-11-19: "the tutorial tips need to be
     on the outer arena so they do not block the arena"), at the card's
     upright or wide size (`TipRules.layout`). Nil in the lobby, or with no
     room built. `last`: where it stood a moment ago, so a card above or
     below the arena keeps its end as the camera follows. ]]
local function runSpot(size: Vector2, last: ArenaMargin.Form?): ArenaMargin.Spot?
	local run, arena = RunMargin.read(Vector2.zero, size)
	if not run or not arena then
		return nil
	end
	local layout = TipRules.layout
	return ArenaMargin.place(run, arena, {
		sideMin = layout.sideMin,
		sideMax = layout.sideMax,
		bandMax = layout.wideWidth,
		height = function(_width: number, form: ArenaMargin.Form): number
			return if form == "Right" or form == "Left"
				then layout.sideHeight
				else layout.wideHeight
		end,
	}, last)
end

--[[ OK, or its time is up (`quiet`): the tip goes, and for a `hold` tip the
     run and the music come back. ]]
local function close(item: GuiObject, quiet: boolean?)
	if current ~= item then
		return
	end
	current = nil
	currentForm = nil
	local held = currentHolds
	currentHolds = false
	lastGone = os.clock()
	if held then
		closedAt = os.clock()
		RunPaused.setTip(false)
		MusicFx.setTip(false)
		Remotes.event(Remotes.TipClosed):FireServer()
	end
	if not quiet then
		SoundFx.play("card_click")
	end
	if selectionWatch then
		selectionWatch:Disconnect()
		selectionWatch = nil
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(item) then
		GuiService.SelectedObject = nil
	end
	-- given back once this press is done, so it cannot press that too
	local restore = restoreSelection
	restoreSelection = nil
	if restore then
		task.delay(KEY_GRACE, function()
			if current == nil and restore:IsDescendantOf(game) and restore.Visible then
				GuiService.SelectedObject = restore
			end
		end)
	end
	local scale = item:FindFirstChild("PopScale") :: UIScale?
	if scale and not reducedMotion() then
		local tween = TweenService:Create(
			scale,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Scale = 0 }
		)
		tween.Completed:Once(function()
			item:Destroy()
		end)
		tween:Play()
	else
		item:Destroy()
	end
end

--[[ The tip's card beside the arena with its OK. A `hold` tip: the run
     held and the music down until OK. Any other: gone by itself after
     `Tips.showFor`. ]]
local function draw(key: string, spot: Spot?)
	local screen = gui
	local tip = Tips.tips[key]
	if not screen or not tip then
		return
	end
	local size = screen.AbsoluteSize
	currentForm = nil
	local header: GuiObject? = nil
	if spot then
		local _, bar = spot()
		header = bar
	end
	local placed
	if header then
		local at = header.AbsolutePosition - screen.AbsolutePosition
		--[[ A panel's header bar is the panel's child (`Chunky.ribbon`):
		     the panel is what the card goes round when it cannot reach up
		     off it (`TipRules.over`). ]]
		local panel: TipRules.Box? = nil
		local on = header.Parent
		if header.Name == "Header" and on and on:IsA("GuiObject") then
			local corner = on.AbsolutePosition - screen.AbsolutePosition
			panel = { x = corner.X, y = corner.Y, w = on.AbsoluteSize.X, h = on.AbsoluteSize.Y }
		end
		placed = TipRules.over(size.X, size.Y, {
			x = at.X,
			y = at.Y,
			w = header.AbsoluteSize.X,
			h = header.AbsoluteSize.Y,
		}, panel)
	else
		local around = runSpot(size, nil)
		if around then
			placed = { box = around.box, side = around.form == "Right" or around.form == "Left" }
			currentForm = around.form
		else
			placed = TipRules.place(size.X, size.Y, GuiService:GetGuiInset().Y)
		end
	end
	local box = placed.box
	-- the card takes every press that lands on it, and only those
	local holder = Instance.new("Frame")
	holder.Name = "Tip_" .. key
	holder.Active = true
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(box.x + box.w / 2, box.y + box.h / 2)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(box.w, box.h)
	holder:SetAttribute("Side", placed.side)
	holder.Parent = screen
	local words =
		TipPlate.card(holder, Vector2.new(box.w, box.h), PromptText.plain(tip.text), 2, OK_HEIGHT)
	words.RichText = true
	words.Text = PromptText.rich(tip.text, PromptText.palette(UiPalette.card))
	local sheet = Chunky.pointSheet(holder, box.w, box.h)
	local pad = TipPlate.CARD_PAD
	local okWidth = math.min(OK_WIDTH, box.w - pad * 2)
	local ok = Chunky.button(
		sheet,
		"OK",
		Chunky.green,
		(box.w - okWidth),
		(box.h - pad - OK_HEIGHT) * 2,
		okWidth * 2,
		OK_HEIGHT * 2,
		function()
			close(holder)
		end
	)
	ok.Name = "Ok"
	if not reducedMotion() then
		local scale = Instance.new("UIScale")
		scale.Name = "PopScale"
		scale.Scale = 0.82
		scale.Parent = holder
		TweenService
			:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = 1,
			})
			:Play()
	end
	current = holder
	currentKey = key
	currentSpot = spot
	currentHolds = TipRules.holds(key)
	if not currentHolds then
		task.delay(Tips.showFor, function()
			close(holder, true)
		end)
		return
	end
	RunPaused.setTip(true)
	MusicFx.setTip(true)
	--[[ Enter and a gamepad's A press whatever is selected: while the tip
	     is up that is its OK, never a button under it. Taken after the
	     caller has finished, since a screen that asks for a tip as it opens
	     may then select its own. ]]
	local face = ok:FindFirstChildWhichIsA("GuiButton", true)
	if face then
		-- over whatever is open under it, for a gamepad (`UI/PadFocus`)
		PadFocus.screen(holder, {
			first = function()
				return face
			end,
		})
	end
	if face and (UserInputService.GamepadEnabled or GuiService.SelectedObject ~= nil) then
		task.defer(function()
			if current ~= holder then
				return
			end
			local before = GuiService.SelectedObject
			restoreSelection = if before and not before:IsDescendantOf(holder) then before else nil
			GuiService.SelectedObject = face
			selectionWatch = GuiService:GetPropertyChangedSignal("SelectedObject")
				:Connect(function()
					local now = GuiService.SelectedObject
					if current == holder and now ~= face then
						if now and not now:IsDescendantOf(holder) then
							restoreSelection = now
						end
						GuiService.SelectedObject = face
					end
				end)
		end)
	end
end

--[[ Whether the screen a `hold` tip explains has gone from under it: the
     class is chosen, the card is taken. The tip goes with it (seen in
     Studio, 2026-11-14: a card taken under REROLL's tip left the tip up
     and the run held for it). ]]
local function passed(key: string?): boolean
	local player = Players.LocalPlayer
	if key == "ClassSelect" then
		return player:GetAttribute("ClassSelecting") ~= true
	elseif key == "Reroll" then
		local playerGui = player:FindFirstChild("PlayerGui")
		local draft = playerGui and playerGui:FindFirstChild("DraftScreen")
		return not (draft and draft:IsA("ScreenGui") and draft.Enabled)
	end
	return false
end

--[[ Whether a waiting tip's header has stood still from one look to the
     next (`SPOT_EVERY` apart): a screen drawn again as the tip comes up (the
     profile arriving redraws class select) has a header that is not laid
     out yet, and a card measured against it stood 645 points off its
     middle (seen in Studio, 2026-11-16). A tip with no header to stand on
     has nothing to wait for. ]]
local function settled(waiting: Waiting): boolean
	local spot = waiting.spot
	if not spot then
		return true
	end
	if spotCheck then
		local _, bar = spot()
		local at = if bar then bar.AbsolutePosition else nil
		local size = if bar then bar.AbsoluteSize else nil
		waiting.still = waiting.looked == true and waiting.barAt == at and waiting.barSize == size
		waiting.looked = true
		waiting.barAt, waiting.barSize = at, size
	end
	return waiting.still == true
end

--[[ Puts up the next tip waiting, if one may show now. ]]
local function pump()
	local now = os.clock()
	-- let go of tips that waited too long; they are asked again next time
	for i = #queue, 1, -1 do
		local waiting = queue[i]
		local spot = waiting.spot
		if
			now - waiting.asked > Tips.patience
			or (seen ~= nil and not TipRules.due(waiting.key, seen, shown))
			-- its screen has shut: asked again the next time it opens
			or (spot ~= nil and spotCheck and not spot())
		then
			table.remove(queue, i)
		end
	end
	if seen == nil or gui == nil or current ~= nil or guideUp then
		return
	end
	--[[ The first one waiting that may come up now: the quiet since the
	     last tip is over for it (`TipRules.spaced`, at once for a `hold`
	     tip) and nothing else owns the screen. One a screen asked for goes
	     before the ambient ones, which are asked again anyway. ]]
	local since = now - lastGone
	local index: number? = nil
	-- a station's screen is open: what the profile says is new waits for the lobby
	local inStation = Players.LocalPlayer:GetAttribute("InStation") == true
	for _, ambient in { false, true } do
		for i, each in queue do
			if
				each.ambient == ambient
				and not (ambient and inStation)
				and not (each.spot ~= nil and now - each.asked < SETTLE)
				and settled(each)
				and TipRules.spaced(each.key, since)
				and not covered(each.key)
			then
				index = i
				break
			end
		end
		if index then
			break
		end
	end
	if not index then
		return
	end
	local waiting = table.remove(queue, index) :: Waiting
	if not TipRules.due(waiting.key, seen, shown) then
		return
	end
	-- its screen shut since the last look: asked again the next time it opens
	local theirs = waiting.spot
	if theirs and not theirs() then
		return
	end
	shown[waiting.key] = true
	if waiting.key == EndlessGuideConfig.tip then
		-- its own card, and the way to the gate once it has been read
		guideUp = true
		EndlessGuide.open(function()
			guideUp = false
			lastGone = os.clock()
			EndlessPointer.begin()
		end)
	else
		draw(waiting.key, waiting.spot)
	end
	Remotes.event(Remotes.TipSeen):FireServer(waiting.key)
end

--[[ Whether Return, Enter or A belongs to a tip: a `hold` one is up, or one
     closed a moment ago on that very press. A screen under a tip that also answers
     those keys (NEW ENEMY!'s GOT IT!, the portal's START, the draft's
     CHOOSE on A) asks this first, so one press closes the tip and nothing
     else. ]]
function FirstTips.takesKeys(): boolean
	return (current ~= nil and currentHolds) or os.clock() - closedAt < KEY_GRACE
end

local function ask(key: string, ambient: boolean, spot: Spot?)
	if not TipRules.due(key, seen, shown) then
		return
	end
	for _, waiting in queue do
		if waiting.key == key then
			-- its screen has opened again: from this opening, as a new ask
			waiting.spot = spot
			waiting.asked = os.clock()
			return
		end
	end
	table.insert(queue, { key = key, asked = os.clock(), ambient = ambient, spot = spot })
	pump()
end

--[[ Asks for tip `key`, for the screen or the moment that is up now: shown
     once ever, when the screen is free and the quiet since the last tip is
     over. A lobby screen gives its `spot` (`FirstTips.header`). ]]
function FirstTips.show(key: string, spot: Spot?)
	ask(key, false, spot)
end

--[[ The `Spot` of a screen drawn with the kit's header (`Chunky.ribbon`)
     somewhere under `root`, open while `open()` says so. ]]
function FirstTips.header(root: () -> Instance?, open: () -> boolean): Spot
	return function()
		if not open() then
			return false, nil
		end
		local from = root()
		local bar = from and from:FindFirstChild("Header", true)
		return true, if bar and bar:IsA("GuiObject") then bar else nil
	end
end

--[[ Class select's `Spot`: its CHOOSE YOUR CLASS plate, which stands by
     itself over the panel (`UI/ClassScreen`). The panel fills the screen,
     so the tip stands on the title: under the top HUD it covered the LEVEL
     chips of two cards (the every-class run-through, 2026-11-16). ]]
local function classSpot(): (boolean, GuiObject?)
	local player = Players.LocalPlayer
	if player:GetAttribute("ClassSelecting") ~= true then
		return false, nil
	end
	local playerGui = player:FindFirstChild("PlayerGui")
	local screen = playerGui and playerGui:FindFirstChild("ClassScreen")
	local plate = screen and screen:FindFirstChild("Ribbon", true)
	return true, if plate and plate:IsA("GuiObject") then plate else nil
end

--[[ Class select while it is up; what the profile says is new, in the
     lobby; and a first area past Mossy Glade in a run. ]]
local function look()
	if Players.LocalPlayer:GetAttribute("ClassSelecting", true) == true then
		-- asked once: asking again would start its wait to settle again
		local waits = false
		for _, waiting in queue do
			waits = waits or waiting.key == "ClassSelect"
		end
		if not waits then
			ask("ClassSelect", false, classSpot)
		end
	elseif Workspace:GetAttribute("InLobby", true) == true then
		local profile = latest
		if not profile then
			return
		end
		-- first, so nothing else the profile says is new comes before it
		if EndlessGuideRules.owed(profile.bossesBeaten) then
			ask(EndlessGuideConfig.tip, true)
		end
		if next(profile.pets) ~= nil then
			ask("FirstPet", true)
		end
		for weapon in profile.weapons do
			if not starters[weapon] then
				ask("NewWeapon", true)
				break
			end
		end
		local tiers = profile.tiers
		local books: { { [string]: MergeRules.Counts } } = if tiers
			then { tiers.weapons, tiers.pets }
			else {}
		for _, book in books do
			for _, counts in book do
				for _, tier in MergeRules.TIERS do
					if MergeRules.canMerge(counts, tier) then
						ask("Merge", true)
					end
				end
			end
		end
		if profile.gems > 0 then
			ask("Gems", true)
		end
		if next(profile.items) ~= nil then
			ask("BossItem", true)
		end
	else
		local stage = CurrentStage.config()
		if
			stage.mode ~= "Endless"
			and stage.area ~= nil
			and stage.area ~= firstArea
			and not inTutorial()
		then
			ask("NewArea", true)
		end
	end
end

function FirstTips.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local made = Instance.new("ScreenGui")
	made.Name = "FirstTips"
	made.ResetOnSpawn = false
	made.IgnoreGuiInset = true
	-- in the viewport's own points, as the arena is projected (`RunMargin`)
	made.ScreenInsets = Enum.ScreenInsets.None
	made.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	made.DisplayOrder = DISPLAY_ORDER
	made.Parent = playerGui
	gui = made

	Remotes.event(Remotes.ProfileChanged).OnClientEvent:Connect(function(profile)
		if type(profile) == "table" then
			latest = profile
			seen = if type(profile.tipsSeen) == "table" then profile.tipsSeen else {}
		end
	end)
	Remotes.event(Remotes.RunSummary).OnClientEvent:Connect(function(summary)
		if type(summary) == "table" and summary.won == false then
			FirstTips.show("Defeat")
		end
	end)
	Remotes.event(Remotes.EndlessCheckpoint).OnClientEvent:Connect(function()
		FirstTips.show("EndlessCheckpoint")
	end)

	--[[ OK by key too: Return or Enter, or A on a gamepad. A probe's
	     synthetic Return clears it, as it does NEW ENEMY!. ]]
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local item = current
		local key = input.KeyCode
		if
			item
			and currentHolds
			and (
				key == Enum.KeyCode.Return
				or key == Enum.KeyCode.KeypadEnter
				or key == Enum.KeyCode.ButtonA
			)
		then
			close(item)
		end
	end)

	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= LOOK_EVERY then
			since = 0
			look()
		end
		local item = current
		if item and currentHolds and passed(currentKey) then
			close(item, true)
		end
		-- above or below the arena it rides on the end wall as the camera follows
		local form = currentForm
		local screen = gui
		if item and current == item and screen and (form == "Above" or form == "Below") then
			local spot = runSpot(screen.AbsoluteSize, form)
			if spot and (spot.form == "Above" or spot.form == "Below") then
				currentForm = spot.form
				item.Position =
					UDim2.fromOffset(spot.box.x + spot.box.w / 2, spot.box.y + spot.box.h / 2)
			end
		end
		--[[ A tip that holds nothing gives way to a hatch or a crate opened
		     under it: it stayed up over the reveal and over the NEW DEX
		     ENTRY toast after it (the Hatchery, the every-class run-through,
		     2026-11-16). ]]
		if item and current == item and not currentHolds and Reveal.busy() then
			close(item, true)
		end
		-- the screen it explains has shut under it
		sinceSpot += dt
		spotCheck = sinceSpot >= SPOT_EVERY
		if spotCheck then
			sinceSpot = 0
		end
		local spot = currentSpot
		if item and current == item and spot and spotCheck and not spot() then
			close(item, true)
		end
		pump()
		spotCheck = false
	end)
end

return FirstTips
