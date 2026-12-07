--!strict
--[[
	Who is who in a co-op run (owner, 2026-12-06: "there needs to be the name
	of your teammate ingame and a circle under their player model as well").

	- **The name** is the tag every player already wears (`UI/NameTags`). It
	  was there, and on a phone it went out as the player walked up the
	  room: a tag stopped showing 100 studs from the camera, and a touch
	  screen's camera sits 110 from its focus (`Balance.Camera.touch`; an
	  upright phone's sat at 107 before that). `NAME_RANGE` is how far a
	  tag shows now: further than any screen's camera sits, which
	  `tests/TeamMarks.spec` holds it to.
	- **The circle** is the ring under the player (`Fx/CombatMarkers`), which
	  only your own character wore. A teammate wears one too, in a colour of
	  its own: yours is blue, theirs gold, the enemy you aim at red. Gold is
	  the colour of the arrow that points at a teammate off the screen
	  (`UI/CoopHud`), so the two say the same thing. Green was tried first
	  and was lost on Mossy Glade's grass.

	Pure, so a test can hold both. Presentation only: nothing here changes
	what happens in a run.
]]

local TeamMarks = {}

--[[ Studs from the camera a name tag still shows. ]]
TeamMarks.NAME_RANGE = 400

--[[ Studio's Play has one player. This attribute on Workspace, true (Studio
     only), puts a teammate's ring under your own character in place of
     yours, so its look can be seen there. ]]
TeamMarks.SOLO = "TeamMarksSolo"

export type Ring = { edge: Color3, disc: Color3 }

--[[ The ring under a player: its bright edge and the dark disc inside it. ]]
TeamMarks.rings = {
	you = { edge = Color3.fromRGB(46, 150, 255), disc = Color3.fromRGB(16, 34, 74) },
	mate = { edge = Color3.fromRGB(255, 214, 92), disc = Color3.fromRGB(74, 50, 8) },
} :: { you: Ring, mate: Ring }

--[[ Whether another player wears a teammate's ring: in a run with more than
     one player in its party. In the lobby the party is 1, so strangers
     there wear none. ]]
function TeamMarks.ringed(partySize: number): boolean
	return partySize > 1
end

--[[ The ring your own character wears: yours, or a teammate's under the
     Studio stand-in. ]]
function TeamMarks.mine(standIn: boolean): Ring
	return if standIn then TeamMarks.rings.mate else TeamMarks.rings.you
end

return TeamMarks
