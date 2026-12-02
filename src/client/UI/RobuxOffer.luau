--!strict
--[[
	The two Robux offers that come to the player instead of waiting in the
	STORE (`Config/RobuxStore`):

	- **REVIVE?** over the DEFEAT screen (`revive`), when the server says the
	  run can take one (`RunSummary.revive`): "buy" for 15 Robux, "use" for
	  one already held. REVIVE sends `Remotes.StoreBuy`; the server prompts,
	  grants and puts the player back into the room (`Server/Data/Purchases`),
	  and the room's fight starting clears DEFEAT and this with it. NO THANKS
	  leaves DEFEAT as it was. Robux only, never gems (owner).
	- **STARTER PACK** once, as the player leaves a Victory for the lobby
	  with `RobuxStore.starterAfterWins` levels won, never over NEXT LEVEL
	  (`RunSummary.starter`; `owe`, then `after` runs what leaving was going
	  to do once the offer is answered). Bought, its eggs are shown
	  as a prize and the button says CONTINUE.

	Chunky panels (`UI/Chunky`), every word in Fredoka One, the numbers beside
	the one coin and one diamond.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RobuxConfig = require(ReplicatedStorage.Shared.Config.RobuxStore)
local RunHudRules = require(ReplicatedStorage.Shared.Util.RunHudRules)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)

local Chunky = require(script.Parent.Chunky)
local EggOdds = require(script.Parent.EggOdds)
local Kit = require(script.Parent.Kit)
local PadFocus = require(script.Parent.PadFocus)
local Preload = require(script.Parent.Parent.Preload)
local RobuxStore = require(script.Parent.RobuxStore)

local RobuxOffer = {}

local WIDTH = 400
local MARGIN = 12
--[[ Seconds an offer's Robux button takes no tap after it appears. The
     offers pop up where a mashing finger already is (DEFEAT's TRY AGAIN,
     Victory's BACK TO LOBBY), and that tap opened Roblox's purchase prompt
     (found 2026-11-28, the little-kid pass). ]]
local ARM = 0.9

local gui: ScreenGui? = nil
--[[ The offer up now, if any, and how to answer it from outside. ]]
local current: string? = nil
local primary: Frame? = nil
local onGrant: ((key: string) -> ())? = nil
--[[ The revive's watch on Roblox's prompt, while its offer is up. ]]
local promptWatch: RBXScriptConnection? = nil
local starterOwed = false

local function close()
	EggOdds.close()
	current = nil
	primary = nil
	onGrant = nil
	if promptWatch then
		promptWatch:Disconnect()
		promptWatch = nil
	end
	local screen = gui
	if screen then
		screen.Enabled = false
		screen:ClearAllChildren()
	end
end

type Button = { words: string, colour: Color3, action: () -> () }

--[[ The panel: a title, a picture, what it gives, a line, then the main
     button and NO THANKS under it. Returns the main button. `odds`, for an
     offer that gives eggs, puts ODDS beside the picture: what they can give,
     before buying (`UI/EggOdds`; Roblox's paid random items policy). ]]
local function show(
	name: string,
	title: string,
	icon: string,
	chips: { RobuxStore.Chip },
	line: string,
	main: Button,
	other: Button,
	odds: (() -> ())?
): Frame?
	local screen = gui
	if not screen then
		return nil
	end
	-- whatever was up before is answered by this one
	close()
	current = name
	local shownAt = os.clock()
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local w = WIDTH * 2
	local pad = 40
	local header = 104
	local iconTop, iconH = header + 26, 210
	local chipsTop = iconTop + iconH + 14
	local chipsH = if #chips > 0 then 70 else 0
	local lineTop = chipsTop + chipsH + 8
	local lineH = 84
	local mainTop = lineTop + lineH + 20
	local buttonH = 116
	local otherTop = mainTop + buttonH + 18
	local otherH = 92
	local h = otherTop + otherH + 30 + 12
	local fit = RunHudRules.fit(view, WIDTH, h / 2, MARGIN)

	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = screen

	local box = Instance.new("Frame")
	box.Name = name
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(WIDTH * fit, h / 2 * fit)
	box.Parent = screen
	local sheet = Chunky.pointSheet(box, WIDTH, h / 2)
	Chunky.panel(sheet, 0, 0, w, h - 12)
	Chunky.ribbon(sheet, title, 0, 0, w, header)

	local picture = Kit.image(box, icon)
	picture.AnchorPoint = Vector2.new(0.5, 0)
	picture.Position = UDim2.fromScale(0.5, iconTop / h)
	picture.Size = UDim2.fromScale(0.5, iconH / h)
	picture.ZIndex = 6
	if odds then
		Chunky.button(sheet, "ODDS", Chunky.blue, w - pad - 170, iconTop, 170, 72, odds).Name =
			"Odds"
	end
	if #chips > 0 then
		local strip = Instance.new("Frame")
		strip.BackgroundTransparency = 1
		strip.Position = UDim2.fromScale(pad / w, chipsTop / h)
		strip.Size = UDim2.fromScale(1 - 2 * pad / w, chipsH / h)
		strip.ZIndex = 6
		strip.Parent = box
		RobuxStore.chipRow(strip, chips, 6)
	end
	local words = Chunky.text(box, line, Chunky.ink, 0)
	words.Position = UDim2.fromScale(pad / w, lineTop / h)
	words.Size = UDim2.fromScale(1 - 2 * pad / w, lineH / h)
	words.TextWrapped = true
	words.ZIndex = 6

	local button = Chunky.button(
		sheet,
		main.words,
		main.colour,
		pad,
		mainTop,
		w - 2 * pad,
		buttonH,
		function()
			if os.clock() - shownAt >= ARM then
				main.action()
			end
		end
	)
	local decline = Chunky.button(
		sheet,
		other.words,
		other.colour,
		pad + 60,
		otherTop,
		w - 2 * pad - 120,
		otherH,
		other.action
	)
	--[[ A gamepad's selection starts on the way out and B takes it: an A
	     meant for the dash, pressed as this came up, must never be a press
	     on the button that asks Roblox for Robux (`UI/PadFocus`). ]]
	PadFocus.screen(box, {
		first = function()
			return decline
		end,
		cancel = other.action,
	})
	primary = button
	screen.Enabled = true
	Chunky.pop(box)
	return button
end

--[[ DEFEAT's offer: `offer` is the summary's "buy" or "use". ]]
function RobuxOffer.revive(offer: unknown)
	if offer ~= "buy" and offer ~= "use" then
		return
	end
	local product = StoreRules.product("Revive")
	if not product then
		return
	end
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	-- DEFEAT already gone (the run moved on before this came up)
	if not playerGui or not playerGui:FindFirstChild("EndScreen") then
		return
	end
	local words = if offer == "use"
		then "REVIVE (OWNED)"
		else `REVIVE  {RobuxStore.price(product.robux)}`
	local waiting = false
	show(
		"Revive",
		"REVIVE?",
		RobuxStore.art(product),
		{},
		"Back into the fight where you fell. Your cards stay.",
		{
			words = words,
			colour = Chunky.green,
			action = function()
				if waiting then
					return
				end
				waiting = true
				local button = primary
				if button then
					Chunky.repaint(button, Chunky.grey, "...")
				end
				Remotes.event(Remotes.StoreBuy):FireServer("Revive", "Defeat")
				--[[ "use" asks no prompt; if nothing happens the server said no
			     (the run moved on), so the button comes back. ]]
				if offer == "use" then
					task.delay(6, function()
						if current == "Revive" and primary == button and button then
							waiting = false
							Chunky.repaint(button, Chunky.green, words)
						end
					end)
				end
			end,
		},
		{
			words = "NO THANKS",
			colour = Chunky.grey,
			action = close,
		}
	)
	-- Roblox's prompt turned down: the button is pressable again
	local button = primary
	promptWatch = MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(_userId: number, productId: number, purchased: boolean)
			if productId == product.id and not purchased and button and primary == button then
				waiting = false
				Chunky.repaint(button, Chunky.green, words)
			end
		end
	)
end

--[[ The summary says whether this win is when the starter pack is offered. ]]
function RobuxOffer.owe(starter: unknown)
	starterOwed = starter == true
end

--[[ Leaving Victory for the lobby: the starter pack's one offer first if
     it is owed, then `proceed`. ]]
function RobuxOffer.after(proceed: () -> ())
	local product = StoreRules.product("StarterPack")
	if not starterOwed or not product then
		proceed()
		return
	end
	starterOwed = false
	local bought = false
	-- one ask at a time: a mashed BUY sent one on every tap
	local askedAt = -math.huge
	local eggs: { RobuxConfig.Egg } = product.eggs or {}
	local eggKey = if eggs[1] then eggs[1].key else nil
	local function leave()
		close()
		proceed()
	end
	show(
		"Starter",
		"STARTER PACK",
		RobuxStore.art(product),
		RobuxStore.chips(product),
		"Only once per player. A strong start for your next areas.",
		{
			words = `BUY  {RobuxStore.price(product.robux)}`,
			colour = Chunky.green,
			action = function()
				if bought then
					leave()
				elseif os.clock() - askedAt >= 3 then
					askedAt = os.clock()
					Remotes.event(Remotes.StoreBuy):FireServer(product.key, "Starter")
				end
			end,
		},
		{
			words = "NO THANKS",
			colour = Chunky.grey,
			action = leave,
		},
		if eggKey
			then function()
				EggOdds.open(eggKey :: string)
			end
			else nil
	)
	onGrant = function(key: string)
		if key == product.key then
			bought = true
			local button = primary
			if button then
				Chunky.repaint(button, Chunky.blue, "CONTINUE")
			end
		end
	end
end

function RobuxOffer.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("RobuxOffer")
	if existing then
		existing:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "RobuxOffer"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- over DEFEAT and Victory (130), under a prize's reveal (150)
	screen.DisplayOrder = 140
	screen.Enabled = false
	screen.Parent = playerGui
	gui = screen

	--[[ The two offers' pictures, fetched now. Nothing else fetches them (a
	     run's own server skips the lobby's preload), so a first defeat drew
	     REVIVE? with its picture still on the way: a blank where the winged
	     heart belongs until it arrived (a live playtest, 2026-11-30, saw the
	     offer's picture change a moment after it came up). ]]
	local pictures: { string } = {}
	for _, key in { "Revive", "StarterPack" } do
		local product = StoreRules.product(key)
		if product then
			table.insert(pictures, RobuxStore.art(product))
		end
	end
	Preload.fetchAsync(pictures)
	Remotes.event(Remotes.StoreGranted).OnClientEvent:Connect(function(key: unknown)
		local answer = onGrant
		if answer and type(key) == "string" then
			answer(key)
		end
	end)
end

--[[ The run moved on (a revive's room is fighting, or the lobby): the
     revive's offer is over. The starter offer answers for itself. ]]
function RobuxOffer.onRunStateChanged(state: string)
	if current == "Revive" and (state == "Fighting" or state == "Lobby") then
		close()
	end
end

return RobuxOffer
