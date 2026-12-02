--!strict
--[[
	The rules a gamepad's selection follows (`UI/PadFocus`), kept pure so
	they can be tested without a controller.

	A console has no pointer: the only way to press a button is to have it
	selected and press A. Roblox moves the selection by itself in ways that
	strand a player (onto a button hidden under the title, onto the HUD
	behind a panel), so one module decides where it may stand:

	- on the screen that is on top, and nowhere else, while one is open;
	- nowhere at all while the player is walking or fighting, so the stick
	  moves and A jumps or dashes;
	- on the lobby's own buttons only after the player asks with the D-pad.
]]

local PadRules = {}

--[[ What kind of thing the player last touched, by the name of its
     `Enum.UserInputType`. A window gaining focus, a typed letter, a tilt
     are not a choice of device. ]]
local PADS = {
	Gamepad1 = true,
	Gamepad2 = true,
	Gamepad3 = true,
	Gamepad4 = true,
	Gamepad5 = true,
	Gamepad6 = true,
	Gamepad7 = true,
	Gamepad8 = true,
}
local OTHERS = {
	Keyboard = true,
	MouseButton1 = true,
	MouseButton2 = true,
	MouseButton3 = true,
	MouseMovement = true,
	MouseWheel = true,
	Touch = true,
}

--[[ Whether the player is steering with a gamepad after an input of type
     `typeName`, given whether they were before it. ]]
function PadRules.mode(was: boolean, typeName: string): boolean
	if PADS[typeName] then
		return true
	end
	if OTHERS[typeName] then
		return false
	end
	return was
end

--[[ How a session starts: on a television there is only the controller;
     elsewhere a gamepad that is the only way in, or the last thing touched. ]]
function PadRules.startsOnPad(
	tenFoot: boolean,
	gamepad: boolean,
	keyboard: boolean,
	mouse: boolean,
	touch: boolean,
	lastTypeName: string
): boolean
	if tenFoot then
		return true
	end
	if gamepad and not keyboard and not mouse and not touch then
		return true
	end
	return PADS[lastTypeName] == true
end

export type Open = {
	-- the DisplayOrder of the screen it is on
	order: number,
	-- how many of the other open ones it sits inside
	depth: number,
	-- when it was put up, later is larger
	seq: number,
}

--[[ Which of the open screens has the controller: the one drawn on top;
     of two on one layer, the one inside the other (a card over its grid);
     then the one put up last. Nil when none is open. ]]
function PadRules.top(open: { Open }): number?
	local best: number? = nil
	for index, item in open do
		local held = if best then open[best] else nil
		if
			not held
			or item.order > held.order
			or (item.order == held.order and item.depth > held.depth)
			or (item.order == held.order and item.depth == held.depth and item.seq > held.seq)
		then
			best = index
		end
	end
	return best
end

export type Choice = {
	x: number,
	y: number,
	w: number,
	h: number,
	-- the screen's own way out (its X or back arrow)
	cancel: boolean,
}

--[[ Where the selection starts on a screen that names no button of its
     own: the first in reading order (rows `row` tall, left to right) that
     is not the way out, so a first A never closes what just opened. The
     way out itself when it is all there is. ]]
function PadRules.first(choices: { Choice }, row: number): number?
	local best: number? = nil
	local fallback: number? = nil
	for index, item in choices do
		if item.w <= 0 or item.h <= 0 then
			continue
		end
		if item.cancel then
			fallback = fallback or index
			continue
		end
		local held = if best then choices[best] else nil
		if not held then
			best = index
		else
			local line, heldLine = math.floor(item.y / row), math.floor(held.y / row)
			if line < heldLine or (line == heldLine and item.x < held.x) then
				best = index
			end
		end
	end
	return best or fallback
end

--[[ Where the selection goes when the button it stood on was drawn again
     (a claim taken, a tab changed): the button now nearest that spot, so it
     does not jump back to the top of the screen. ]]
function PadRules.nearest(choices: { Choice }, x: number, y: number): number?
	local best: number? = nil
	local bestAway = math.huge
	for index, item in choices do
		if item.w > 0 and item.h > 0 then
			local dx, dy = item.x + item.w / 2 - x, item.y + item.h / 2 - y
			local away = dx * dx + dy * dy
			if away < bestAway then
				best, bestAway = index, away
			end
		end
	end
	return best
end

--[[ A button that is really the screen's backdrop (the dimmer that takes
     a tap outside a panel): it covers half the screen or more, and is never
     where a selection should stand. ]]
function PadRules.backdrop(w: number, h: number, screenW: number, screenH: number): boolean
	return w * h >= 0.5 * screenW * screenH
end

--[[ What a press of B does: closes the open screen that has a way out,
     else leaves the lobby's buttons, else nothing. ]]
function PadRules.back(
	hasTop: boolean,
	topCloses: boolean,
	inMenu: boolean
): "close" | "leave" | "none"
	if hasTop then
		return if topCloses then "close" else "none"
	end
	return if inMenu then "leave" else "none"
end

--[[ Whether the D-pad may take the selection to the lobby's buttons: in
     the lobby, a controller in hand, nothing open over it and nothing
     holding the player (the title, class select, a station). ]]
function PadRules.mayMenu(pad: boolean, inLobby: boolean, hasTop: boolean, held: boolean): boolean
	return pad and inLobby and not hasTop and not held
end

--[[ What the words on screen call a gamepad button, from the name Roblox
     gives it on the controller in hand (`GetStringForKeyCode`): a
     PlayStation's bottom button is not A. "X" for its cross, as its players
     say it. ]]
local WORDS: { [string]: string } = {
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonCross = "X",
	ButtonCircle = "CIRCLE",
	ButtonSquare = "SQUARE",
	ButtonTriangle = "TRIANGLE",
}

function PadRules.word(name: string, fallback: string): string
	return WORDS[name] or fallback
end

--[[ How long a button is held before it does something a tap must not
     (SKIP TUTORIAL on B: a tap is the way out of every screen), and how far
     along a hold is, 0 to 1. ]]
PadRules.HOLD = 0.8

function PadRules.held(since: number, now: number): number
	return math.clamp((now - since) / PadRules.HOLD, 0, 1)
end

--[[ The share of the screen kept clear at each edge on a television
     (`UI/TvSafe`): inside what a set that overscans still shows, without
     making the HUD more than a tenth smaller. ]]
PadRules.TV_MARGIN = 0.025

return PadRules
