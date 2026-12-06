--!strict
--[[
	Special rooms: one fight of a level is swapped for a room with a risky
	or rewarding choice in it (owner, 2026-12-05, picking three of four
	ideas: the treasure vault, the fortune wheel and the cursed altar, and
	"every level" for how often).

	  * **Treasure Vault**: one elite guards a chest and a pile of coins.
	    Beat it and the chest opens: coins, gems and a free skill.
	  * **Fortune Wheel**: step on its pad to spin, once each. It lands on a
	    free skill, gems, coins, or a curse on the next two fights.
	  * **Cursed Altar**: step on its pad to take the curse. The next fight's
	    enemies are tougher, and its coins and XP are doubled.

	The wheel and the altar can be walked past: the exit is open from the
	start, and in a Waves level the next wave comes after `waveWait`
	seconds whether or not anyone has used them. The altar stands only
	`altar.seconds`, counted down over it, in either kind of level: then it
	goes and the next room or wave starts.

	Which fight is swapped, and for which room, is decided once a run starts
	(`Util/SpecialRoomRules.plan`), so a level plays a little differently
	each time. A swapped fight still counts as a fight for the level's
	difficulty ramp, so the fights after it are exactly as hard as before.

	Every model is blocks (the owner calls smooth shapes "AI-looking"), built
	by `Run/SpecialRoomProp`. Offsets are from the floor point the prop
	stands on, +Y up, and the prop faces **-Z**, as the Angel does
	(`Config/AngelDesign`): towards whoever walked in.
]]

export type Kind = "Vault" | "Wheel" | "Altar"
export type Slice = "Card" | "Coins" | "Gems" | "Curse"

export type Block = {
	size: Vector3,
	offset: Vector3,
	color: Color3,
	--[[ Drawn Neon. ]]
	glow: boolean?,
}

export type Pay = {
	vaultCoins: number,
	vaultGems: number,
	wheelCoins: number,
	wheelGems: number,
}

local WOOD = Color3.fromRGB(138, 90, 43)
local WOOD_DARK = Color3.fromRGB(100, 64, 32)
local GOLD = Color3.fromRGB(242, 192, 67)
local GOLD_LIGHT = Color3.fromRGB(250, 218, 110)
local STONE = Color3.fromRGB(74, 70, 82)
local STONE_LIGHT = Color3.fromRGB(100, 95, 110)
local CURSE = Color3.fromRGB(157, 92, 240)
local CURSE_LIGHT = Color3.fromRGB(196, 155, 255)
local CURSE_PALE = Color3.fromRGB(230, 210, 255)
local POINTER = Color3.fromRGB(226, 70, 70)

local function block(size: Vector3, offset: Vector3, color: Color3, glow: boolean?): Block
	return { size = size, offset = offset, color = color, glow = glow }
end

--[[ The coin pile: a stepped heap of gold blocks, three layers, with a few
     loose coins lying round it. Alternating shades, so the layers read as
     separate coins rather than one gold lump. ]]
local function coinPile(centre: Vector3): { Block }
	local out: { Block } = {}
	local cube = 0.9
	for layer, width in { 3, 2, 1 } do
		local start = -(width - 1) / 2
		for i = 0, width - 1 do
			for j = 0, width - 1 do
				local shade = if (i + j + layer) % 2 == 0 then GOLD else GOLD_LIGHT
				table.insert(
					out,
					block(
						Vector3.new(cube, cube, cube),
						centre
							+ Vector3.new(
								(start + i) * cube,
								(layer - 0.5) * cube,
								(start + j) * cube
							),
						shade
					)
				)
			end
		end
	end
	for _, loose in
		{ Vector3.new(-1.9, 0, -1.2), Vector3.new(1.8, 0, -1.4), Vector3.new(1.6, 0, 1.5) }
	do
		table.insert(
			out,
			block(Vector3.new(0.8, 0.25, 0.8), centre + loose + Vector3.new(0, 0.125, 0), GOLD)
		)
	end
	return out
end

local CHEST = Vector3.new(-2.2, 0, 0)
local PILE = Vector3.new(2.6, 0, 0.3)

local vaultBlocks: { Block } = {
	-- the chest's body, with two gold bands and its lock
	block(Vector3.new(3.4, 1.8, 2.4), CHEST + Vector3.new(0, 0.9, 0), WOOD),
	block(Vector3.new(0.35, 1.84, 2.44), CHEST + Vector3.new(-1.05, 0.9, 0), GOLD),
	block(Vector3.new(0.35, 1.84, 2.44), CHEST + Vector3.new(1.05, 0.9, 0), GOLD),
	block(Vector3.new(0.7, 0.8, 0.3), CHEST + Vector3.new(0, 1.35, -1.3), GOLD),
	-- the treasure inside, seen once the lid is up
	block(Vector3.new(3, 0.3, 2), CHEST + Vector3.new(0, 1.65, 0), GOLD_LIGHT, true),
}
for _, coin in coinPile(PILE) do
	table.insert(vaultBlocks, coin)
end

local SpecialRooms = {
	--[[ Each area's chance that one of its levels has a special room, per
	     run. The Mossy Glade only, to start with (owner, 2026-12-05: every
	     level). An area left out never has one. ]]
	chance = {
		MossyGlade = 1,
	} :: { [string]: number },

	--[[ The kinds, drawn evenly. ]]
	kinds = { "Vault", "Wheel", "Altar" } :: { Kind },

	--[[ Never the first two fights of a level (the warm-up), and never the
	     last two rooms (the boss, or its lead-in). ]]
	earliest = 3,
	lastFromEnd = 2,

	names = {
		Vault = "Treasure Vault",
		Wheel = "Fortune Wheel",
		Altar = "Cursed Altar",
	} :: { [string]: string },

	--[[ The sign over each: its title and what to do. ]]
	signs = {
		Vault = { "TREASURE VAULT", "Beat the elite to open the chest!" },
		Wheel = { "FORTUNE WHEEL", "Step on the pad to spin!" },
		Altar = { "CURSED ALTAR", "Step on: harder fight, 2x loot!" },
	} :: { [string]: { string } },

	--[[ What each pays, per area. Coins go through `RunSession.payEarned`,
	     so a run's coin bonuses apply to them as to a kill's; gems are
	     paid as they are. The Mossy Glade's boss pays 10 gems, so the
	     vault is half a boss and a wheel's gems a little less. ]]
	pay = {
		MossyGlade = { vaultCoins = 150, vaultGems = 5, wheelCoins = 80, wheelGems = 4 },
	} :: { [string]: Pay },

	--[[ The skill hand a vault or a wheel deals: as many cards as a
	     level-up's. ]]
	cards = 3,

	wheel = {
		--[[ Clockwise from the top, as seen from the front. ]]
		slices = { "Card", "Coins", "Gems", "Curse", "Card", "Coins", "Gems", "Curse" } :: { Slice },
		--[[ How likely each result is, whatever the slices look like. ]]
		weights = { Card = 30, Coins = 30, Gems = 25, Curse = 15 } :: { [string]: number },
		colors = {
			Card = Color3.fromRGB(127, 95, 208),
			Coins = GOLD,
			Gems = Color3.fromRGB(58, 143, 224),
			Curse = Color3.fromRGB(59, 42, 79),
		} :: { [string]: Color3 },
		--[[ The disc: a voxel circle of `cell`-stud blocks, `radius` studs
		     out from its hub at `hub`, with a rim of `rim` studs. ]]
		hub = Vector3.new(0, 2.9, 0),
		--[[ The disc leans back this many degrees, its face turned up to the
		     game's camera, which looks down at 68 degrees: stood upright it
		     was seen edge on, a smear of colour (Studio, 2026-12-05). ]]
		lean = 60,
		radius = 3.2,
		cell = 0.64,
		rim = 0.6,
		thickness = 0.5,
		rimColor = WOOD_DARK,
		hubColor = Color3.fromRGB(248, 243, 222),
		spinSeconds = 3.2,
		--[[ Whole turns before it slows onto its slice. ]]
		turns = 3,
		--[[ How many fights the curse slice lasts. ]]
		curseFights = 2,
		--[[ The stand, an easel: a base, a pillar holding the axle behind
		     the disc, and a post at the back whose arm holds the pointer over
		     the disc's top. None of it turns. ]]
		blocks = {
			block(Vector3.new(5.4, 0.6, 7), Vector3.new(0, 0.3, 0.6), WOOD_DARK),
			block(Vector3.new(1, 1.5, 1), Vector3.new(0, 1.35, 0.45), WOOD),
			block(Vector3.new(0.8, 5.8, 0.8), Vector3.new(0, 3.5, 3.6), WOOD),
			block(Vector3.new(0.6, 0.6, 2.1), Vector3.new(0, 6.1, 2.75), WOOD),
			-- the pointer, hanging in front of the disc's top
			block(Vector3.new(0.8, 0.9, 0.6), Vector3.new(0, 5.4, 2), POINTER),
			block(Vector3.new(0.4, 0.4, 0.4), Vector3.new(0, 4.75, 2), POINTER),
		} :: { Block },
		--[[ The axle behind the disc's middle, from the disc's own frame. ]]
		axle = {
			block(Vector3.new(1, 1, 1.2), Vector3.new(0, 0, 0.85), WOOD),
		} :: { Block },
		pad = GOLD,
	},

	altar = {
		--[[ The next fight only, at these multiples, paying double. ]]
		curseFights = 1,
		rewardScale = 2,
		--[[ How long it stands, in a Rooms level or a Waves one, before it
		     goes and the next room or wave starts, counted down on a clock
		     over its sign (owner, 2026-12-05: "make the cursed alter have a
		     10 second timer above it until it disappears and the next room
		     or wave starts"); and how high over the sign that clock is. ]]
		seconds = 10,
		clockLift = Vector3.new(0, 3.6, 0),
		blocks = {
			-- base step, body and top slab
			block(Vector3.new(6.4, 0.8, 4), Vector3.new(0, 0.4, 0), STONE),
			block(Vector3.new(5.2, 2.4, 3), Vector3.new(0, 2, 0), STONE),
			block(Vector3.new(5.8, 0.6, 3.4), Vector3.new(0, 3.5, 0), STONE_LIGHT),
			-- runes on its face
			block(Vector3.new(0.8, 0.8, 0.2), Vector3.new(-1.6, 2, -1.55), CURSE, true),
			block(Vector3.new(0.8, 0.8, 0.2), Vector3.new(1.6, 2, -1.55), CURSE, true),
			block(Vector3.new(0.5, 1.2, 0.2), Vector3.new(0, 2.1, -1.55), CURSE, true),
			-- the bowl the flame stands in
			block(Vector3.new(2.2, 0.6, 2.2), Vector3.new(0, 4.1, 0), STONE_LIGHT),
			-- two candle pillars at its back corners
			block(Vector3.new(0.8, 3.2, 0.8), Vector3.new(-3.7, 1.6, 0.9), STONE),
			block(Vector3.new(0.8, 3.2, 0.8), Vector3.new(3.7, 1.6, 0.9), STONE),
			block(Vector3.new(0.5, 0.5, 0.5), Vector3.new(-3.7, 3.45, 0.9), CURSE_LIGHT, true),
			block(Vector3.new(0.5, 0.5, 0.5), Vector3.new(3.7, 3.45, 0.9), CURSE_LIGHT, true),
		} :: { Block },
		--[[ The flame, which flickers, and flares when the curse is taken. ]]
		flame = {
			block(Vector3.new(1.6, 1.4, 1.6), Vector3.new(0, 5.1, 0), CURSE, true),
			block(Vector3.new(1, 1, 1), Vector3.new(0, 6.3, 0), CURSE_LIGHT, true),
			block(Vector3.new(0.5, 0.8, 0.5), Vector3.new(0, 7.2, 0), CURSE_PALE, true),
		} :: { Block },
		light = CURSE,
		pad = CURSE,
	},

	vault = {
		blocks = vaultBlocks,
		--[[ The chest's lid, hinged along its back top edge, and how far it
		     swings open. ]]
		lid = {
			block(Vector3.new(3.4, 0.9, 2.4), CHEST + Vector3.new(0, 2.25, 0), WOOD_DARK),
			block(Vector3.new(0.35, 0.94, 2.44), CHEST + Vector3.new(-1.05, 2.25, 0), GOLD),
			block(Vector3.new(0.35, 0.94, 2.44), CHEST + Vector3.new(1.05, 2.25, 0), GOLD),
		} :: { Block },
		hinge = CHEST + Vector3.new(0, 1.8, 1.2),
		openDegrees = 105,
		light = GOLD,
	},

	--[[ The curse: enemy health and damage, times these. ]]
	curse = { health = 1.5, damage = 1.3 },

	--[[ The pad in front of the wheel and the altar: where, how big, and
	     how close a player must stand to it. ]]
	pad = { offset = Vector3.new(0, 0.1, -5.2), size = Vector3.new(4, 0.2, 4), radius = 2.4 },
	--[[ Where the sign stands: high, and behind the model, so that from the
	     game's camera it shows above it rather than over the wheel's
	     pointer or the altar's flame (Studio, 2026-12-05). ]]
	signOffset = Vector3.new(0, 8, 4),

	--[[ How long a Waves level's special wave waits for players who walk
	     past it before the next wave comes. ]]
	waveWait = 18,
	--[[ And how long after everyone has used it. ]]
	doneWait = 2.5,
}

return SpecialRooms
