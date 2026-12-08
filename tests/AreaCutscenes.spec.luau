--!strict
--[[
	The area cutscenes (`Config/AreaCutscenes`), each ported from its own
	approved Claude Design project and drawn by `Util/StoryMotion` as the
	King's is (`tests/StoryMotion.spec`).

	Each one's groups cover every frame once, in order, on both stages; the
	camera never shows past a frame's edge; it fades in and out of black;
	every overlay block sits on whole pixels and there are not too many;
	the wobbling cut-outs stay on their frame and slide no further than
	they say; every sound is real and on a real shot; every frame is
	uploaded, both halves. And it plays once per player
	(`Util/CutsceneRules`, the profile's `cutscenesSeen`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AreaCutscenes = require(ReplicatedStorage.Shared.Config.AreaCutscenes)
local CutsceneRules = require(ReplicatedStorage.Shared.Util.CutsceneRules)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local StoryBeats = require(ReplicatedStorage.Shared.Config.StoryBeats)
local StoryMotion = require(ReplicatedStorage.Shared.Util.StoryMotion)
local StoryTimeline = require(ReplicatedStorage.Shared.Util.StoryTimeline)
local TestRunner = require(script.Parent.TestRunner)

local function always(_: number): boolean
	return true
end

local function cuesOf(cutscene: AreaCutscenes.Cutscene): StoryMotion.Cues
	local holds = {}
	for _, shot in cutscene.story.shots do
		for _, frame in shot.frames do
			table.insert(holds, frame.hold)
		end
	end
	return StoryMotion.cues(holds)
end

return function(t: TestRunner.Helper)
	t.test("every area cutscene belongs to an area after Mossy Glade", function()
		for area, cutscene in AreaCutscenes do
			t.notNil(Economy.areas[area], `{area} is an area`)
			t.isTrue(area ~= "MossyGlade", "Mossy Glade has the King's story")
			t.equal(cutscene.area, area)
		end
	end)

	t.test("both stages' groups cover every frame once, in order", function()
		for area, cutscene in AreaCutscenes do
			local cues = cuesOf(cutscene)
			for _, layout in { cutscene.look.landscape, cutscene.look.portrait } do
				local expect = 1
				for _, group in layout.groups do
					for _, n in group.f do
						t.equal(n, expect, `{area}'s frame order`)
						expect += 1
					end
				end
				t.equal(expect - 1, #cues.starts, `{area}: every frame it shows`)
			end
		end
	end)

	t.test("Thornwood runs the Design's own length (30.9 s with its black)", function()
		t.near(
			cuesOf(AreaCutscenes.Thornwood).black + AreaCutscenes.Thornwood.story.blackHold,
			30.9,
			1e-6
		)
	end)

	t.test("the camera never shows past a frame's edge, and cut-outs stay put", function()
		local scene = StoryMotion.newScene()
		for area, cutscene in AreaCutscenes do
			local look = cutscene.look
			local cues = cuesOf(cutscene)
			for _, layout in { look.landscape, look.portrait } do
				local stage = layout.stage
				for step = 0, math.floor(cues.black * 20) do
					StoryMotion.draw(scene, layout, cues, step / 20, always, look)
					for i = 1, scene.count do
						local layer = scene.layers[i]
						t.isTrue(
							layer.tx <= 1e-6 and layer.ty <= 1e-6,
							`{area}: no gap at the top left`
						)
						t.isTrue(
							layer.tx + look.image.X * layer.s >= stage.X - 1e-3,
							`{area}: covers the right`
						)
						t.isTrue(
							layer.ty + look.image.Y * layer.s >= stage.Y - 1e-3,
							`{area}: covers the bottom`
						)
						local shift = layout.groups[layer.group].shift
						for c = 1, layer.cuts do
							local cut = layer.cut[c]
							local most = ((shift :: any).amp + 0.5) * layer.s
							-- the frame inside a cut sits where the frame is, slid at most `amp`
							t.isTrue(
								math.abs(cut.x + cut.ox - layer.tx) <= most + 1e-6,
								`{area}: cut slides x`
							)
							t.isTrue(
								math.abs(cut.y + cut.oy - layer.ty) <= most + 1e-6,
								`{area}: cut slides y`
							)
						end
					end
				end
			end
		end
	end)

	t.test("it fades in from black and out to black", function()
		local scene = StoryMotion.newScene()
		for _, cutscene in AreaCutscenes do
			local cues = cuesOf(cutscene)
			StoryMotion.draw(scene, cutscene.look.landscape, cues, 0, always, cutscene.look)
			t.near(scene.black, 1, 1e-6)
			StoryMotion.draw(scene, cutscene.look.landscape, cues, 2, always, cutscene.look)
			t.near(scene.black, 0, 1e-6)
			StoryMotion.draw(
				scene,
				cutscene.look.landscape,
				cues,
				cues.black,
				always,
				cutscene.look
			)
			t.near(scene.black, 1, 1e-6)
		end
	end)

	t.test("the Broodmother's shriek flashes and her eyes glow", function()
		local cutscene = AreaCutscenes.Thornwood
		local cues = cuesOf(cutscene)
		local scene = StoryMotion.newScene()
		StoryMotion.draw(
			scene,
			cutscene.look.landscape,
			cues,
			cues.starts[20] + 0.01,
			always,
			cutscene.look
		)
		t.isTrue(scene.flash > 0.3, "the shriek's flash")
		StoryMotion.draw(
			scene,
			cutscene.look.landscape,
			cues,
			cues.starts[13] + 0.3,
			always,
			cutscene.look
		)
		local glowing = 0
		for i = 1, scene.count do
			local r = scene.layers[i].rects
			for b = 1, r.n do
				if r.colour[b] == cutscene.look.glowColour then
					glowing += 1
				end
			end
		end
		-- up to eight eyes, two outlines of four sides each (a dim beat may skip some)
		t.isTrue(glowing > 0 and glowing <= 8 * 2 * 4, `{glowing} glow blocks`)
	end)

	t.test("every overlay block sits on whole pixels, and there are not too many", function()
		local scene = StoryMotion.newScene()
		for area, cutscene in AreaCutscenes do
			local cues = cuesOf(cutscene)
			local most = 0
			for _, layout in { cutscene.look.landscape, cutscene.look.portrait } do
				for step = 0, math.floor(cues.black * 10) do
					StoryMotion.draw(scene, layout, cues, step / 10, always, cutscene.look)
					local total = scene.screen.n
					for i = 1, scene.count do
						local r = scene.layers[i].rects
						total += r.n
						for b = 1, r.n do
							t.equal(r.x[b] % 1, 0)
							t.equal(r.y[b] % 1, 0)
						end
					end
					most = math.max(most, total)
				end
			end
			t.isTrue(most > 0, `{area}: overlays draw`)
			t.isTrue(most < 2500, `{area}: {most} blocks at most`)
		end
	end)

	t.test("every sound cue is a real sound, on a real shot's own time", function()
		for area, cutscene in AreaCutscenes do
			for _, cue in cutscene.story.sounds do
				t.notNil(Sounds[cue.sound], `{area} plays unknown sound {cue.sound}`)
				local found = false
				for _, shot in cutscene.story.shots do
					if shot.name == cue.shot then
						found = true
						t.isTrue(
							cue.at >= 0 and cue.at < StoryTimeline.lengthOf(shot),
							`{area}: {cue.sound}'s time`
						)
					end
				end
				t.isTrue(found, `{area}: {cue.sound} is on a real shot`)
			end
		end
	end)

	t.test("every frame is uploaded, both halves", function()
		for area, cutscene in AreaCutscenes do
			t.isTrue(CutsceneRules.playable(cutscene), `{area}'s frames are all uploaded`)
			for _, shot in cutscene.story.shots do
				for _, frame in shot.frames do
					local halves = cutscene.story.pictures[frame.picture]
					t.notNil(halves, `{area}: {frame.picture} has halves`)
					if halves then
						t.isTrue(
							halves.left:match("^rbxassetid://%d+$") ~= nil,
							`{area}: {frame.picture} left`
						)
						t.isTrue(
							halves.right:match("^rbxassetid://%d+$") ~= nil,
							`{area}: {frame.picture} right`
						)
					end
				end
			end
		end
	end)

	t.test("a win over a boss owes the next area's cutscene, once", function()
		-- the King's fall owes Thornwood's; seen, it owes nothing
		t.equal(CutsceneRules.after("MossyGlade", {}), "Thornwood")
		t.equal(CutsceneRules.after("MossyGlade", nil), "Thornwood")
		t.isNil(CutsceneRules.after("MossyGlade", { Thornwood = true }))
		-- the last boss has no area after it, and a made-up area none
		t.isNil(CutsceneRules.after("FrostpeakPass", {}))
		t.isNil(CutsceneRules.after("Nowhere", {}))
		t.isNil(CutsceneRules.after(nil, {}))
		-- an area whose next has no cutscene yet owes none
		for at, area in StoryBeats.order do
			local nextArea = StoryBeats.order[at + 1]
			if nextArea and not AreaCutscenes[nextArea] then
				t.isNil(CutsceneRules.after(area, {}), `{area} has none to follow it yet`)
			end
		end
	end)

	t.test("a client may mark one seen only after the boss before it", function()
		t.equal(CutsceneRules.before("Thornwood"), "MossyGlade")
		t.isNil(CutsceneRules.before("MossyGlade"))
		t.isTrue(CutsceneRules.mayMark("Thornwood", { MossyGlade = true }, {}))
		t.isFalse(CutsceneRules.mayMark("Thornwood", {}, {}))
		t.isFalse(CutsceneRules.mayMark("Thornwood", nil, nil))
		t.isFalse(CutsceneRules.mayMark("Thornwood", { MossyGlade = true }, { Thornwood = true }))
		t.isFalse(CutsceneRules.mayMark("MossyGlade", { MossyGlade = true }, {}))
		t.isFalse(CutsceneRules.mayMark(7, { MossyGlade = true }, {}))
	end)

	t.test("it plays once per player, and only for an area that has one", function()
		local fresh = SaveSchema.migrate(nil)
		t.isNil((next(fresh.cutscenesSeen)), "a new player has seen none")
		t.isTrue(CutsceneRules.owed("Thornwood", fresh.cutscenesSeen))
		fresh.cutscenesSeen.Thornwood = true
		t.isFalse(CutsceneRules.owed("Thornwood", fresh.cutscenesSeen), "not twice")
		local again = SaveSchema.migrate(fresh)
		t.isTrue(again.cutscenesSeen.Thornwood, "kept over a save")
		t.isFalse(CutsceneRules.owed("MossyGlade", {}), "Mossy Glade has the King's story")
		t.isFalse(CutsceneRules.owed("Nowhere", {}))
		t.isFalse(CutsceneRules.owed(nil, {}))
		local old =
			SaveSchema.migrate({ version = 30, cutscenesSeen = { Thornwood = true, Bad = "yes" } })
		t.isTrue(old.cutscenesSeen.Thornwood)
		t.isNil(old.cutscenesSeen.Bad, "only a yes is kept")
	end)
end
