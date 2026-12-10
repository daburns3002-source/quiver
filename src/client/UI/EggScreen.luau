--!strict
--[[
	The Egg Hatchery, as Tap Simulator Reborn's egg stand (`UI/HatchStand`;
	owner, 2026-10-27; docs/EGG-HATCH-REFERENCE.md): HATCH 1 and HATCH 3,
	AUTO, the egg picker. The server rolls the eggs; this screen only
	previews the pool and shows its answer (`UI/Reveal`).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EggRules = require(ReplicatedStorage.Shared.Util.EggRules)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local GearAssets = require(ReplicatedStorage.Shared.Config.GearAssets)
local HatchStand = require(script.Parent.HatchStand)
local ItemIcons = require(ReplicatedStorage.Shared.Util.ItemIcons)
local Kit = require(script.Parent.Kit)
local LiveBoosts = require(ReplicatedStorage.Shared.Util.LiveBoosts)
local LiveState = require(ReplicatedStorage.Shared.Util.LiveState)
local LuckRules = require(ReplicatedStorage.Shared.Util.LuckRules)
local MergeRules = require(ReplicatedStorage.Shared.Util.MergeRules)
local Pity = require(ReplicatedStorage.Shared.Util.Pity)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Reveal = require(script.Parent.Reveal)
local RobuxStore = require(ReplicatedStorage.Shared.Config.RobuxStore)
local StationScreen = require(script.Parent.StationScreen)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local EggScreen = {}
local screen: StationScreen.Screen? = nil
local selected = 1
--[[ Whether `selected` has been set from the save yet this session
     (`SaveSchema.lastPicks`): once, the first time a profile is drawn. ]]
local restored = false
--[[ The luck the odds were last drawn at: a boost starting or ending
     redraws them (docs/LIVE-EVENTS.md). ]]
local drawnLuck = 1
--[[ The player's own lucky opens when the odds were drawn (`Util/LuckRules`,
     the FREE CHEST's): each makes the next egg luckier. ]]
local drawnOpens = 0

local function luckyOpens(): number
	return LuckRules.read(Players.LocalPlayer:GetAttribute(LuckRules.ATTRIBUTE))
end

--[[ The luck the next egg is rolled at: the boosts running, and the
     player's own while they have a lucky open. ]]
local function luckNow(): number
	return LuckRules.egg(LiveState.luck(), luckyOpens())
end
--[[ The Server Luck, offered on the odds card unless PolicyService
     restricts paid random items for this player (or has not answered). ]]
local function luckOffer(): (() -> ())?
	local product = StoreRules.product("ServerLuck")
	local restricted = Players.LocalPlayer:GetAttribute(RobuxStore.paidRandomAttribute)
	if not product or not StoreRules.live(product) or restricted ~= false then
		return nil
	end
	return function()
		Remotes.event(Remotes.StoreBuy):FireServer(product.key, "Eggs")
	end
end
function EggScreen.open()
	if screen then
		screen.open()
	end
end
function EggScreen.close()
	if screen and not Reveal.busy() then
		screen.close()
	end
end
function EggScreen.isOpen(): boolean
	return screen ~= nil and screen.isOpen()
end
function EggScreen.start()
	if screen then
		return
	end
	local s = StationScreen.new("EggScreen", "EggHatchery", "HATCH EGGS")
	screen = s
	local dim = s.canvas.Parent :: GuiObject
	local layer = Instance.new("ScreenGui")
	layer.Name = "HatcheryBackground"
	layer.IgnoreGuiInset = true
	layer.ScreenInsets = Enum.ScreenInsets.None
	layer.ResetOnSpawn = false
	layer.DisplayOrder = s.gui.DisplayOrder - 1
	layer.Enabled = false
	layer.Parent = s.gui.Parent
	local backdrop = Kit.image(layer, GearAssets.backgrounds.hatchery)
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.ScaleType = Enum.ScaleType.Crop
	backdrop.ResampleMode = Enum.ResamplerMode.Default
	--[[ Codex's screens stand on an empty dark background: the area's
	     scene belongs inside the odds panel and nowhere else (owner,
	     2026-10-31, on the full-screen art). The layer stays, because it is
	     what covers Roblox's own top bar; what it carries goes dark. ]]
	--[[ The approved mockups (2026-11-05) stand the panel over the lobby
	     itself, dimmed, rather than over a black screen. ]]
	backdrop.Visible = false
	local veil = Instance.new("Frame")
	veil.BackgroundColor3 = Color3.fromRGB(10, 14, 40)
	veil.BackgroundTransparency = 0.45
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = 50
	veil.Parent = layer
	s.connect(dim:GetPropertyChangedSignal("Visible"), function()
		layer.Enabled = dim.Visible and GearAssets.backgrounds.hatchery ~= ""
	end)
	s.gui.Destroying:Once(function()
		layer:Destroy()
	end)
	-- whether a press of `count` can hatch the selected egg now
	local function affordable(count: number): boolean
		local p = s.profile
		local egg = Eggs.list[selected]
		return p ~= nil
			and EggRules.open(egg, p.bossesBeaten)
			and #EggRules.pool(egg.key) > 0
			and p.coins >= egg.price * count
	end
	local function press(count: number)
		if affordable(count) then
			local key = Eggs.list[selected].key
			Reveal.request(function()
				Remotes.event(Remotes.HatchEgg):FireServer(key, count)
			end)
		end
	end
	local control = HatchStand.controller(s, Eggs.counts, press, affordable, function()
		return true
	end)
	s.draw = function()
		local p = s.profile
		--[[ The egg last stepped to, from the save, the first time there
		     is one to read (`SaveSchema.lastPicks`). ]]
		if p and not restored then
			restored = true
			local saved = p.lastPicks and p.lastPicks.egg
			for index, each in Eggs.list do
				if each.key == saved then
					selected = index
				end
			end
		end
		local egg = Eggs.list[selected]
		drawnLuck = luckNow()
		drawnOpens = luckyOpens()
		local pool = EggRules.pool(egg.key, drawnLuck)
		local unlocked = EggRules.open(egg, if p then p.bossesBeaten else {})
		local tiles = {}
		for _, entry in pool do
			local owned = p ~= nil and (p.pets[entry.pet] or 0) > 0
			table.insert(tiles, {
				rarity = entry.rarity,
				icon = ItemIcons.pet(entry.pet),
				key = entry.pet,
				chance = entry.chance,
				owned = owned,
				tier = if p and owned then MergeRules.best(p.tiers.pets[entry.pet]) or "C" else nil,
				-- the Mythic stays a shape until somebody pulls it
				silhouette = entry.rarity == "Mythic" and not owned,
			})
		end
		HatchStand.draw(s, {
			title = egg.name,
			price = egg.price,
			picker = egg.name,
			onPick = function(direction: number)
				selected = (selected - 1 + direction) % #Eggs.list + 1
				-- kept in the save, so the screen opens here again
				Remotes.event(Remotes.PickRemember):FireServer("egg", Eggs.list[selected].key)
				s.open()
			end,
			tabs = {},
			tiles = tiles,
			locked = if not unlocked
				then EggRules.lockWords(egg, if p then p.bossesBeaten else {}) or "LOCKED"
				elseif #pool == 0 then "COMING SOON"
				else nil,
			pity = Pity.since(if p then p.pity.eggs else nil, egg.key),
			-- its cut frames' whole egg, else its area's one picture
			picture = if GearAssets.eggs[egg.key]
				then GearAssets.eggs[egg.key].whole
				else (GearAssets.areaPictures.eggs[egg.area] or ""),
			backdrop = GearAssets.backgrounds.hatchery,
			counts = Eggs.counts,
			verb = "HATCH",
			noun = "PETS",
			heading = "HATCHERY",
			luck = if drawnOpens > 0
				then `{LiveBoosts.times(drawnLuck)} LUCK: {drawnOpens} LEFT`
				elseif drawnLuck > 1 then LiveBoosts.times(drawnLuck) .. " LUCK!"
				else nil,
			boost = luckOffer(),
		}, control, press, affordable)
	end
	-- a boost that starts or ends while the odds are up redraws them
	task.spawn(function()
		while s.gui.Parent do
			task.wait(1)
			local moved = luckNow() ~= drawnLuck or luckyOpens() ~= drawnOpens
			if s.isOpen() and not Reveal.busy() and moved then
				s.open()
			end
		end
	end)
	s.connect(
		Players.LocalPlayer:GetAttributeChangedSignal(RobuxStore.paidRandomAttribute),
		function()
			if s.isOpen() and not Reveal.busy() then
				s.open()
			end
		end
	)
	s.connect(Remotes.event(Remotes.EggHatched).OnClientEvent, function(key, results)
		if type(key) == "string" and type(results) == "table" then
			Reveal.eggs(key, results, if s.profile then s.profile.pets else nil)
		end
	end)
end
return EggScreen
