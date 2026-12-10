--!strict
--[[
	The area cutscenes (`Config/AreaCutscenes`), each ported from its own
	approved Claude Design project and drawn by `Util/StoryMotion` as the
	King's is (`tests/StoryMotion.spec`).

	Each one's groups cover every frame once, in order, on both stages; the
	camera never shows past a frame's edge; a tall screen has the same
	shots under a camera of its own (a subject centred, a wide shot panned,
	no faster than the King's phone version); it fades in and out of black;
	every overlay block sits on whole pixels and there are not too many;
	the later areas' own overlays and camera moves (`Look.worldFx`,
	`Look.screenFx`, sway, timed flashes, a late kick) show at their moments;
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
	t.test("taken out (owner, 2026-12-09): none plays, none is owed", function()
		t.isFalse(CutsceneRules.on)
		for area in AreaCutscenes do
			t.isNil(CutsceneRules.of(area), `{area} plays nothing`)
			t.isFalse(CutsceneRules.owed(area, {}), `{area} is not owed`)
			t.isFalse(
				CutsceneRules.mayMark(area, { MossyGlade = true }, {}),
				`{area} is not marked`
			)
		end
		t.isNil(CutsceneRules.after("MossyGlade", {}), "the King's fall owes nothing")
	end)

	-- what follows pins the cutscenes and their rules as they play with the
	-- switch on, so they come back as they were
	local wasOn = CutsceneRules.on
	CutsceneRules.on = true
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

	t.test("each later area runs its Design's own length, with its black", function()
		local lengths: { [string]: number } = {
			DrownedVillage = 29.9,
			BogheartCaverns = 28.9,
			WindsweptCliffs = 26.9,
			FrostpeakPass = 26.6,
		}
		for area, length in lengths do
			local cutscene = AreaCutscenes[area]
			t.near(cuesOf(cutscene).black + cutscene.story.blackHold, length, 1e-6)
		end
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

	t.test("a tall screen has the same shots with a camera of its own", function()
		for area, cutscene in AreaCutscenes do
			local wide, tall = cutscene.look.landscape, cutscene.look.portrait
			t.equal(#tall.groups, #wide.groups, `{area}: as many groups`)
			local reframed = 0
			for i, group in tall.groups do
				local from = wide.groups[i]
				t.isTrue(group.f == from.f, `{area} group {i}: the same frames`)
				t.isTrue(group.fx == from.fx, `{area} group {i}: the same overlays`)
				t.equal(group.e, from.e, `{area} group {i}: the same ease`)
				t.isTrue(group.s[1] >= 1 and group.s[2] >= 1, `{area} group {i} fills the screen`)
				if group.c ~= from.c then
					reframed += 1
				end
			end
			t.isTrue(
				reframed * 2 > #tall.groups,
				`{area}: most shots are framed again ({reframed} of {#tall.groups})`
			)
		end
	end)

	t.test("a tall screen's camera is never pinned to a frame's side", function()
		for area, cutscene in AreaCutscenes do
			local look = cutscene.look
			local tall = look.portrait
			for i, group in tall.groups do
				for k = 1, 2 do
					local half = tall.stage.X / (2 * tall.base * group.s[k])
					local x = group.c[k][1]
					t.isTrue(
						x >= half and x <= look.image.X - half,
						`{area} group {i}: centre {x} is {half} px from a side`
					)
				end
			end
		end
	end)

	t.test("a tall screen's pans are no faster than the King's own", function()
		--[[ The opening's phone version sweeps a frame at up to 800 px of
		     screen a second (its "Pan" shot); faster than that a face is
		     gone before it is seen. ]]
		for area, cutscene in AreaCutscenes do
			local tall = cutscene.look.portrait
			local holds = {}
			for _, shot in cutscene.story.shots do
				for _, frame in shot.frames do
					table.insert(holds, frame.hold)
				end
			end
			for i, group in tall.groups do
				local seconds = 0
				for _, n in group.f do
					seconds += holds[n]
				end
				local px = math.abs(group.c[2][1] - group.c[1][1])
					* tall.base
					* math.max(group.s[1], group.s[2])
				t.isTrue(
					px / seconds <= 800,
					`{area} group {i} pans {math.round(px / seconds)} px a second`
				)
			end
		end
	end)

	t.test("on a tall screen the heroes' last stand is panned, mage to knight", function()
		local last: { [string]: number } = {
			Thornwood = 16,
			DrownedVillage = 16,
			BogheartCaverns = 16,
			WindsweptCliffs = 15,
		}
		for area, i in last do
			local group = AreaCutscenes[area].look.portrait.groups[i]
			t.isTrue(group.c[1][1] <= 450, `{area}: it starts on the mage`)
			t.isTrue(group.c[2][1] >= 800, `{area}: it ends on the knight`)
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

	--[[ Draws `area`'s landscape stage `after` seconds into frame `frame`. ]]
	local function drawAt(scene: StoryMotion.Scene, area: string, frame: number, after: number)
		local cutscene = AreaCutscenes[area]
		local cues = cuesOf(cutscene)
		StoryMotion.draw(
			scene,
			cutscene.look.landscape,
			cues,
			cues.starts[frame] + after,
			always,
			cutscene.look
		)
	end

	--[[ How many of the blocks over the groups are `colour`. ]]
	local function blocksOf(scene: StoryMotion.Scene, colour: Color3): number
		local n = 0
		for i = 1, scene.count do
			local r = scene.layers[i].rects
			for b = 1, r.n do
				if r.colour[b] == colour then
					n += 1
				end
			end
		end
		return n
	end

	local function groupBlocks(scene: StoryMotion.Scene): number
		local n = 0
		for i = 1, scene.count do
			n += scene.layers[i].rects.n
		end
		return n
	end

	t.test("Old Tollcrab's eyes light, his bell flashes and rings", function()
		local scene = StoryMotion.newScene()
		drawAt(scene, "DrownedVillage", 22, 0.2)
		-- two eyes, two outlines of four sides each
		t.equal(blocksOf(scene, Color3.fromRGB(93, 255, 90)), 2 * 2 * 4)
		drawAt(scene, "DrownedVillage", 23, 0.01)
		t.isTrue(scene.flash > 0.3, "the BONG's flash")
		drawAt(scene, "DrownedVillage", 23, 0.5)
		local rings = blocksOf(scene, AreaCutscenes.DrownedVillage.look.ringColour)
		t.isTrue(rings > 24, `{rings} blocks of the bell's rings`)
		-- before he strikes it, none
		drawAt(scene, "DrownedVillage", 22, 0.5)
		t.equal(blocksOf(scene, AreaCutscenes.DrownedVillage.look.ringColour), 0)
	end)

	t.test("the caverns' glows come on one by one, and Gulp's gulp throws bog water", function()
		local scene = StoryMotion.newScene()
		-- the first glowcap at once, the fifth 1.1 s in: two outlines of four sides each
		drawAt(scene, "BogheartCaverns", 5, 0.5)
		t.equal(blocksOf(scene, Color3.fromRGB(214, 255, 90)), 2 * 2 * 4)
		drawAt(scene, "BogheartCaverns", 5, 1.5)
		local lit = blocksOf(scene, Color3.fromRGB(214, 255, 90))
		-- all five by now (the camera has slid one partly off screen)
		t.isTrue(lit > 4 * 2 * 4 and lit <= 5 * 2 * 4, `{lit} glowcap blocks`)
		drawAt(scene, "BogheartCaverns", 21, 0.01)
		t.isTrue(scene.flash > 0.3, "the gulp's flash")
		drawAt(scene, "BogheartCaverns", 21, 0.3)
		t.isTrue(groupBlocks(scene) > 26, "drops and rings")
		-- the island only breathes: no overlay, the camera in and out again
		drawAt(scene, "BogheartCaverns", 13, 0.8)
		t.equal(groupBlocks(scene), 0)
		local mid = scene.layers[1].s
		drawAt(scene, "BogheartCaverns", 13, 0.1)
		t.isTrue(mid > scene.layers[1].s + 0.05, "the breath zooms in at its middle")
	end)

	t.test("the cliffs' lightning flashes on time, and the wind stops dead", function()
		local scene = StoryMotion.newScene()
		drawAt(scene, "WindsweptCliffs", 8, 0.01)
		t.near(scene.flash, 0.8 * (1 - 0.01 / 0.22), 1e-6)
		-- the Roc soaring: two flashes, 0.3 s and 0.7 s in, dark between
		drawAt(scene, "WindsweptCliffs", 18, 0.31)
		t.isTrue(scene.flash > 0.6, "the first")
		drawAt(scene, "WindsweptCliffs", 18, 0.6)
		t.equal(scene.flash, 0)
		drawAt(scene, "WindsweptCliffs", 18, 0.71)
		t.isTrue(scene.flash > 0.6, "the second")
		-- rain: 80 streaks of three blocks, less what falls off screen
		drawAt(scene, "WindsweptCliffs", 1, 1)
		t.isTrue(scene.screen.n > 120 and scene.screen.n <= 240, `{scene.screen.n} rain blocks`)
		-- the bridge sways: the camera moves sideways and back
		drawAt(scene, "WindsweptCliffs", 2, 0.3)
		local left = scene.layers[1].tx
		drawAt(scene, "WindsweptCliffs", 2, 1.6)
		t.isTrue(math.abs(scene.layers[1].tx - left) > 20, "the sway")
		-- the still shot: no rain, no shake, nothing drawn over it
		drawAt(scene, "WindsweptCliffs", 10, 0.9)
		t.equal(scene.screen.n, 0)
		t.equal(groupBlocks(scene), 0)
	end)

	t.test("Frostpeak's snow blows, and the second chest beat kicks half a second on", function()
		local scene = StoryMotion.newScene()
		drawAt(scene, "FrostpeakPass", 1, 1)
		t.isTrue(scene.screen.n > 30 and scene.screen.n <= 70, `{scene.screen.n} snow blocks`)
		drawAt(scene, "FrostpeakPass", 10, 0.49)
		local before = scene.layers[1].s
		drawAt(scene, "FrostpeakPass", 10, 0.51)
		t.isTrue(scene.layers[1].s > before + 0.03, "the second beat's kick")
		-- his eyes: two boxes, two outlines of four sides each
		drawAt(scene, "FrostpeakPass", 7, 0.2)
		t.equal(blocksOf(scene, Color3.fromRGB(127, 220, 255)), 2 * 2 * 4)
		-- the roar comes on the group's second frame, not its first
		drawAt(scene, "FrostpeakPass", 10, 0.3)
		t.equal(groupBlocks(scene), 0)
		drawAt(scene, "FrostpeakPass", 11, 0.3)
		t.isTrue(groupBlocks(scene) > 22, "frost and rings")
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
		-- and so on down the story, each boss to the next area's
		t.equal(CutsceneRules.after("Thornwood", {}), "DrownedVillage")
		t.equal(CutsceneRules.after("DrownedVillage", {}), "BogheartCaverns")
		t.equal(CutsceneRules.after("BogheartCaverns", {}), "WindsweptCliffs")
		t.equal(CutsceneRules.after("WindsweptCliffs", {}), "FrostpeakPass")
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
	CutsceneRules.on = wasOn
end
