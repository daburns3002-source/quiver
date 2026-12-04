--!strict
--[[
	When an area's cutscene plays (`Config/AreaCutscenes`): once per player,
	the first time they load into a level of that area (`Run/Party`), and
	only once its frames are all uploaded. The profile's `cutscenesSeen`
	(`Util/SaveSchema`, version 31) remembers it, watched or skipped.
	Pure, so `tests/AreaCutscenes.spec` pins it.
]]

local AreaCutscenes = require(script.Parent.Parent.Config.AreaCutscenes)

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

--[[ The area's cutscene, if it has one that can play. ]]
function CutsceneRules.of(area: unknown): AreaCutscenes.Cutscene?
	if type(area) ~= "string" then
		return nil
	end
	local cutscene = AreaCutscenes[area]
	return if cutscene and CutsceneRules.playable(cutscene) then cutscene else nil
end

--[[ Whether a player who has seen `seen` is owed `area`'s cutscene. ]]
function CutsceneRules.owed(area: unknown, seen: { [string]: boolean }?): boolean
	return CutsceneRules.of(area) ~= nil and (seen or {})[area :: string] ~= true
end

return CutsceneRules
