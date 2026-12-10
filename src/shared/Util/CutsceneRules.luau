--!strict
--[[
	When an area's cutscene plays (`Config/AreaCutscenes`): once per player,
	and only once its frames are all uploaded.

	**Right after the boss before it falls** (owner, 2026-12-07: "the new
	cutscenes that were made should play right after the defeat clips of
	the last boss to get the player excited to fight the next boss"): a win
	over an area's boss owes the next area's cutscene (`after`), and it
	plays as the player leaves Victory, after that boss's story beat
	(`UI/StoryBeat`). A player who was past that boss already sees it the
	first time they load into a level of its area instead (`Run/Party`).

	The profile's `cutscenesSeen` (`Util/SaveSchema`, version 38) remembers
	it, watched or skipped. Pure, so `tests/AreaCutscenes.spec` pins it.
]]

local AreaCutscenes = require(script.Parent.Parent.Config.AreaCutscenes)
local StoryBeats = require(script.Parent.Parent.Config.StoryBeats)

local CutsceneRules = {}

--[[ Whether every frame `cutscene` shows has both its halves uploaded. ]]
function CutsceneRules.playable(cutscene: AreaCutscenes.Cutscene): boolean
	local pictures = cutscene.story.pictures
	for _, shot in cutscene.story.shots do
		for _, frame in shot.frames do
			local halves = pictures[frame.picture]
			if not halves or halves.left == "" or halves.right == "" then
				return false
			end
		end
	end
	return true
end

--[[ Whether the area cutscenes play at all. Off (owner, 2026-12-09: "lets
     take the cutscenes out of the game besides the king bloblin one"):
     none plays, after a boss or over a loading screen, and none is owed or
     fetched. King Bloblin's opening story (`UI/StoryCutscene`, `Config/
     Story`) and the story beats after each boss (`UI/StoryBeat`) are not
     area cutscenes and stay. The cutscenes themselves are kept in
     `Config/AreaCutscenes`; this switched back on plays them again, to a
     player who has not seen them. A spec may switch it on to pin the
     rules. ]]
CutsceneRules.on = false

--[[ The area's cutscene, if it has one that can play. ]]
function CutsceneRules.of(area: unknown): AreaCutscenes.Cutscene?
	if not CutsceneRules.on or type(area) ~= "string" then
		return nil
	end
	local cutscene = AreaCutscenes[area]
	return if cutscene and CutsceneRules.playable(cutscene) then cutscene else nil
end

--[[ Whether a player who has seen `seen` is owed `area`'s cutscene. ]]
function CutsceneRules.owed(area: unknown, seen: { [string]: boolean }?): boolean
	return CutsceneRules.of(area) ~= nil and (seen or {})[area :: string] ~= true
end

--[[ The area before `area` in story order (`Config/StoryBeats.order`): the
     one whose boss falls before `area`'s cutscene. ]]
function CutsceneRules.before(area: unknown): string?
	local at = if type(area) == "string" then table.find(StoryBeats.order, area) else nil
	return if at and at > 1 then StoryBeats.order[at - 1] else nil
end

--[[ The area whose cutscene a win over `area`'s boss owes a player who has
     seen `seen`: the next in story order, if it has one to play and they
     have not seen it. ]]
function CutsceneRules.after(area: unknown, seen: { [string]: boolean }?): string?
	local at = if type(area) == "string" then table.find(StoryBeats.order, area) else nil
	local nextArea = if at then StoryBeats.order[at + 1] else nil
	return if nextArea and CutsceneRules.owed(nextArea, seen) then nextArea else nil
end

--[[ Whether a client may say it has watched `area`'s cutscene after a boss
     (`Remotes.CutsceneSeen`): it is owed, and the boss before it is beaten. ]]
function CutsceneRules.mayMark(
	area: unknown,
	bossesBeaten: { [string]: boolean }?,
	seen: { [string]: boolean }?
): boolean
	local before = CutsceneRules.before(area)
	return before ~= nil and (bossesBeaten or {})[before] == true and CutsceneRules.owed(area, seen)
end

return CutsceneRules
