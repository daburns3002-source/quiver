--!strict
--[[
	The music table (`Config/Music`): every id is empty or an asset, and the
	intro's title theme loops only after the cutscene's cut to the picture
	(`Config/Intro.revealAt`), so the loop never replays the build.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AreaCutscenes = require(ReplicatedStorage.Shared.Config.AreaCutscenes)
local Intro = require(ReplicatedStorage.Shared.Config.Intro)
local Music = require(ReplicatedStorage.Shared.Config.Music)
local StoryTimeline = require(ReplicatedStorage.Shared.Util.StoryTimeline)
local TestRunner = require(script.Parent.TestRunner)

local function isAsset(id: string): boolean
	return id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil
end

return function(t: TestRunner.Helper)
	t.test("every track is empty or a Roblox asset, its loop inside it", function()
		for name, list in Music.playlists :: { [string]: { Music.Track } } do
			for _, track in list do
				t.isTrue(
					isAsset(track.id),
					`{name}'s {track.name} id {track.id} is not an asset id`
				)
				t.isTrue(
					(track.loopStart == nil) == (track.loopEnd == nil),
					`{track.name} has half a loop`
				)
				if track.loopStart and track.loopEnd then
					t.isTrue(track.loopStart < track.loopEnd, `{track.name}'s loop runs backwards`)
				end
			end
		end
	end)

	t.test(
		"every area cutscene has its theme, a part of the sprite that lasts to the black",
		function()
			local parts: { { number } } = {}
			for area, cutscene in AreaCutscenes do
				local track = (Music.areas :: { [string]: Music.Track })[area]
				t.isTrue(track ~= nil, `{area}'s cutscene has no theme`)
				if not track then
					continue
				end
				t.isTrue(
					isAsset(track.id) and track.id ~= "",
					`{area}'s theme id {track.id} is not an asset id`
				)
				local region = track.region
				t.isTrue(region ~= nil and #region == 2, `{area}'s theme has no part of the sprite`)
				if region then
					t.isTrue(region[1] >= 0 and region[2] > 0, `{area}'s part runs backwards`)
					local black = StoryTimeline.blackAt(cutscene.story :: any)
					t.isTrue(
						region[2] >= black,
						`{area}'s theme ends at {region[2]} s, before the black at {black} s`
					)
					table.insert(parts, region)
				end
			end
			table.sort(parts, function(a, b)
				return a[1] < b[1]
			end)
			for i = 2, #parts do
				t.isTrue(
					parts[i - 1][1] + parts[i - 1][2] <= parts[i][1],
					"two area themes' parts overlap"
				)
			end
		end
	)

	t.test("the title theme loops only after the cut, round a long region", function()
		local intro = Music.intro
		local start, finish = intro.loopStart, intro.loopEnd
		t.isTrue(isAsset(intro.id), `the title theme's id {intro.id} is not an asset id`)
		t.isTrue(start ~= nil and finish ~= nil, "the title theme has no loop for the title screen")
		if start and finish then
			t.isTrue(start >= Intro.revealAt, "the loop would replay the build before the cut")
			t.isTrue(finish - start > 10, "the title screen's loop is too short to sit under")
		end
	end)
end
