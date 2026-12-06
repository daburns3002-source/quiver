--!strict
--[[
	Everything the game sells for Robux (owner, 2026-11-13: "Yes, build them").
	The prices are starting numbers, to tune after launch. The rules are
	`Util/StoreRules`; the server grants through `Server/Data/Purchases` (each
	receipt once, by `MarketplaceService.ProcessReceipt`) and checks passes in
	`Server/Data/Passes`; the STORE screen is `UI/RobuxStore`, opened by the +
	on the lobby's gem pill.

	**Developer products** can be bought again and again: the gem packs, the
	starter pack (once a player, offered once on the way back to the lobby
	from a win, `starterAfterWins`) and the revive (DEFEAT only, from
	`reviveFromRoom`). **Game passes** are permanent.

	**The revive is Robux only, never gems** (owner: "the revive should only be
	robux not diamonds and it should be 15"). The free revive is gone
	(`Balance.Revive.perStage` 0), so this is the only way back: once a run, on
	the DEFEAT screen, and the room the player fell in starts over with their
	build kept. In co-op it stands up only the buyer; the others sit that room
	out, as a teammate who bled out does, and are back for the next one.
	A revive bought when it can no longer be used (the run was restarted under
	the prompt) is kept in the save and spent on the next DEFEAT for free.

	**Never sold:** boss items, Starfall, boss badges. No energy and no
	timers. A product gives only gems, coins, eggs, crates, a revive, the
	Server Luck's time, a season's premium track or, in a class bundle
	alone, a class's Mythic (`tests/RobuxStore.spec` holds that). Mythics
	were never sold at all until the owner asked for the class bundles
	(2026-12-06: "there should be a mythic weapon bundle for each class as
	well that it a starter bundle for 99 robux", "a 1 time purchase").

	**The deals** (owner, 2026-12-06: "come up with cheap robux bundles",
	then "they need to scale with the farthest arena reached", then "Yes,
	build them"): five products under the cheapest gem pack's 49 Robux.
	Their gems are fixed; everything else follows the buyer's progress
	(`Util/BundleRules`): `bestEggs` and `bestCrates` are of the furthest
	area's egg and crate they have reached, as a free prize's are
	(`Util/PrizeRules`), and `eggCoins` is coins counted in that egg's
	price, so a bundle buys as many eggs in Frostpeak Pass as in the Mossy
	Glade. The Daily Deal is sold once a UTC day (`daily`). Eggs and crates
	are random, so those bundles are `paidRandom` and say their odds.

	**The class bundles** (same day): one for each class at 99 Robux, each
	bought once a player (`once`), giving that class's Mythic from the
	furthest area's crate the buyer has reached (`mythic`), gems and coins.
	The Mythic is fixed, not rolled, so they are not paid random items.

	**The Season Pass** (owner, 2026-11-18: 299 Robux) opens the premium
	track of the season running (`Config/Season`), saved for that season
	only, so it is a developer product, not a pass. Bought from the REWARDS
	screen's SEASON tab, never on the STORE's shelves; the server prompts it
	only while a season runs and the player has not bought it for that one
	(`Server/Data/Season`). It gives fixed things only, never random ones.

	`id` is the Creator Dashboard's number (universe 10772468005, "Archer Legends
	[TEST]", created 2026-11-14 with managed pricing off so these prices hold;
	the five deals and the four class bundles on 2026-12-06, the same way, at
	the owner's word: "Use the dashboard");
	a product or pass at 0 is shown but cannot be bought. What to create there:
	`docs/ROBUX-STORE.md`.
]]

export type Egg = { key: string, count: number }

export type Product = {
	--[[ The grant's name, saved nowhere: receipts are matched by `id`. ]]
	key: string,
	id: number,
	name: string,
	robux: number,
	description: string,
	gems: number?,
	coins: number?,
	eggs: { Egg }?,
	--[[ Once a player (the starter pack, a class bundle). ]]
	once: boolean?,
	--[[ Once a UTC day (the Daily Deal). ]]
	daily: boolean?,
	--[[ Eggs of the best egg the buyer has reached, and crates of the best
	     crate for the class they play (`Util/BundleRules`). ]]
	bestEggs: number?,
	bestCrates: number?,
	--[[ Coins worth this many of that best egg, at its price. ]]
	eggCoins: number?,
	--[[ The class whose Mythic it gives: the one in the furthest area's
	     crate the buyer has reached (`BundleRules.mythic`). ]]
	mythic: string?,
	--[[ The DEFEAT screen's revive: never on the STORE's shelves. ]]
	revive: boolean?,
	--[[ The season's premium track (`Config/Season`): never on the
	     STORE's shelves either, bought from the SEASON tab. ]]
	season: boolean?,
	--[[ What the STORE draws it as, and on which banner: "gem", "starter",
	     "deal" (DEALS), "class" (CLASS BUNDLES), "revive", "luck" or
	     "season". ]]
	art: string,
	--[[ Its own 2D icon (Codex), "" until uploaded; a gem pack is always the
	     one diamond (CLAUDE.md rule 15). ]]
	icon: string?,
	--[[ A word over the tile, for the packs worth the most. ]]
	flag: string?,
	--[[ Seconds of 2x egg luck for everyone in the server (the Server Luck,
	     `docs/LIVE-EVENTS.md`); another one adds the time. Never on the
	     STORE's shelves: the egg screen offers it. ]]
	serverLuck: number?,
	--[[ It touches random rewards (luck, or eggs): never offered to, and
	     refused for, a player PolicyService restricts paid random items for
	     (`Server/Data/Policy`, `StoreRules.canPrompt`, `StoreRules.shelf`,
	     `Purchases.offerStarter`). ]]
	paidRandom: boolean?,
}

export type Pass = {
	key: string,
	id: number,
	name: string,
	robux: number,
	description: string,
	--[[ The 2D icon (Codex, `assets/concepts/blocky/ui/robux/`, cut by
	     `assets/ui/robux/cutout.py`; owner-approved 2026-11-13). ]]
	icon: string,
	--[[ What owning it does, as numbers the rules read. ]]
	coinBonus: number?,
	petSlots: number?,
	dailyGems: number?,
	nameTag: boolean?,
}

local products: { Product } = {
	{
		key = "Gems120",
		id = 3731091948,
		name = "Handful of Gems",
		robux = 49,
		description = "120 gems.",
		gems = 120,
		art = "gem",
	},
	{
		key = "Gems325",
		id = 3731092230,
		name = "Pouch of Gems",
		robux = 99,
		description = "325 gems.",
		gems = 325,
		art = "gem",
	},
	{
		key = "Gems750",
		id = 3731092299,
		name = "Bag of Gems",
		robux = 199,
		description = "750 gems.",
		gems = 750,
		art = "gem",
		flag = "POPULAR",
	},
	{
		key = "Gems2300",
		id = 3731092363,
		name = "Chest of Gems",
		robux = 499,
		description = "2,300 gems.",
		gems = 2300,
		art = "gem",
	},
	{
		key = "Gems5500",
		id = 3731092429,
		name = "Vault of Gems",
		robux = 999,
		description = "5,500 gems.",
		gems = 5500,
		art = "gem",
		flag = "BEST VALUE",
	},
	{
		key = "StarterPack",
		id = 3731092480,
		name = "Starter Pack",
		robux = 99,
		description = "500 gems, 3 Mossy Eggs and 2,000 coins. Once per player.",
		gems = 500,
		coins = 2000,
		eggs = { { key = "MossyEgg", count = 3 } },
		once = true,
		--[[ Its eggs are random and bought with Robux: never offered to, and
		     refused for, a player PolicyService restricts paid random items
		     for, and their odds are on ODDS before it is bought (owner,
		     2026-11-19: "Yes to all three"; `UI/EggOdds`). ]]
		paidRandom = true,
		art = "starter",
		icon = "rbxassetid://127186255327342",
	},
	{
		key = "DailyDeal",
		id = 3740892206,
		name = "Daily Deal",
		robux = 19,
		description = "40 gems and coins for 2 of your best egg. Once a day.",
		gems = 40,
		eggCoins = 2,
		daily = true,
		art = "deal",
		flag = "DAILY",
	},
	{
		key = "CoinSack",
		id = 3740892540,
		name = "Coin Sack",
		robux = 25,
		description = "Coins for 3 of your best egg.",
		eggCoins = 3,
		art = "deal",
	},
	{
		key = "EggPack",
		id = 3740892813,
		name = "Egg Pack",
		robux = 29,
		description = "4 of your best egg, hatched on the spot.",
		bestEggs = 4,
		paidRandom = true,
		art = "deal",
	},
	{
		key = "CratePack",
		id = 3740892891,
		name = "Crate Pack",
		robux = 29,
		description = "4 of your best crate for the class you play, opened on the spot.",
		bestCrates = 4,
		paidRandom = true,
		art = "deal",
	},
	{
		key = "HunterBundle",
		id = 3740892959,
		name = "Hunter's Bundle",
		robux = 39,
		description = "60 gems, 2 of your best egg, 2 of your best crate and coins for 1 more egg.",
		gems = 60,
		bestEggs = 2,
		bestCrates = 2,
		eggCoins = 1,
		paidRandom = true,
		art = "deal",
		-- the starter pack's banner already says BEST DEAL
		flag = "HOT",
	},
	{
		key = "RangerBundle",
		id = 3740893289,
		name = "Ranger Bundle",
		robux = 99,
		description = "The Ranger's Mythic bow from your furthest area, 150 gems and coins for 3 eggs. Once per player.",
		mythic = "Ranger",
		gems = 150,
		eggCoins = 3,
		once = true,
		art = "class",
	},
	{
		key = "ArcanistBundle",
		id = 3740893353,
		name = "Arcanist Bundle",
		robux = 99,
		description = "The Arcanist's Mythic staff from your furthest area, 150 gems and coins for 3 eggs. Once per player.",
		mythic = "Arcanist",
		gems = 150,
		eggCoins = 3,
		once = true,
		art = "class",
	},
	{
		key = "WardenBundle",
		id = 3740893411,
		name = "Warden Bundle",
		robux = 99,
		description = "The Warden's Mythic blade from your furthest area, 150 gems and coins for 3 eggs. Once per player.",
		mythic = "Warden",
		gems = 150,
		eggCoins = 3,
		once = true,
		art = "class",
	},
	{
		key = "AssassinBundle",
		id = 3740893475,
		name = "Assassin Bundle",
		robux = 99,
		description = "The Assassin's Mythic daggers from your furthest area, 150 gems and coins for 3 eggs. Once per player.",
		mythic = "Assassin",
		gems = 150,
		eggCoins = 3,
		once = true,
		art = "class",
	},
	{
		key = "Revive",
		id = 3731092534,
		name = "Revive",
		robux = 15,
		description = "Back into the room you fell in, with your build. Once per run.",
		revive = true,
		art = "revive",
		icon = "rbxassetid://79041273355190",
	},
	{
		key = "ServerLuck",
		id = 3733414190,
		name = "Server Luck",
		robux = 49,
		description = "2x egg luck for everyone in the server for 15 minutes. Buy again to add time.",
		serverLuck = 15 * 60,
		paidRandom = true,
		art = "luck",
		-- Codex's lucky egg (`assets/ui/robux/icons/ServerLuck.png`), also the banner's luck picture
		icon = "rbxassetid://86009941468388",
	},
	{
		key = "SeasonPass",
		-- created 2026-11-19 at the owner's word, managed pricing off
		id = 3733524465,
		name = "Season Pass",
		robux = 299,
		description = "This season's premium track: gems, coins, its trail and its title. This season only.",
		season = true,
		art = "season",
		-- the Wish Ribbon's picture (`assets/ui/robux/dashboard/SeasonPass.png`)
		icon = "rbxassetid://81835227744691",
	},
}

local passes: { Pass } = {
	{
		key = "DoubleCoins",
		id = 2089910820,
		name = "2x Coins",
		robux = 199,
		description = "Double the coins from every kill and every clear.",
		icon = "rbxassetid://71089485757551",
		coinBonus = 1,
	},
	{
		key = "PetSlot",
		id = 2089742794,
		name = "Extra Pet Slot",
		robux = 249,
		description = "A third pet slot: take three pets into every run.",
		icon = "rbxassetid://86275051898179",
		petSlots = 1,
	},
	{
		key = "VIP",
		id = 2089826773,
		name = "VIP",
		robux = 399,
		description = "A gold name tag, 10% more coins and 25 gems every day.",
		icon = "rbxassetid://81851812963940",
		coinBonus = 0.1,
		dailyGems = 25,
		nameTag = true,
	},
}

return table.freeze({
	products = table.freeze(products),
	passes = table.freeze(passes),
	--[[ Pet slots without the Extra Pet Slot pass (`Config/Eggs.slots` has
	     room for the pass's one more). ]]
	petSlots = 2,
	--[[ Seconds the run holds TRY AGAIN for a revive's prompt to be answered
	     (co-op: a teammate's press must not restart the run under it). ]]
	reviveHold = 30,
	--[[ The first room, wave or floor of a run a revive is sold in (owner,
	     2026-11-14, after the kid playtest: dead 11 seconds into 1-2 with a
	     price over DEFEAT, "Build top 5"). Before it there is nothing to
	     save yet and TRY AGAIN costs seconds; a revive already held can
	     still be used. ]]
	reviveFromRoom = 4,
	--[[ Levels a player has won before the starter pack's one offer, made
	     as they go back to the lobby from a win and never over NEXT LEVEL
	     (same day: it came 36 seconds before that death, answering the
	     first win's NEXT LEVEL with a price). ]]
	starterAfterWins = 2,
	--[[ The receipts a save keeps, newest last: a retry of anything older is
	     long past (Roblox retries a receipt until it is granted). ]]
	receiptsKept = 100,
	--[[ The Player attribute a pass's ownership is shown on, for the screens
	     (`"Pass" .. key`); the server reads its own table, never this. ]]
	passAttribute = "Pass",
	--[[ The Player attribute that says PolicyService restricts paid random
	     items for this player (`Server/Data/Policy`): true until the answer
	     is in, false once it says they are not. ]]
	paidRandomAttribute = "PaidRandomRestricted",
	--[[ The VIP name tag's gold. ]]
	vipGold = Color3.fromRGB(255, 205, 64),
})
