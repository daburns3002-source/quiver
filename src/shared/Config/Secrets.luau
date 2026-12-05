--!strict
--[[
	The secrets (owner, 2026-12-05: "i want a bunch of secrets as well", and
	every one of the eight offered picked, with the SECRETS count, the title
	and the trail). Rare and found by playing, never explained: nothing in
	the game names one until it is found. Their rules are `Util/SecretRules`,
	the save's found set `SaveSchema.secrets` (version 32), the finding and
	paying `Data/Secrets`, the run's four `Run/Secrets` and the lobby's four
	`Run/LobbySecrets`; their look on screen is `Fx/SecretsFx`.

	In a run, rolled for each fight as it starts (`SecretRules.roll`), in a
	campaign level or an Endless floor, never the tutorial, a boss fight or
	the sandbox:
	- the Golden Bloblin: as a fight is won, a gold slime pops up and runs
	  for it; caught before it gets away, it bursts into gems;
	- a cracked rock: a rock with glowing cracks on the open floor, which
	  crumbles after a few hits and spills a chest's coins and gems;
	- a hidden chest: a little chest tucked against a side wall under the
	  edge's plants, burst open by a couple of hits;
	  both stand still and are struck like enemies, but are a target only
	  for a player who walks up to them (`EnemyConfig.near`), so nobody's
	  aim turns to them from across the room; a stray shot still lands;
	- a gold rush: every enemy in the fight comes out gold and pays three
	  times its coins.
	In the lobby, always there (`lobby` below):
	- a code carved low on the terrace's wall, typed in CODES;
	- a stone button at the foot of a ruined column, stepped on once a day;
	- a little Bloblin hiding behind the Dex Hall, touched once;
	- the fountain's wish: three laps round its rim one way, once a day.

	Finding one the first time pays `firstFind` gems and says SECRET FOUND!
	with the count; finding all of them gives the SECRET KEEPER title (worn
	at once) and the Lost Keys trail. The count is on a stone tablet by the
	Dex Hall, the found ones named and the rest ???.
]]

local Balance = require(script.Parent.Balance)

export type Secret = {
	--[[ Its name on the tablet once found. ]]
	name: string,
	--[[ "Run" or "Lobby": where it is found. ]]
	place: string,
}

--[[ The Golden Bloblin's own enemy (`EnemyConfig.secret` "Flee"): it never
     attacks, runs from the nearest player, is not counted in the fight
     (its room is already won), has no NEW ENEMY! screen and no Dex entry,
     and gives no XP; `Run/Secrets` pays its gems. Its body is
     `EnemyDesigns.GoldenBloblin`, its hop `Balance.SlimeHop.kinds`. ]]
local bloblin: Balance.EnemyConfig = {
	displayName = "GoldenBloblin",
	turnRate = 720,
	--[[ Five arrows at the start; the area's health scale on top. ]]
	health = 500,
	--[[ Below the player's 13.5, so it can be run down, above every
	     slime's, so it has to be. ]]
	moveSpeed = 11,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 99,
	knockback = 2,
	hitboxSize = Vector3.new(2.8, 2.6, 2.8),
	color = Color3.fromRGB(255, 196, 40),
	xpReward = 0,
	shot = nil,
	secret = "Flee",
}

--[[ The cracked rock and the hidden chest, "Still" secrets: struck as
     enemies are, a target only within `near` studs of a player. Their
     health is the area's scaled as an enemy's is; four arrows and two at
     the start. Bodies `EnemyDesigns.CrackedRock` and `.SecretChest`. ]]
local rock: Balance.EnemyConfig = {
	displayName = "CrackedRock",
	turnRate = 0,
	health = 400,
	moveSpeed = 0,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 99,
	knockback = 0,
	hitboxSize = Vector3.new(3.6, 3, 3.6),
	color = Color3.fromRGB(128, 122, 116),
	xpReward = 0,
	shot = nil,
	secret = "Still",
	near = 9,
}

local chest: Balance.EnemyConfig = {
	displayName = "SecretChest",
	turnRate = 0,
	health = 200,
	moveSpeed = 0,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 99,
	knockback = 0,
	hitboxSize = Vector3.new(2.4, 2, 1.8),
	color = Color3.fromRGB(150, 96, 48),
	xpReward = 0,
	shot = nil,
	secret = "Still",
	near = 7,
}

local Secrets = {
	--[[ The tablet's order, and every secret there is. ]]
	order = {
		"GoldenBloblin",
		"CrackedRock",
		"HiddenChest",
		"GoldRush",
		"CarvedCode",
		"HiddenButton",
		"Stowaway",
		"FountainWish",
	} :: { string },

	secrets = {
		GoldenBloblin = { name = "GOLDEN BLOBLIN", place = "Run" },
		CrackedRock = { name = "CRACKED ROCK", place = "Run" },
		HiddenChest = { name = "HIDDEN CHEST", place = "Run" },
		GoldRush = { name = "GOLD RUSH", place = "Run" },
		CarvedCode = { name = "CARVED CODE", place = "Lobby" },
		HiddenButton = { name = "HIDDEN BUTTON", place = "Lobby" },
		Stowaway = { name = "DEX STOWAWAY", place = "Lobby" },
		FountainWish = { name = "FOUNTAIN WISH", place = "Lobby" },
	} :: { [string]: Secret },

	--[[ Gems the first time each one is found, once ever. ]]
	firstFind = 20,

	--[[ For finding every one: the title (`Config/Season.titles`) and the
	     trail (`Config/Trails`, earn "Secret"). ]]
	title = "SecretKeeper",
	trail = "LostKeys",

	--[[ A fight's chances, each its own roll (`SecretRules.roll`): a rock
	     or a chest (never both), the gold rush, and the Golden Bloblin as
	     the fight is won. ]]
	chances = {
		rock = 0.09,
		chest = 0.07,
		rush = 0.025,
		bloblin = 0.03,
	},

	bloblin = bloblin,
	--[[ The secrets that are enemies, for the specs that know every enemy
	     (`EnemyDesigns.spec`, `ResidueSpray.spec`). ]]
	enemies = { bloblin, rock, chest },
	--[[ Seconds it runs (while the world runs) before it gets away, and
	     the gems each player in the run gets when it is caught. ]]
	bloblinEscape = 8,
	bloblinGems = 10,

	--[[ The cracked rock: its enemy, and how far it stands from cover, the
	     spawn and the door, and how far in from the walls. ]]
	rock = rock,
	rockClear = 3.5,
	--[[ The hidden chest: its enemy, how far in from its side wall, and
	     where along the wall (a share of the way from the door's end,
	     -1, to the spawn's, 1). ]]
	chest = chest,
	chestIn = 1.6,
	chestAlong = NumberRange.new(-0.7, 0.3),
	--[[ What a crumbled rock's chest and the hidden chest pay each player:
	     a share of the area's clear coins, and gems. ]]
	rockPrize = { clearShare = 0.6, gems = 5 },
	chestPrize = { clearShare = 0.4, gems = 8 },
	--[[ A gold rush pays this many times a kill's coins in all: the kill's
	     own and the rest as the fight is won. ]]
	rushCoins = 3,
	--[[ The gold enemies' colour, mixed into their tinted parts. ]]
	rushTint = Color3.fromRGB(255, 200, 50),
	rushMix = 0.7,

	lobby = {
		--[[ The code (the word is the server's, `Data/CodeList`, marked
		     `secret`); its pixels, studs, and how high off the floor. ]]
		codePixel = 0.32,
		codeLift = 1.1,
		--[[ The stone button: how near a player's feet must come to step
		     on it, and its daily coins. ]]
		buttonReach = 1.6,
		buttonCoins = 300,
		--[[ The stowaway: how near a player must come. ]]
		stowawayReach = 4,
		--[[ The fountain's wish: laps round the rim one way, in a band this
		     many studs out from the basin's edge, and its daily coins. ]]
		wishLaps = 3,
		wishBand = 7,
		wishCoins = 200,
	},
}

return table.freeze(Secrets)
