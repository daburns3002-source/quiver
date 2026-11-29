--!strict
--[[
	Frost Wilf as Claude uploaded it (Tripo, low poly, 2026-11-28), Frostpeak
	Pass's Legendary (docs/FROSTPEAK-PASS.md): the Glowcap Wilf recoloured
	ice-blue and snow-white, with a red scarf and the family's longer
	front-right sock. One textured Tripo mesh like `GaleWilf`: the mesh id,
	the colour map as its texture, the size and the place over the pivot are
	read out of the Open Cloud upload (asset 135041771655080). Read them
	again after a re-upload.

	It stands on its pivot facing -Z, the front `Fx/PetPreview` turns
	toward the player, so nothing here turns it.
]]

return table.freeze({
	{
		name = "Body",
		meshId = "rbxassetid://102788644490321",
		textureId = "rbxassetid://118837339348581",
		color = { 0.63922, 0.63529, 0.64706 },
		material = "Plastic",
		transparency = 0,
		size = { 0.777, 0.864, 1 },
		cframe = { 0, 0.4318, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 },
	},
})
