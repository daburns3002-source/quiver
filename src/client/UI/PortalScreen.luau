--!strict
--[[
	An area's level screen (owner, 2026-10-26: "need screen for portal entry
	with the level selector"). Two ways lead to it. Walking into a lit
	portal's mouth: the server sees the player there and sends the portal's
	index (`Remotes.PortalOpen`, 0 as they step out). Or the lobby's PLAY
	button, by way of the area list (`UI/AreaScreen`; owner, 2026-11-14:
	"there should be a screen where they can choose the area and then the
	level"), which opens it with a way back (`PortalScreen.open(index,
	back)`): a `< AREAS` button, and Escape or B, go back to that list.
	Either way this shows the area and its levels to pick from, and PLAY
	asks the server (`Remotes.PortalStart`), which checks the player has
	that area and that level open and starts the run; X, or walking out of
	the portal, closes it.

	Drawn in the chunky style (owner, 2026-11-05, approving
	`assets/concepts/ui_refs/mockups/portal.jpg`): the blue panel with the
	area's name on the gold ribbon and its act on a pill under it, the
	levels as round numbered buttons in rows of `Config/Lobby.levelColumns`
	(Mossy Glade's ten, owner 2026-10-26: "2 ROWS OF 5 LEVELS EACH") joined
	by dotted paths, and a white card beside them naming the picked level,
	its rooms or waves, its boss, and PLAY. A beaten level is green, an open
	one blue, the picked one ringed in gold, a locked one grey under a lock;
	a level that ends in a boss carries the boss's banner icon. Which are
	open is `Util/LevelUnlocks` over the profile's `levelsBeaten`; the server
	checks it again on START.

	The whole panel is redrawn by `fill` whenever anything on it changes (a
	pick, the profile, the phone turning), on a 1920 x 1080 sheet, or
	1080 x 1920 when the phone is held upright. The level buttons are all
	drawn by `levelButtons`, one `node` each: anything a level carries on
	its button (a star count, say) is added there.

	**Hard mode** (owner, 2026-11-18; `Util/HardRules`): once the area's boss
	is beaten a NORMAL / HARD pair of tabs sits above the levels. On HARD
	the buttons are red and open in order over the hard wins
	(`profile.hardBeaten`), no stars are drawn (hard has none of its own),
	the card says HARD and what a first hard clear pays, and PLAY asks the
	server for the level on hard (`Remotes.PortalStart(index, level, true)`),
	which checks it again (`Run/Lobby.hardOpen`).
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BossBanners = require(ReplicatedStorage.Shared.Config.BossBanners)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local EndScreenAssets = require(ReplicatedStorage.Shared.Config.EndScreenAssets)
local GearAssets = require(ReplicatedStorage.Shared.Config.GearAssets)
local HardRules = require(ReplicatedStorage.Shared.Util.HardRules)
local LaunchLocks = require(ReplicatedStorage.Shared.Util.LaunchLocks)
local LevelUnlocks = require(ReplicatedStorage.Shared.Util.LevelUnlocks)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RunBonus = require(ReplicatedStorage.Shared.Util.RunBonus)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local SoulstoneShop = require(script.Parent.SoulstoneShop)
local StarRules = require(ReplicatedStorage.Shared.Util.StarRules)

local Chunky = require(script.Parent.Chunky)
local FirstTips = require(script.Parent.FirstTips)
local Kit = require(script.Parent.Kit)
local PadFocus = require(script.Parent.PadFocus)
local SoundFx = require(script.Parent.Parent.Fx.SoundFx)

local PortalScreen = {}

local gui: ScreenGui? = nil
local canvas: Frame? = nil
local startButton: TextButton? = nil
local profile: SaveSchema.Profile? = nil
--[[ The portal showing (its index in `Config/Lobby.portals`), the level
     picked, and whether START has been pressed. ]]
local portalIndex: number? = nil
local picked = 1
local starting = false
--[[ When PLAY was last pressed, and how long STARTING... may stand with no
     run to show for it: a teleport takes about 20 s when it works. ]]
local startedAt = 0
local START_WAIT = 30
--[[ The HARD tab is on (`Util/HardRules`): only once the area's boss is
     beaten, and back to NORMAL for each new area. ]]
local hardOn = false
--[[ Set while the screen was opened from the lobby's PLAY button: the way
     back to the area list (`UI/AreaScreen`). Nil for a portal walked into. ]]
local backTo: (() -> ())? = nil
--[[ Whether the area list is up, as `UI/AreaScreen` tells it: the lobby's
     other screens ask this one whether a level is being chosen (`isOpen`). ]]
local areaStep: (() -> boolean)? = nil

--[[ Where the panel's pieces sit, in sheet pixels. `nodes` is the box the
     level buttons share; `card` the white card and the rows down it. ]]
type Layout = {
	panel: { number },
	ribbon: { number },
	act: { number },
	close: { number },
	nodes: { number },
	card: { number },
	title: { number },
	size: { number },
	boss: { number },
	status: { number },
	--[[ What the level pays, a row of pictures and numbers above PLAY
	     (review item 10, as the mockup's coin and gem row). ]]
	rewards: { number },
	play: { number },
	--[[ With a way back to the area list (`backTo`): the `< AREAS` button,
	     and the boxes that make room for it. ]]
	back: { number },
	nodesBack: { number },
	playBack: { number },
	--[[ The NORMAL / HARD tabs, once the area's boss is beaten, and where
	     the level buttons go to make room for them (nil: they need none). ]]
	toggle: { number },
	nodesHard: { number }?,
}

local WIDE: Layout = {
	panel = { 150, 104, 1620, 940 },
	ribbon = { 520, 22, 880, 150 },
	act = { 790, 168, 340, 72 },
	close = { 1688, 66, 108 },
	nodes = { 200, 270, 1060, 720 },
	card = { 1290, 262, 440, 748 },
	title = { 1314, 290, 392, 110 },
	size = { 1322, 420, 376, 86 },
	boss = { 1322, 524, 376, 130 },
	status = { 1342, 672, 336, 64 },
	rewards = { 1314, 748, 392, 86 },
	play = { 1314, 846, 392, 136 },
	-- under the level buttons, which close up a little
	back = { 214, 912, 330, 110 },
	nodesBack = { 200, 256, 1060, 644 },
	playBack = { 1314, 846, 392, 136 },
	-- under the header, left of the act's pill
	toggle = { 214, 184, 440, 76 },
	nodesHard = nil,
}

local TALL: Layout = {
	panel = { 30, 196, 1020, 1694 },
	ribbon = { 120, 116, 840, 150 },
	act = { 370, 256, 340, 72 },
	close = { 956, 150, 110 },
	nodes = { 70, 350, 940, 800 },
	card = { 70, 1180, 940, 670 },
	title = { 110, 1200, 860, 100 },
	size = { 110, 1308, 860, 72 },
	boss = { 110, 1390, 860, 80 },
	status = { 250, 1480, 580, 58 },
	rewards = { 110, 1546, 860, 88 },
	play = { 230, 1648, 620, 160 },
	-- beside PLAY, which gives it room
	back = { 110, 1648, 290, 160 },
	nodesBack = { 70, 350, 940, 800 },
	playBack = { 424, 1648, 546, 160 },
	-- across the top of the levels, which move down under it
	toggle = { 110, 344, 860, 84 },
	nodesHard = { 70, 440, 940, 710 },
}

--[[ The boss banner (`Config/BossBanners`) of the area named `area`. ]]
local function bannerFor(area: string?): BossBanners.Banner?
	for _, banner in BossBanners.bosses do
		if banner.area == area then
			return banner
		end
	end
	return nil
end

--[[ The levels this player has beaten, from their profile. ]]
local function beaten(): LevelUnlocks.Beaten?
	local p = profile
	return if p then p.levelsBeaten else nil
end

local function bosses(): { [string]: boolean }?
	local p = profile
	return if p then p.bossesBeaten else nil
end

--[[ The levels this player has won on hard (`Util/HardRules`). ]]
local function hardDone(): LevelUnlocks.Beaten?
	local p = profile
	return if p then p.hardBeaten else nil
end

local function close()
	local screen = gui
	if screen then
		screen.Enabled = false
	end
	if startButton and GuiService.SelectedObject == startButton then
		GuiService.SelectedObject = nil
	end
	portalIndex = nil
	starting = false
	backTo = nil
end

--[[ Back to the area list, for a screen opened from it. ]]
local function goBack()
	local back = backTo
	if not back or starting then
		return
	end
	close()
	back()
end

--[[ How big a stage is, in its own unit: rooms, waves, or — for Endless,
     which has no last floor — the hard cap it stops at
     (`Balance.Endless.maxFloor`, `docs/ENDLESS.md`). ]]
local function sizeOf(stage: Balance.StageConfig): string
	if stage.mode == "Endless" then
		return `ENDLESS FLOORS`
	end
	return if stage.mode == "Waves"
		then `{stage.waves or 0} WAVES`
		else `{#(stage.rooms or {})} ROOMS`
end

--[[ The boss a level ends in, if it ends in one: a Waves stage's
     `finale`, or a Rooms stage's last room (Mossy Glade 1-10 is King
     Bloblin alone in the Glade Heart, Thornwood the Broodmother in the
     Brood Heart). Read the same way `RoomController.endsInBoss` reads it,
     so the card and the boss drop can never disagree. ]]
local function bossOf(stage: Balance.StageConfig): Balance.EnemyBoss?
	local roster: { Balance.EnemyConfig }
	local finale = stage.finale
	if finale then
		roster = finale.roster
	else
		local rooms = stage.rooms or {}
		local last = Balance.Rooms[rooms[#rooms]]
		roster = if last then last.roster else {}
	end
	for _, config in roster do
		local boss = (config :: any).boss
		if boss then
			return boss
		end
	end
	return nil
end

--[[ The boss's line on the card: by its banner's name (King Bloblin), as
     the boss bar shows it. ]]
local function bossLine(stage: Balance.StageConfig): string
	if stage.mode == "Endless" then
		return "EVERY 10TH FLOOR A BOSS"
	end
	local boss = bossOf(stage)
	if not boss then
		return "NO BOSS"
	end
	local banner = BossBanners.bosses[boss.title]
	return `BOSS: {string.upper(if banner then banner.name else boss.title)}`
end

--[[ Endless's own two lines on the card, where a level has CLEARED and
     its pay: the player's best floor, and the next one-time prize with its
     floor (`Balance.Endless.milestones`; it was one round "1" in an empty
     panel, the run-through, 2026-11-14). Nil for a line with nothing to
     say. ]]
local function endlessLines(): (string?, string?)
	local p = profile
	local best = if p then p.endlessBest else 0
	local prize: string? = nil
	for _, milestone in Balance.Endless.milestones do
		if not (p and p.endlessMilestones[tostring(milestone.floor)]) then
			prize = `FLOOR {milestone.floor}: {milestone.name}`
			break
		end
	end
	return if best > 0 then `BEST FLOOR {best}` else nil, prize
end

--[[ What winning a level pays (review item 10, owner 2026-11-11), as the
     server pays it (`Config/Economy`, `RoomController.complete`,
     `Wallet.beatBoss`): the area's free egg on the level's first clear,
     the clear's coins, and for a level that ends in its boss the gems
     (more the first time) and the boss's item. Kill coins come on top.
     Nothing for Endless, which pays Soulstones by the floor. ]]
type Reward = { icon: string, words: string? }
--[[ On hard (`hardGems` given): no free egg (that is the normal first
     clear's), the clear's coins with hard's share added, and the first hard
     clear's gems (`hardGems`, 0 once won on hard) with any boss gems. ]]
local function rewardsOf(
	stage: Balance.StageConfig,
	done: LevelUnlocks.Beaten?,
	hardGems: number?
): { Reward }
	local area = stage.area
	local pay = area and Economy.areas[area]
	local list: { Reward } = {}
	if not area or not pay or stage.mode == "Endless" then
		return list
	end
	local egg = pay.firstClearEgg
	if egg and stage.level and hardGems == nil and not LevelUnlocks.isBeaten(stage, done) then
		local art = GearAssets.eggs[egg]
		local icon = if art then art.whole else GearAssets.areaPictures.eggs[area]
		if icon then
			table.insert(list, { icon = icon, words = "FREE" })
		end
	end
	local coins = if hardGems ~= nil
		then math.floor(pay.clearCoins * (1 + RunBonus.hard(true)) + 0.5)
		else pay.clearCoins
	table.insert(list, { icon = ShopAssets.coin, words = tostring(coins) })
	if hardGems and hardGems > 0 and not bossOf(stage) then
		table.insert(list, { icon = ShopAssets.gem, words = tostring(hardGems) })
	end
	if bossOf(stage) then
		local p = profile
		local first = not (p and p.bossesBeaten[area])
		local gems = (if first then pay.firstBossGems else pay.bossGems) + (hardGems or 0)
		table.insert(list, { icon = ShopAssets.gem, words = tostring(gems) })
		local item = ShopAssets.items[pay.bossItem]
		if item then
			table.insert(list, { icon = item })
		end
	end
	return list
end

--[[ The rewards in a row: each one's picture, then its number, sized to
     share the row's width and never taller than it. ]]
local function rewardRow(sheet: Chunky.Sheet, rewards: { Reward }, box: { number })
	if #rewards == 0 then
		return
	end
	local row = Instance.new("Frame")
	row.Name = "Rewards"
	row.BackgroundTransparency = 1
	row.ZIndex = 6
	Chunky.put(sheet, row, box[1], box[2], box[3], box[4])
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0.015, 0)
	list.Parent = row
	-- widths in pictures: a picture is 1, its words about half that a letter
	local total = 0
	for _, reward in rewards do
		total += 1 + (if reward.words then 0.2 + 0.5 * #reward.words else 0.15)
	end
	local unit = math.min(0.9 / total, box[4] / box[3])
	for i, reward in rewards do
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.Image = reward.icon
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Size = UDim2.fromScale(unit, 0.96)
		icon.LayoutOrder = i * 2
		icon.ZIndex = 7
		icon.Parent = row
		local words = reward.words
		local t = Chunky.text(row, words or "", Chunky.ink, 0)
		t.Name = "Words"
		t.Size = UDim2.fromScale(unit * (if words then 0.2 + 0.5 * #words else 0.15), 0.6)
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.LayoutOrder = i * 2 + 1
		t.ZIndex = 7
	end
end

--[[ A pale pill with dark words, as the mockup's ROOMS and REWARD rows; in
     a `colour` of the kit's it takes that colour's own words. ]]
local function pill(sheet: Chunky.Sheet, words: string, box: { number }, colour: Color3?)
	local p = Instance.new("Frame")
	p.Name = "Pill"
	p.BorderSizePixel = 0
	local ground = colour or Chunky.pale
	p.BackgroundColor3 = ground
	p.ZIndex = 6
	Chunky.put(sheet, p, box[1], box[2], box[3], box[4])
	Chunky.round(p, math.min(box[4], 60))
	local t = Chunky.textOn(p, words, ground, 4)
	t.Position, t.Size = UDim2.fromScale(0.06, 0.16), UDim2.fromScale(0.88, 0.68)
	t.ZIndex = 7
end

--[[ A beaten level's line on its card when a star is still to be won: the
     three stars, gold for the ones held, and beside them what the first
     dark one asks ("OVER HALF HEALTH", "UNDER 4:10"). The card said
     CLEARED and nothing of what the missing star wanted (the every-class
     run-through, 2026-11-16). ]]
local function starLine(
	sheet: Chunky.Sheet,
	box: { number },
	held: number?,
	stage: Balance.StageConfig
)
	local p = Instance.new("Frame")
	p.Name = "StarLine"
	p.BorderSizePixel = 0
	p.BackgroundColor3 = Chunky.pale
	p.ZIndex = 6
	Chunky.put(sheet, p, box[1], box[2], box[3], box[4])
	Chunky.round(p, math.min(box[4], 60))
	local asks = StarRules.words(StarRules.par(stage))
	local missing: string? = nil
	-- each star a square as tall as the line allows, from its left end
	local side = box[4] * 0.74
	local step = side * 1.04
	local left = box[4] * 0.3
	for at, bit in StarRules.ALL do
		local star = Kit.image(p, EndScreenAssets.star)
		star.Name = "Star" .. at
		star.AnchorPoint = Vector2.new(0, 0.5)
		star.Position = UDim2.fromScale((left + (at - 1) * step) / box[3], 0.5)
		star.Size = UDim2.fromScale(side / box[3], side / box[4])
		star.ZIndex = 7
		if not StarRules.has(held, bit) then
			star.ImageColor3 = Color3.new(0, 0, 0)
			star.ImageTransparency = 0.72
			missing = missing or asks[at]
		end
	end
	local from = left + #StarRules.ALL * step + box[4] * 0.1
	local t = Chunky.textOn(p, missing or "CLEARED", Chunky.pale, 4)
	t.Name = "Ask"
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Position = UDim2.fromScale(from / box[3], 0.18)
	t.Size = UDim2.fromScale((box[3] - from - box[4] * 0.3) / box[3], 0.64)
	t.ZIndex = 7
end

--[[ A round level button: its number, a lock if shut, the boss's icon if
     it ends in one, a gold ring if picked. ]]
local function node(
	sheet: Chunky.Sheet,
	words: string,
	open: boolean,
	cleared: boolean,
	chosen: boolean,
	bossIcon: string?,
	x: number,
	y: number,
	size: number,
	action: () -> (),
	onHard: boolean?
): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Node"
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	Chunky.put(sheet, holder, x, y, size, size)
	if chosen then
		for ring, spread in { 18, 10 } do
			local halo = Instance.new("Frame")
			halo.BackgroundTransparency = 1
			halo.AnchorPoint = Vector2.new(0.5, 0.5)
			halo.Position = UDim2.fromScale(0.5, 0.5)
			halo.Size = UDim2.fromScale(1 + spread / size * 2, 1 + spread / size * 2)
			halo.ZIndex = 5
			halo.Parent = holder
			Chunky.round(halo, size)
			local glow = Chunky.outline(halo, spread, Chunky.gold)
			glow.Transparency = ({ 0.6, 0 })[ring]
		end
	end
	-- a hard level is red where a normal one is blue
	local tone = if not open
		then Chunky.grey
		elseif chosen then (if onHard then Chunky.red else Chunky.blue)
		elseif cleared then Chunky.green
		elseif onHard then Chunky.red
		else Chunky.blue
	local ball = Instance.new("Frame")
	ball.BorderSizePixel = 0
	ball.Size = UDim2.fromScale(1, 1)
	ball.ZIndex = 6
	ball.Parent = holder
	Chunky.light(ball, tone)
	Chunky.round(ball, size)
	Chunky.outline(ball, 7)
	-- a sliver of shine along the crown, clear of the number: a shine under
	-- white words would lose them
	local gloss = Instance.new("Frame")
	gloss.BorderSizePixel = 0
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.6
	gloss.Position, gloss.Size = UDim2.fromScale(0.26, 0.045), UDim2.fromScale(0.48, 0.06)
	gloss.ZIndex = 7
	gloss.Parent = ball
	Chunky.round(gloss, size)

	local lower = not open or (bossIcon ~= nil and bossIcon ~= "")
	local number = Chunky.textOn(ball, words, tone, 6)
	number.Position = UDim2.fromScale(0.12, if lower then 0.1 else 0.22)
	number.Size = UDim2.fromScale(0.76, if lower then 0.36 else 0.5)
	number.ZIndex = 9
	if bossIcon and bossIcon ~= "" then
		local cell = BossBanners.sheet.cell
		local face = Instance.new("ImageLabel")
		face.Name = "Boss"
		face.BackgroundTransparency = 1
		face.ScaleType = Enum.ScaleType.Fit
		face.Image = bossIcon
		face.ImageRectOffset = Vector2.zero
		face.ImageRectSize = Vector2.new(cell, cell)
		face.Position, face.Size = UDim2.fromScale(0.18, 0.42), UDim2.fromScale(0.64, 0.5)
		face.ZIndex = 8
		face.Parent = ball
	end
	if not open then
		local lock = Kit.image(ball, ShopAssets.lock)
		lock.Position = if bossIcon and bossIcon ~= ""
			then UDim2.fromScale(0.56, 0.6)
			else UDim2.fromScale(0.3, 0.48)
		lock.Size = if bossIcon and bossIcon ~= ""
			then UDim2.fromScale(0.34, 0.34)
			else UDim2.fromScale(0.4, 0.4)
		lock.ZIndex = 10
	elseif cleared then
		-- small words: on a white chip, as a tile's caption is
		local chip = Instance.new("Frame")
		chip.Name = "Cleared"
		chip.BorderSizePixel = 0
		chip.BackgroundColor3 = Chunky.cardFill
		chip.Position, chip.Size = UDim2.fromScale(0.08, 0.72), UDim2.fromScale(0.84, 0.19)
		chip.ZIndex = 10
		chip.Parent = ball
		Chunky.round(chip, size)
		Chunky.outline(chip, 3, Chunky.shade(tone))
		local tick = Chunky.text(chip, "CLEARED", Chunky.ink, 0)
		tick.Position, tick.Size = UDim2.fromScale(0.08, 0.1), UDim2.fromScale(0.84, 0.8)
		tick.ZIndex = 11
	end
	Chunky.press(holder, action)
	return holder
end

local fill: (index: number) -> ()

local function start()
	local index = portalIndex
	local portal = index and LobbyConfig.portals[index]
	local levels = portal and portal.levels
	if not index or not levels or not levels[picked] or starting then
		return
	end
	--[[ The portal's own gate (Endless waits on 1-10), then the level's.
	     The server checks both again, and its answer is the one that
	     decides (`Run/Lobby.levelOpen`). ]]
	if not portal or not LaunchLocks.portalOpen(portal, beaten(), bosses()) then
		return
	end
	if hardOn then
		if not HardRules.isOpen(levels, Balance.Stages, bosses(), hardDone(), picked) then
			return
		end
	elseif not LevelUnlocks.isUnlocked(levels, Balance.Stages, beaten(), picked) then
		return
	end
	starting = true
	startedAt = os.clock()
	SoundFx.play("card_click")
	Remotes.event(Remotes.PortalStart):FireServer(index, picked, hardOn)
	fill(index)
	--[[ A start the server refuses says nothing back, and one whose teleport
	     fails says so only in the notice line: either way this screen stayed
	     on STARTING... with PLAY and its ways back shut (found 2026-11-28,
	     the little-kid pass). Still here `START_WAIT` seconds on, the same
	     press, it is pressable again. ]]
	local asked = startedAt
	task.delay(START_WAIT, function()
		if starting and startedAt == asked and portalIndex == index then
			starting = false
			fill(index)
		end
	end)
end

--[[ The NORMAL / HARD tabs: the levels are drawn again for the mode, the
     pick moved to the first one not yet won in it. ]]
local function setHard(index: number, on: boolean)
	local portal = LobbyConfig.portals[index]
	if starting or hardOn == on or not portal or not portal.levels then
		return
	end
	hardOn = on
	SoundFx.play("card_click")
	picked = if on
		then HardRules.suggested(portal.levels, Balance.Stages, hardDone())
		else LevelUnlocks.suggested(portal.levels, Balance.Stages, beaten())
	fill(index)
end

--[[
	Every level button of portal `index`, `levelColumns` to a row, as big as
	fits `box`, with a dotted path from each to the next along its row. This
	is the one place a level's button is drawn: `node` returns the button's
	frame (`size` sheet pixels square, its ball at ZIndex 6 to 11), so a
	badge on a level, such as its stars, is made here from `stage` and
	parented to that frame.
]]
local function levelButtons(
	sheet: Chunky.Sheet,
	box: { number },
	index: number,
	levels: { number },
	done: LevelUnlocks.Beaten?,
	openAt: (position: number) -> boolean,
	banner: BossBanners.Banner?,
	onHard: boolean
)
	local columns = math.min(math.max(LobbyConfig.levelColumns, 1), math.max(#levels, 1))
	local lines = math.max(math.ceil(#levels / columns), 1)
	local bx, by, bw, bh = box[1], box[2], box[3], box[4]
	local cell = math.min(bw / columns, bh / lines, 300)
	local size = cell * 0.76
	local left = bx + (bw - cell * columns) / 2
	local top = by + (bh - cell * lines) / 2
	for position, stageIndex in levels do
		local stage = Balance.Stages[stageIndex]
		local column = (position - 1) % columns
		local line = (position - 1) // columns
		local cx = left + column * cell + cell / 2
		local cy = top + line * cell + cell / 2
		if column < columns - 1 and position < #levels then
			for dot = 1, 3 do
				local d = Instance.new("Frame")
				d.BorderSizePixel = 0
				d.BackgroundColor3 = Chunky.inkSoft
				d.ZIndex = 5
				local step = (cell - size) / 4
				Chunky.put(sheet, d, cx + size / 2 + step * dot - 5, cy - 5, 10, 10)
				Chunky.round(d, 10)
				Chunky.outline(d, 2)
			end
		end
		local open = openAt(position)
		local cleared = stage ~= nil and LevelUnlocks.isBeaten(stage, done)
		local icon = if stage and bossOf(stage) and banner then banner.icon else nil
		local button = node(
			sheet,
			if stage then stage.level or tostring(position) else tostring(position),
			open,
			cleared,
			position == picked,
			icon,
			cx - size / 2,
			cy - size / 2,
			size,
			function()
				if open and not starting and picked ~= position then
					picked = position
					SoundFx.play("card_click")
					fill(index)
				end
			end,
			onHard
		)
		--[[ The level's three stars under its button (`Util/StarRules`):
		     gold once earned, a dark shape until then. None on hard, which
		     has no stars of its own (`HardRules.starLevel`). ]]
		local name = if stage then stage.level else nil
		if open and name and not onHard then
			local p = profile
			local held = if p and p.levelStars then p.levelStars[name] else nil
			for at, bit in StarRules.ALL do
				local star = Kit.image(button, EndScreenAssets.star)
				star.Name = "Star"
				star.Position = UDim2.fromScale(0.14 + (at - 1) * 0.25, 0.99)
				star.Size = UDim2.fromScale(0.22, 0.22)
				star.ZIndex = 12
				if not StarRules.has(held, bit) then
					star.ImageColor3 = Color3.new(0, 0, 0)
					star.ImageTransparency = 0.72
				end
			end
		end
	end
end

--[[ Draws the whole panel for portal `index`. ]]
fill = function(index: number)
	local c = canvas
	local portal = LobbyConfig.portals[index]
	if not c or not portal then
		return
	end
	for _, child in c:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local sheet = Chunky.sheet(c)
	local L = if sheet.upright then TALL else WIDE
	local banner = bannerFor(portal.name)
	local levels: { number } = portal.levels or {}
	local done = beaten()
	--[[ A portal with a `requires` this player has not beaten (Endless
	     before 1-10) draws every level locked and says what opens it,
	     rather than looking playable and being refused on START. ]]
	local portalOpen = LaunchLocks.portalOpen(portal, done, bosses())
	--[[ Hard (`Util/HardRules`): offered once the area's boss is beaten;
	     on it the levels open, and read as won, over the hard wins. ]]
	local canHard = portalOpen and HardRules.offered(levels, Balance.Stages, bosses())
	if not canHard then
		hardOn = false
	end
	local onHard = hardOn
	local function openAt(position: number): boolean
		if onHard then
			return HardRules.isOpen(levels, Balance.Stages, bosses(), hardDone(), position)
		end
		return portalOpen and LevelUnlocks.isUnlocked(levels, Balance.Stages, done, position)
	end
	if portalOpen and not openAt(picked) then
		picked = if onHard
			then HardRules.suggested(levels, Balance.Stages, hardDone())
			else LevelUnlocks.suggested(levels, Balance.Stages, done)
	end
	picked = math.clamp(picked, 1, math.max(#levels, 1))

	Chunky.panel(sheet, table.unpack(L.panel))
	Chunky.ribbon(sheet, string.upper(portal.name or ""), table.unpack(L.ribbon))
	if banner then
		pill(sheet, string.upper(banner.act), L.act, Chunky.blue)
	end
	Chunky.close(sheet, L.close[1], L.close[2], L.close[3], close)
	--[[ Endless pays Soulstones, and this is where they are spent
	     (`UI/SoulstoneShop`): a purple button in the header, left of the X. ]]
	local on, deep = sheet.panel, sheet.header
	if portal.name == "Endless" and on and deep then
		local bw, bh = 300, deep * 0.72
		Chunky.button(
			sheet,
			"SOUL SHOP",
			Chunky.purple,
			on.x + on.w - deep * 1.16 - bw,
			on.y + (deep - bh) / 2,
			bw,
			bh,
			SoulstoneShop.open
		).ZIndex =
			30
	end

	local nodesBox = if backTo then L.nodesBack else L.nodes
	if canHard then
		local box = L.toggle
		local gap = 16
		local half = (box[3] - gap) / 2
		Chunky.tab(sheet, "NORMAL", not onHard, box[1], box[2], half, box[4], function()
			setHard(index, false)
		end).Name =
			"NormalTab"
		Chunky.tab(sheet, "HARD", onHard, box[1] + half + gap, box[2], half, box[4], function()
			setHard(index, true)
		end).Name =
			"HardTab"
		nodesBox = L.nodesHard or nodesBox
	end
	levelButtons(
		sheet,
		nodesBox,
		index,
		levels,
		if onHard then hardDone() else done,
		openAt,
		banner,
		onHard
	)
	if backTo then
		local back = Chunky.button(
			sheet,
			"< AREAS",
			Chunky.blue,
			L.back[1],
			L.back[2],
			L.back[3],
			L.back[4],
			goBack
		)
		back.Name = "Back"
	end

	-- the picked level's card
	Chunky.card(sheet, table.unpack(L.card))
	local stage = Balance.Stages[levels[picked]]
	local pickedOpen = openAt(picked)
	local title = Chunky.text(
		c,
		if not portalOpen
			then "LOCKED"
			elseif stage and stage.mode == "Endless" then "ENDLESS"
			elseif stage and onHard then `HARD {stage.level or picked}`
			elseif stage then `LEVEL {stage.level or picked}`
			else "COMING SOON",
		Chunky.ink,
		0
	)
	Chunky.put(sheet, title, table.unpack(L.title))
	title.ZIndex = 8
	if not portalOpen then
		pill(sheet, LaunchLocks.portalWords(portal), L.size)
	elseif stage then
		pill(sheet, sizeOf(stage), L.size)
		pill(sheet, bossLine(stage), L.boss)
		if stage.mode == "Endless" then
			local best, prize = endlessLines()
			if best then
				pill(sheet, best, L.status, Chunky.gold)
			end
			if prize then
				pill(sheet, prize, L.rewards)
			end
		elseif onHard then
			if LevelUnlocks.isBeaten(stage, hardDone()) then
				pill(sheet, "HARD CLEARED", L.status, Chunky.gold)
			elseif not pickedOpen then
				pill(sheet, "LOCKED", L.status, Chunky.grey)
			end
		elseif LevelUnlocks.isBeaten(stage, done) then
			-- every star held: CLEARED in gold; else the stars and what is still asked
			local p = profile
			local held = if p
					and p.levelStars
					and stage.level
				then p.levelStars[stage.level]
				else nil
			if StarRules.count(held) >= #StarRules.ALL then
				pill(sheet, "CLEARED", L.status, Chunky.gold)
			else
				starLine(sheet, L.status, held, stage)
			end
		elseif not pickedOpen then
			pill(sheet, "LOCKED", L.status, Chunky.grey)
		end
		local hardGems = if not onHard
			then nil
			elseif LevelUnlocks.isBeaten(stage, hardDone()) then 0
			else HardRules.gems(levels, picked)
		rewardRow(sheet, rewardsOf(stage, done, hardGems), L.rewards)
	end
	local idle = starting or not pickedOpen or stage == nil
	local playBox = if backTo then L.playBack else L.play
	local play = Chunky.button(
		sheet,
		if starting then "STARTING..." elseif idle then "LOCKED" else "PLAY",
		if idle then Chunky.grey else Chunky.gold,
		playBox[1],
		playBox[2],
		playBox[3],
		playBox[4],
		start
	)
	play.Name = "Play"
	startButton = play:FindFirstChildWhichIsA("TextButton", true)
	--[[ A gamepad's selection goes to PLAY each time the panel is drawn (a
	     level picked, a tab changed), so the next A starts the run; B steps
	     back to the area list, or shuts (`UI/PadFocus`). ]]
	PadFocus.screen(c, {
		first = function()
			return startButton
		end,
		cancel = function()
			if backTo then
				goBack()
			else
				close()
			end
		end,
	})
end

--[[ Whether this screen itself is up. ]]
local function shown(): boolean
	local screen = gui
	return screen ~= nil and screen.Enabled
end
PortalScreen.levelsOpen = shown

--[[ Whether the player is choosing where to play: this screen, or the area
     list before it. The lobby's HUD and its other pop-ups wait on this. ]]
function PortalScreen.isOpen(): boolean
	local areas = areaStep
	return shown() or (areas ~= nil and areas())
end

--[[ `UI/AreaScreen` says how to ask whether its list is up. ]]
function PortalScreen.setAreaStep(isUp: () -> boolean)
	areaStep = isUp
end

local function build(playerGui: PlayerGui)
	local screen = Instance.new("ScreenGui")
	screen.Name = "PortalScreen"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	-- above the station screens (115), whose lobby wallet would cover the X
	screen.DisplayOrder = 116
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen.Parent = playerGui
	gui = screen

	-- the lobby dimmed behind, as the other chunky screens stand over it
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.BorderSizePixel = 0
	dim.BackgroundColor3 = Color3.fromRGB(10, 14, 40)
	dim.BackgroundTransparency = 0.45
	dim.Size = UDim2.new(1, 0, 1, 200)
	dim.Position = UDim2.fromOffset(0, -100)
	dim.ZIndex = 1
	dim.Parent = screen

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 2
	holder.Parent = screen

	local c = Instance.new("Frame")
	c.Name = "Canvas"
	c.BackgroundTransparency = 1
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.Position = UDim2.fromScale(0.5, 0.5)
	c.Size = UDim2.fromScale(0.98, 0.98)
	c.ZIndex = 2
	c.Parent = holder
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 16 / 9
	aspect.Parent = c
	canvas = c

	-- lay out again when a phone turns between upright and landscape
	local upright = holder.AbsoluteSize.Y > holder.AbsoluteSize.X
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local now = holder.AbsoluteSize.Y > holder.AbsoluteSize.X
		local index = portalIndex
		if now ~= upright then
			upright = now
			if index and shown() then
				fill(index)
			end
		end
	end)
end

--[[ Opens portal `index`'s screen: for the server's message as a portal is
     walked into (no `back`), for the area list (`back` returns to it), and
     for a Studio capture. ]]
function PortalScreen.open(index: number, back: (() -> ())?)
	if Players.LocalPlayer:GetAttribute("ClassSelecting") == true then
		return
	end
	local screen = gui
	local portal = LobbyConfig.portals[index]
	if not screen or not portal or not portal.levels then
		return
	end
	local fresh = not screen.Enabled or portalIndex ~= index
	if portalIndex ~= index then
		-- the first open level not beaten yet (1 for a single-level area)
		picked = LevelUnlocks.suggested(portal.levels, Balance.Stages, beaten())
		hardOn = false
	end
	portalIndex = index
	starting = false
	backTo = back
	screen.Enabled = true
	fill(index)
	if fresh and canvas then
		Chunky.pop(canvas)
	end
	FirstTips.show(
		"Portal",
		FirstTips.header(function()
			return canvas
		end, function()
			return screen.Enabled
		end)
	)
	if Kit.gamepadInUse() then
		GuiService.SelectedObject = startButton
	end
end

PortalScreen.close = close

function PortalScreen.start()
	local player = Players.LocalPlayer
	build(player:WaitForChild("PlayerGui") :: PlayerGui)

	--[[ The teleport failed (`Run/Party`): PLAY is pressable again. ]]
	Remotes.event(Remotes.PartyNotice).OnClientEvent:Connect(function(text: unknown)
		local index = portalIndex
		if
			starting
			and index
			and type(text) == "string"
			and string.sub(text, 1, 15) == "COULD NOT START"
		then
			starting = false
			fill(index)
		end
	end)
	Remotes.event(Remotes.PortalOpen).OnClientEvent:Connect(function(index)
		if type(index) == "number" and index > 0 then
			PortalScreen.open(index)
		elseif not backTo then
			-- stepped out of the portal (a screen from PLAY's list is not at one)
			close()
		end
	end)
	Remotes.event(Remotes.ProfileChanged).OnClientEvent:Connect(function(next)
		if type(next) ~= "table" then
			return
		end
		profile = next
		local index = portalIndex
		if index and shown() then
			fill(index)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not shown() then
			return
		end
		-- a gamepad's B does the same, through `UI/PadFocus`
		if input.KeyCode == Enum.KeyCode.Escape then
			-- a step back: to the area list it came from, or shut
			if backTo then
				goBack()
			else
				close()
			end
		elseif
			not processed
			and not FirstTips.takesKeys()
			and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter)
		then
			start()
		end
	end)
	RunService.RenderStepped:Connect(function()
		-- the run has begun (or the lobby is gone): nothing to choose
		if shown() and Workspace:GetAttribute("InLobby") ~= true then
			close()
		end
	end)
end

return PortalScreen
