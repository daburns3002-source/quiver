--!strict
--[[
	The Endless guide (`Config/EndlessGuide`, `Util/EndlessGuideRules`):
	owed once King Bloblin has fallen, a first-time tip so it shows once
	ever, three pages (the gate, the mode, the shop) that are short, well
	marked and say the mode's own numbers, and a gold path that goes when
	the player reaches the gate.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local EndlessGuide = require(ReplicatedStorage.Shared.Config.EndlessGuide)
local EndlessGuideRules = require(ReplicatedStorage.Shared.Util.EndlessGuideRules)
local Lobby = require(ReplicatedStorage.Shared.Config.Lobby)
local PromptText = require(ReplicatedStorage.Shared.Util.PromptText)
local TestRunner = require(script.Parent.TestRunner)
local TipRules = require(ReplicatedStorage.Shared.Util.TipRules)

return function(t: TestRunner.Helper)
	t.test("it is owed once the first area's boss has fallen", function()
		t.equal(EndlessGuideRules.area, "MossyGlade")
		t.isFalse(EndlessGuideRules.owed(nil))
		t.isFalse(EndlessGuideRules.owed({}))
		t.isFalse(EndlessGuideRules.owed({ Thornwood = true }))
		t.isTrue(EndlessGuideRules.owed({ MossyGlade = true }))
	end)

	t.test("it waits for the first area's boss; the gate itself is open from the start", function()
		local gate = nil
		for _, portal in Lobby.portals do
			if portal.name == "Endless" then
				gate = portal
			end
		end
		t.notNil(gate, "an Endless portal")
		-- open from the first join (owner, 2026-12-09)
		t.isNil((gate :: any).atLaunch, "Endless waits on nothing")
		t.isNil((gate :: any).requires, "Endless waits on nothing")
		local first = Lobby.portals[1]
		local levels = first.levels :: { number }
		t.equal(Balance.Stages[levels[#levels]].area, EndlessGuideRules.area)
	end)

	t.test("it is a first-time tip: shown once ever", function()
		t.isTrue(TipRules.isTip(EndlessGuide.tip))
		t.isTrue(TipRules.due(EndlessGuide.tip, {}, {}))
		local seen = {}
		t.isTrue(TipRules.mark(seen, EndlessGuide.tip))
		t.isFalse(TipRules.due(EndlessGuide.tip, seen, {}))
		t.isFalse(TipRules.holds(EndlessGuide.tip))
	end)

	t.test("three pages: the gate, how it works, the shop", function()
		local pages = EndlessGuideRules.pages()
		t.equal(#pages, 3)
		t.isTrue(string.find(pages[1].words, "gate", 1, true) ~= nil, "where the gate is")
		t.isTrue(string.find(pages[2].words, "floors", 1, true) ~= nil, "how the mode works")
		t.isTrue(string.find(pages[3].words, "SOUL SHOP", 1, true) ~= nil, "the shop")
		t.isTrue(string.find(pages[3].words, "Soulstones", 1, true) ~= nil, "what it takes")
	end)

	t.test("every page is short, well marked and has a heading", function()
		for i, page in EndlessGuideRules.pages() do
			t.isTrue(#page.title > 0 and #page.title <= 16, `page {i}'s heading`)
			t.isTrue(PromptText.valid(page.words), `page {i}: a mark is not closed`)
			local plain = PromptText.plain(page.words)
			t.isTrue(#plain > 0, `page {i}: no words`)
			t.isTrue(
				#plain <= EndlessGuide.maxLength,
				`page {i}: {#plain} letters, over {EndlessGuide.maxLength}`
			)
			t.isNil(string.find(page.words, "{", 1, true), `page {i}: a number not filled in`)
		end
	end)

	t.test("the pages say the mode's own numbers", function()
		local how = EndlessGuideRules.pages()[2].words
		t.isTrue(
			string.find(how, `every {Balance.Endless.draftEvery} floors`, 1, true) ~= nil,
			"a card every draftEvery floors"
		)
		t.isTrue(
			string.find(how, `every {Balance.Endless.bossEvery}`, 1, true) ~= nil,
			"a boss every bossEvery floors"
		)
	end)

	t.test("NEXT on every page but the last", function()
		t.equal(EndlessGuideRules.button(1, 3), EndlessGuide.next)
		t.equal(EndlessGuideRules.button(2, 3), EndlessGuide.next)
		t.equal(EndlessGuideRules.button(3, 3), EndlessGuide.done)
	end)

	t.test("the gold path goes at the gate, or when its time is up", function()
		local pointer = EndlessGuide.pointer
		t.isTrue(EndlessGuideRules.pointing(0, pointer.reach + 40))
		t.isTrue(EndlessGuideRules.pointing(pointer.seconds - 1, pointer.reach + 1))
		t.isFalse(EndlessGuideRules.pointing(1, pointer.reach))
		t.isFalse(EndlessGuideRules.pointing(1, 0))
		t.isFalse(EndlessGuideRules.pointing(pointer.seconds, pointer.reach + 40))
		t.isFalse(EndlessGuideRules.pointing(-1, pointer.reach + 40))
	end)
end
