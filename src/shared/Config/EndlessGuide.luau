--!strict
--[[
	The Endless guide (owner, 2026-12-07: "make sure that there is a
	tutorial telling the player what endless is after they beat area 1.
	showing them how to get there, how the mode works, and about the shop
	as well").

	The Endless gate is open from the first join (owner, 2026-12-09: "you
	shouldnt have to beat area 1 first"); the guide still waits for King
	Bloblin's fall. The next time the player stands in the lobby after it a
	card comes up, once ever, with three pages: where the gate is, how the
	mode works, and what Soulstones buy. When it closes a gold path runs
	from the player to the gate (`Fx/EndlessPointer`), until they reach it.

	It is one of the first-time tips (`Config/Tips`, key `tip`), so the
	save's `tipsSeen` remembers it and `UI/FirstTips` decides when the
	lobby is free for it; `UI/EndlessGuide` draws it. A page's words use
	the tips' marks (`Util/PromptText`: `[..]` a button, `*..*` an action);
	`{draft}` and `{boss}` are filled from `Balance.Endless`
	(`Util/EndlessGuideRules.pages`), so the card cannot disagree with the
	mode. `tests/EndlessGuide.spec` holds every page short and well marked.
]]

export type Page = {
	--[[ The page's heading and its words. ]]
	title: string,
	words: string,
}

local EndlessGuide = {
	--[[ Its key in `Config/Tips`: saved, so never rename it. ]]
	tip = "EndlessGuide",
	heading = "ENDLESS IS OPEN!",
	pages = {
		{
			title = "THE RIFT GATE",
			words = "The Endless gate glows east of the fountain. *Follow the gold path* to it and press [PLAY].",
		},
		{
			title = "HOW IT WORKS",
			words = "The floors never end and each one is harder. *Pick a card* every {draft} floors. A boss waits every {boss}: beat it, then take a gift and *push deeper* or [BANK & LEAVE].",
		},
		{
			title = "SOULSTONES",
			words = "Every boss floor pays Soulstones, and they stay yours even if you fall. Spend them on eggs, crates and gear sets in the [SOUL SHOP] on the gate's screen.",
		},
	} :: { Page },
	--[[ The button on every page but the last, and on the last. ]]
	next = "NEXT",
	done = "LET'S GO!",
	--[[ The longest a page's words may read (marks dropped), so they fit
	     the card in four lines on an upright phone. ]]
	maxLength = 170,

	--[[ The gold path to the gate after the card closes: the words under
	     its arrow, how high over the gate's mouth the arrow's tip bobs, how
	     near the player comes before it goes (studs), and the longest it
	     stays (seconds). ]]
	pointer = {
		words = "ENDLESS",
		height = 30,
		reach = 16,
		seconds = 120,
	},
}

return EndlessGuide
