--!strict
--[[
	The lobby HUD's sizes on a touch layout (a phone, or any screen held
	upright), in points (Fable's loop review item 3, owner-approved
	2026-11-11): PLAY across the bottom (`UI/LobbyHud`) and the station
	button just above it (`UI/StationScreen`), each a finger's target, the
	pair standing under the phone's JUMP button (`Input/LobbyButtons`, at
	`UI/HudLayout`'s lifted dash corner). `tests/LobbyHud.spec` pins both.
]]

local LobbyHud = {
	-- kept clear at the screen's edges
	gutter = 16,
	playHeight = 64,
	stationHeight = 60,
	-- between PLAY and the station button
	stackGap = 10,
	-- the widest a bar grows, on a phone held sideways
	barWidth = 520,
	-- the smallest a button may be for a finger
	minTouch = 56,
	--[[ The coin and gem pills' height, pinned to the top. ]]
	pillHeight = 44,
	--[[ The bottom bar on a touch layout (`Util/LobbyBarRules`, owner,
	     2026-12-02): REWARDS, BADGES, PLAY, PARTY, SETTINGS in one row. ]]
	bar = table.freeze({
		-- kept clear at the screen's sides and under the bar
		edge = 8,
		bottom = 8,
		-- the widest the row grows, on a wide touch screen
		maxWidth = 520,
		-- between two buttons of the row, and on the narrowest phones
		gap = 6,
		narrowGap = 4,
		-- a round button: its disc, its word under it and the gap between
		disc = 52,
		word = 15,
		wordGap = 2,
		--[[ The gift's clock over REWARDS (`Util/PlaytimeRules`): its height,
		     and how far it sits down over the disc. ]]
		clock = 20,
		clockOver = 6,
		-- PLAY: this share of the row, within these widths
		playShare = 0.3,
		playMin = 96,
		playMax = 150,
		-- the station button over the bar, and JUMP over the station button
		above = 10,
	}),
}

return table.freeze(LobbyHud)
