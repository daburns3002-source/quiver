--!strict
--[[
	The lobby's bottom bar on a touch layout: a phone, or any screen held
	upright (owner, 2026-12-02: "the buttons are overlapping on the phone, i
	dont like the vertical layout for the lobby", and chose "Bottom bar").
	REWARDS, BADGES, a big PLAY, PARTY and SHOP in one row along the
	bottom (SHOP, the Robux STORE, took SETTINGS's place on 2026-12-06: the
	owner looked for "the shop button at the bottom", and chose to swap them;
	settings is the cog under the wallet, `UI/LobbyHud`), each round button with its word under it, laid out by
	`Util/LobbyBarRules` and drawn on `UI/LobbyHud`'s canvas, which shows and
	hides it with PLAY.

	The playtime gift (`Util/PlaytimeRules`) rides on REWARDS: a clock over
	its disc counting to the next gift, which says GIFT! and turns gold once
	one has opened, while REWARDS pulses; a press then opens the GIFTS tab.
	REWARDS keeps its red count, PARTY its green one.

	A computer, a television and a tablet held sideways keep the buttons
	where they were, each drawn by its own module (`UI/RewardsScreen`,
	`UI/BadgeCase`, `UI/PlaytimeButton`, `UI/PartyScreen`,
	`UI/SettingsScreen`), which puts its own away on a touch layout; there
	the STORE opens from the green + beside the gems.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local BadgeCase = require(script.Parent.BadgeCase)
local BossBadges = require(ReplicatedStorage.Shared.Config.BossBadges)
local Chunky = require(script.Parent.Chunky)
local Config = require(ReplicatedStorage.Shared.Config.LobbyHud)
local HookAssets = require(ReplicatedStorage.Shared.Config.HookAssets)
local Kit = require(script.Parent.Kit)
local LobbyBarRules = require(ReplicatedStorage.Shared.Util.LobbyBarRules)
local PartyScreen = require(script.Parent.PartyScreen)
local PlaytimeRules = require(ReplicatedStorage.Shared.Util.PlaytimeRules)
local RewardsScreen = require(script.Parent.RewardsScreen)
local RobuxStore = require(script.Parent.RobuxStore)
local RunPaused = require(script.Parent.Parent.RunPaused)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)

local LobbyBar = {}

-- sheet pixels to a point (`Chunky.pointSheet`)
local K = 2
--[[ Seconds between the count's hops while a reward waits, as on the
     REWARDS button of a wide screen. ]]
local HOP = 3

local player = Players.LocalPlayer

--[[ The live pieces of the bar last drawn. ]]
local parts: {
	sides: { GuiObject },
	party: GuiObject?,
	count: Frame?,
	countWords: TextLabel?,
	members: Frame?,
	memberWords: TextLabel?,
	clock: Frame?,
	clockWords: TextLabel?,
	pulse: UIScale?,
} =
	{ sides = {} }
local hoppedAt = 0
--[[ Seconds between two counts of what waits, and when they were last
     counted. ]]
local COUNT_EVERY = 0.25
local countedAt = -math.huge
local giftReady = false
local wasReady = false

--[[ The largest the row's words may be so the longest fits its button:
     every word the same size. ]]
local function wordSize(width: number): number
	local longest = 1
	for _, word in { "REWARDS", "BADGES", "PARTY", "SHOP" } do
		local size = TextService:GetTextSize(word, 100, Chunky.font, Vector2.new(10000, 1000))
		longest = math.max(longest, size.X)
	end
	return math.clamp(math.floor(100 * (width - 2) / longest), 8, Config.bar.word)
end

--[[ A round piece in `colour` inside `parent`, placed in points within
     the box `w` by `h`. ]]
local function disc(
	parent: GuiObject,
	colour: Color3,
	x: number,
	y: number,
	size: number,
	w: number,
	h: number
): Frame
	local look = Chunky.face(colour)
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.BackgroundColor3 = look.bottom:Lerp(Color3.new(0, 0, 0), 0.2)
	lip.Position = UDim2.fromScale(x / w, (y + 3) / h)
	lip.Size = UDim2.fromScale(size / w, size / h)
	lip.ZIndex = 10
	lip.Parent = parent
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BorderSizePixel = 0
	face.Position = UDim2.fromScale(x / w, y / h)
	face.Size = UDim2.fromScale(size / w, size / h)
	face.ZIndex = 11
	face.Parent = parent
	Chunky.light(face, colour)
	for _, piece in { lip, face } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = piece
		Chunky.outline(piece, 5, look.edge)
	end
	return face
end

--[[ A round button of the row: its disc with `picture` drawn on it, the
     word under it, and room over it for the gift's clock. ]]
local function round(
	sheet: Chunky.Sheet,
	name: string,
	box: LobbyBarRules.Box,
	colour: Color3,
	word: string,
	textSize: number,
	picture: (GuiObject) -> (),
	action: () -> ()
): (Frame, Frame, Frame)
	local c = Config.bar
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.BackgroundTransparency = 1
	holder.ZIndex = 10
	Chunky.put(sheet, holder, box.x * K, box.y * K, box.w * K, box.h * K)
	-- what a press squeezes and a ready gift pulses
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.ZIndex = 10
	body.Parent = holder
	local top = c.clock - c.clockOver
	local face = disc(body, colour, (box.w - c.disc) / 2, top, c.disc, box.w, box.h)
	local inside = Instance.new("Frame")
	inside.Name = "Picture"
	inside.BackgroundTransparency = 1
	inside.Position, inside.Size = UDim2.fromScale(0.13, 0.11), UDim2.fromScale(0.74, 0.74)
	inside.ZIndex = 12
	inside.Parent = face
	picture(inside)
	local words = Chunky.text(body, word, Chunky.white, 4, Chunky.navy)
	words.Name = "Words"
	words.Position = UDim2.fromScale(-0.05, (top + c.disc + c.wordGap) / box.h)
	words.Size = UDim2.fromScale(1.1, c.word / box.h)
	words.ZIndex = 14
	local most = Instance.new("UITextSizeConstraint")
	most.MaxTextSize = textSize
	most.Parent = words
	Chunky.press(holder, action)
	return holder, body, face
end

--[[ A count on a disc's shoulder: a small round piece in `colour` with the
     number on it, under the gift's clock where REWARDS has one. ]]
local function count(face: Frame, colour: Color3): (Frame, TextLabel)
	local dot = Instance.new("Frame")
	dot.Name = "Count"
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = colour
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.86, 0.34)
	dot.Size = UDim2.fromScale(0.38, 0.38)
	dot.ZIndex = 45
	dot.Visible = false
	dot.Parent = face
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = dot
	Chunky.outline(dot, 4)
	local n = Chunky.textOn(dot, "1", colour, 3)
	n.Position, n.Size = UDim2.fromScale(0.15, 0.12), UDim2.fromScale(0.7, 0.76)
	n.ZIndex = 46
	return dot, n
end

local function image(asset: string): (GuiObject) -> ()
	return function(inside: GuiObject)
		local picture = Kit.image(inside, asset)
		picture.ZIndex = 13
	end
end

--[[ Draws the bar on `sheet`, a point sheet over the whole screen (two
     sheet pixels to a point); `play` is PLAY's action. Returns PLAY, named
     "Play" for the gamepad's menu (`UI/PadFocus`). ]]
function LobbyBar.draw(sheet: Chunky.Sheet, play: () -> ()): Frame
	local layout = LobbyBarRules.layout(sheet.w / K, sheet.h / K)
	local size = wordSize(layout.slots.Rewards.w)
	table.clear(parts.sides)
	-- counted again on the next update, onto the new pieces
	countedAt = -math.huge
	parts.count, parts.countWords, parts.members, parts.memberWords = nil, nil, nil, nil
	parts.clock, parts.clockWords, parts.pulse, parts.party = nil, nil, nil, nil

	local slot = layout.slots.Play
	local playButton = Chunky.button(
		sheet,
		"PLAY",
		Chunky.green,
		slot.x * K,
		slot.y * K,
		slot.w * K,
		slot.h * K,
		play
	)
	playButton.Name = "Play"

	local rewards, rewardsBody, rewardsFace = round(
		sheet,
		"Rewards",
		layout.slots.Rewards,
		Chunky.gold,
		"REWARDS",
		size,
		image(ShopAssets.gem),
		function()
			RewardsScreen.open(if giftReady then "GIFTS" else nil)
		end
	)
	table.insert(parts.sides, rewards)
	parts.count, parts.countWords = count(rewardsFace, Chunky.red)
	local pulse = Instance.new("UIScale")
	pulse.Parent = rewardsBody
	parts.pulse = pulse
	-- the gift's clock, over the disc
	local c = Config.bar
	local box = layout.slots.Rewards
	local plate = Instance.new("Frame")
	plate.Name = "GiftClock"
	plate.BorderSizePixel = 0
	plate.BackgroundColor3 = Chunky.navy
	plate.Position = UDim2.fromScale(0, 0)
	plate.Size = UDim2.fromScale(1, c.clock / box.h)
	plate.ZIndex = 20
	plate.Visible = false
	plate.Parent = rewardsBody
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = plate
	Chunky.outline(plate, 4, Chunky.gold)
	local gift = Kit.image(plate, HookAssets.gift)
	gift.Position, gift.Size = UDim2.fromScale(-0.08, -0.25), UDim2.fromScale(0.36, 1.5)
	gift.ZIndex = 22
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = gift
	local clockWords = Chunky.text(plate, "", Chunky.white, 3)
	clockWords.Position, clockWords.Size = UDim2.fromScale(0.26, 0.1), UDim2.fromScale(0.7, 0.8)
	clockWords.ZIndex = 21
	parts.clock, parts.clockWords = plate, clockWords

	local badges = round(
		sheet,
		"Badges",
		layout.slots.Badges,
		Chunky.blue,
		"BADGES",
		size,
		image(BossBadges.order[1].image),
		BadgeCase.open
	)
	table.insert(parts.sides, badges)

	local party, _, partyFace = round(
		sheet,
		"Party",
		layout.slots.Party,
		Chunky.blue,
		"PARTY",
		size,
		image(HookAssets.invite),
		PartyScreen.open
	)
	parts.party = party
	parts.members, parts.memberWords = count(partyFace, Chunky.green)

	-- the STORE, with the starter pack's chest of gems on it
	local starter = StoreRules.product("StarterPack")
	local shop = round(
		sheet,
		"Shop",
		layout.slots.Shop,
		Chunky.orange,
		"SHOP",
		size,
		image(if starter then RobuxStore.art(starter) else ShopAssets.gem),
		function()
			RobuxStore.open("GEMS")
		end
	)
	table.insert(parts.sides, shop)
	return playButton
end

--[[ Brings the bar's counts and the gift's clock up to date; every frame
     the lobby HUD shows. ]]
function LobbyBar.update(profile: SaveSchema.Profile?)
	local free = not RunPaused.beforeArrival()
	for _, side in parts.sides do
		side.Visible = free
	end
	local party = parts.party
	if party then
		-- the server answers an invite only once the player has arrived
		party.Visible = free and player:GetAttribute("Arrived") == true
	end
	local pulse = parts.pulse
	if pulse then
		pulse.Scale = if giftReady then 1 + 0.06 * math.sin(os.clock() * 6) else 1
	end
	-- the counts and the clock four times a second, as the old buttons were
	if os.clock() - countedAt < COUNT_EVERY then
		return
	end
	countedAt = os.clock()
	local dot, words = parts.count, parts.countWords
	if dot and words then
		local waiting = RewardsScreen.waiting()
		dot.Visible = waiting > 0
		words.Text = tostring(waiting)
		if waiting > 0 and os.clock() - hoppedAt >= HOP then
			hoppedAt = os.clock()
			Chunky.pop(dot)
		end
	end
	local members, memberWords = parts.members, parts.memberWords
	if members and memberWords then
		local n = #PartyScreen.members()
		members.Visible = n > 0
		memberWords.Text = tostring(n)
	end

	local clock = if profile and (profile :: any).playtime then profile.playtime else nil
	local plate, clockWords = parts.clock, parts.clockWords
	local now = Workspace:GetServerTimeNow()
	local live = clock ~= nil and not PlaytimeRules.finished(clock)
	giftReady = live and clock ~= nil and PlaytimeRules.ready(clock, now) > 0
	if plate and clockWords then
		plate.Visible = live
		if clock and live then
			local nextGift, left = PlaytimeRules.upcoming(clock, now)
			clockWords.Text = if giftReady
				then "GIFT!"
				elseif nextGift then PlaytimeRules.clockText(left)
				else ""
			clockWords.TextColor3 = if giftReady then Chunky.gold else Chunky.white
			if giftReady and not wasReady then
				Chunky.pop(plate)
			end
		end
	end
	wasReady = giftReady
end

return LobbyBar
