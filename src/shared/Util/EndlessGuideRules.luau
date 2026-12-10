--!strict
--[[
	The Endless guide's rules (`Config/EndlessGuide`), pure so
	`tests/EndlessGuide.spec` pins them: who is owed it, what its pages say
	once the mode's own numbers are in, and how long the gold path to the
	gate stays.
]]

local Balance = require(script.Parent.Parent.Config.Balance)
local EndlessGuide = require(script.Parent.Parent.Config.EndlessGuide)

local EndlessGuideRules = {}

--[[ The area whose boss's fall brings the guide: the first. Endless is
     open from the first join (owner, 2026-12-09); the guide still waits for
     King Bloblin, when a player is ready for it. ]]
EndlessGuideRules.area = Balance.Stages[Balance.campaign[1]].area :: string

--[[ Whether a player who has beaten `bossesBeaten` is owed the guide: the
     first area's boss has fallen. Whether they have seen it already is the
     tips' one rule (`Util/TipRules.due`). ]]
function EndlessGuideRules.owed(bossesBeaten: { [string]: boolean }?): boolean
	return (bossesBeaten or {})[EndlessGuideRules.area] == true
end

--[[ The pages as they are read: `{draft}` and `{boss}` filled from the
     mode's own schedule. ]]
function EndlessGuideRules.pages(): { EndlessGuide.Page }
	local numbers = {
		draft = tostring(Balance.Endless.draftEvery),
		boss = tostring(Balance.Endless.bossEvery),
	}
	local out: { EndlessGuide.Page } = {}
	for _, page in EndlessGuide.pages do
		local words = string.gsub(page.words, "{(%a+)}", function(name: string): string
			return numbers[name] or ("{" .. name .. "}")
		end)
		table.insert(out, { title = page.title, words = words })
	end
	return out
end

--[[ The button under page `index` of `count`. ]]
function EndlessGuideRules.button(index: number, count: number): string
	return if index >= count then EndlessGuide.done else EndlessGuide.next
end

--[[ Whether the gold path still shows: `elapsed` seconds after the card
     closed, with the player `distance` studs from the gate's mouth. ]]
function EndlessGuideRules.pointing(elapsed: number, distance: number): boolean
	local pointer = EndlessGuide.pointer
	return elapsed >= 0 and elapsed < pointer.seconds and distance > pointer.reach
end

return EndlessGuideRules
