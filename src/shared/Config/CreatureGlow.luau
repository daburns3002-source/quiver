--!strict
--[[
	How bright a pet's or an enemy's glowing parts rest: their Neon eyes,
	runes, crystals and spots. Neon draws at its colour's full brightness and
	the arena's bloom spreads that into a halo, so a Neon part's colour is
	scaled by `shade` (owner, 2026-12-05: "the glow is still too strong", of
	pets and enemies). 1 is the colour as designed. Used where enemies are
	built (`Enemies/EnemyModel`) and where pets are (`Dev/PetPreview`), which
	every pet on screen is copied from. A flash or a tell that recolours a
	part for a moment is not dimmed, and a Legendary's or Mythic's aura
	(`Config/PetAuras`) keeps its own strength.
]]
local CreatureGlow = {
	shade = 0.6,
}

--[[ The colour a part of `material` rests at: dimmed when it is Neon. ]]
function CreatureGlow.colour(colour: Color3, material: Enum.Material?): Color3
	if material ~= Enum.Material.Neon then
		return colour
	end
	local s = CreatureGlow.shade
	return Color3.new(colour.R * s, colour.G * s, colour.B * s)
end

return CreatureGlow
