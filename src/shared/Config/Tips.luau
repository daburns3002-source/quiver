--!strict
--[[
	First-time tips (owner, 2026-11-13: "there should be a tutorial for
	everything new that the player has not done yet. if they have already
	seen that certain tutorial tip then dont play it anymore").

	One short tip for each thing a player meets for the first time, shown
	once ever: the moment it is on screen the server writes it down
	(`Remotes.TipSeen`, `SaveSchema` v13 `tipsSeen`) and `Util/TipRules.due`
	never lets it show again. `UI/FirstTips` draws them on the loading tip's
	plate (`Util/TipPlate`), one at a time. Since 2026-11-14 a tip is up for
	`showFor` seconds and goes by itself, holding nothing (owner, after the
	kid playtest counted 13 tips that each stopped the game for an OK:
	"Build top 5"); only a tip marked `hold` still waits for OK and holds
	the run, and those are the two that explain a choice already on a
	stopped screen (class select, the draft's REROLL).

	A key is saved, so never rename one; drop a tip by removing it. `[..]`
	marks a button or control and `*..*` an action, as in the tutorial's
	prompts (`Util/PromptText`). `tests/Tips.spec` holds every tip short
	and well marked.

	What already teaches itself is not repeated here: the tutorial (moving,
	shooting, the crystals, the dash, the gate, the first card draft), the
	NEW ENEMY! card, the story beats, a first badge's pop-up and the
	Hatchery pointer.
]]

local Tips = {}

export type Tip = {
	--[[ The words, at most `Tips.maxLength` read. ]]
	text: string,
	--[[ Stays until OK and holds the run meanwhile (`TipRules.holds`).
	     Nil: it goes by itself after `Tips.showFor`. ]]
	hold: boolean?,
}

--[[ The longest a tip may read (its marks dropped), so it fits two lines
     on an upright phone. ]]
Tips.maxLength = 84

--[[ Seconds a tip is on screen before it goes by itself; OK sends it
     away sooner. Long enough to read `maxLength` letters once. ]]
Tips.showFor = 6
--[[ A `hold` tip stays until OK and holds the run meanwhile (owner,
     2026-11-13: "pause the game and have an ok button to dismiss the tip
     and resume the game"); the server lets the run go after `holdMax`
     seconds even without OK. ]]
Tips.holdMax = 60
--[[ Seconds of quiet after a tip has gone before the next may come up
     (owner, 2026-11-14: "there needs to be spacing between them, so
     everything isnt just popping up one after another"; it was 0.6, which
     read as one tip turning into the next). Longer than a tip is up, so
     the screen is clear more than it is covered. A `hold` tip explains a
     screen that is stopped and waiting, so it only waits `holdGap`
     (`TipRules.spaced`). ]]
Tips.gap = 10
Tips.holdGap = 0.6
--[[ Seconds a tip asked for may wait to be shown before it is let go, to
     be asked again the next time its thing happens. Longer than a tip's
     turn and the quiet after it (`showFor` + `gap`), so one asked for as
     another comes up still shows when the quiet ends (seen in Studio,
     2026-11-14: at 12 s the REWARDS tip gave up while the screen it
     explains was still open). ]]
Tips.patience = 20

Tips.tips = {
	-- the lobby's stations, the first time each screen opens (`UI/StationScreen`)
	Blacksmith = {
		text = "[OPEN] a crate for a random weapon, or buy one outright in the [STORE].",
	},
	EggHatchery = {
		text = "[HATCH] eggs for pets. Your pets *fight beside you* in every run.",
	},
	GearStation = {
		text = "Pick your weapon and up to two pets. Three of a tier [MERGE] into the next.",
	},
	DexHall = {
		text = "Every enemy, weapon and pet you find goes in the Dex, and each new one *pays gems*.",
	},
	Rewards = {
		text = "Come back every day for a gift, and finish quests to [CLAIM] more.",
	},
	Badges = {
		text = "Beat an area's boss to *win its badge* for this case.",
	},
	-- the lobby's other screens
	Portal = {
		text = "Pick a level and press [PLAY]. *Win it* to open the next one.",
	},
	SoulstoneShop = {
		text = "Soulstones come from Endless runs. Spend them here on eggs and crates.",
	},
	-- the Robux store (`UI/RobuxStore`), opened by the + on the gem pill
	Store = {
		text = "Gems, passes and packs for Robux. Gems are also *earned by playing*.",
	},
	-- the class select screen (`UI/ClassScreen`), while it is up
	ClassSelect = {
		text = "Each class *fights its own way*. Tap a card, pick [BOY] or [GIRL], then [CHOOSE].",
		hold = true,
	},
	-- what the profile says is new, shown in the lobby
	FirstPet = {
		text = "Your pets *fight beside you* in runs. Choose who comes along at [GEAR].",
	},
	NewWeapon = {
		text = "A new weapon! Equip it at [GEAR]. Each class holds its own kind.",
	},
	Merge = {
		text = "You have three of one tier! [MERGE] them at [GEAR] for a stronger one.",
	},
	Gems = {
		text = "Gems buy weapons in the Blacksmith's [STORE].",
	},
	BossItem = {
		text = "Boss items and coins buy *Legendary weapons* at the Blacksmith.",
	},
	-- in a run
	Boss = {
		text = "A boss! Watch for its *warnings* and [DASH] out of the way.",
	},
	Reroll = {
		text = "Not keen on these cards? [REROLL] deals a new hand, a few times a run.",
		hold = true,
	},
	NewArea = {
		text = "A new area! New enemies, a new boss, and *new pets and weapons* to find.",
	},
	Defeat = {
		text = "Every coin you picked up is *yours to keep*. Grow stronger and try again!",
	},
	EndlessCheckpoint = {
		text = "Take a gift and *push deeper*, or [BANK & LEAVE] with your Soulstones.",
	},
	--[[ The Endless guide, once King Bloblin has fallen: not a plate but a
	     three-page card (`Config/EndlessGuide`, `UI/EndlessGuide`), kept
	     here so the one rule and the save's `tipsSeen` show it once ever.
	     These words are its short form and are not drawn. ]]
	EndlessGuide = {
		text = "Endless is open! *Follow the gold path* to the gate east of the fountain.",
	},
} :: { [string]: Tip }

return Tips
