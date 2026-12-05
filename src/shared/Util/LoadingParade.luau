--!strict
--[[
	The pets that hop along the loading cover's path (owner, 2026-12-04,
	picking "B", the pet parade, from the cover's options): the player's
	own, the ones in their run slots first, then the rest they have hatched,
	most copies first. With fewer than `FEW` hatched, the starter area's
	pets fill the line, so a new player sees the pets they can hatch first.
	Only a pet with a picture (`Util/ItemIcons.pet`) walks.

	Pure: `first/Loading` hands it the save, `Config/Pets` and where the
	pictures are.
]]

local Pets = require(script.Parent.Parent.Config.Pets)

local LoadingParade = {}

--[[ The most pets on the path at once. ]]
LoadingParade.MAX = 8
--[[ Fewer hatched than this and the starter area's pets join them. ]]
LoadingParade.FEW = 3
--[[ The area whose pets walk for a player with few of their own. ]]
LoadingParade.STARTER_AREA = "MossyGlade"

--[[ `Config/Pets` keys, in the order they walk. `profile` may be nil
     (the save has not arrived) or any shape a save can be. ]]
function LoadingParade.pick(
	profile: any,
	pets: { [string]: Pets.Pet },
	pictureOf: (key: string) -> string
): { string }
	local chosen: { string } = {}
	local taken: { [string]: boolean } = {}
	local function add(key: string)
		if
			#chosen < LoadingParade.MAX
			and not taken[key]
			and pets[key]
			and pictureOf(key) ~= ""
		then
			taken[key] = true
			table.insert(chosen, key)
		end
	end

	local owned = if type(profile) == "table" and type(profile.pets) == "table"
		then profile.pets
		else {}
	local slots = if type(profile) == "table" and type(profile.equippedPets) == "table"
		then profile.equippedPets
		else {}
	for slot = 1, 3 do
		local key = slots[slot]
		if type(key) == "string" and type(owned[key]) == "number" and owned[key] > 0 then
			add(key)
		end
	end
	local rest: { string } = {}
	for key, count in owned do
		if type(key) == "string" and type(count) == "number" and count > 0 then
			table.insert(rest, key)
		end
	end
	table.sort(rest, function(a, b)
		if owned[a] ~= owned[b] then
			return owned[a] > owned[b]
		end
		return a < b
	end)
	for _, key in rest do
		add(key)
	end

	if #chosen < LoadingParade.FEW then
		local starters: { string } = {}
		for key, pet in pets do
			if pet.area == LoadingParade.STARTER_AREA then
				table.insert(starters, key)
			end
		end
		table.sort(starters)
		for _, key in starters do
			add(key)
		end
	end
	return chosen
end

return LoadingParade
