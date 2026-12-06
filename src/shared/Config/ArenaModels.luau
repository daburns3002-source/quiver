--!strict
--[[
	Arena models: a room's look, built from the owner's Claude Design models
	in place of the grey-box dressing (`Arena.build`).

	Presentation only. A room with a model keeps the same invisible floor,
	walls and obstacle boxes as every other room — those are what collide
	and stop arrows — and draws the model over them. Cover in the model
	(a log, a stump) is cover because the room lists an obstacle box where
	it stands, not because of the mesh.

	Pipeline as for enemies: GLB from Claude Design →
	`assets/models/arenas/optimise_arena.py` → the owner imports it in Studio
	→ the mesh ids and sizes go here, scaled into the room and turned to face
	the way Claude Design shows it (the importer turns models 180°).
]]

export type ArenaPart = {
	name: string,
	meshId: string,
	--[[ Size and offset from the room's centre on the floor (y = 0), already
	     scaled and turned. ]]
	size: Vector3,
	offset: Vector3,
	--[[ Drawn Neon, for glowing mushrooms and the like. ]]
	glow: boolean?,
	--[[ Drawn matte. The glades' ground needs it: as plastic, its dark outer
	     grass caught the light and read pale grey (owner, 2026-10-22). Its
	     bright lawn keeps its own colour either way. ]]
	matte: boolean?,
	--[[ Drawn as a flat ellipse of water this size, at this place on the
	     lawn, not as its mesh: the pond's water is a single sheet with no
	     thickness, which Roblox does not draw (the pond showed as a dark
	     hole). ]]
	water: Color3?,
	--[[ For water: the darker lawn the model paints in a ring round it, in
	     low-poly steps. Drawn as a smooth ellipse instead, so the pond's
	     edge is round (owner, 2026-10-23). ]]
	bank: Color3?,
	--[[ The part's colour, in place of white (which shows the mesh's own
	     vertex colours). For glow whose colour was a material, which the
	     importer drops: the outer forest's cyan mushroom caps. ]]
	tint: Color3?,
}

--[[ Cover that hurts to touch (owner, 2026-12-05: "the terrain should do
     dmg in thorn wood"): a player within `reach` studs of a cover box takes
     `damage`, at most once every `every` seconds, while the fight is on
     (`Arena/Thorns`). ]]
export type Thorns = { damage: number, every: number, reach: number }

export type ArenaModel = {
	--[[ Its cover hurts to touch (`Thorns`), if it does. ]]
	thorns: Thorns?,
	parts: { ArenaPart },
	--[[
		What fills the screen past the model's edges, so the camera never
		sees the grey void (owner, 2026-10-22). The model is about 81 studs
		wide and a desktop screen sees about 124: `surround` is parts (trees,
		bushes, grass) drawn again `surroundSpacing` studs to either side,
		and `outsideColor` is a forest floor laid under everything, the
		model's own outer ground colour.
	]]
	surround: { ArenaPart }?,
	surroundSpacing: number?,
	outsideColor: Color3?,
	--[[ Where that floor's top sits, for an area whose ground lies far
	     below the room's: the Cliffs' cloud sea, which a floor at the
	     room's own height hid, all but the spires' tops (owner,
	     2026-12-04: "i need the windswept cliffs outer arena to be
	     better"). Without it, just under the outer forest's ground. ]]
	outsideDepth: number?,
	--[[ The life drawn in the scenery past the walls, a `Balance.Ambience`
	     entry (`Fx/ForestAmbience`): leaves, fireflies, mist, birds. ]]
	ambience: string?,
	--[[ `Balance.Lighting` fields this area lights differently, applied
	     while one of its rooms is up (`Arena/Atmosphere`); every other
	     field, and every area without this, keeps the game's own. ]]
	lighting: { [string]: any }?,
	--[[ An `ArenaKits` entry the room is built from, in place of `parts`'
	     ground, walls and cover (`Shared/Util/KitLayout`), and what its
	     flat, low cover is: water or a thicket. ]]
	kit: string?,
	lowCover: ("Water" | "Thicket")?,
	--[[ How far the scenery past the walls (`parts`, and the floor under
	     it) is toned down so the fight in the room reads first (owner,
	     2026-10-26: "make outer arenas a little less distracting"): its
	     colours times this grey (1 = as imported), and its glowing pieces'
	     colours times `outerGlow`, dimmer Neon that blooms less. The
	     kit's room is never toned. ]]
	outerShade: number?,
	outerGlow: number?,
	--[[ Its matte pieces toned this much instead, where they want it
	     different: the Cliffs' cloud, white as the room's own cloud gap,
	     while its slate spires keep the sheet's darker grey-blue. ]]
	outerMatteShade: number?,
	--[[ The floor is shallow water: every step splashes and leaves a ring
	     (`Fx/Footsteps`; owner, 2026-11-05: "the footsteps in the shallow
	     water need to be emphasized"). ]]
	shallowWater: boolean?,
	--[[ What the floor sounds like underfoot: the local player's every
	     stride plays one of `Config/Sounds`' `<steps>_step_1..3` in place
	     of Roblox's own footsteps (`Fx/Footsteps`; owner, 2026-11-29: "i do
	     want footstep noises for each area as well"). ]]
	steps: string?,
	--[[ The room is a cliff top: its walls and void strips are drops, and a
	     push over one is a fall (`Shared/Util/CliffEdges`; the Windswept
	     Cliffs, owner 2026-11-26). ]]
	edges: boolean?,
	--[[ The `Config/ForestChunks` entry its outer forest is drawn from,
	     stamped on the room (the `Forest` attribute) so the scenery's life
	     can settle on the trees' crowns, which the merged chunks no longer
	     name (`Fx/ForestAmbience`). ]]
	forest: string?,
}

--[[
	Act 1, area 1: the Mossy Glade, five arenas for Level 1's rooms (owner,
	2026-10-22): logs, hollow, boulders, thorns, boss. Since 2026-10-24 every
	one is built from the owner's blocky kit (`Config/ArenaKits`), laid out
	to the room's own cover boxes in `Balance`; the forest round it is the
	blocky outer forest.
]]

local ForestChunks = require(script.Parent.ForestChunks)
local GladeForest = require(script.Parent.GladeForest)

--[[ An area's outer forest as a room draws it: its merged chunks
     (`Config/ForestChunks`, about ten draws, docs/PERFORMANCE.md), or every
     part of its layout one by one where it has none yet. ]]
local function outer(key: string, layout: { ArenaPart }): { ArenaPart }
	local chunks = ForestChunks[key]
	return if chunks then chunks.parts else layout
end

--[[ Every area's outer forest a little darker and its glow dimmer, the
     same share for each so each keeps its own look (`outerShade`). ]]
local OUTER_SHADE = 0.72
local OUTER_GLOW = 0.8

local GLADE_FOREST: { ArenaPart } = outer("Glade", GladeForest)

--[[ The forest floor past the outer forest's own edge (75 studs out to
     either side, 60 north and south): its ground's darkest green
     (docs/arenas/mossy-glade-outer.md), so the two read as one floor
     (owner, 2026-10-22: "it should not be two different shades of green").
     Both are drawn matte, so the same colour reads the same. ]]
local GLADE_FLOOR = Color3.fromRGB(63, 107, 42)

--[[ A blocky glade (the owner's Mossy Glade kit, 2026-10-24): every room
     built from the kit to its own size and cover (`Config/ArenaKits`),
     inside the blocky outer forest (`Config/GladeForest`, 2026-10-24),
     which reaches past every screen's edges on its own. The round forest
     it replaces, drawn again either side as `surround`, is in the history
     (before the outer forest's PR). ]]
local function glade(lowCover: "Water" | "Thicket"): ArenaModel
	return {
		parts = GLADE_FOREST,
		outsideColor = GLADE_FLOOR,
		ambience = "Forest",
		steps = "grass",
		forest = "Glade",
		kit = "Mossy",
		lowCover = lowCover,
		outerShade = OUTER_SHADE,
		outerGlow = OUTER_GLOW,
	}
end

local ThornwoodForest = require(script.Parent.ThornwoodForest)

local THORNWOOD_FOREST: { ArenaPart } = outer("Thornwood", ThornwoodForest)

--[[ Past the wood's own edge, its ground's darkest green, as the glade's. ]]
local THORNWOOD_FLOOR = Color3.fromRGB(10, 36, 3)

--[[ Act 1, area 2: Thornwood (Level 2), built from the owner's blocky
     Thornwood kit the same way, inside its own outer wood
     (`Config/ThornwoodForest`, 2026-10-25): the room's thorn trees,
     bramble banks, bone spikes and dead snags with crows, with its own life
     (`Balance.Ambience.Thornwood`). Thickets are thorn bushes. ]]
local function thornwood(): ArenaModel
	return {
		--[[ The brambles prick (owner, 2026-12-05: "the terrain should do
		     dmg in thorn wood"): about a twentieth of a fresh player's 225
		     a second against them, a quarter of an icicle, so walking into
		     one is a mistake and hiding in one a bad idea. ]]
		thorns = { damage = 12, every = 1, reach = 0.8 },
		parts = THORNWOOD_FOREST,
		outsideColor = THORNWOOD_FLOOR,
		ambience = "Thornwood",
		steps = "leaf",
		forest = "Thornwood",
		kit = "Thornwood",
		lowCover = "Thicket",
		outerShade = OUTER_SHADE,
		outerGlow = OUTER_GLOW,
		--[[ A little darker than the glade under its brambles (owner,
		     2026-10-25: "make the lighting for thornwood a little darker"):
		     about a fifth less light, and a cooler, dimmer ambient. ]]
		lighting = {
			--[[ About a quarter off (owner, 2026-11-08: "take some lighting
			     off of the objects"): was 1.7, 98/98/84 and 116/120/96. ]]
			brightness = 1.3,
			ambient = Color3.fromRGB(78, 78, 67),
			outdoorAmbient = Color3.fromRGB(93, 96, 77),
			gradeBrightness = -0.08,
		},
	}
end

local BogheartForest = require(script.Parent.BogheartForest)
local DrownedForest = require(script.Parent.DrownedForest)
local WindsweptForest = require(script.Parent.WindsweptForest)

local DROWNED_OUTER: { ArenaPart } = outer("Drowned", DrownedForest)
local BOGHEART_OUTER: { ArenaPart } = outer("Bogheart", BogheartForest)
local WINDSWEPT_OUTER: { ArenaPart } = outer("Windswept", WindsweptForest)
local FrostpeakForest = require(script.Parent.FrostpeakForest)
local FROSTPEAK_OUTER: { ArenaPart } = outer("Frostpeak", FrostpeakForest)

--[[ Act 1, area 3: the Drowned Village, built from the owner's kit
     (`Config/ArenaKits.Drowned`), inside its own outer flood
     (`Config/DrownedForest`, 2026-11-05): sunken houses, the bell tower,
     the toll gate, dead trees with nets, boats and reeds, with its own life
     (`Balance.Ambience.Drowned`). Past that, the deep flood water, the
     sheet's darkest teal. Its floor is shallow water, so
     `Fx/Footsteps` splashes and rings under every step (`shallowWater`).
     Its low cover would be water, though no room has any. ]]
local DROWNED_FLOOD = Color3.fromRGB(0, 110, 118)
local function drowned(): ArenaModel
	return {
		parts = DROWNED_OUTER,
		outsideColor = DROWNED_FLOOD,
		ambience = "Drowned",
		forest = "Drowned",
		kit = "Drowned",
		lowCover = "Water",
		outerShade = OUTER_SHADE,
		outerGlow = OUTER_GLOW,
		shallowWater = true,
		steps = "water",
	}
end

--[[ Act 2, area 4: Bogheart Caverns (`Config/ArenaKits.Bogheart`), inside
     its own outer cavern (`Config/BogheartForest`, 2026-11-05): rock rims
     and columns, giant mushroom groves, bog sprouts, the glowing stream
     running on to its pools and two side cave mouths, with its own life
     (`Balance.Ambience.Bogheart`). Its water boxes are the glowing stream;
     past it all, the cave's dark slate. Darker than the glade, a cave lit by its own glow. ]]
local CAVERN_ROCK = Color3.fromRGB(46, 50, 64)
local function bogheart(): ArenaModel
	return {
		parts = BOGHEART_OUTER,
		outsideColor = CAVERN_ROCK,
		ambience = "Bogheart",
		steps = "bog",
		forest = "Bogheart",
		kit = "Bogheart",
		lowCover = "Water",
		outerShade = OUTER_SHADE,
		outerGlow = OUTER_GLOW,
		lighting = {
			--[[ About a quarter off (owner, 2026-11-08: "take some lighting
			     off of the objects"): was 1.4, 84/92/112 and 96/106/128. ]]
			brightness = 1.05,
			ambient = Color3.fromRGB(67, 74, 90),
			outdoorAmbient = Color3.fromRGB(77, 85, 102),
			gradeBrightness = -0.06,
		},
	}
end

--[[ Act 2, area 5: the Windswept Cliffs (`Config/ArenaKits.Windswept`,
     docs/WINDSWEPT-CLIFFS.md), a slate plateau in the sky
     (`Config/WindsweptForest`, built by outer5_build.py): its own cliff
     under the walls, the cloud sea below, grassy spires, prayer flags and
     wind, with its own life (`Balance.Ambience.Windswept`). Its low boxes
     are drops into the cloud (`void`), drawn as the kit's cloud gap, with a
     plank bridge over the middle; a push can send a player over one, or
     over the plateau's edge (`edges`, `Arena/CliffFalls`). Under it all,
     at the cloud's base far below, the blue-grey of the cloud's creases
     (the second pass, 2026-12-04: blocky voxel cloud banks and the
     sheet's spire clusters, drifting clouds and wind streaks in
     `Fx/SkyDrift`). Bright high daylight. ]]
local CLOUD_SEA = Color3.fromRGB(196, 210, 236)
local function cliffs(): ArenaModel
	return {
		parts = WINDSWEPT_OUTER,
		outsideColor = CLOUD_SEA,
		outsideDepth = -17.2,
		ambience = "Windswept",
		steps = "stone",
		kit = "Windswept",
		lowCover = "Water",
		--[[ The spires toned a little less than the other areas, to the
		     sheet's slate; the cloud not at all, as white as the room's
		     own cloud gap (at the shared share it read grey, 2026-12-04). ]]
		outerShade = 0.8,
		outerMatteShade = 1,
		outerGlow = OUTER_GLOW,
		edges = true,
		lighting = {
			brightness = 1.6,
			ambient = Color3.fromRGB(120, 130, 150),
			outdoorAmbient = Color3.fromRGB(140, 150, 172),
			gradeBrightness = 0.02,
		},
	}
end

--[[ Act 3, area 6: Frostpeak Pass (`Config/ArenaKits.Frostpeak`,
     docs/FROSTPEAK-PASS.md), the floor of a mountain pass
     (`Config/FrostpeakForest`, built by outer6_build.py): deep snow, the
     ice lane running on out of both gates, ridges of ice behind the
     side walls, mountains either hand, snow falling
     (`Balance.Ambience.Frostpeak`). Its low boxes are banks of snow.
     Past it all, the snow's own white. A cold bright day. ]]
local SNOWFIELD = Color3.fromRGB(240, 241, 251)
local function frostpeak(): ArenaModel
	return {
		parts = FROSTPEAK_OUTER,
		outsideColor = SNOWFIELD,
		ambience = "Frostpeak",
		steps = "snow",
		kit = "Frostpeak",
		lowCover = "Thicket",
		outerShade = OUTER_SHADE,
		outerGlow = OUTER_GLOW,
		lighting = {
			brightness = 1.5,
			ambient = Color3.fromRGB(124, 134, 156),
			outdoorAmbient = Color3.fromRGB(142, 152, 176),
			gradeBrightness = 0,
		},
	}
end

local ArenaModels = {
	GladeLogs = glade("Thicket"),
	--[[ Was the pond, until the owner took the water out of the Mossy Glade
	     (2026-10-24). The room keeps its shape — the wide low patch is now a
	     bramble hollow, which blocks walking and lets arrows over exactly as
	     the water did. `glade("Water")` still works and area 3, the Drowned
	     Village, will want it. ]]
	GladeHollow = glade("Thicket"),
	GladeBoulders = glade("Thicket"),
	GladeThorns = glade("Thicket"),
	GladeBoss = glade("Thicket"),
	ThornHedges = thornwood(),
	ThornHollow = thornwood(),
	ThornBoulders = thornwood(),
	ThornBrambles = thornwood(),
	ThornBoss = thornwood(),
	--[[ The Drowned Village's rooms: the sheet's (well, ruins, crates) and
	     its variants, the open floor, and the last room. One look, so one
	     builder; the names say which kind of room it is. ]]
	DrownedVillage = drowned(),
	DrownedOpen = drowned(),
	DrownedBoss = drowned(),
	--[[ Bogheart Caverns: stream rooms, the open floor (no stream), and the
	     last room. ]]
	BogheartStream = bogheart(),
	BogheartOpen = bogheart(),
	BogheartBoss = bogheart(),
	--[[ The Windswept Cliffs: the open plateau, the ones split by a drop
	     with a bridge over it, the ledged ones, and the boss's peak. ]]
	CliffsOpen = cliffs(),
	CliffsBridge = cliffs(),
	CliffsLedge = cliffs(),
	CliffsBoss = cliffs(),
	--[[ Frostpeak Pass: the frozen lake (ice wall to wall), the pass
	     (a lane of ice up the middle), the gorge (ice in the gaps
	     between its cover), and Rimeheart's hall. ]]
	FrostLake = frostpeak(),
	FrostPass = frostpeak(),
	FrostGorge = frostpeak(),
	FrostBoss = frostpeak(),
}

return table.freeze(ArenaModels)
