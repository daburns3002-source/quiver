--!strict
--[[
	Frostpeak Pass's Icefall rooms (`Arena/Icefall`, `Balance.Icefall`;
	docs/FROSTPEAK-PASS.md): where a volley lands, and that the numbers
	leave a player room to answer it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Icefall = require(ServerScriptService.Server.Arena.Icefall)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	local config = Balance.Icefall
	local half = Vector2.new(Balance.Arena.size.X / 2, Balance.Arena.size.Z / 2)

	t.test("a volley marks the player and spots apart from each other, inside the room", function()
		for seed = 1, 20 do
			local target = Vector3.new(3, 4, -5)
			local spots = Icefall.spots(config.count, target, half, config.radius, Random.new(seed))
			t.equal(#spots, config.count, "every icicle finds a spot")
			t.near(spots[1].X, target.X, 1e-6)
			t.near(spots[1].Z, target.Z, 1e-6)
			t.near(spots[1].Y, 0, 1e-6)
			for i, spot in spots do
				if i > 1 then
					t.isTrue(math.abs(spot.X) <= half.X - config.radius + 1e-6, "inside the walls")
					t.isTrue(math.abs(spot.Z) <= half.Y - config.radius + 1e-6, "inside the walls")
				end
				for j = i + 1, #spots do
					t.isTrue(
						(spots[j] - spot).Magnitude >= config.radius * 2 - 1e-6,
						"two rings never overlap: stepping out of one is not stepping into another"
					)
				end
			end
		end
	end)

	t.test("with nobody to aim at it still falls, on the room", function()
		local spots = Icefall.spots(config.count, nil, half, config.radius, Random.new(7))
		t.equal(#spots, config.count)
	end)

	t.test("a ring can be walked out of, even chilled, and the room is not all rings", function()
		local pace = Balance.Player.moveSpeed * Balance.Chill.slow
		t.isTrue(
			(config.radius + 1) / pace < config.warn,
			"from its middle to clear of its edge inside the warning"
		)
		t.isTrue(config.every > config.warn * 2, "a breath between volleys")
		t.isTrue(config.count >= 1, "something falls")
		local rings = config.count * math.pi * config.radius ^ 2
		t.isTrue(
			rings < Balance.Arena.size.X * Balance.Arena.size.Z / 4,
			"less than a quarter of the floor is marked at once"
		)
		t.isTrue(
			config.damage > 0 and config.damage < Balance.Player.maxHealth / 4,
			"a hazard stings; the enemies are the fight"
		)
	end)
end
