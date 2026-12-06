--!strict
--[[
	Every pet a player can own (owner, 2026-10-26: real hatching, two pets
	equipped), keyed by its `Config/PetModels` name: its name on screen, its
	rarity (docs/PETS-FOREST.md), and the egg it hatches from (`Config/Eggs`),
	or no egg at all for one benched to keep an egg down to eight.

	A pet is only hatchable once its model is in the game: `Util/EggRules`
	leaves out any pet with no `Config/PetModels` entry, so an egg whose pets
	are not imported yet shows as a silhouette.
]]

export type Pet = {
	name: string,
	rarity: string,
	--[[ The area it belongs to (a `Balance.Stages` `area`), egg or no egg:
	     the Dex lays its books out a page an area (`Util/DexBook`). ]]
	area: string,
	--[[ The egg it comes out of, or nil for a pet no egg holds: still
	     modelled and animated, simply not hatchable. ]]
	egg: string?,
}

local Pets: { [string]: Pet } = {
	Mosslet = { name = "MOSSLET", rarity = "Common", area = "MossyGlade", egg = "MossyEgg" },
	Babacorn = { name = "BABACORN", rarity = "Common", area = "MossyGlade", egg = "MossyEgg" },
	--[[ Eight pets to an egg, not twelve (owner, 2026-10-31: "the eggs from
	     now on will only have 8 pets each, 12 is too much"): a dozen made
	     each one's share too thin to feel and the hatchery's odds a wall of
	     numbers. The four benched from each egg are the second of its
	     doubled-up Common, Uncommon, Rare and Epic; both Legendaries and the
	     Mythic stay, so the top of the ladder is untouched.

	     They are benched, not deleted -- every one is still modelled and
	     animated, and comes back by putting its `egg` field back. ]]
	FernFrog = { name = "FERN FROG", rarity = "Common", area = "MossyGlade" },
	ToadstoolTot = { name = "TOADSTOOL TOT", rarity = "Uncommon", area = "MossyGlade" },
	MossbackSnail = {
		name = "MOSSBACK SNAIL",
		rarity = "Uncommon",
		area = "MossyGlade",
		egg = "MossyEgg",
	},
	FireflyBun = { name = "FIREFLY BUN", rarity = "Rare", area = "MossyGlade" },
	Stumpy = { name = "STUMPY", rarity = "Rare", area = "MossyGlade", egg = "MossyEgg" },
	GladeFox = { name = "GLADE FOX", rarity = "Epic", area = "MossyGlade", egg = "MossyEgg" },
	Hootmoss = { name = "HOOTMOSS", rarity = "Epic", area = "MossyGlade" },
	SlimePrince = {
		name = "SLIME PRINCE",
		rarity = "Legendary",
		area = "MossyGlade",
		egg = "MossyEgg",
	},
	EmberWilfPet = {
		name = "EMBER WILF",
		rarity = "Legendary",
		area = "MossyGlade",
		egg = "MossyEgg",
	},
	Glimmerhorn = { name = "GLIMMERHORN", rarity = "Mythic", area = "MossyGlade", egg = "MossyEgg" },
	-- Thornwood (docs/PETS-THORNWOOD.md): hatchable once imported
	BarkHoglet = {
		name = "BARK HOGLET",
		rarity = "Common",
		area = "Thornwood",
		egg = "ThornwoodEgg",
	},
	Burrball = { name = "BURRBALL", rarity = "Common", area = "Thornwood" },
	Budbulb = { name = "BUDBULB", rarity = "Common", area = "Thornwood" },
	--[[ Thornwood's Uncommon is the guard, not the healer (owner,
	     2026-10-31): the Thistle Mole's Thorn Shell is in and the Berry
	     Mouse is benched, so each egg holds one guard and a player always
	     has that option. It costs both eggs their healer, since the
	     Toadstool Tot is benched too. ]]
	BerryMouse = { name = "BERRY MOUSE", rarity = "Uncommon", area = "Thornwood" },
	ThistleMole = {
		name = "THISTLE MOLE",
		rarity = "Uncommon",
		area = "Thornwood",
		egg = "ThornwoodEgg",
	},
	BriarBeetle = {
		name = "BRIAR BEETLE",
		rarity = "Rare",
		area = "Thornwood",
		egg = "ThornwoodEgg",
	},
	--[[ The Berry Bat is a Common now, not a Rare (owner, 2026-10-31: "i
	     like the berry bat design so take the burrball out", then "make the
	     berry bat a common"). Dropping a Common for a Rare would have left
	     the egg with one Common carrying the whole 53.5% Common weight, so
	     the Bat moved rarity instead and the slots stay 2/1/1/1/2/1. The
	     Burrball is benched in its place. ]]
	BerryBat = { name = "BERRY BAT", rarity = "Common", area = "Thornwood", egg = "ThornwoodEgg" },
	BrambleBear = {
		name = "BRAMBLE BEAR",
		rarity = "Epic",
		area = "Thornwood",
		egg = "ThornwoodEgg",
	},
	BriarLynx = { name = "BRIAR LYNX", rarity = "Epic", area = "Thornwood" },
	BrambleWilf = {
		name = "BRAMBLE WILF",
		rarity = "Legendary",
		area = "Thornwood",
		egg = "ThornwoodEgg",
	},
	ThornPrincess = {
		name = "THORN PRINCESS",
		rarity = "Legendary",
		area = "Thornwood",
		egg = "ThornwoodEgg",
	},
	Thornwake = { name = "THORNWAKE", rarity = "Mythic", area = "Thornwood", egg = "ThornwoodEgg" },
	--[[ Drowned Village (docs/PETS-DROWNED.md), all eight since
	     2026-12-06 (owner: "build the drowned village and bogheart
	     content"), so the Drowned Egg holds them. Five are the owner's
	     Tripo meshes (their gaits in `Config/PetGaits`); the Dock Otter,
	     Reed Duck and Toll Prince are Claude Design models with their own
	     clips. ]]
	DockOtter = {
		name = "DOCK OTTER",
		rarity = "Common",
		area = "DrownedVillage",
		egg = "DrownedEgg",
	},
	ReedDuck = {
		name = "REED DUCK",
		rarity = "Common",
		area = "DrownedVillage",
		egg = "DrownedEgg",
	},
	SlateTurtle = {
		name = "SLATE TURTLE",
		rarity = "Uncommon",
		area = "DrownedVillage",
		egg = "DrownedEgg",
	},
	BuoyPuffer = {
		name = "BUOY PUFFER",
		rarity = "Rare",
		area = "DrownedVillage",
		egg = "DrownedEgg",
	},
	Inkpot = { name = "INKPOT", rarity = "Epic", area = "DrownedVillage", egg = "DrownedEgg" },
	TideWilf = {
		name = "TIDE WILF",
		rarity = "Legendary",
		area = "DrownedVillage",
		egg = "DrownedEgg",
	},
	TollPrince = {
		name = "TOLL PRINCE",
		rarity = "Legendary",
		area = "DrownedVillage",
		egg = "DrownedEgg",
	},
	AbyssJelly = {
		name = "ABYSS JELLY",
		rarity = "Mythic",
		area = "DrownedVillage",
		egg = "DrownedEgg",
	},
	--[[ Bogheart Caverns (docs/PETS-BOGHEART.md), all eight, modelled on
	     Tripo and imported 2026-11-06 (`Config/PetModels`), so the Bogheart
	     Egg holds the full eight. Their attacks and clips are in. ]]
	CaveCricket = {
		name = "CAVE CRICKET",
		rarity = "Common",
		area = "BogheartCaverns",
		egg = "BogheartEgg",
	},
	LichenGecko = {
		name = "LICHEN GECKO",
		rarity = "Common",
		area = "BogheartCaverns",
		egg = "BogheartEgg",
	},
	BogBeaver = {
		name = "BOG BEAVER",
		rarity = "Uncommon",
		area = "BogheartCaverns",
		egg = "BogheartEgg",
	},
	Lanternfin = {
		name = "LANTERNFIN",
		rarity = "Rare",
		area = "BogheartCaverns",
		egg = "BogheartEgg",
	},
	Olm = { name = "OLM", rarity = "Epic", area = "BogheartCaverns", egg = "BogheartEgg" },
	GlowcapWilf = {
		name = "GLOWCAP WILF",
		rarity = "Legendary",
		area = "BogheartCaverns",
		egg = "BogheartEgg",
	},
	Gulpling = {
		name = "GULPLING",
		rarity = "Legendary",
		area = "BogheartCaverns",
		egg = "BogheartEgg",
	},
	PrismLeviathan = {
		name = "PRISM LEVIATHAN",
		rarity = "Mythic",
		area = "BogheartCaverns",
		egg = "BogheartEgg",
	},
	--[[ The Windswept Cliffs (docs/WINDSWEPT-CLIFFS.md, 2026-11-26): eight,
	     the owner's rule, with the Gale Wilf, the Rocling (the Tempest Roc's
	     heir) and the Zephyr Whale among them. ]]
	WhistleMarmot = {
		name = "WHISTLE MARMOT",
		rarity = "Common",
		area = "WindsweptCliffs",
		egg = "WindsweptEgg",
	},
	CliffPuffin = {
		name = "CLIFF PUFFIN",
		rarity = "Common",
		area = "WindsweptCliffs",
		egg = "WindsweptEgg",
	},
	WoollyAlpaca = {
		name = "WOOLLY ALPACA",
		rarity = "Uncommon",
		area = "WindsweptCliffs",
		egg = "WindsweptEgg",
	},
	GaleGlider = {
		name = "GALE GLIDER",
		rarity = "Rare",
		area = "WindsweptCliffs",
		egg = "WindsweptEgg",
	},
	FlagtailPanda = {
		name = "FLAGTAIL PANDA",
		rarity = "Epic",
		area = "WindsweptCliffs",
		egg = "WindsweptEgg",
	},
	GaleWilf = {
		name = "GALE WILF",
		rarity = "Legendary",
		area = "WindsweptCliffs",
		egg = "WindsweptEgg",
	},
	Rocling = {
		name = "ROCLING",
		rarity = "Legendary",
		area = "WindsweptCliffs",
		egg = "WindsweptEgg",
	},
	ZephyrWhale = {
		name = "ZEPHYR WHALE",
		rarity = "Mythic",
		area = "WindsweptCliffs",
		egg = "WindsweptEgg",
	},
	--[[ Frostpeak Pass (docs/FROSTPEAK-PASS.md, 2026-11-28): eight, the
	     owner's rule, with the Frost Wilf, the Rimeling (Rimeheart's heir)
	     and the Aurora Drake among them. Out of their egg (no `egg` yet)
	     until their models and pictures are in. ]]
	SnowStoat = {
		name = "SNOW STOAT",
		rarity = "Common",
		area = "FrostpeakPass",
		egg = "FrostpeakEgg",
	},
	FloePup = { name = "FLOE PUP", rarity = "Common", area = "FrostpeakPass", egg = "FrostpeakEgg" },
	Snowbud = {
		name = "SNOWBUD",
		rarity = "Uncommon",
		area = "FrostpeakPass",
		egg = "FrostpeakEgg",
	},
	Tuskling = { name = "TUSKLING", rarity = "Rare", area = "FrostpeakPass", egg = "FrostpeakEgg" },
	MiniMammoth = {
		name = "MINI MAMMOTH",
		rarity = "Epic",
		area = "FrostpeakPass",
		egg = "FrostpeakEgg",
	},
	FrostWilf = {
		name = "FROST WILF",
		rarity = "Legendary",
		area = "FrostpeakPass",
		egg = "FrostpeakEgg",
	},
	Rimeling = {
		name = "RIMELING",
		rarity = "Legendary",
		area = "FrostpeakPass",
		egg = "FrostpeakEgg",
	},
	AuroraDrake = {
		name = "AURORA DRAKE",
		rarity = "Mythic",
		area = "FrostpeakPass",
		egg = "FrostpeakEgg",
	},
}

return table.freeze(Pets)
