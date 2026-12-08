--!strict
--[[
	A cutscene's groups with another camera: each group copied, with the
	fields `changes` names for it (by the group's number) put in place of
	its own. An area cutscene's tall-screen layout is its landscape groups
	run through this, so its frames, timings and overlays stay one list and
	only the framing differs.
]]

local Config = require(script.Parent.Parent.Config.StoryMotion)

return function(
	groups: { Config.Group },
	changes: { [number]: { [string]: any } }
): { Config.Group }
	local out = {}
	for i, group in groups do
		local copy = table.clone(group) :: any
		for key, value in changes[i] or {} :: { [string]: any } do
			copy[key] = value
		end
		out[i] = copy
	end
	return out
end
