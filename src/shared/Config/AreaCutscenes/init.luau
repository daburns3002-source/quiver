--!strict
--[[
	The area cutscenes (owner, 2026-12-03: "create cutscenes for the other
	areas the same way that the king bloblin one was created"): one for each
	area after Mossy Glade, each its own scene with its boss (not a
	messenger again: "that was only for bloblin").

	Each is made as the King's was (`Config/Story`, `Config/StoryMotion`):
	Codex frames from an approved storyboard, animated in Claude Design, and
	ported number for number into a `Look` that `Util/StoryMotion` draws and
	`UI/StoryCutscene` plays. One plays once per player, with SKIP: right
	after the boss before it falls, as they leave Victory (owner,
	2026-12-07: "to get the player excited to fight the next boss";
	`UI/StoryBeat`, `Util/CutsceneRules.after`), or, for a player who was
	past that boss already, the first time they load into a level of its
	area (`Run/Party`), over the loading screen. The profile's
	`cutscenesSeen` keeps it from playing again.

	Thornwood's overlays are the engine's own (`Config/StoryMotion`); each
	later area brings its own with its `Look` (`worldFx`, `screenFx`):
	bubbles and a bell's rings, glowcaps and bog water, rain and lightning,
	snow and an avalanche.

	Keyed by `Config/Economy` area key. An area missing here has none yet.
]]

local StoryMotion = require(script.Parent.StoryMotion)
local StoryTimeline = require(script.Parent.Parent.Util.StoryTimeline)

--[[ What a cutscene plays (the shape of `Config/Story`): its timing, its
     uploaded halves, its game sounds and its shots. ]]
export type Story = {
	loadWait: number,
	leadShots: number,
	lead: number,
	blackHold: number,
	skipAt: number,
	skip: string,
	picture: { width: number, height: number, half: number, rightFrom: number },
	pictures: { [string]: { left: string, right: string } },
	sounds: { { shot: string, at: number, sound: string } },
	shots: { StoryTimeline.Shot },
}

export type Cutscene = {
	area: string,
	story: Story,
	look: StoryMotion.Look,
}

local AreaCutscenes: { [string]: Cutscene } = {
	Thornwood = require(script.Thornwood) :: Cutscene,
	DrownedVillage = require(script.DrownedVillage) :: Cutscene,
	BogheartCaverns = require(script.BogheartCaverns) :: Cutscene,
	WindsweptCliffs = require(script.WindsweptCliffs) :: Cutscene,
	FrostpeakPass = require(script.FrostpeakPass) :: Cutscene,
}

return table.freeze(AreaCutscenes)
