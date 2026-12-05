--!strict
--[[
	Asking again for a mesh or a picture that did not come
	(`Shared/Util/Retry`; owner, 2026-12-05: "no missing models or
	textures"): a first try that works waits for nothing; a failure is
	tried again after each wait, in order, and no more; and both fetchers'
	waits are short enough to live with.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Retry = require(ReplicatedStorage.Shared.Util.Retry)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	t.test("a first try that works waits for nothing", function()
		local waited = 0
		local came, tries = Retry.run(function()
			return true
		end, { 1, 2 }, function(seconds)
			waited += seconds
		end)
		t.isTrue(came, "it did not come")
		t.equal(tries, 1)
		t.equal(waited, 0)
	end)

	t.test("a failure is tried again after each wait, in order", function()
		local waits: { number } = {}
		local asked: { number } = {}
		local came, tries = Retry.run(function(try)
			table.insert(asked, try)
			return try == 3
		end, { 0.5, 1.5, 4 }, function(seconds)
			table.insert(waits, seconds)
		end)
		t.isTrue(came, "the third try was not taken")
		t.equal(tries, 3)
		t.equal(#asked, 3)
		t.equal(asked[3], 3)
		-- only the waits before the tries that were made
		t.equal(#waits, 2)
		t.equal(waits[1], 0.5)
		t.equal(waits[2], 1.5)
	end)

	t.test("what never comes is given up on once the tries are spent", function()
		local waited = 0
		local came, tries = Retry.run(function()
			return false
		end, { 1, 2 }, function(seconds)
			waited += seconds
		end)
		t.isFalse(came, "it came")
		t.equal(tries, 3)
		t.equal(waited, 3)
	end)

	t.test("the waits: a mesh never holds a room long, a picture outwaits a hiccup", function()
		local function total(waits: { number }): number
			local sum = 0
			for at, seconds in waits do
				t.isTrue(seconds > 0, "a wait of nothing")
				if at > 1 then
					t.isTrue(seconds > waits[at - 1], "the waits do not grow")
				end
				sum += seconds
			end
			return sum
		end
		t.isTrue(
			#Retry.mesh >= 1 and total(Retry.mesh) <= 2,
			"a missing mesh holds a build over 2 s"
		)
		t.isTrue(#Retry.content >= 2 and total(Retry.content) >= 5, "a picture gives up too soon")
	end)
end
