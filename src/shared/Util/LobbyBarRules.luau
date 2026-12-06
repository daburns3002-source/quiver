--!strict
--[[
	Where the lobby's bottom bar puts things on a touch layout (owner,
	2026-12-02: "the buttons are overlapping on the phone, i dont like the
	vertical layout for the lobby", and chose "Bottom bar"), in points on a
	screen `w` by `h`, from its top left.

	One row along the bottom: REWARDS, BADGES, a big PLAY, PARTY, SHOP
	(`UI/LobbyBar`; SHOP took SETTINGS's place on 2026-12-06, owner: "where
	is the shop button at the bottom", and settings became a cog under the
	wallet, `UI/LobbyHud`). Over it, the station button (`UI/StationScreen`); over
	that, JUMP and SPRINT at the right (`Input/LobbyButtons`), so nothing on a
	phone's lobby can touch anything else. Sizes in `Config/LobbyHud`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.LobbyHud)
local Hud = require(ReplicatedStorage.Shared.Config.Hud)

local LobbyBarRules = {}

export type Box = { x: number, y: number, w: number, h: number }

export type Layout = {
	--[[ Each of the row's buttons, by name: a round one's box holds its
	     clock, disc and word; PLAY's is the button. ]]
	slots: { [string]: Box },
	-- left to right
	order: { string },
	-- the top of the row's tallest piece
	top: number,
	-- the station button, centred over the bar
	prompt: Box,
	--[[ JUMP's bottom-right corner, in points from the screen's right and
	     bottom edges, as `UDim2.new(1, -right, 1, -bottom)`. ]]
	jumpRight: number,
	jumpBottom: number,
}

LobbyBarRules.ORDER = table.freeze({ "Rewards", "Badges", "Play", "Party", "Shop" })

--[[ Whether a screen gets the bar: held upright, or a phone. The same test
     as `StationScreen.touchLayout`. ]]
function LobbyBarRules.applies(w: number, h: number, phone: boolean): boolean
	return h > w or phone
end

--[[ A round button's height: the gift's clock over it, its disc, its word. ]]
function LobbyBarRules.roundHeight(): number
	local c = Config.bar
	return c.clock - c.clockOver + c.disc + c.wordGap + c.word
end

function LobbyBarRules.layout(w: number, h: number): Layout
	local c = Config.bar
	local width = math.min(w - c.edge * 2, c.maxWidth)
	local left = (w - width) / 2
	local gap = c.gap
	local play = math.clamp(width * c.playShare, c.playMin, c.playMax)
	local round = (width - play - gap * 4) / 4
	if round < Config.minTouch then
		--[[ A narrow phone: PLAY gives up width before a finger's target
		     does, and on the narrowest the gaps close up to keep PLAY the
		     biggest. ]]
		round = Config.minTouch
		play = width - round * 4 - gap * 4
		if play < round + 8 then
			gap = c.narrowGap
			play = width - round * 4 - gap * 4
		end
	end
	local tall = LobbyBarRules.roundHeight()
	local bottom = h - c.bottom
	local slots: { [string]: Box } = {}
	local x = left
	for _, name in LobbyBarRules.ORDER do
		if name == "Play" then
			slots[name] = { x = x, y = bottom - Config.playHeight, w = play, h = Config.playHeight }
			x += play + gap
		else
			slots[name] = { x = x, y = bottom - tall, w = round, h = tall }
			x += round + gap
		end
	end
	local top = bottom - math.max(tall, Config.playHeight)
	local promptW = math.min(w - Config.gutter * 2, Config.barWidth)
	local prompt = {
		x = (w - promptW) / 2,
		y = top - c.above - Config.stationHeight,
		w = promptW,
		h = Config.stationHeight,
	}
	return {
		slots = slots,
		order = LobbyBarRules.ORDER :: any,
		top = top,
		prompt = prompt,
		jumpRight = Hud.phone.dashButtonMargin,
		jumpBottom = h - prompt.y + c.above,
	}
end

--[[ The boxes of JUMP and SPRINT on that layout (`Input/LobbyButtons`):
     SPRINT stands over JUMP, their right edges in line. ]]
function LobbyBarRules.jumpBoxes(layout: Layout, w: number, h: number): (Box, Box)
	local u = Hud.phone
	local right = w - layout.jumpRight
	local jumpTop = h - layout.jumpBottom - u.lobbyJumpSize
	local jump = {
		x = right - u.lobbyJumpSize,
		y = jumpTop,
		w = u.lobbyJumpSize,
		h = u.lobbyJumpSize,
	}
	local sprint = {
		x = right - u.lobbySprintSize,
		y = jumpTop - u.lobbyGap - u.lobbySprintSize,
		w = u.lobbySprintSize,
		h = u.lobbySprintSize,
	}
	return jump, sprint
end

--[[ Whether two boxes share any point, or come closer than `gap`. ]]
function LobbyBarRules.touch(a: Box, b: Box, gap: number?): boolean
	local g = gap or 0
	return a.x < b.x + b.w + g
		and b.x < a.x + a.w + g
		and a.y < b.y + b.h + g
		and b.y < a.y + a.h + g
end

return LobbyBarRules
