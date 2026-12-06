--!strict
--[[
	The Daily Run (owner, 2026-12-05: "add the daily run with a twist too",
	then "Build as proposed"): one run a day, the same for every player, with
	a twist rule and its own board. `docs/DAILY.md` has the whole of it;
	`Util/DailyRules` the rules, `Run/DailyRun` the board and the reward.

	A day runs from 00:00 UTC to the next. Its date picks the area (one of
	the built six, `Balance.Stages` entries with `daily`), the rooms from that
	area's levels, the twist and the order cards are dealt in. Starting
	numbers, as the shop's prices are.
]]

export type Twist = {
	--[[ The key the Workspace's `DailyTwist` attribute carries and the code
	     asks after (`Util/DailyTwist`). ]]
	key: string,
	--[[ As the PLAY card and the run's banner print it. ]]
	name: string,
	--[[ One line saying what it does. ]]
	line: string,
}

export type Prize = { gems: number, coins: number }

return table.freeze({
	--[[ The day's ten twists, one a day, never yesterday's again
	     (`DailyRules.twistOf`). The numbers each one uses are below them. ]]
	twists = {
		{ key = "Fast", name = "FAST FORWARD", line = "YOU, ENEMIES AND SHOTS MOVE 1.5X FASTER" },
		{
			key = "Glass",
			name = "GLASS CANNON",
			line = "ONE HIT KILLS YOU, BUT YOU DEAL 3X DAMAGE",
		},
		{ key = "OneCard", name = "NO CHOICE", line = "EVERY LEVEL-UP GIVES ONE CARD, NO PICK" },
		{
			key = "Double",
			name = "DOUBLE TROUBLE",
			line = "TWICE THE ENEMIES, TWICE THE COINS AND XP",
		},
		{ key = "Mythic", name = "MYTHIC LOAN", line = "START WITH A MYTHIC WEAPON, FOR THIS RUN" },
		{ key = "Giants", name = "GIANTS", line = "ENEMIES ARE HUGE, TOUGHER AND A LITTLE SLOWER" },
		{ key = "LoneWolf", name = "LONE WOLF", line = "NO PETS IN THIS RUN" },
		{ key = "Lucky", name = "LUCKY DRAFT", line = "EVERY DRAFT HOLDS A LEGENDARY OR MYTHIC" },
		{
			key = "HeadStart",
			name = "HEAD START",
			line = "START WITH THREE CARDS, THE SAME FOR EVERYONE",
		},
		{
			key = "Bloodthirst",
			name = "BLOODTHIRST",
			line = "NO HEALING, BUT EVERY KILL HEALS YOU A LITTLE",
		},
	} :: { Twist },

	--[[ FAST FORWARD: the player's walk, attacks and shots, and every
	     enemy's walk, attacks and shots, this much faster. ]]
	fast = 1.5,
	--[[ GLASS CANNON: the player's damage, and any hit taken is all of
	     their health. ]]
	glassDamage = 3,
	--[[ NO CHOICE: cards in a hand, and no redeals. ]]
	oneCard = 1,
	--[[ DOUBLE TROUBLE: enemies in a fight. The kills pay their own coins
	     and XP, so twice the enemies is twice the coins and XP. ]]
	double = 2,
	--[[ GIANTS: an ordinary enemy's size, health and walk; a boss grows
	     less, since its moves are measured for its own body. ]]
	giant = { size = 1.8, bossSize = 1.25, health = 1.5, speed = 0.85 },
	--[[ LUCKY DRAFT: the rarities one card in every hand is drawn from. ]]
	lucky = { "Legendary", "Mythic" },
	--[[ HEAD START: cards dealt before the first room, the day's own. ]]
	headStart = 3,
	--[[ BLOODTHIRST: a kill heals this share of the player's most health. ]]
	bloodthirst = 0.03,

	--[[ The areas by the number their weapons carry (`WeaponStats` `area`):
	     MYTHIC LOAN lends the day's area's Mythic. ]]
	areaOrder = {
		"MossyGlade",
		"Thornwood",
		"DrownedVillage",
		"BogheartCaverns",
		"WindsweptCliffs",
		"FrostpeakPass",
	},

	--[[ A day's run: `fights` fight rooms from the area's levels, the area's
	     Angel after `angelAfter` of them, then its boss. ]]
	fights = 10,
	angelAfter = 5,

	--[[ Paid once a UTC day, for the first clear of that day's run: these,
	     and an egg one day and a weapon crate the next, the best open to
	     the player (`RewardRules.bonusKind`, as the quests' chest). ]]
	prize = { gems = 30, coins = 1500 } :: Prize,

	--[[ The day's board: an OrderedDataStore scoped by the day's date
	     ("2026-12-05"), so every day is its own board and an old one is
	     never rewritten. The value is `DailyRules.score`: the rooms
	     cleared, with the time it took breaking a tie. The board itself is
	     not built in the lobby since 2026-12-06 (two boards only);
	     `DailyRun.attach` still draws with the words below. ]]
	storeName = "DailyRun_v1",
	heading = "TODAY'S RUNNERS",
	columns = { rank = 0.11, name = 0.43, rooms = 0.26, time = 0.2 },
	colors = {
		heading = Color3.fromRGB(255, 150, 70),
		countdown = Color3.fromRGB(120, 214, 220),
		time = Color3.fromRGB(170, 176, 196),
		--[[ The PLAY card's own: a warm sunrise orange. ]]
		card = Color3.fromRGB(255, 150, 70),
	},
	--[[ The Workspace attributes a run publishes for both sides: the day
	     being played and its twist's key (`Util/DailyTwist`). ]]
	dayAttribute = "DailyDay",
	twistAttribute = "DailyTwist",
	--[[ The Workspace attributes the lobby's server publishes for the PLAY
	     card: the day it reckons it is, and Studio's clock shift
	     (`Run/DailyRun`, `Remotes.DebugDaily`). ]]
	todayAttribute = "DailyToday",
	shiftAttribute = "DailyShift",
	--[[ The Player attribute that says the day they last cleared, for the
	     PLAY card's tick (`UI/AreaScreen`). ]]
	clearedAttribute = "DailyCleared",
})
