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

	It decides nothing. BUY sends `Remotes.StoreBuy`; the server opens
	Roblox's prompt and grants on Roblox's receipt (`Server/Data/Purchases`,
	`Server/Data/Passes`). When a grant lands (`Remotes.StoreGranted`) or a
	pass bought here turns up, a thank-you shows at the top of the screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GearAssets = require(ReplicatedStorage.Shared.Config.GearAssets)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RobuxConfig = require(ReplicatedStorage.Shared.Config.RobuxStore)
local RunHudRules = require(ReplicatedStorage.Shared.Util.RunHudRules)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local StoreLayout = require(ReplicatedStorage.Shared.Util.StoreLayout)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)

local Chunky = require(script.Parent.Chunky)
local EggOdds = require(script.Parent.EggOdds)
local FirstTips = require(script.Parent.FirstTips)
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
	state: "buy" | "owned" | "soon",
	flag: string?,
	--[[ The egg it gives, whose odds its ODDS button shows before it is
	     bought (`UI/EggOdds`; Roblox's paid random items policy). ]]
	odds: string?,
	--[[ A gem pack's gems, as the pill over its button says them. ]]
	amount: string?,
	--[[ A game pass, bought once and kept, rather than a product. ]]
	pass: boolean,
}
--[[ What is for sale now: the starter pack until it is bought, the gem
     packs and the passes. ]]
type Shelf = { starter: Offer?, packs: { Offer }, passes: { Offer } }

local gui: ScreenGui? = nil
local toastGui: ScreenGui? = nil
local profile: SaveSchema.Profile? = nil
local isOpen = false
--[[ Whether the screen was last drawn for a phone held upright. ]]
local drawnUpright = false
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

--[[ A product's picture: its own icon once uploaded, else the game's own
     pictures (the diamond, the Mossy Egg, the heart). ]]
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
	return GearAssets.uiIcons.heart
end

--[[ What a product gives, as pictures beside numbers. ]]
function RobuxStore.chips(product: RobuxConfig.Product): { Chip }
	local out: { Chip } = {}
	if product.gems then
		table.insert(out, { icon = ShopAssets.gem, words = Chunky.commas(product.gems) })
	end
	local eggs: { RobuxConfig.Egg } = product.eggs or {}
	for _, egg in eggs do
		local look = GearAssets.eggs[egg.key]
		table.insert(out, { icon = if look then look.whole else "", words = `x{egg.count}` })
	end
	if product.coins then
		table.insert(out, { icon = ShopAssets.coin, words = Chunky.commas(product.coins) })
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

local function shelf(): Shelf
	local out: Shelf = { starter = nil, packs = {}, passes = {} }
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
		}
		table.insert(out.passes, offer)
	end
	local p = profile
	local restricted = Players.LocalPlayer:GetAttribute(RobuxConfig.paidRandomAttribute)
	for _, product in StoreRules.shelf(if p then p.purchases else nil, restricted) do
		local starter = product.art == "starter"
		local eggs: { RobuxConfig.Egg } = product.eggs or {}
		local offer: Offer = {
			key = product.key,
			title = string.upper(product.name),
			chips = RobuxStore.chips(product),
			line = if starter then "ONCE PER PLAYER" else nil,
			icon = RobuxStore.art(product),
			robux = product.robux,
			state = if StoreRules.live(product) then "buy" else "soon",
			flag = if starter then "BEST DEAL" else product.flag,
			odds = if eggs[1] then eggs[1].key else nil,
			amount = if product.gems then Chunky.commas(product.gems) else nil,
			pass = false,
		}
		if starter then
			out.starter = offer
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
)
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
	local L = StoreLayout.place(upright, on.starter ~= nil, #on.packs, #on.passes)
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

	if on.starter and L.starter then
		drawStarter(sheet, on.starter, L.starter)
	end
	if L.gems then
		drawGems(sheet, on.packs, L.gems)
	end
	if L.passes then
		drawPasses(sheet, on.passes, L.passes)
	end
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
	-- PolicyService's answer can change what is on the shelf (`Server/Data/Policy`)
	player:GetAttributeChangedSignal(RobuxConfig.paidRandomAttribute):Connect(function()
		if isOpen then
			draw()
		end
	end)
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
