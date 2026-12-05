--!strict
--[[
	The Gear sheet (owner, 2026-10-26: "the player's own character in the middle"),
	in the chunky style (owner, 2026-11-05; mockup assets/concepts/ui_refs/
	mockups/gear.jpg): the gold GEAR ribbon and red X, the hero on a stone
	pedestal with ATK and HP on a gold plate, the slots either side, and a
	white inventory card of tabs, rarity tiles and buttons. Laid out on
	1920 x 1080, or 1080 x 1920 held upright. Weapons remain 2D pictures; the
	character, held preview and companions enter the viewport.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Chunky = require(script.Parent.Chunky)
local ClassLevelPlate = require(script.Parent.ClassLevelPlate)
local ClassLevelRules = require(ReplicatedStorage.Shared.Util.ClassLevelRules)
local ClassList = require(ReplicatedStorage.Shared.Util.ClassList)
local Classes = require(ReplicatedStorage.Shared.Config.Classes)
local EggRules = require(ReplicatedStorage.Shared.Util.EggRules)
local EggScreen = require(script.Parent.EggScreen)
local GearAssets = require(ReplicatedStorage.Shared.Config.GearAssets)
local GearGlory = require(ReplicatedStorage.Shared.Util.GearGlory)
local HatchStand = require(script.Parent.HatchStand)
local ItemIcons = require(ReplicatedStorage.Shared.Util.ItemIcons)
local Kit = require(script.Parent.Kit)
local LiveState = require(ReplicatedStorage.Shared.Util.LiveState)
local MergeRules = require(ReplicatedStorage.Shared.Util.MergeRules)
local PetCombat = require(ReplicatedStorage.Shared.Config.PetCombat)
local PetPower = require(ReplicatedStorage.Shared.Util.PetPower)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local PowerBoosts = require(ReplicatedStorage.Shared.Util.PowerBoosts)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Reveal = require(script.Parent.Reveal)
local RobuxStore = require(script.Parent.RobuxStore)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local SetRotation = require(ReplicatedStorage.Shared.Util.SetRotation)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local ShopScreen = require(script.Parent.ShopScreen)
local SoulstoneShop = require(script.Parent.SoulstoneShop)
local SoundFx = require(script.Parent.Parent.Fx.SoundFx)
local StationScreen = require(script.Parent.StationScreen)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local TrailRules = require(ReplicatedStorage.Shared.Util.TrailRules)
local Trails = require(ReplicatedStorage.Shared.Config.Trails)
local UnlockRules = require(ReplicatedStorage.Shared.Util.UnlockRules)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)
local GearScreen = {}
local screen: StationScreen.Screen? = nil
local tab = "GEAR"
local byName = false
local preferredPetSlot: number? = nil
--[[ The item whose box was last pressed in the grid ("pet:Key" or
     "weapon:Key"), ringed in gold so the player sees which they chose. ]]
local picked: string? = nil
function GearScreen.open()
	if screen then
		screen.open()
	end
end
function GearScreen.close()
	if screen and not Reveal.busy() then
		screen.close()
	end
end
function GearScreen.isOpen(): boolean
	return screen ~= nil and screen.isOpen()
end
local function currentClass(): string
	local name = Players.LocalPlayer:GetAttribute("Class")
	return if type(name) == "string" and Classes[name] then name else "Ranger"
end
local function equippedForClass(profile: SaveSchema.Profile?): string
	local name = currentClass()
	local saved = profile and profile.equipped and ShopRules.find(profile.equipped)
	return if saved and saved.class == name then saved.weapon else Classes[name].weapon
end
--[[ `stand`, for the hero on Gear's pedestal: `feet` is where the soles
     go, as a share of the frame's height from its top (the pedestal's
     middle), and `clear` the share of the frame's width, about its middle,
     that nothing must leave (the gap between the slot tiles). Without it the
     body simply fills the frame (class select's portraits). ]]
type Stand = { feet: number, clear: number }
local function portrait(
	parent: Instance,
	put: (GuiObject, number, number, number, number) -> (),
	rect: { number },
	weaponName: string?,
	pets: { string }?,
	stand: Stand?
)
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = 2
	viewport.Ambient = Color3.fromRGB(200, 200, 200)
	viewport.LightColor = Color3.new(1, 0.94, 0.8)
	put(viewport, rect[1], rect[2], rect[3], rect[4])
	viewport.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = 36
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	local archivable = character.Archivable
	character.Archivable = true
	local clone = character:Clone()
	character.Archivable = archivable
	-- Preserve intentionally invisible parts while undoing camera hiding on the copy.
	local function restoreVisibility(original: Instance, copy: Instance)
		if original:IsA("BasePart") and copy:IsA("BasePart") then
			copy.LocalTransparencyModifier = 0
			if original.Transparency == 0 and original.Name ~= "HumanoidRootPart" then
				copy.Transparency = 0
			end
		end
		for _, child in copy:GetChildren() do
			local source = original:FindFirstChild(child.Name)
			if source then
				restoreVisibility(source, child)
			end
		end
	end
	restoreVisibility(character, clone)
	for _, child in clone:GetDescendants() do
		if
			child:IsA("Script")
			or child:IsA("LocalScript")
			or child:IsA("ModuleScript")
			or child:IsA("Tool")
			or child.Name == "HeldWeapon"
			or child.Name == "Weapon"
		then
			child:Destroy()
		elseif child:IsA("BasePart") then
			child.Anchored = true
			child.CanCollide = false
			child.LocalTransparencyModifier = 0
			if child.Name == "HumanoidRootPart" then
				child.Transparency = 1
			end
		end
	end
	clone.Parent = world
	clone:PivotTo(CFrame.new())
	-- their weapon in hand and their pets at their feet (owner, 2026-10-26)
	local body, bodySize = clone:GetBoundingBox()
	local floor = body.Position.Y - bodySize.Y / 2
	local weapons = ReplicatedStorage:FindFirstChild("WeaponPreview")
	local held = weaponName and weapons and weapons:FindFirstChild(weaponName)
	if held and held:IsA("Model") then
		local hand = clone:FindFirstChild(held:GetAttribute("Hand") or "RightHand")
		if hand and hand:IsA("BasePart") then
			local copy = held:Clone()
			copy:PivotTo(hand.CFrame)
			copy.Parent = clone
		end
	end
	local petModels = ReplicatedStorage:FindFirstChild("PetPreview")
	for index, key in pets or ({} :: { string }) do
		local template = petModels and petModels:FindFirstChild(key)
		if template and template:IsA("Model") then
			local pet = template:Clone()
			local _, petSize = pet:GetBoundingBox()
			if petSize.Y > 0 then
				pet:ScaleTo(pet:GetScale() * (bodySize.Y * 0.36) / petSize.Y)
			end
			local box, scaled = pet:GetBoundingBox()
			local lift = pet:GetPivot().Position.Y - (box.Position.Y - scaled.Y / 2)
			local side = if index == 2 then 1 else -1
			--[[ One at each side, close in; the third (the Extra Pet Slot
			     pass's) in front of the hero's feet rather than a step
			     further out, where it made the group half as wide again and
			     the hero that much smaller. Towards the camera is -Z. ]]
			--[[ Beside the legs, not beside the whole body: a wide avatar (a
			     sword across its back, wings) pushed them out to its widest
			     point and shrank itself to fit them in. A step forward, so
			     they stand in front of whatever hangs there. ]]
			local legs = math.min(bodySize.X, bodySize.Y * 0.5)
			local x = side * (legs / 2 + scaled.X / 2 + 0.1)
			local z = -0.9
			if index == 3 then
				x = -legs * 0.25
				z = -(bodySize.Z / 2 + scaled.Z / 2 + 0.25)
			end
			pet:PivotTo(CFrame.new(x, floor + lift, z))
			for _, part in pet:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored = true
				end
			end
			pet.Parent = clone
		end
	end
	local bounds, size = clone:GetBoundingBox()
	local center = bounds.Position
	--[[ On Gear's pedestal (`stand`): the hero is at the origin, so the
	     camera aims down its own middle line whichever side the pets are on
	     (framed on the whole group's box, a hero with one pet stood off the
	     pedestal's middle), far enough back that the group's widest reach
	     stays inside the clear part of the frame (it was framed 15% wider
	     than the frame, and the pets ran under the PET tiles) and that the
	     head stays in it, and at the height that puts the soles on the
	     pedestal (framed on the box's middle, a hero made small by its pets
	     floated above the stone). Seen in the run-throughs of 2026-11-14
	     and 16. ]]
	local reach = math.max(
		math.abs(bounds.Position.X - size.X / 2),
		math.abs(bounds.Position.X + size.X / 2),
		0.5
	)
	local tall = math.max(bounds.Position.Y + size.Y / 2 - floor, 0.5)
	local function standCamera(on: Stand)
		local aspect = viewport.AbsoluteSize.X / math.max(1, viewport.AbsoluteSize.Y)
		local halfFov = math.tan(math.rad(camera.FieldOfView / 2))
		-- the head no nearer the frame's top than 4% of it
		local span = math.max(on.feet - 0.04, 0.1)
		local distance = math.max(
			tall / (2 * span * halfFov),
			-- 0.94: room for the gentle turn
			reach / (on.clear * 0.94 * halfFov * math.max(aspect, 0.1))
		)
		local aim = Vector3.new(0, floor + (on.feet - 0.5) * 2 * distance * halfFov, 0)
		camera.CFrame = CFrame.lookAt(aim - Vector3.new(0, 0, distance), aim)
	end
	-- Fit the full body to 92% of the frame, allowing for depth and the gentle turn;
	-- a held sword or an aura may reach a little past the sides.
	local function frameCamera()
		if stand then
			standCamera(stand)
			return
		end
		local aspect = viewport.AbsoluteSize.X / math.max(1, viewport.AbsoluteSize.Y)
		local halfFov = math.tan(math.rad(camera.FieldOfView / 2))
		local chest = center
		local halfWidth = (size.X + size.Z * 0.35) / 2
		local distance = math.max(
			size.Y / (2.04 * halfFov),
			halfWidth / (1.15 * halfFov * math.max(aspect, 0.1))
		) + size.Z / 2
		-- Roblox characters face -Z after PivotTo(CFrame.new()).
		camera.CFrame = CFrame.lookAt(chest - Vector3.new(0, 0, distance), chest)
	end
	frameCamera()
	local resized = viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(frameCamera)
	local began = os.clock()
	local step = RunService.RenderStepped:Connect(function()
		clone:PivotTo(CFrame.Angles(0, math.sin((os.clock() - began) * 0.18) * 0.35, 0))
	end)
	viewport.Destroying:Once(function()
		step:Disconnect()
		resized:Disconnect()
	end)
end
--[[ The player's own character holding `weaponName`, turning gently,
     filling `parent`: the gear screen's portrait for another screen (class
     select draws one a class). ]]
function GearScreen.portrait(parent: GuiObject, weaponName: string?)
	portrait(parent, function(item)
		item.Size = UDim2.fromScale(1, 1)
	end, { 0, 0, 0, 0 }, weaponName, nil)
end
--[[ A weapon's 2D art, the same picture the Blacksmith shows (never a
     render: owner's standing rule). ]]
local function weaponArt(weapon: string): string
	return ItemIcons.weapon(weapon)
end
type Entry = {
	key: string,
	name: string,
	rarity: string,
	icon: string,
	owned: boolean,
	count: number,
	--[[ Copies at each merge tier (`Util/MergeRules`), nil when none. ]]
	tiers: MergeRules.Counts?,
}
--[[ Whether an item wears a merge tier: every pet, and every weapon but one
     that can never be had twice (`ShopRules.merges`, the golden weapons). ]]
local function tiered(key: string, isPet: boolean): boolean
	return isPet or ShopRules.merges(key)
end
--[[ "C 2  B 1  A 0  S 0": the copies held at each merge tier. ]]
local function tierLine(tiers: MergeRules.Counts?): string
	local parts = {}
	for _, tier in MergeRules.TIERS do
		table.insert(parts, tier .. " " .. tostring(if tiers then tiers[tier] or 0 else 0))
	end
	return table.concat(parts, "   ")
end
--[[ The lowest tier with three copies to merge, nil for none. ]]
local function mergeable(tiers: MergeRules.Counts?): string?
	for _, tier in MergeRules.TIERS do
		if MergeRules.canMerge(tiers, tier) then
			return tier
		end
	end
	return nil
end
--[[ A fresh sheet that draws over everything already on `sheet`: the
     same sheet pixels, laid on `over` (which covers the whole canvas). ]]
local function overlay(sheet: Chunky.Sheet, over: GuiObject): Chunky.Sheet
	return { canvas = over :: any, w = sheet.w, h = sheet.h, upright = sheet.upright }
end
--[[ The dark behind a pop-up: `shade` covers the 16:9 sheet, which is not
     the whole window on a wider or taller screen, so the dark itself is a
     piece three sheets wide and tall behind it (the run-through,
     2026-11-14: "bright strips left, right and above"). It is the
     lowest of the pop-up's pieces (the screen is Sibling-ordered, and the
     card's pieces are its siblings), so it darkens only what is behind
     the card: at the shade's own ZIndex it lay over the card too (owner,
     2026-11-19: "it makes the screen tinted"). ]]
local function darken(shade: GuiObject)
	shade.BackgroundTransparency = 1
	local dark = Instance.new("Frame")
	dark.Name = "Dark"
	dark.BorderSizePixel = 0
	dark.BackgroundColor3 = Color3.new(0, 0, 0)
	dark.BackgroundTransparency = 0.35
	dark.Position, dark.Size = UDim2.fromScale(-1, -1), UDim2.fromScale(3, 3)
	dark.ZIndex = 0
	dark.Parent = shade
end
local function plate(
	sheet: Chunky.Sheet,
	colour: Color3,
	x: number,
	y: number,
	w: number,
	h: number
): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.ZIndex = 8
	Chunky.put(sheet, f, x, y, w, h)
	Chunky.light(f, colour)
	Chunky.round(f, math.min(26, h * 0.4))
	Chunky.outline(f, 6)
	return f
end
--[[ The item MERGE was just pressed on, so its card comes back up with
     the new tier when the save answers (2026-11-14, the kid playtest:
     MERGE shut the card, and equipping the merged pet was two more taps).
     Only for `MERGE_WAIT` seconds: a merge the server refused changes
     nothing and must not open a card later. ]]
local MERGE_WAIT = 3
local afterMerge: { key: string, pet: boolean, at: number }? = nil
--[[ The plate's ATK and PETS the last time it was drawn, so a rise pops. ]]
local lastPower: number? = nil

--[[ An item's details over the screen (owner, 2026-10-27, with a video of
     the reference game: tapping an item opens its card first), in the
     chunky style: a blue panel, the name on the gold ribbon, the rarity on
     a plate in its colour, the item big in its rarity frame, what it does
     on a white card, MERGE (three copies of a tier into one of the next,
     `Util/MergeRules`), and EQUIP (or EQUIPPED / UNEQUIP / LOCKED) and CLOSE. ]]
--[[ GET IT on a locked weapon's card: the Blacksmith on the weapon's
     crate, store or set (GEAR shut first, as SMITH does), or the Soulstone
     shop's SKINS over GEAR. ]]
local function getIt(go: UnlockRules.Go, entry: ShopRules.Entry)
	if go == "Soulstones" then
		SoulstoneShop.openOn("Set")
		return
	end
	if screen then
		screen.close()
	end
	StationScreen.openShortcut(function()
		ShopScreen.show(go, entry.area, entry.class, entry.set)
	end)
end

local function details(
	sheet: Chunky.Sheet,
	entry: Entry,
	isPet: boolean,
	isEquipped: boolean,
	onEquip: () -> ()
)
	local shade = Instance.new("TextButton")
	shade.Name = "Details"
	shade.Selectable = false
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 100
	shade.Parent = sheet.canvas
	darken(shade)
	local function close()
		shade:Destroy()
	end
	shade.Activated:Connect(close)
	local pop = overlay(sheet, shade)
	local up = sheet.upright
	-- panel, ribbon, X, rarity, tile, lines card, buttons (sheet pixels)
	local L = if up
		then {
			panel = { 90, 430, 900, 1110 },
			ribbon = { 150, 354, 780, 150 },
			x = { 920, 386, 104 },
			rarity = { 380, 540, 320, 64 },
			tile = { 370, 626, 340, 340 },
			lines = { 150, 990, 780, 230 },
			merge = { 150, 1240, 780, 96 },
			equip = { 150, 1356, 460, 116 },
			shut = { 640, 1356, 290, 116 },
		}
		else {
			panel = { 560, 140, 800, 840 },
			ribbon = { 590, 68, 740, 144 },
			x = { 1296, 100, 100 },
			rarity = { 800, 230, 320, 60 },
			tile = { 835, 300, 250, 250 },
			lines = { 620, 562, 680, 180 },
			merge = { 620, 754, 680, 78 },
			equip = { 620, 846, 400, 104 },
			shut = { 1040, 846, 260, 104 },
		}
	local panel = Chunky.panel(pop, table.unpack(L.panel))
	-- swallow clicks on the panel itself
	local guard = Instance.new("TextButton")
	guard.Text, guard.BackgroundTransparency, guard.AutoButtonColor = "", 1, false
	-- a pointer's catcher, never where a gamepad's selection stands
	guard.Selectable = false
	guard.ZIndex = 3
	Chunky.put(pop, guard, table.unpack(L.panel))
	Chunky.pop(panel)
	Chunky.ribbon(pop, string.upper(entry.name), table.unpack(L.ribbon))
	Chunky.close(pop, L.x[1], L.x[2], L.x[3], close)
	local colour = if entry.owned then Chunky.rarity[entry.rarity] or Chunky.grey else Chunky.grey
	local badge = plate(pop, colour, table.unpack(L.rarity))
	Chunky.textOn(badge, string.upper(entry.rarity), colour, 5).Position = UDim2.fromScale(0, 0)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	Chunky.put(pop, holder, table.unpack(L.tile))
	-- one 2D picture, a weapon's or a pet's (`Util/ItemIcons`)
	local tile = Chunky.tile(holder, entry.rarity, entry.icon, nil, not entry.owned, false)
	local hasTier = tiered(entry.key, isPet)
	if entry.owned then
		Chunky.gleam(tile)
		local best = if hasTier then MergeRules.best(entry.tiers) or "C" else nil
		Chunky.tier(tile, best)
		-- a Legendary, a Mythic or a high tier opens with a flourish
		Chunky.grand(tile, entry.rarity, best)
		if GearGlory.rank(entry.rarity, best) >= 1 then
			task.delay(0.15, function()
				if tile.Parent then
					Chunky.burst(tile)
				end
			end)
		end
	end
	local lines: { string } = {}
	if isPet then
		local info = Pets[entry.key]
		local egg = if info and info.egg then EggRules.find(info.egg) else nil
		-- an owned pet's card says its tier and copies in that line's place
		if not entry.owned then
			table.insert(lines, "FIGHTS BESIDE YOU IN RUNS")
		end
		table.insert(lines, "FROM THE " .. string.upper(if egg then egg.name else "EGG"))
		if entry.owned then
			local best = MergeRules.best(entry.tiers) or "C"
			table.insert(
				lines,
				"TIER " .. best .. "   DAMAGE x" .. string.format("%.2f", MergeRules.petScale[best])
			)
			table.insert(lines, tierLine(entry.tiers))
		end
	else
		local stats = WeaponStats.weapons[entry.key]
		local shop = ShopRules.find(entry.key)
		if stats then
			local boost = WeaponStats.bonus[stats.rarity] or 0
			local scale = WeaponStats.areaScale[stats.area] or 1
			local best = if entry.owned and hasTier
				then MergeRules.best(entry.tiers) or "C"
				else "C"
			local tierScale = MergeRules.weaponScale[best]
			table.insert(
				lines,
				(if entry.owned and hasTier then "TIER " .. best .. "   " else "")
					.. "DAMAGE x"
					.. string.format("%.2f", (1 + boost) * scale * tierScale)
			)
		end
		if entry.owned and hasTier then
			table.insert(lines, tierLine(entry.tiers))
		end
		if shop then
			table.insert(lines, string.upper(shop.class) .. " WEAPON")
		end
		if stats and stats.effect then
			table.insert(lines, string.upper(stats.effect))
		end
	end
	--[[ A golden weapon (`Config/ClassLevels`) is earned, not rolled: one
	     copy ever, so it has no merge tier and no MERGE (`hasTier`). ]]
	local shopEntry = if isPet then nil else ShopRules.find(entry.key)
	--[[ A weapon not held lists every way to have it (`Util/UnlockRules`):
	     it said OPEN CRATES AT THE BLACKSMITH for all of them, wrong for a
	     Legendary and a themed set's weapon (2026-12-04). ]]
	local routes: { UnlockRules.Route } = {}
	if not entry.owned then
		if isPet then
			table.insert(lines, "HATCH IT AT THE EGG HATCHERY")
		elseif shopEntry then
			local profile = if screen then screen.profile else nil
			local set = shopEntry.set
			routes = UnlockRules.routes(
				shopEntry,
				if profile then profile.items else nil,
				set ~= nil and SetRotation.onSale(set, LiveState.now())
			)
			for _, route in routes do
				table.insert(lines, route.words)
			end
		end
	end
	local card = Chunky.card(pop, table.unpack(L.lines))
	local count = math.max(#lines, 1)
	for i, words in lines do
		local line = Chunky.text(card, words, Chunky.ink, 0)
		line.Position = UDim2.fromScale(0.05, 0.08 + (i - 1) * 0.84 / count)
		line.Size = UDim2.fromScale(0.9, 0.84 / math.max(count, 3) * 0.8)
	end
	-- where a weapon not held is had, GET IT takes the player there
	local go: UnlockRules.Go? = if entry.owned then nil else UnlockRules.go(routes)
	local label = if not entry.owned
		then (if go then "GET IT" else "LOCKED")
		elseif isEquipped and isPet then "UNEQUIP"
		elseif isEquipped then "EQUIPPED"
		else "EQUIP"
	local can = entry.owned and not (isEquipped and not isPet)
	local e = L.equip
	Chunky.button(
		pop,
		label,
		if can or go then Chunky.green else Chunky.grey,
		e[1],
		e[2],
		e[3],
		e[4],
		function()
			if can then
				close()
				onEquip()
			elseif go and shopEntry and not Reveal.busy() then
				close()
				getIt(go, shopEntry)
			end
		end
	)
	local c = L.shut
	Chunky.button(pop, "CLOSE", Chunky.blue, c[1], c[2], c[3], c[4], close)
	--[[ MERGE (owner, 2026-10-28: "the player has to get 3 of 1 tier and then
	     they can merge into the next tier. starting at C going to B, then A,
	     then S"): three of the lowest tier that has them; the server checks. ]]
	if entry.owned and hasTier then
		local from = mergeable(entry.tiers)
		local nextUp = from and MergeRules.nextTier(from)
		local low = MergeRules.TIERS[1]
		--[[ The tiers are their badges, not bare letters (owner, 2026-11-14:
		     "where it says merge c to b it should have the actual letter
		     icons for c and b"). ]]
		local cost = tostring(MergeRules.COST)
		local parts: { Chunky.Part }
		if from and nextUp then
			parts = { "MERGE " .. cost, { tier = from }, "INTO", { tier = nextUp } }
		elseif MergeRules.best(entry.tiers) == "S" then
			parts = { "TOP TIER", { tier = "S" } }
		else
			local have = tostring((entry.tiers and entry.tiers[low]) or 0)
			parts = { "MERGE: " .. have .. "/" .. cost, { tier = low }, "COPIES" }
		end
		local m = L.merge
		local tone = if from then Chunky.gold else Chunky.grey
		local button = Chunky.button(pop, "", tone, m[1], m[2], m[3], m[4], function()
			if from then
				-- stays up: redrawn with the new tier when the save answers
				afterMerge = { key = entry.key, pet = isPet, at = os.clock() }
				Remotes.event(Remotes.MergeItem)
					:FireServer(if isPet then "pet" else "weapon", entry.key, from)
				SoundFx.play("new_item")
			end
		end)
		Chunky.spell(button, tone, parts)
	end
	SoundFx.play("new_item")
end

--[[ A trail's card (`Config/Trails`): its picture, what it is and how it
     is had, and one button: EQUIP / UNEQUIP for one held, BUY with the
     diamond and its price for one on sale, else LOCKED. Laid out as the
     item card above, without its MERGE row (a trail has no copies). ]]
local function trailDetails(sheet: Chunky.Sheet, key: string, profile: SaveSchema.Profile)
	local trail = Trails.trails[key]
	if not trail then
		return
	end
	local owned = profile.trails[key] == true
	local worn = profile.equippedTrail == key
	local shade = Instance.new("TextButton")
	shade.Name = "Details"
	shade.Selectable = false
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 100
	shade.Parent = sheet.canvas
	darken(shade)
	local function close()
		shade:Destroy()
	end
	shade.Activated:Connect(close)
	local pop = overlay(sheet, shade)
	local L = if sheet.upright
		then {
			panel = { 90, 430, 900, 1050 },
			ribbon = { 150, 354, 780, 150 },
			x = { 920, 386, 104 },
			rarity = { 380, 540, 320, 64 },
			tile = { 370, 626, 340, 340 },
			lines = { 150, 990, 780, 230 },
			equip = { 150, 1250, 460, 116 },
			shut = { 640, 1250, 290, 116 },
		}
		else {
			panel = { 560, 140, 800, 780 },
			ribbon = { 590, 68, 740, 144 },
			x = { 1296, 100, 100 },
			rarity = { 800, 230, 320, 60 },
			tile = { 835, 300, 250, 250 },
			lines = { 620, 562, 680, 180 },
			equip = { 620, 770, 400, 104 },
			shut = { 1040, 770, 260, 104 },
		}
	local panel = Chunky.panel(pop, table.unpack(L.panel))
	local guard = Instance.new("TextButton")
	guard.Text, guard.BackgroundTransparency, guard.AutoButtonColor = "", 1, false
	-- a pointer's catcher, never where a gamepad's selection stands
	guard.Selectable = false
	guard.ZIndex = 3
	Chunky.put(pop, guard, table.unpack(L.panel))
	Chunky.pop(panel)
	Chunky.ribbon(pop, trail.name, table.unpack(L.ribbon))
	Chunky.close(pop, L.x[1], L.x[2], L.x[3], close)
	local colour = Chunky.rarity[trail.rarity] or Chunky.grey
	local badge = plate(pop, colour, table.unpack(L.rarity))
	Chunky.textOn(badge, string.upper(trail.rarity), colour, 5).Position = UDim2.fromScale(0, 0)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	Chunky.put(pop, holder, table.unpack(L.tile))
	local tile = Chunky.tile(holder, trail.rarity, trail.icon)
	if owned then
		Chunky.gleam(tile)
	end
	local lines = { "A TRAIL BEHIND YOU, LOOKS ONLY", TrailRules.from(key) }
	local how = if owned then nil else TrailRules.howTo(key, profile)
	if how then
		table.insert(lines, how)
	end
	local card = Chunky.card(pop, table.unpack(L.lines))
	local count = math.max(#lines, 1)
	for i, words in lines do
		local line = Chunky.text(card, words, Chunky.ink, 0)
		line.Position = UDim2.fromScale(0.05, 0.08 + (i - 1) * 0.84 / count)
		line.Size = UDim2.fromScale(0.9, 0.84 / math.max(count, 3) * 0.8)
	end
	local price = if owned then nil else TrailRules.price(key)
	local onSale = price ~= nil and TrailRules.onSale(key, profile.bossesBeaten)
	local canPay = onSale and price ~= nil and profile.gems >= price
	local e = L.equip
	if owned then
		Chunky.button(
			pop,
			if worn then "UNEQUIP" else "EQUIP",
			Chunky.green,
			e[1],
			e[2],
			e[3],
			e[4],
			function()
				close()
				SoundFx.play("equip_weapon")
				Remotes.event(Remotes.TrailEquip):FireServer(if worn then nil else key)
			end
		)
	elseif onSale and price then
		-- the diamond beside the number (rule 15)
		Chunky.button(
			pop,
			Chunky.commas(price),
			if canPay then Chunky.green else Chunky.grey,
			e[1],
			e[2],
			e[3],
			e[4],
			function()
				if canPay then
					close()
					SoundFx.play("new_item")
					Remotes.event(Remotes.TrailBuy):FireServer(key)
				end
			end,
			ShopAssets.gem
		)
	else
		local locked: Frame? = nil
		locked = Chunky.button(pop, "LOCKED", Chunky.grey, e[1], e[2], e[3], e[4], function()
			if locked then
				Kit.shake(locked)
			end
		end)
	end
	local c = L.shut
	Chunky.button(pop, "CLOSE", Chunky.blue, c[1], c[2], c[3], c[4], close)
	SoundFx.play("new_item")
end

--[[ One of the hero's slots: its name over a rarity tile, the equipped
     thing on it (gleaming), "+" when empty, a lock when there is nothing
     to put in it yet. Pressing it opens the matching tab. ]]
local function slot(
	sheet: Chunky.Sheet,
	words: string,
	x: number,
	y: number,
	size: number,
	rarity: string?,
	icon: string?,
	locked: boolean,
	action: () -> (),
	tier: string?,
	--[[ The slot being chosen for: ringed in gold. ]]
	selected: boolean?
): Frame
	local holder = Instance.new("Frame")
	holder.Name = words:gsub(" ", "") .. "Slot"
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	local tall = size + 58
	Chunky.put(sheet, holder, x, y, size, tall)
	local name = Chunky.text(holder, words, Chunky.ink, 0)
	name.Size = UDim2.fromScale(1, 50 / tall)
	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.Position, box.Size = UDim2.fromScale(0, 58 / tall), UDim2.fromScale(1, size / tall)
	box.ZIndex = 6
	box.Parent = holder
	local filled = icon ~= nil and icon ~= ""
	local tile = Chunky.tile(box, if filled then rarity or "Common" else "Common", icon or "")
	if filled then
		Chunky.gleam(tile, x * 0.003 + y * 0.002)
		Chunky.tier(tile, tier)
		Chunky.grand(tile, rarity, tier)
	elseif locked then
		local lock = Kit.image(tile, ShopAssets.lock)
		lock.Position, lock.Size = UDim2.fromScale(0.25, 0.22), UDim2.fromScale(0.5, 0.5)
		lock.ZIndex = 12
	else
		local plus = Chunky.text(tile, "+", Chunky.inkSoft, 0)
		plus.Position, plus.Size = UDim2.fromScale(0.25, 0.18), UDim2.fromScale(0.5, 0.56)
	end
	if selected then
		Chunky.select(tile)
	end
	Chunky.press(holder, function()
		if not Reveal.busy() then
			action()
		end
	end)
	return holder
end

local function draw(s: StationScreen.Screen)
	local c, p = s.canvas, s.profile
	for _, child in c:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local area = HatchStand.chrome(s, "GEAR")
	local sheet = area.sheet
	local up = sheet.upright
	local class = Classes[currentClass()] or Classes.Ranger
	local equipped = equippedForClass(p)
	local weapon = ShopRules.find(equipped)
	--[[ PET 3 is the Extra Pet Slot pass's: locked without it, and pressing
	     it then opens the STORE on its pass (`UI/RobuxStore`). ]]
	local openSlots = StoreRules.petSlots(RobuxStore.owned())
	local petKeys: { string } = {}
	for index = 1, openSlots do
		local key = p and p.equippedPets[index]
		if key then
			table.insert(petKeys, key)
		end
	end
	local function reopen(nextTab: string)
		return function()
			tab = nextTab
			s.open()
		end
	end

	-- the hero on a round stone pedestal, the slots either side
	local L = if up
		then {
			hero = { 290, 290, 500, 700 },
			pedestal = { 320, 826, 440, 100 },
			plate = { 330, 960, 420, 92 },
			level = { 340, 1064, 400, 93 },
			left = 90,
			right = 800,
			rows = { 310, 562, 814 },
			size = 176,
			card = { 60, 1176, 960, 694 },
		}
		else {
			hero = { 360, 176, 400, 700 },
			pedestal = { 400, 712, 320, 90 },
			-- clear of PET 3's tile, which starts at 728 (they ran under it)
			plate = { 392, 850, 320, 100 },
			level = { 397, 958, 310, 76 },
			left = 196,
			right = 728,
			rows = { 196, 476, 756 },
			size = 180,
			card = { 950, 190, 780, 830 },
		}
	local pedestal = Instance.new("Frame")
	pedestal.BorderSizePixel = 0
	pedestal.BackgroundColor3 = Color3.new(1, 1, 1)
	pedestal.ZIndex = 4
	Chunky.put(sheet, pedestal, table.unpack(L.pedestal))
	local stone = Instance.new("UIGradient")
	stone.Rotation = 90
	stone.Color = ColorSequence.new(Color3.fromRGB(150, 160, 186), Color3.fromRGB(84, 92, 124))
	stone.Parent = pedestal
	local oval = Instance.new("UICorner")
	oval.CornerRadius = UDim.new(0.5, 0)
	oval.Parent = pedestal
	Chunky.outline(pedestal, 6)
	--[[ The soles on the pedestal's middle; nothing past the nearer of the
	     two slot columns, measured from the frame's middle. ]]
	local middle = L.hero[1] + L.hero[3] / 2
	portrait(
		c,
		function(item, x, y, w, h)
			Chunky.put(sheet, item, x, y, w, h)
			item.ZIndex = 6
		end,
		L.hero,
		equipped,
		petKeys,
		{
			feet = (L.pedestal[2] + L.pedestal[4] * 0.45 - L.hero[2]) / L.hero[4],
			clear = math.min(
				1,
				2 * math.min(middle - (L.left + L.size), L.right - middle) / L.hero[3]
			),
		}
	)

	-- ATK and HP on the gold plate under the hero (the mockup's POWER plate)
	local stats = WeaponStats.weapons[equipped]
	local scale = if stats
		then (1 + WeaponStats.bonus[stats.rarity]) * (WeaponStats.areaScale[stats.area] or 1)
		else 1
	local chosenClass = if weapon then Classes[weapon.class] or class else class
	-- the held weapon's merge tier is in its damage (`Util/MergeRules`),
	-- unless it is one with no tier
	local held = if p and tiered(equipped, false)
		then MergeRules.best(p.tiers.weapons[equipped])
		else nil
	--[[ The class's level and the pets in the slots (`Util/PowerBoosts`):
	     the damage and health they add, as the run will have them. ]]
	local boost = PowerBoosts.of(p, currentClass())
	local atk = math.round(
		Balance.Player.baseDamage
			* chosenClass.damageScale
			* scale
			* (MergeRules.weaponScale[held or "C"] or 1)
			* (1 + boost.damage)
	)
	--[[ What the pets in the slots add, so the plate moves when a pet goes
	     in or is merged up (2026-11-14, the kid playtest: it read ATK 100
	     HP 225 before and after both): their damage a second against a room
	     (`Util/PetPower`) at their merge tier, shown once a pet is in. ]]
	local pets = 0
	for _, key in petKeys do
		local spec = PetCombat.pets[key]
		local tier = if p then MergeRules.best(p.tiers.pets[key]) else nil
		if spec then
			pets += PetPower.dps(spec) * (MergeRules.petScale[tier or "C"] or 1)
		end
	end
	pets = math.round(pets)
	local power = plate(sheet, Chunky.gold, table.unpack(L.plate))
	local line = "ATK "
		.. Chunky.commas(atk)
		.. (if #petKeys > 0 then "   PETS " .. Chunky.commas(pets) else "")
		.. "   HP "
		.. Chunky.commas(math.round(Balance.Player.maxHealth * (1 + boost.health)))
	-- spaces that cannot break: scaled words otherwise wrap HP's number under it
	local words = Chunky.textOn(power, (string.gsub(line, " ", "\u{A0}")), Chunky.gold, 6)
	-- a rise since it was last drawn pops the plate
	if lastPower and atk + pets > lastPower then
		Chunky.pop(power)
		SoundFx.play("new_item")
	end
	lastPower = atk + pets
	words.Position, words.Size = UDim2.fromScale(0.06, 0.16), UDim2.fromScale(0.88, 0.68)

	--[[ The class's own level under the power plate (`Config/ClassLevels`):
	     its badge, and the bar to the next. ]]
	local levelFrame = Instance.new("Frame")
	levelFrame.Name = "ClassLevel"
	levelFrame.BackgroundTransparency = 1
	levelFrame.ZIndex = 8
	Chunky.put(sheet, levelFrame, table.unpack(L.level))
	ClassLevelPlate.build(
		levelFrame,
		currentClass(),
		ClassLevelRules.standing(p and p.classLevels, currentClass())
	)

	local weaponSlot = slot(
		sheet,
		"WEAPON",
		L.left,
		L.rows[1],
		L.size,
		if weapon then weapon.rarity else "Common",
		weaponArt(equipped),
		false,
		reopen("GEAR"),
		if tiered(equipped, false) then held or "C" else nil,
		tab == "GEAR"
	)
	-- the trail worn (`Config/Trails`), "+" while none is
	local worn = p and p.equippedTrail and Trails.trails[p.equippedTrail]
	slot(
		sheet,
		"TRAIL",
		L.left,
		L.rows[2],
		L.size,
		if worn then worn.rarity else nil,
		if worn then worn.icon else nil,
		false,
		reopen("TRAILS"),
		nil,
		tab == "TRAILS"
	)
	--[[ The pet slot a pick from the grid goes into: the one pressed, else
	     the first empty one, else the first (as the grid's EQUIP does). ]]
	local petTarget = 1
	if preferredPetSlot and preferredPetSlot <= openSlots then
		petTarget = preferredPetSlot
	else
		for free = 1, openSlots do
			if not (p and p.equippedPets[free]) then
				petTarget = free
				break
			end
		end
	end
	local petSlots: { GuiObject } = {}
	for index = 1, SaveSchema.PET_SLOTS do
		local open = index <= openSlots
		local key = if open then p and p.equippedPets[index] else nil
		local info = key and Pets[key]
		petSlots[index] = slot(
			sheet,
			"PET " .. tostring(index),
			L.right,
			L.rows[index],
			L.size,
			if info then info.rarity else nil,
			if key then ItemIcons.pet(key) else nil,
			not open,
			function()
				if not open then
					RobuxStore.open("PASSES")
					return
				end
				preferredPetSlot = index
				tab = "PETS"
				s.open()
			end,
			if key then MergeRules.best(p and p.tiers.pets[key]) or "C" else nil,
			tab == "PETS" and open and index == petTarget
		)
	end

	-- the white inventory card: its tabs, the grid, the buttons under it
	local cx, cy, cw, ch = table.unpack(L.card)
	Chunky.card(sheet, cx, cy, cw, ch)
	local tabs = {
		{ id = "CLASSES", words = "CLASSES" },
		{ id = "GEAR", words = "WEAPONS" },
		{ id = "PETS", words = "PETS" },
		{ id = "TRAILS", words = "TRAILS" },
	}
	local tabGap = 10
	local tabW = (cw - 44 - tabGap * (#tabs - 1)) / #tabs
	for i, entry in tabs do
		Chunky.tab(
			sheet,
			entry.words,
			tab == entry.id,
			cx + 22 + (i - 1) * (tabW + tabGap),
			cy + 20,
			tabW,
			if up then 86 else 80,
			function()
				if not Reveal.busy() and tab ~= entry.id then
					tab = entry.id
					s.open()
				end
			end
		)
	end
	local buttonH = if up then 110 else 100
	local gx, gy = cx + 22, cy + 120
	local gw, gh = cw - 44, ch - 120 - buttonH - 40

	local entries: { Entry } = {}
	if tab == "GEAR" then
		for _, entry in ShopRules.catalog() do
			if entry.class ~= currentClass() then
				continue
			end
			table.insert(entries, {
				key = entry.weapon,
				name = entry.label,
				rarity = entry.rarity,
				icon = weaponArt(entry.weapon),
				owned = p ~= nil and p.weapons[entry.weapon] == true,
				count = if p then MergeRules.total(p.tiers.weapons[entry.weapon]) else 0,
				tiers = if p then p.tiers.weapons[entry.weapon] else nil,
			})
		end
	elseif tab == "PETS" then
		for key, info in Pets do
			table.insert(entries, {
				key = key,
				name = info.name,
				rarity = info.rarity,
				icon = ItemIcons.pet(key),
				owned = p ~= nil and (p.pets[key] or 0) > 0,
				count = if p then p.pets[key] or 0 else 0,
				tiers = if p then p.tiers.pets[key] else nil,
			})
		end
	end
	table.sort(entries, function(a, b)
		if a.owned ~= b.owned then
			return a.owned
		end
		if not byName and a.rarity ~= b.rarity then
			return Rarities.byName[a.rarity].tier > Rarities.byName[b.rarity].tier
		end
		return a.name < b.name
	end)

	-- the grid: four tiles a row landscape, five upright; it scrolls
	local cols = if up then 5 else 4
	local pad, gap = 14, 16
	local cell = (gw - 24 - pad * 2 - gap * (cols - 1)) / cols
	local count = if tab == "CLASSES" then 3 elseif tab == "TRAILS" then #Trails.order else #entries
	local rows = math.max(math.ceil(count / cols), 1)
	local contentH = math.max(gh, pad * 2 + rows * cell + (rows - 1) * gap)
	local grid = Instance.new("ScrollingFrame")
	grid.Name = "InventoryGrid"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 10
	grid.ScrollBarImageColor3 = Chunky.glow
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.ZIndex = 6
	Chunky.put(sheet, grid, gx, gy, gw, gh)
	--[[ The cells in screen pixels, from the grid's width: a scroll
	     canvas's own scale does not follow its window, so scale positions
	     inside it stretch. ]]
	local placed: { { holder: Frame, x: number, y: number } } = {}
	local function layout()
		local unit = grid.AbsoluteSize.X / gw
		grid.CanvasSize = UDim2.fromOffset(0, contentH * unit)
		for _, each in placed do
			each.holder.Position = UDim2.fromOffset(each.x * unit, each.y * unit)
			each.holder.Size = UDim2.fromOffset(cell * unit, cell * unit)
		end
	end
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	--[[ The gold ring on the box last pressed (`picked`): put on at once,
	     with no redraw, and taken off the one before. ]]
	local pickedRing: Frame? = nil
	local function pick(id: string, tile: GuiObject)
		if pickedRing then
			pickedRing:Destroy()
		end
		picked = id
		pickedRing = Chunky.select(tile)
	end
	local function cellAt(n: number): Frame
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.ZIndex = 6
		table.insert(placed, {
			holder = holder,
			x = pad + ((n - 1) % cols) * (cell + gap),
			y = pad + ((n - 1) // cols) * (cell + gap),
		})
		holder.Parent = grid
		return holder
	end
	if tab == "CLASSES" then
		for i, className in ClassList.open() do
			local selected = className == currentClass()
			local holder = cellAt(i)
			local tile = Chunky.tile(
				holder,
				if selected then "Legendary" else "Common",
				weaponArt(Classes[className].weapon),
				string.upper(className),
				false,
				selected
			)
			Chunky.gleam(tile, i * 0.37)
			--[[ The class's own level (`Config/ClassLevels`), on its tile. ]]
			local chip = Instance.new("Frame")
			chip.Name = "Level"
			chip.Position, chip.Size = UDim2.fromScale(0.06, 0.05), UDim2.fromScale(0.7, 0.19)
			chip.ZIndex = 14
			chip.Parent = holder
			ClassLevelPlate.chip(
				chip,
				className,
				ClassLevelRules.standing(p and p.classLevels, className).level
			)
			Chunky.press(holder, function()
				if
					not selected
					and Workspace:GetAttribute("InLobby") == true
					and not Reveal.busy()
				then
					SoundFx.play("equip_weapon")
					Remotes.event(Remotes.SwitchClass):FireServer(className)
				end
			end)
		end
	elseif tab == "TRAILS" then
		--[[ Every trail, in `Trails.order`: held ones first-class, the
		     rest under a lock but shown as they look, so a player sees
		     what they are buying or earning. ]]
		for i, key in Trails.order do
			local trail = Trails.trails[key]
			local owned = p ~= nil and p.trails[key] == true
			local isWorn = p ~= nil and p.equippedTrail == key
			local holder = cellAt(i)
			local tile = Chunky.tile(holder, trail.rarity, trail.icon, nil, false, isWorn)
			if owned then
				Chunky.gleam(tile, i * 0.37)
				Chunky.grand(tile, trail.rarity, nil)
				if trail.glow and GearGlory.rank(trail.rarity, nil) < 1 then
					Chunky.twinkle(tile)
				end
			else
				local lock = Kit.image(tile, ShopAssets.lock)
				lock.Position, lock.Size = UDim2.fromScale(0.6, 0.56), UDim2.fromScale(0.34, 0.34)
				lock.ZIndex = 13
			end
			if picked == "trail:" .. key then
				pickedRing = Chunky.select(tile)
			end
			Chunky.press(holder, function()
				if p and not Reveal.busy() then
					pick("trail:" .. key, tile)
					trailDetails(sheet, key, p)
				end
			end)
		end
	end
	for i, entry in entries do
		local isPet = tab == "PETS"
		local isEquipped = if isPet
			then p ~= nil and table.find(petKeys, entry.key) ~= nil
			else equipped == entry.key
		local holder = cellAt(i)
		-- a weapon is always its 2D art (owner's standing rule); a pet stands
		local tile = Chunky.tile(
			holder,
			entry.rarity,
			entry.icon,
			--[[ Every copy held ("x4"). The best merge tier is the badge
			     beside it and the tick marks the one in hand, which is why
			     the chip no longer says EQUIPPED: beside the badge that
			     word was too small to read. ]]
			if entry.owned and tiered(entry.key, isPet) then "x" .. tostring(entry.count) else nil,
			not entry.owned,
			isEquipped
		)
		local id = (if isPet then "pet:" else "weapon:") .. entry.key
		if entry.owned then
			Chunky.gleam(tile, i * 0.37)
			local best = if tiered(entry.key, isPet)
				then MergeRules.best(entry.tiers) or "C"
				else nil
			Chunky.tier(tile, best)
			-- a Legendary, a Mythic or a high tier is drawn grand
			Chunky.grand(tile, entry.rarity, best)
		else
			local lock = Kit.image(tile, ShopAssets.lock)
			lock.Position, lock.Size = UDim2.fromScale(0.6, 0.56), UDim2.fromScale(0.34, 0.34)
			lock.ZIndex = 13
		end
		local function openDetails()
			if not p then
				return
			end
			details(sheet, entry, isPet, isEquipped, function()
				if isPet and isEquipped then
					for index = 1, openSlots do
						if p.equippedPets[index] == entry.key then
							Remotes.event(Remotes.EquipPet):FireServer(index, nil)
						end
					end
				elseif isPet then
					local index = 1
					if preferredPetSlot and preferredPetSlot <= openSlots then
						index = preferredPetSlot
					else
						for free = 1, openSlots do
							if not p.equippedPets[free] then
								index = free
								break
							end
						end
					end
					Reveal.equip(holder, petSlots[index], entry.icon, true)
					Remotes.event(Remotes.EquipPet):FireServer(index, entry.key)
				else
					Reveal.equip(holder, weaponSlot, entry.icon, false)
					Remotes.event(Remotes.ShopEquip):FireServer(entry.key)
				end
			end)
		end
		if picked == id then
			pickedRing = Chunky.select(tile)
		end
		Chunky.press(holder, function()
			if not Reveal.busy() then
				pick(id, tile)
				openDetails()
			end
		end)
		-- just merged: its card again, with the new tier
		local merged = afterMerge
		if merged and merged.key == entry.key and merged.pet == isPet then
			afterMerge = nil
			if os.clock() - merged.at < MERGE_WAIT then
				openDetails()
			end
		end
	end

	layout()

	-- under the grid: the sort, and the Blacksmith and Hatchery shortcuts
	local by = cy + ch - buttonH - 22
	local bw = (cw - 44 - 2 * 16) / 3
	local crate = GearAssets.crates.MossyGlade
	local egg = GearAssets.eggs.MossyEgg
	local function shortcut(open: () -> ()): () -> ()
		return function()
			if not Reveal.busy() then
				s.close()
				StationScreen.openShortcut(open)
			end
		end
	end
	Chunky.button(
		sheet,
		if byName then "BY NAME" else "BY RARITY",
		Chunky.gold,
		cx + 22,
		by,
		bw,
		buttonH,
		function()
			if not Reveal.busy() then
				byName = not byName
				s.open()
			end
		end
	)
	Chunky.button(
		sheet,
		"SMITH",
		Chunky.blue,
		cx + 22 + bw + 16,
		by,
		bw,
		buttonH,
		shortcut(ShopScreen.open),
		if crate then crate.closed else nil
	)
	Chunky.button(
		sheet,
		"HATCH",
		Chunky.green,
		cx + 22 + 2 * (bw + 16),
		by,
		bw,
		buttonH,
		shortcut(EggScreen.open),
		if egg then egg.whole else nil
	)
end
function GearScreen.start()
	if screen then
		return
	end
	local s = StationScreen.new("GearScreen", "GearStation", "GEAR")
	screen = s
	s.draw = function()
		draw(s)
	end
end
return GearScreen
