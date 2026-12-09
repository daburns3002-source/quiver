--!strict
--[[
	The later areas' enemies attack less often (`Balance.AreaAttackPace`,
	`EnemyManager.areaPace`; owner, 2026-12-08: "make area 4, 5, and 6
	easier", "make the enemies not attack as often"). Each value divides
	every archetype's `attackCooldown` and a boss's rest between moves.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	t.test("every paced area is a real one, and slows its attacks", function()
		local areas: { [string]: boolean } = {}
		for _, stage in Balance.Stages do
			if stage.area then
				areas[stage.area] = true
			end
		end
		for area, pace in Balance.AreaAttackPace do
			t.isTrue(areas[area] == true, `{area} is no stage's area`)
			t.isTrue(pace > 0 and pace <= 1, `{area} attacks {pace} as often`)
		end
	end)

	t.test("areas 4, 5 and 6 attack less often; 1, 2 and 3 as before", function()
		for _, area in { "BogheartCaverns", "WindsweptCliffs", "FrostpeakPass" } do
			local pace = Balance.AreaAttackPace[area]
			t.isTrue(pace ~= nil and pace < 1, `{area} is not slowed`)
		end
		for _, area in { "MossyGlade", "Thornwood", "DrownedVillage" } do
			t.isNil(Balance.AreaAttackPace[area], `{area} is slowed`)
		end
	end)
end
