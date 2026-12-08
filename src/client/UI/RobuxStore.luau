--!strict
--[[
	The STORE (`Config/RobuxStore`, owner 2026-11-13): what the game sells for
	Robux, opened by the + beside the lobby's gem pill (`UI/LobbyHud`) and by
	a locked PET 3 on the gear sheet.

	A chunky panel (`UI/Chunky`, `Config/UiPalette`) with a wide banner for
	each kind of thing sold, all on show at once (`Util/StoreLayout`; owner,
	2026-12-06, with a shop they liked open: "it should look like the shop
	from the game", "make everything more readable"; before that it was two
	tabs of small cards). The STARTER PACK's banner, until it is bought, has
	its picture, what it gives with the one coin and one diamond beside the
	numbers (CLAUDE.md rule 15), its green button and ODDS. GEMS has a column
	a pack: the gems over a green button with the Robux price. PASSES has a
	column a pass (2x Coins, Extra Pet Slot, VIP): one owned says OWNED, one
	the dashboard has not got yet says SOON. On an upright phone the gem
	packs stand three to a row.

	**DEALS and CLASS BUNDLES** (owner, 2026-12-06: "come up with cheap
	robux bundles", "they need to scale with the farthest arena reached",
	"a mythic weapon bundle for each class", "make the bundles look
	special"). A deal is a card with its picture over slow rays, what it
	gives THIS player (`Util/BundleRules`: their best egg and crate, coins
	counted in that egg's price) and its button, with a shine that sweeps
	across it; EGG ODDS and CRATE ODDS on the banner say what the eggs and
	crates in them can give before one is bought (`UI/EggOdds`). The Daily
	Deal bought today says TOMORROW. A class bundle is a card with the
	class's Mythic in its rainbow tile, sparkling, on a dark banner ringed
	in the same rainbow; one bought leaves the shelf. The banners are
	taller than a screen now, so they scroll inside the panel.

	**The FREE CHEST** (owner, 2026-12-07: "a free chest ... for liking,
	favoriting, and joining the community"; `Config/FreeChest`) stands over
	them all until it is opened: its three steps side by side (LIKE THE
	GAME, which no game can check and is only asked for; FAVORITE and JOIN
	COMMUNITY, which open Roblox's own prompts, `UI/FreeChestSteps`, and
	turn green when done), what it gives, and OPEN. The server decides
	whether it opens (`Data/FreeChest`) and says why not.

	It decides nothing. BUY sends `Remotes.StoreBuy`; the server opens
	Roblox's prompt and grants on Roblox's receipt (`Server/Data/Purchases`,
	`Server/Data/Passes`). When a grant lands (`Remotes.StoreGranted`) or a
	pass bought here turns up, a thank-you shows at the top of the screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BundleRules = require(ReplicatedStorage.Shared.Util.BundleRules)
local ClassSelect = require(ReplicatedStorage.Shared.Config.ClassSelect)
local FreeChest = require(ReplicatedStorage.Shared.Config.FreeChest)
local FreeChestRules = require(ReplicatedStorage.Shared.Util.FreeChestRules)
local GearAssets = require(ReplicatedStorage.Shared.Config.GearAssets)
local ItemIcons = require(ReplicatedStorage.Shared.Util.ItemIcons)
local PrizeRules = require(ReplicatedStorage.Shared.Util.PrizeRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RobuxConfig = require(ReplicatedStorage.Shared.Config.RobuxStore)
local RunHudRules = require(ReplicatedStorage.Shared.Util.RunHudRules)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local StoreLayout = require(ReplicatedStorage.Shared.Util.StoreLayout)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)

local Chunky = require(script.Parent.Chunky)
local EggOdds = require(script.Parent.EggOdds)
local FirstTips = require(script.Parent.FirstTips)
local FreeChestSteps = require(script.Parent.FreeChestSteps)
local Kit = require(script.Parent.Kit)

local RobuxStore = {}

--[[ The panel's clearance from the screen's edges, in points. ]]
local MARGIN = 12
--[[ Roblox's own Robux sign, which every font draws. ]]
RobuxStore.ROBUX = utf8.char(0xE002)

export type Chip = { icon: string, words: string }
type Offer = {
	key: string,
	title: string,
	chips: { Chip },
	line: string?,
	icon: string,
	robux: number,
	--[[ "wait": the Daily Deal, bought today. ]]
	state: "buy" | "owned" | "soon" | "wait",
	flag: string?,
	--[[ The egg it gives, whose odds its ODDS button shows before it is
	     bought (`UI/EggOdds`; Roblox's paid random items policy). ]]
	odds: string?,
	--[[ A gem pack's gems, as the pill over its button says them. ]]
	amount: string?,
	--[[ A game pass, bought once and kept, rather than a product. ]]
	pass: boolean,
	--[[ A class bundle: its class, that class's colour, and the Mythic it
	     gives this player with its name. ]]
	class: string?,
	colour: Color3?,
	weapon: string?,
	weaponName: string?,
}
--[[ What is for sale now: the deals, the starter pack and each class's
     bundle until it is bought, the gem packs and the passes. ]]
type Shelf = {
	deals: { Offer },
	starter: Offer?,
	classes: { Offer },
	packs: { Offer },
	passes: { Offer },
}

local gui: ScreenGui? = nil
local toastGui: ScreenGui? = nil
local profile: SaveSchema.Profile? = nil
local isOpen = false
--[[ Whether the screen was last drawn for a phone held upright. ]]
local drawnUpright = false
--[[ The strip of banners, to keep its place when the screen is drawn again
     under the player (a purchase landing). ]]
local bannerList: ScrollingFrame? = nil
--[[ Whether this screen is what set the player's `InStation`, which
     clears the lobby's own buttons from behind it and ducks the music as a
     station screen does. Opened over a station (the gear sheet's locked
     PET 3), the station already had it and keeps it. ]]
local tookStation = false
--[[ A pass whose prompt this screen opened, for its thank-you. ]]
local askedPass: string? = nil

--[[ "<robux sign> 199". ]]
function RobuxStore.price(robux: number): string
	return `{RobuxStore.ROBUX} {Chunky.commas(robux)}`
end

--[[ The passes this player owns, as the server shows them. ]]
function RobuxStore.owned(): StoreRules.Owned
	local player = Players.LocalPlayer
	local out: StoreRules.Owned = {}
	for _, pass in RobuxConfig.passes do
		if player:GetAttribute(RobuxConfig.passAttribute .. pass.key) == true then
			out[pass.key] = true
		end
	end
	return out
end

--[[ The class the player is on (the server's `Class` attribute). ]]
local function classPlayed(): string?
	local class = Players.LocalPlayer:GetAttribute("Class")
	return if type(class) == "string" then class else nil
end

--[[ What `product` gives this player (`Util/BundleRules`): fixed for a gem
     pack, by how far they have come for a deal or a class bundle. ]]
local function contents(product: RobuxConfig.Product): BundleRules.Contents
	local p = profile
	return BundleRules.contents(product, classPlayed(), if p then p.bossesBeaten else nil)
end

--[[ The player's best egg's and best crate's pictures (a deal's). ]]
local function eggPicture(key: string?): string
	local look = if key then GearAssets.eggs[key] else nil
	return if look then look.whole else GearAssets.eggs.MossyEgg.whole
end
local function cratePicture(index: number?): string
	local crate = if index then Shop.crates[index] else Shop.crates[1]
	local look = if crate then GearAssets.crates[crate.area] else nil
	return if look then look.closed else ""
end

--[[ A product's picture: its own icon once uploaded, else the game's own
     pictures (the diamond, the Mossy Egg, the heart; a deal's is the
     biggest thing in it, the player's own egg or crate). ]]
function RobuxStore.art(product: RobuxConfig.Product): string
	if product.art == "gem" then
		return ShopAssets.gem
	end
	if product.icon and product.icon ~= "" then
		return product.icon
	end
	if product.art == "starter" then
		return GearAssets.eggs.MossyEgg.whole
	end
	if product.art == "deal" or product.art == "class" then
		local gives = contents(product)
		if gives.weapon then
			return ItemIcons.weapon(gives.weapon)
		elseif gives.crates > 0 and gives.eggs == 0 then
			return cratePicture(gives.crate)
		elseif gives.eggs > 0 then
			return eggPicture(gives.eggKey)
		elseif gives.gems > 0 then
			return ShopAssets.gem
		end
		return ShopAssets.coin
	end
	return GearAssets.uiIcons.heart
end

--[[ Coins as a chip says them: in thousands from 10,000 ("60K"), which a
     scaled bundle's always are a whole number of. ]]
local function shortCoins(coins: number): string
	if coins >= 10000 and coins % 1000 == 0 then
		return `{coins // 1000}K`
	end
	return Chunky.commas(coins)
end

--[[ What a product gives this player, as pictures beside numbers. ]]
function RobuxStore.chips(product: RobuxConfig.Product): { Chip }
	local out: { Chip } = {}
	local gives = contents(product)
	if gives.gems > 0 then
		table.insert(out, { icon = ShopAssets.gem, words = Chunky.commas(gives.gems) })
	end
	local eggs: { RobuxConfig.Egg } = product.eggs or {}
	for _, egg in eggs do
		table.insert(out, { icon = eggPicture(egg.key), words = `x{egg.count}` })
	end
	if gives.eggs > 0 then
		table.insert(out, { icon = eggPicture(gives.eggKey), words = `x{gives.eggs}` })
	end
	if gives.crates > 0 then
		table.insert(out, { icon = cratePicture(gives.crate), words = `x{gives.crates}` })
	end
	if gives.coins > 0 then
		table.insert(out, { icon = ShopAssets.coin, words = shortCoins(gives.coins) })
	end
	return out
end

local function passChips(pass: RobuxConfig.Pass): { Chip }
	local out: { Chip } = {}
	if pass.coinBonus then
		local words = if pass.coinBonus >= 1
			then `x{1 + pass.coinBonus}`
			else `+{math.round(pass.coinBonus * 100)}%`
		table.insert(out, { icon = ShopAssets.coin, words = words })
	end
	if pass.dailyGems then
		table.insert(out, { icon = ShopAssets.gem, words = `{pass.dailyGems} A DAY` })
	end
	return out
end

-- in capitals, as every other word on the screen is
local PASS_LINES: { [string]: string } = {
	DoubleCoins = "EVERY KILL AND CLEAR",
	PetSlot = "TAKE 3 PETS INTO EVERY RUN",
	VIP = "GOLD NAME TAG",
}

--[[ The day the server is on (`RewardDay`, `Server/Data/Rewards`), for
     the Daily Deal; nil until it has said. ]]
local function today(): number?
	local day = Players.LocalPlayer:GetAttribute("RewardDay")
	return if type(day) == "number" then day else nil
end

local function shelf(): Shelf
	local out: Shelf = { deals = {}, starter = nil, classes = {}, packs = {}, passes = {} }
	local owned = RobuxStore.owned()
	for _, pass in RobuxConfig.passes do
		local offer: Offer = {
			key = pass.key,
			title = string.upper(pass.name),
			chips = passChips(pass),
			line = PASS_LINES[pass.key],
			icon = pass.icon,
			robux = pass.robux,
			state = if owned[pass.key]
				then "owned"
				elseif StoreRules.live(pass) then "buy"
				else "soon",
			flag = nil,
			odds = nil,
			amount = nil,
			pass = true,
			class = nil,
			colour = nil,
			weapon = nil,
			weaponName = nil,
		}
		table.insert(out.passes, offer)
	end
	local p = profile
	local purchases = if p then p.purchases else nil
	local restricted = Players.LocalPlayer:GetAttribute(RobuxConfig.paidRandomAttribute)
	for _, product in StoreRules.shelf(purchases, restricted) do
		local starter = product.art == "starter"
		local eggs: { RobuxConfig.Egg } = product.eggs or {}
		local gives = contents(product)
		local found = if gives.weapon then ShopRules.find(gives.weapon) else nil
		local colour: Color3? = nil
		for _, card in ClassSelect.cards do
			if card.class == product.mythic then
				colour = card.colour
			end
		end
		local offer: Offer = {
			key = product.key,
			title = string.upper(product.name),
			chips = RobuxStore.chips(product),
			line = if starter then "ONCE PER PLAYER" else nil,
			icon = RobuxStore.art(product),
			robux = product.robux,
			state = if not StoreRules.live(product)
				then "soon"
				elseif StoreRules.dealt(purchases, product, today()) then "wait"
				else "buy",
			flag = if starter then "BEST DEAL" else product.flag,
			odds = if eggs[1] then eggs[1].key else nil,
			amount = if product.gems then Chunky.commas(product.gems) else nil,
			pass = false,
			class = product.mythic,
			colour = colour,
			weapon = gives.weapon,
			weaponName = if found then found.label else nil,
		}
		if starter then
			out.starter = offer
		elseif product.art == "deal" then
			table.insert(out.deals, offer)
		elseif product.art == "class" then
			-- a class with no Mythic to give has nothing to sell
			if offer.weapon then
				table.insert(out.classes, offer)
			end
		else
			table.insert(out.packs, offer)
		end
	end
	return out
end

--[[ A row of pictures beside numbers, centred in `parent` (a strip). ]]
function RobuxStore.chipRow(parent: GuiObject, chips: { Chip }, z: number)
	local row = Instance.new("Frame")
	row.Name = "Chips"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.ZIndex = z
	row.Parent = parent
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0.03, 0)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local share = 1 / math.max(#chips, 1)
	for n, chip in chips do
		local pair = Instance.new("Frame")
		pair.BackgroundTransparency = 1
		pair.LayoutOrder = n
		pair.Size = UDim2.fromScale(share * 0.94, 1)
		pair.ZIndex = z
		pair.Parent = row
		local picture = Kit.image(pair, chip.icon)
		picture.Size = UDim2.fromScale(1, 1)
		picture.ZIndex = z + 1
		local square = Instance.new("UIAspectRatioConstraint")
		square.Parent = picture
		local words = Chunky.text(pair, chip.words, Chunky.ink, 0)
		words.AnchorPoint = Vector2.new(1, 0)
		words.Position, words.Size = UDim2.fromScale(1, 0.1), UDim2.fromScale(0.62, 0.8)
		words.TextXAlignment = Enum.TextXAlignment.Left
		words.ZIndex = z + 1
	end
end

local function close()
	isOpen = false
	if tookStation then
		tookStation = false
		Players.LocalPlayer:SetAttribute("InStation", nil)
	end
	EggOdds.close()
	bannerList = nil
	local screen = gui
	if screen then
		screen.Enabled = false
		screen:ClearAllChildren()
	end
end

local function put(sheet: Chunky.Sheet, item: GuiObject, r: StoreLayout.Rect)
	Chunky.put(sheet, item, r.x, r.y, r.w, r.h)
end

--[[ Words filling `r`: white with the navy stroke round them, which reads
     on every banner's colour. ]]
local function say(
	sheet: Chunky.Sheet,
	text: string,
	r: StoreLayout.Rect,
	stroke: number?
): TextLabel
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	put(sheet, holder, r)
	return Chunky.text(holder, text, Chunky.white, stroke or 4)
end

--[[ A banner: a wide strip in a colour of its own, lit from the top, with
     slow rays behind the place its picture stands (`spot`). ]]
local function banner(
	sheet: Chunky.Sheet,
	name: string,
	r: StoreLayout.Rect,
	colour: Color3,
	spot: StoreLayout.Rect?
): Frame
	local strip = Instance.new("Frame")
	strip.Name = name
	strip.BorderSizePixel = 0
	strip.BackgroundColor3 = Color3.new(1, 1, 1)
	strip.ZIndex = 4
	put(sheet, strip, r)
	local wash = Instance.new("UIGradient")
	wash.Rotation = 90
	wash.Color = ColorSequence.new(colour:Lerp(Chunky.white, 0.1), colour:Lerp(Chunky.navy, 0.6))
	wash.Parent = strip
	Chunky.round(strip, 22)
	Chunky.outline(strip, 5)
	if spot then
		-- no wider than the banner is tall: a turning picture is not clipped
		local size = r.h * 0.8
		local rays = Kit.image(strip, GearAssets.fx.rays)
		rays.Name = "Rays"
		rays.AnchorPoint = Vector2.new(0.5, 0.5)
		rays.Position =
			UDim2.fromScale((spot.x + spot.w / 2 - r.x) / r.w, (spot.y + spot.h / 2 - r.y) / r.h)
		rays.Size = UDim2.fromScale(size / r.w, size / r.h)
		rays.ImageTransparency = 0.78
		rays.ZIndex = 4
		Kit.animate(rays, function(t)
			rays.Rotation = (t * 6) % 360
		end)
	end
	return strip
end

--[[ The gold flag over something worth pointing at ("BEST DEAL",
     "POPULAR"). ]]
local function flag(sheet: Chunky.Sheet, text: string, r: StoreLayout.Rect)
	local pill = Instance.new("Frame")
	pill.Name = "Flag"
	pill.BorderSizePixel = 0
	pill.BackgroundColor3 = Chunky.gold
	pill.ZIndex = 8
	put(sheet, pill, r)
	Chunky.light(pill, Chunky.gold)
	Chunky.round(pill, 14)
	Chunky.outline(pill, 4, Chunky.face(Chunky.gold).edge)
	local label = Chunky.textOn(pill, text, Chunky.gold, 3)
	label.Position, label.Size = UDim2.fromScale(0.08, 0.14), UDim2.fromScale(0.84, 0.72)
	label.ZIndex = 9
end

--[[ What an offer gives, as pictures beside numbers on a dark plate (the
     numbers are in the kit's light ink, which a banner's colour would
     drown). ]]
local function gives(sheet: Chunky.Sheet, chips: { Chip }, r: StoreLayout.Rect)
	local plate = Instance.new("Frame")
	plate.Name = "Gives"
	plate.BorderSizePixel = 0
	plate.BackgroundColor3 = Chunky.panelBottom
	plate.ZIndex = 6
	put(sheet, plate, r)
	Chunky.round(plate, r.h)
	Chunky.outline(plate, 3, Chunky.glow).Transparency = 0.4
	RobuxStore.chipRow(plate, chips, 6)
end

--[[ An offer's green button with its Robux price; grey and OWNED for a
     pass held, SOON for one the dashboard has not got yet. ]]
local function buyButton(sheet: Chunky.Sheet, offer: Offer, r: StoreLayout.Rect)
	local label = if offer.state == "owned"
		then "OWNED"
		elseif offer.state == "soon" then "SOON"
		elseif offer.state == "wait" then "TOMORROW"
		else RobuxStore.price(offer.robux)
	Chunky.button(
		sheet,
		label,
		if offer.state == "buy" then Chunky.green else Chunky.grey,
		r.x,
		r.y,
		r.w,
		r.h,
		function()
			if offer.state ~= "buy" then
				return
			end
			if offer.pass then
				askedPass = offer.key
			end
			Remotes.event(Remotes.StoreBuy):FireServer(offer.key, "Store")
		end
	).Name = "Buy"
		.. offer.key
end

--[[ A bundle's card on its banner: a deep navy well, ringed in gold when
     it is one to point at, with a shine that sweeps across it. ]]
local function bundleCard(sheet: Chunky.Sheet, r: StoreLayout.Rect, n: number, gold: boolean): Frame
	local card = Chunky.card(sheet, r.x, r.y, r.w, r.h)
	card.ZIndex = 5
	if gold then
		local ring = card:FindFirstChildOfClass("UIStroke")
		if ring then
			ring.Color = Chunky.gold
			ring.Transparency = 0
		end
	end
	-- out of step with its neighbours
	Chunky.gleam(card, n * 0.37)
	return card
end

--[[ Slow rays turning behind a picture at `r`. ]]
local function raysBehind(sheet: Chunky.Sheet, r: StoreLayout.Rect, colour: Color3)
	local rays = Kit.image(sheet.canvas, GearAssets.fx.rays)
	rays.Name = "Rays"
	rays.ImageColor3 = colour
	rays.ImageTransparency = 0.55
	rays.ZIndex = 6
	Chunky.put(sheet, rays, r.x - r.w * 0.12, r.y - r.h * 0.12, r.w * 1.24, r.h * 1.24)
	Kit.animate(rays, function(t)
		rays.Rotation = (t * 10) % 360
	end)
end

--[[ A step of the FREE CHEST that is no button: an ask, or one done. ]]
local function plate(
	sheet: Chunky.Sheet,
	name: string,
	text: string,
	r: StoreLayout.Rect,
	colour: Color3
)
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.BorderSizePixel = 0
	pill.BackgroundColor3 = colour
	pill.ZIndex = 8
	put(sheet, pill, r)
	Chunky.light(pill, colour)
	Chunky.round(pill, 16)
	Chunky.outline(pill, 4, Chunky.face(colour).edge)
	local label = Chunky.textOn(pill, text, colour, 3)
	label.Position, label.Size = UDim2.fromScale(0.06, 0.18), UDim2.fromScale(0.88, 0.64)
	label.ZIndex = 9
end

--[[ What the FREE CHEST gives, as pictures beside numbers. ]]
local function freeChips(): { Chip }
	local luck = StoreRules.product("ServerLuck")
	local lucky = if luck and luck.icon and luck.icon ~= "" then luck.icon else eggPicture(nil)
	return {
		{ icon = ShopAssets.coin, words = Chunky.commas(FreeChest.coins) },
		{ icon = ShopAssets.gem, words = Chunky.commas(FreeChest.gems) },
		{ icon = lucky, words = `{FreeChest.luck}x LUCK` },
	}
end

--[[ The FREE CHEST: its three steps, what it gives, and OPEN. A like has
     no prompt and cannot be seen, so its step is words; the other two are
     buttons until they are done. ]]
local function drawFree(sheet: Chunky.Sheet, L: StoreLayout.Free)
	local p = profile
	local state = if p then p.freeChest else nil
	local favourite = state ~= nil and state.favourite
	local member = FreeChestSteps.member()
	local teal = Chunky.green:Lerp(Chunky.blue, 0.5)
	local strip = banner(sheet, "FreeChest", L.box, teal, L.picture)
	local ring = strip:FindFirstChildOfClass("UIStroke")
	if ring then
		ring.Color = Chunky.gold
	end
	local picture = Kit.image(sheet.canvas, cratePicture(1))
	put(sheet, picture, L.picture)
	picture.ZIndex = 6
	say(sheet, "FREE CHEST", L.title, 5).TextXAlignment = Enum.TextXAlignment.Left
	say(
		sheet,
		`{FreeChest.luck}x LUCK ON YOUR NEXT {FreeChest.luckOpens} EGGS AND CHESTS`,
		L.line,
		3
	).TextXAlignment =
		Enum.TextXAlignment.Left
	local like, fav, join = L.steps[1], L.steps[2], L.steps[3]
	plate(sheet, "StepLike", "LIKE THE GAME", like, Chunky.gold)
	if favourite then
		plate(sheet, "StepFavorite", "FAVORITED", fav, Chunky.green)
	else
		Chunky.button(sheet, "FAVORITE", Chunky.blue, fav.x, fav.y, fav.w, fav.h, function()
			FreeChestSteps.favourite()
		end).Name =
			"StepFavorite"
	end
	if member then
		plate(sheet, "StepJoin", "JOINED", join, Chunky.green)
	else
		Chunky.button(
			sheet,
			"JOIN COMMUNITY",
			Chunky.blue,
			join.x,
			join.y,
			join.w,
			join.h,
			function()
				FreeChestSteps.join()
			end
		).Name =
			"StepJoin"
	end
	gives(sheet, freeChips(), L.gives)
	local ready = FreeChestRules.ready(state, member)
	local at = L.claim
	local open = Chunky.button(
		sheet,
		"OPEN",
		if ready then Chunky.green else Chunky.grey,
		at.x,
		at.y,
		at.w,
		at.h,
		function()
			-- the server looks for the player in the community itself, and says why not
			Remotes.event(Remotes.FreeChestClaim):FireServer()
		end
	)
	open.Name = "OpenFree"
	if ready then
		Chunky.gleam(open, 0)
	end
end

--[[ DEALS: the cheap bundles, each a card with what it gives this player. ]]
local function drawDeals(sheet: Chunky.Sheet, deals: { Offer }, L: StoreLayout.Deals)
	banner(sheet, "Deals", L.box, Chunky.red, nil)
	say(sheet, "DEALS", L.title, 5).TextXAlignment = Enum.TextXAlignment.Left
	say(sheet, "GROW WITH YOUR FURTHEST AREA", L.line, 3).TextXAlignment = Enum.TextXAlignment.Left
	--[[ What the eggs and crates in them can give, before one is bought
	     (Roblox's paid random items policy): this player's best egg and
	     best crate, the ones every deal here gives. ]]
	local p = profile
	local beaten = if p then p.bossesBeaten else nil
	local eggs, crates = false, false
	for _, offer in deals do
		local product = StoreRules.product(offer.key)
		eggs = eggs or (product ~= nil and product.bestEggs ~= nil)
		crates = crates or (product ~= nil and product.bestCrates ~= nil)
	end
	local eggKey = PrizeRules.eggKey(beaten)
	if eggs and eggKey then
		local at = L.eggOdds
		Chunky.button(sheet, "EGG ODDS", Chunky.blue, at.x, at.y, at.w, at.h, function()
			EggOdds.open(eggKey, if profile then profile.pets else nil)
		end).Name =
			"EggOdds"
	end
	local class = classPlayed()
	local index = PrizeRules.crateIndex(class, beaten)
	if crates and index then
		local at = L.crateOdds
		Chunky.button(sheet, "CRATE ODDS", Chunky.blue, at.x, at.y, at.w, at.h, function()
			EggOdds.openCrate(index, class, if profile then profile.weapons else nil)
		end).Name =
			"CrateOdds"
	end
	for i, offer in deals do
		local cell = L.cells[i]
		bundleCard(sheet, cell.box, i, offer.flag ~= nil)
		raysBehind(sheet, cell.picture, Chunky.gold)
		local picture = Kit.image(sheet.canvas, offer.icon)
		put(sheet, picture, cell.picture)
		picture.ZIndex = 7
		if offer.flag then
			flag(sheet, offer.flag, cell.flag)
		end
		say(sheet, offer.title, cell.name, 4).TextXAlignment = Enum.TextXAlignment.Left
		if #offer.chips > 0 then
			gives(sheet, offer.chips, cell.gives)
		end
		buyButton(sheet, offer, cell.buy)
	end
end

--[[ The rainbow a Mythic wears, round a banner, turning (`Kit.rainbowRing`
     is a tile's). ]]
local function rainbowEdge(item: GuiObject)
	local ring = item:FindFirstChildOfClass("UIStroke")
	if not ring then
		return
	end
	ring.Color = Color3.new(1, 1, 1)
	local spin = Instance.new("UIGradient")
	spin.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
		ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 170, 40)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 240, 60)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(70, 230, 90)),
		ColorSequenceKeypoint.new(0.67, Color3.fromRGB(60, 190, 255)),
		ColorSequenceKeypoint.new(0.83, Color3.fromRGB(170, 90, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 70, 70)),
	})
	spin.Parent = ring
	Kit.animate(spin, function(t)
		spin.Rotation = (t * 40) % 360
	end)
end

--[[ CLASS BUNDLES: each class's Mythic in its rainbow tile, once a player. ]]
local function drawClasses(sheet: Chunky.Sheet, classes: { Offer }, L: StoreLayout.Classes)
	rainbowEdge(banner(sheet, "Classes", L.box, Chunky.purple:Lerp(Chunky.navy, 0.55), nil))
	say(sheet, "CLASS BUNDLES", L.title, 5).TextXAlignment = Enum.TextXAlignment.Left
	say(sheet, "A MYTHIC FOR YOUR CLASS - 1 TIME ONLY", L.line, 3).TextXAlignment =
		Enum.TextXAlignment.Left
	for i, offer in classes do
		local cell = L.cells[i]
		bundleCard(sheet, cell.box, i, true)
		raysBehind(sheet, cell.tile, offer.colour or Chunky.gold)
		local slot = Instance.new("Frame")
		slot.Name = "Mythic"
		slot.BackgroundTransparency = 1
		slot.ZIndex = 7
		put(sheet, slot, cell.tile)
		-- the weapon's 2D art, as every screen draws it (CLAUDE.md rules 9 and 14)
		local tile = Chunky.tile(slot, "Mythic", offer.icon)
		Chunky.twinkle(tile)
		local name = say(sheet, string.upper(offer.class or offer.title), cell.name, 4)
		name.TextXAlignment = Enum.TextXAlignment.Left
		if offer.colour then
			name.TextColor3 = offer.colour:Lerp(Chunky.white, 0.35)
		end
		say(sheet, offer.weaponName or "", cell.weapon, 3)
		flag(sheet, "MYTHIC", cell.flag)
		if #offer.chips > 0 then
			gives(sheet, offer.chips, cell.gives)
		end
		buyButton(sheet, offer, cell.buy)
	end
end

local function drawStarter(sheet: Chunky.Sheet, offer: Offer, L: StoreLayout.Starter)
	banner(sheet, "Starter", L.box, Chunky.orange, L.picture)
	local picture = Kit.image(sheet.canvas, offer.icon)
	put(sheet, picture, L.picture)
	picture.ZIndex = 6
	if offer.flag then
		flag(sheet, offer.flag, L.tag)
	end
	if offer.line then
		say(sheet, offer.line, L.line, 3).TextXAlignment = Enum.TextXAlignment.Left
	end
	say(sheet, offer.title, L.title, 5).TextXAlignment = Enum.TextXAlignment.Left
	if #offer.chips > 0 then
		gives(sheet, offer.chips, L.chips)
	end
	buyButton(sheet, offer, L.buy)
	local eggKey = offer.odds
	if eggKey then
		-- what the egg can give, before it is bought (Roblox's paid random items policy)
		Chunky.button(sheet, "ODDS", Chunky.blue, L.odds.x, L.odds.y, L.odds.w, L.odds.h, function()
			EggOdds.open(eggKey, if profile then profile.pets else nil)
		end).Name =
			"Odds"
	end
end

local function drawGems(sheet: Chunky.Sheet, packs: { Offer }, L: StoreLayout.Gems)
	banner(sheet, "Gems", L.box, Chunky.blue, L.picture)
	local spot = L.picture
	if spot then
		local picture = Kit.image(sheet.canvas, ShopAssets.gem)
		put(sheet, picture, spot)
		picture.ZIndex = 6
	end
	say(sheet, "GEMS", L.title, 5).TextXAlignment = Enum.TextXAlignment.Left
	for i, offer in packs do
		local cell = L.cells[i]
		if offer.flag then
			flag(sheet, offer.flag, cell.flag)
		end
		-- the one diamond beside the number, as the wallet draws it (rule 15)
		Chunky.pill(
			sheet,
			ShopAssets.gem,
			offer.amount or offer.title,
			cell.amount.x,
			cell.amount.y,
			cell.amount.w,
			cell.amount.h
		)
		buyButton(sheet, offer, cell.buy)
	end
end

local function drawPasses(sheet: Chunky.Sheet, passes: { Offer }, L: StoreLayout.Passes)
	banner(sheet, "Passes", L.box, Chunky.purple, nil)
	say(sheet, "PASSES", L.title, 5).TextXAlignment = Enum.TextXAlignment.Left
	-- beside its picture on a wide screen, under it on an upright phone
	local side = if sheet.upright then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	for i, offer in passes do
		local cell = L.cells[i]
		local picture = Kit.image(sheet.canvas, offer.icon)
		put(sheet, picture, cell.icon)
		picture.ZIndex = 6
		say(sheet, offer.title, cell.name, 4).TextXAlignment = side
		if #offer.chips > 0 then
			gives(sheet, offer.chips, cell.gives)
		end
		if offer.line then
			say(sheet, offer.line, cell.line, 3).TextXAlignment = side
		end
		buyButton(sheet, offer, cell.buy)
	end
end

local function draw(): Frame?
	local screen = gui
	if not screen then
		return nil
	end
	screen:ClearAllChildren()
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local upright = view.Y > view.X
	drawnUpright = upright
	local on = shelf()
	local p = profile
	local L = StoreLayout.place(upright, {
		free = p ~= nil and FreeChestRules.shown(p.freeChest),
		starter = on.starter ~= nil,
		deals = #on.deals,
		classes = #on.classes,
		packs = #on.packs,
		passes = #on.passes,
	})
	-- where the strip was, if this is a redraw under the player
	local was = bannerList
	local at = if was and was.Parent then was.CanvasPosition else Vector2.zero
	-- laid out in sheet pixels, two to a point
	local width, height = L.w / 2, L.h / 2
	local fit = RunHudRules.fit(view, width, height, MARGIN)

	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = screen

	local box = Instance.new("Frame")
	box.Name = "Store"
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(width * fit, height * fit)
	box.Parent = screen
	local sheet = Chunky.pointSheet(box, width, height)
	Chunky.panel(sheet, 0, 0, L.w, L.h - 12)
	Chunky.ribbon(sheet, "STORE", 0, 0, L.w, L.header)
	Chunky.close(sheet, 0, 0, 0, close)

	--[[ The banners stand on a strip that scrolls inside the panel
	     (`StoreLayout`'s `view` and `content`), laid out in the same sheet
	     pixels as the panel. ]]
	local list = Instance.new("ScrollingFrame")
	list.Name = "Banners"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 10
	list.ScrollBarImageColor3 = Chunky.glow
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	-- a canvas is sized against the frame's parent, the sheet, not the frame
	list.CanvasSize = UDim2.fromScale(0, L.content / L.h)
	list.ZIndex = 4
	put(sheet, list, L.view)
	local banners: Chunky.Sheet = {
		canvas = list :: any,
		w = L.w,
		h = L.content,
		upright = sheet.upright,
		panel = nil,
		panelFrame = nil,
		panelFoot = nil,
		header = nil,
	}
	if L.free then
		drawFree(banners, L.free)
	end
	if L.deals then
		drawDeals(banners, on.deals, L.deals)
	end
	if on.starter and L.starter then
		drawStarter(banners, on.starter, L.starter)
	end
	if L.classes then
		drawClasses(banners, on.classes, L.classes)
	end
	if L.gems then
		drawGems(banners, on.packs, L.gems)
	end
	if L.passes then
		drawPasses(banners, on.passes, L.passes)
	end
	list.CanvasPosition = at
	bannerList = list
	screen.Enabled = true
	return box
end

--[[ Opens the STORE. `_which` ("GEMS" or "PASSES") chose a tab when it had
     tabs; everything is on the one panel now, and the callers still say
     what they came for. ]]
function RobuxStore.open(_which: string?)
	-- a visit, for the server's funnels (`Data/Analytics.opened`)
	if not isOpen then
		Remotes.event(Remotes.ScreenOpened):FireServer("Store")
		local player = Players.LocalPlayer
		tookStation = player:GetAttribute("InStation") ~= true
		if tookStation then
			player:SetAttribute("InStation", true)
		end
	end
	isOpen = true
	-- whether the player is in the community already (the FREE CHEST's step)
	FreeChestSteps.look()
	local box = draw()
	if box then
		Chunky.pop(box)
	end
	FirstTips.show(
		"Store",
		FirstTips.header(function()
			return gui
		end, function()
			return isOpen
		end)
	)
end

function RobuxStore.isOpen(): boolean
	return isOpen
end

--[[ A thank-you across the top of the screen for a moment: `title` and
     what came, as pictures beside numbers. ]]
function RobuxStore.toast(title: string, chips: { Chip })
	local screen = toastGui
	if not screen then
		return
	end
	screen:ClearAllChildren()
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local width, height = 300, 92
	local fit = RunHudRules.fit(view, width, height, MARGIN)
	local box = Instance.new("Frame")
	box.Name = "Toast"
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, 64)
	box.Size = UDim2.fromOffset(width * fit, height * fit)
	box.Parent = screen
	local sheet = Chunky.pointSheet(box, width, height)
	Chunky.panel(sheet, 0, 0, width * 2, height * 2 - 12)
	local words = Chunky.text(box, title, Chunky.ink, 0)
	words.Position, words.Size = UDim2.fromScale(0.08, 0.1), UDim2.fromScale(0.84, 0.36)
	words.ZIndex = 6
	if #chips > 0 then
		local strip = Instance.new("Frame")
		strip.BackgroundTransparency = 1
		strip.Position, strip.Size = UDim2.fromScale(0.1, 0.5), UDim2.fromScale(0.8, 0.34)
		strip.ZIndex = 6
		strip.Parent = box
		RobuxStore.chipRow(strip, chips, 6)
	end
	screen.Enabled = true
	Chunky.pop(box)
	Chunky.burst(box)
	task.delay(2.6, function()
		if box.Parent then
			box:Destroy()
		end
	end)
end

--[[ The server's answer to OPEN on the FREE CHEST: what came, or why not. ]]
local function onFreeChest(ok: unknown, why: unknown)
	if ok == true then
		RobuxStore.toast("FREE CHEST!", freeChips())
	elseif why == "Favourite" then
		RobuxStore.toast("FAVORITE THE GAME FIRST", {})
	elseif why == "Join" then
		FreeChestSteps.notMember()
		RobuxStore.toast("JOIN THE COMMUNITY FIRST", {})
	else
		RobuxStore.toast("TRY AGAIN IN A MOMENT", {})
	end
end

local function onGranted(key: unknown, gems: unknown)
	local amount = if type(gems) == "number" then gems else 0
	if key == "VIPDaily" then
		RobuxStore.toast("VIP GEMS", { { icon = ShopAssets.gem, words = `+{amount}` } })
		return
	end
	local product = StoreRules.product(key)
	-- the revive says nothing; the Season Pass is thanked by its tab's toast
	if not product or product.revive or product.season then
		return
	end
	RobuxStore.toast("THANK YOU!", RobuxStore.chips(product))
end

function RobuxStore.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	for _, name in { "RobuxStore", "StoreToast" } do
		local existing = playerGui:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "RobuxStore"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- over the lobby HUD (110) and the station screens, under a prize (150)
	screen.DisplayOrder = 120
	screen.Enabled = false
	screen.Parent = playerGui
	gui = screen
	local toast = Instance.new("ScreenGui")
	toast.Name = "StoreToast"
	toast.ResetOnSpawn = false
	toast.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	toast.DisplayOrder = 160
	toast.Enabled = false
	toast.Parent = playerGui
	toastGui = toast

	Remotes.event(Remotes.ProfileChanged).OnClientEvent:Connect(function(next_)
		profile = next_
		if isOpen then
			draw()
		end
	end)
	Remotes.event(Remotes.StoreGranted).OnClientEvent:Connect(onGranted)
	Remotes.event(Remotes.FreeChestAnswer).OnClientEvent:Connect(onFreeChest)
	-- a step of the FREE CHEST found done is drawn done
	FreeChestSteps.start(function()
		if isOpen then
			draw()
		end
	end)
	-- PolicyService's answer can change what is on the shelf (`Server/Data/Policy`)
	player:GetAttributeChangedSignal(RobuxConfig.paidRandomAttribute):Connect(function()
		if isOpen then
			draw()
		end
	end)
	-- a new day brings the Daily Deal back; another class has another crate
	for _, attribute in { "RewardDay", "Class" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if isOpen then
				draw()
			end
		end)
	end
	for _, pass in RobuxConfig.passes do
		local attribute = RobuxConfig.passAttribute .. pass.key
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if player:GetAttribute(attribute) == true and askedPass == pass.key then
				askedPass = nil
				RobuxStore.toast(
					"THANK YOU!",
					{ { icon = pass.icon, words = string.upper(pass.name) } }
				)
			end
			if isOpen then
				draw()
			end
		end)
	end
	-- a phone turned while it is open is laid out again
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			local view = camera.ViewportSize
			if isOpen and (view.Y > view.X) ~= drawnUpright then
				draw()
			end
		end)
	end
	--[[ A run starting shuts it: there is nothing to buy mid-fight. ]]
	Workspace:GetAttributeChangedSignal("InLobby"):Connect(function()
		if Workspace:GetAttribute("InLobby") ~= true then
			close()
		end
	end)
end

return RobuxStore
