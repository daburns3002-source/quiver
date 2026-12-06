--!strict
--[[
	Glimmer waves (owner, 2026-12-05: "make the mythic glimmer horn daggers
	and sword shoot out glimmer waves that pierce enemies"): every blow of
	these weapons also sends a wave of glimmer flying on along the blow,
	through every enemy in its way.

	The daggers are the Glimmerhorn Daggers, area 1's Mythic for the
	Assassin. The sword is the Gladeheart Blade, area 1's Mythic for the
	Warden: there is no Glimmerhorn sword, and it is the one in the same
	lilac glimmer.

	`Combat/MeleeSystem` throws the wave (an invented shot, look
	"GlimmerWave", that never stops at an enemy); `Fx/Upgrades/ClassCardFx`
	draws it as a crescent of glowing blocks in the weapon's colours.
]]

return table.freeze({
	--[[ The weapons that throw it. ]]
	weapons = table.freeze({ GlimmerhornDaggers = true, GladeheartBlade = true }) :: { [string]: boolean },
	--[[ Its damage, a share of the player's damage; how fast it flies,
	     times an arrow's; and how far, in studs. ]]
	damage = 0.5,
	speed = 0.8,
	range = 32,
	--[[ The crescent's colours, the Glimmerhorn's lilac, sky and pink
	     (`Config/WeaponFx`), how many blocks across, and how wide. ]]
	colours = table.freeze({
		Color3.fromRGB(240, 190, 255),
		Color3.fromRGB(140, 220, 255),
		Color3.fromRGB(255, 170, 220),
	}),
	blocks = 7,
	width = 4.2,
})
