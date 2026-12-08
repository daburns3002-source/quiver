--!strict
--[[
	Mini bosses: one in the middle of every area (owner, 2026-12-06, "All of
	them", of five ways to make the game more fun: "something new in the
	middle of each area"; the kid playtest guessed players drift away around
	1-3 and 1-4 from sameness).

	The last room of an area's middle level, the heart fight in the boss's
	arena, is led by a mini boss. In areas 1 to 4 it stands where the first
	of an enemy the player already knows would have (`kind`). Since
	2026-12-08 (owner, 2026-12-07: "Own models") that one is spawned as a
	mini boss with a model, clips and attacks of its own (`as`, a
	`Balance.Benched` archetype: the Mossmaul, the Rowback, the Gloomwing).
	Without an `as` it is still a giant of the enemy itself: bigger, much
	tougher, a little slower, hitting harder, and paying several kills' XP
	when it falls, its body the enemy's own model fitted to a bigger box
	(`EnemyModel.importedDesign`), as the Daily Run's GIANTS are (Thornwood's
	Bramble Boar, until the Thornhusk is in). The Windswept Cliffs and
	Frostpeak Pass
	already had an elite of their own there (the Storm Roc, the Glacier
	Golem): those are marked as the mini boss and left as they are (`own`).

	A gold MINI BOSS plate stands over it (`Fx/EnemyHealthBars`), the HUD
	names the room, and a toast says so as the room opens. It is an
	ordinary enemy otherwise: it flashes and is knocked back, it is no
	`boss`, so the boss's free retry (`Util/BossRetry`) does not cover it.

	`Util/MiniBossRules` reads this; `tests/MiniBoss.spec` holds it to the
	levels as they are built.
]]

export type Spec = {
	--[[ The enemy's `EnemyConfig.displayName`. ]]
	kind: string,
	--[[ The mini boss it is spawned as, a `Balance.Benched` key: its own
	     archetype, numbers and all, so nothing below grows it. ]]
	as: string?,
	--[[ Times its health. ]]
	health: number?,
	--[[ The area's own elite: marked, not grown. ]]
	own: boolean?,
}

local levels: { [string]: Spec } = {
	-- about a third of the area's boss each (6000 to 6800)
	["1-3"] = { kind = "BroodSlime", as = "Mossmaul" },
	["2-3"] = { kind = "BrambleBoar", health = 7 },
	["3-4"] = { kind = "DrownedZombie", as = "Rowback" },
	["4-5"] = { kind = "Shellback", as = "Gloomwing" },
	["5-5"] = { kind = "StormRoc", own = true },
	["6-5"] = { kind = "GlacierGolem", own = true },
}

local MiniBosses = {
	levels = levels,
	--[[ A giant's body, speed, damage and XP, times the enemy's own. The
	     Daily Run's GIANTS are 1.8 across (`Config/Daily.giant`). ]]
	size = 1.6,
	speed = 0.9,
	damage = 1.2,
	xp = 4,
	--[[ The model attribute the clients read for the plate. ]]
	ATTRIBUTE = "MiniBoss",
	plate = "MINI BOSS",
	-- beside the HUD's room counter, as Endless names its own
	label = "Mini-Boss",
	-- the toast as the room opens
	line = "MINI BOSS!",
}

return table.freeze(MiniBosses)
