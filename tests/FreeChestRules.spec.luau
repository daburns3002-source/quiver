--!strict
--[[
	The FREE CHEST's rules (`Util/FreeChestRules`, `Config/FreeChest`; owner,
	2026-12-07): in the game only once the owner's community is set, opened
	once, and only by a player who favourited and is in the community.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FreeChest = require(ReplicatedStorage.Shared.Config.FreeChest)
local FreeChestRules = require(ReplicatedStorage.Shared.Util.FreeChestRules)
local TestRunner = require(script.Parent.TestRunner)

local COMMUNITY = 1234567

return function(t: TestRunner.Helper)
	t.test("with no community set the chest is not in the game", function()
		t.isFalse(FreeChestRules.on(0))
		t.isFalse(FreeChestRules.on(-5))
		t.isFalse(FreeChestRules.on(2.5))
		t.isFalse(FreeChestRules.on(0 / 0))
		t.isTrue(FreeChestRules.on(COMMUNITY))
		t.isFalse(FreeChestRules.shown(FreeChestRules.empty(), 0))
		local done = { favourite = true, claimed = false }
		t.isFalse(FreeChestRules.ready(done, true, 0), "nothing to open without one")
		-- the config's own id decides when none is named
		t.equal(FreeChestRules.on(), FreeChestRules.on(FreeChest.communityId))
	end)

	t.test("it is shown until it is opened, and opened once", function()
		t.isTrue(FreeChestRules.shown(nil, COMMUNITY))
		t.isTrue(FreeChestRules.shown(FreeChestRules.empty(), COMMUNITY))
		t.isTrue(FreeChestRules.shown({ favourite = true, claimed = false }, COMMUNITY))
		local opened = { favourite = true, claimed = true }
		t.isFalse(FreeChestRules.shown(opened, COMMUNITY))
		t.isFalse(FreeChestRules.ready(opened, true, COMMUNITY), "never twice")
	end)

	t.test("it opens for a favourite and a member, and for nothing less", function()
		local fresh = FreeChestRules.empty()
		local favourited = { favourite = true, claimed = false }
		t.isFalse(FreeChestRules.ready(nil, true, COMMUNITY))
		t.isFalse(FreeChestRules.ready(fresh, false, COMMUNITY))
		t.isFalse(FreeChestRules.ready(fresh, true, COMMUNITY), "a member who has not favourited")
		t.isFalse(FreeChestRules.ready(favourited, false, COMMUNITY), "a favourite outside it")
		t.isTrue(FreeChestRules.ready(favourited, true, COMMUNITY))
	end)

	t.test("a stored state keeps only its yes flags", function()
		local none = FreeChestRules.read(nil)
		t.isFalse(none.favourite or none.claimed)
		local junk = FreeChestRules.read({ favourite = "yes", claimed = 1 })
		t.isFalse(junk.favourite or junk.claimed)
		local kept = FreeChestRules.read({ favourite = true, claimed = true, other = 3 })
		t.isTrue(kept.favourite and kept.claimed)
		t.isNil((kept :: any).other)
		t.isFalse(FreeChestRules.read("claimed").claimed)
	end)

	t.test("a member is found in Roblox's list by the community's id", function()
		local groups = {
			{ Id = 11, Name = "Another", Rank = 1 },
			{ Id = COMMUNITY, Name = "Ours", Rank = 1 },
		}
		t.isTrue(FreeChestRules.member(groups, COMMUNITY))
		t.isFalse(FreeChestRules.member(groups, 99))
		t.isFalse(FreeChestRules.member({}, COMMUNITY))
		t.isFalse(FreeChestRules.member(nil, COMMUNITY))
		local odd: { any } = {}
		table.insert(odd, "x")
		table.insert(odd, 3)
		table.insert(odd, { Id = tostring(COMMUNITY) })
		t.isFalse(FreeChestRules.member(odd, COMMUNITY))
	end)
end
