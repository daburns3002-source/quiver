--!strict
--[[
	The mini bosses (`Config/MiniBosses`, `Util/MiniBossRules`): one in the
	middle of every area, in the last room of the level named, made of an
	enemy that room really brings.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local EnemyDesigns = require(ReplicatedStorage.Shared.Config.EnemyDesigns)
local MiniBossRules = require(ReplicatedStorage.Shared.Util.MiniBossRules)
local MiniBosses = require(ReplicatedStorage.Shared.Config.MiniBosses)
local NewEnemies = require(ReplicatedStorage.Shared.Config.NewEnemies)
local TestRunner = require(script.Parent.TestRunner)

local function stageOf(level: string): Balance.StageConfig?
	for _, stage in Balance.Stages do
		if stage.level == level then
			return stage
		end
	end
	return nil
end

--[[ How many levels each area has, by the number its levels start with. ]]
local function levelsIn(): { [string]: number }
	local out: { [string]: number } = {}
	for _, stage in Balance.Stages do
		local area = if stage.level then string.match(stage.level, "^(%d+)%-") else nil
		if area then
			out[area] = (out[area] or 0) + 1
		end
	end
	return out
end

return function(t: TestRunner.Helper)
	t.test(
		"every area has one mini boss, in a level that is neither its first nor its last",
		function()
			local counts = levelsIn()
			local had: { [string]: number } = {}
			for level in MiniBosses.levels do
				local area, number = string.match(level, "^(%d+)%-(%d+)$")
				t.isTrue(area ~= nil, level .. " is no level")
				had[area :: string] = (had[area :: string] or 0) + 1
				local n = tonumber(number) :: number
				t.isTrue(
					n > 1 and n < counts[area :: string],
					level .. " is not in its area's middle"
				)
			end
			for area in counts do
				t.equal(had[area], 1, "area " .. area .. " has not exactly one mini boss")
			end
		end
	)

	t.test("each stands in its level's last room, made of an enemy that room brings", function()
		for level, spec in MiniBosses.levels do
			local stage = stageOf(level)
			t.isTrue(stage ~= nil, level .. " has no stage")
			local rooms = (stage :: Balance.StageConfig).rooms or {}
			local total = #rooms
			t.isTrue(total > 0, level .. " has no rooms")
			t.equal(MiniBossRules.at(stage :: Balance.StageConfig, total, total), spec)
			t.isNil(MiniBossRules.at(stage :: Balance.StageConfig, total - 1, total))
			t.isNil(MiniBossRules.at(stage :: Balance.StageConfig, 1, total))
			local room = Balance.Rooms[rooms[total]]
			local slot = MiniBossRules.slot(room.roster, room.enemyCount, spec.kind)
			t.isTrue(slot ~= nil, level .. "'s last room brings no " .. spec.kind)
			-- no boss shares its room, and it is no boss itself
			for _, config in room.roster do
				t.isNil(config.boss, level .. "'s mini boss shares its room with a boss")
			end
		end
	end)

	t.test("a giant is an enemy the player has met before its room", function()
		for level, spec in MiniBosses.levels do
			if spec.own then
				continue
			end
			local met = false
			for _, stage in Balance.Stages do
				if stage.level == nil then
					continue
				end
				local rooms = stage.rooms or {}
				local upTo = if stage.level == level then #rooms - 1 else #rooms
				for at = 1, upTo do
					for _, config in Balance.Rooms[rooms[at]].roster do
						if config.displayName == spec.kind then
							met = true
						end
					end
				end
				if stage.level == level then
					break
				end
			end
			t.isTrue(met, level .. "'s giant " .. spec.kind .. " is a stranger")
		end
	end)

	t.test(
		"a giant is bigger, tougher, slower, and pays more; an area's own elite is left alone",
		function()
			for level, spec in MiniBosses.levels do
				local stage = stageOf(level) :: Balance.StageConfig
				local rooms = stage.rooms or {}
				local room = Balance.Rooms[rooms[#rooms]]
				local slot = MiniBossRules.slot(room.roster, room.enemyCount, spec.kind) :: number
				local config = room.roster[(slot - 1) % #room.roster + 1]
				local grown = MiniBossRules.grown(config, spec)
				if spec.own then
					t.equal(grown, config)
					continue
				end
				if spec.as then
					--[[ A model of its own: a benched archetype as it is, in
					     the slot of the enemy it stands in for, with a body
					     and a NEW ENEMY! card the dex leaves out. ]]
					local as = (Balance.Benched :: any)[spec.as] :: Balance.EnemyConfig?
					t.notNil(as, level .. ": " .. spec.as .. " is no benched archetype")
					t.equal(grown, as)
					t.equal(grown.displayName, spec.as)
					t.notNil((EnemyDesigns.Imported :: any)[spec.as], spec.as .. " has no body")
					-- with no design of its own, an archetype is a bare hitbox
					t.notNil((EnemyDesigns :: any)[spec.as], spec.as .. " has no design")
					local card = NewEnemies.enemies[spec.as]
					t.notNil(card, spec.as .. " has no NEW ENEMY! card")
					t.isTrue(
						card ~= nil and card.miniBoss == true,
						spec.as .. " would join the dex"
					)
					t.isTrue(grown.health >= config.health * 3, spec.as .. " is hardly tougher")
					t.isTrue(grown.health < 4000, spec.as .. " is as tough as a boss")
					t.isTrue(grown.attackDamage > config.attackDamage)
					t.isTrue(grown.xpReward > config.xpReward)
					t.isNil(grown.boss)
					continue
				end
				t.isTrue(grown ~= config, "a giant is a copy, the enemy's own config untouched")
				t.equal(grown.displayName, config.displayName)
				t.isTrue(grown.hitboxSize.Y > config.hitboxSize.Y)
				-- the body grows as much as the box (a hand-built design is in studs)
				t.near(
					grown.bodyScale :: number,
					grown.hitboxSize.Y / config.hitboxSize.Y,
					1e-6,
					level .. "'s giant has a giant's box and its own small body"
				)
				t.isTrue(grown.health >= config.health * 3, level .. "'s giant is hardly tougher")
				t.isTrue(grown.health < 4000, level .. "'s giant is as tough as a boss")
				t.isTrue(grown.moveSpeed < config.moveSpeed)
				t.isTrue(grown.attackDamage > config.attackDamage)
				t.isTrue(grown.xpReward > config.xpReward)
				t.isNil(grown.boss)
			end
		end
	)

	--[[ No level has a plain giant since the Thornhusk (2026-12-08), so the
	     rule is checked on a spec of its own. ]]
	t.test("a level without a model of its own would still grow a giant", function()
		local config = (Balance.Enemies :: any).BrambleBoar :: Balance.EnemyConfig
		local grown = MiniBossRules.grown(config, { kind = "BrambleBoar", health = 7 })
		t.isTrue(grown ~= config, "a giant is a copy, the enemy's own config untouched")
		t.equal(grown.displayName, config.displayName)
		t.near(grown.health, config.health * 7, 1e-6)
		t.near(grown.bodyScale :: number, grown.hitboxSize.Y / config.hitboxSize.Y, 1e-6)
		t.isTrue(grown.moveSpeed < config.moveSpeed)
		t.isTrue(grown.attackDamage > config.attackDamage)
		t.isTrue(grown.xpReward > config.xpReward)
	end)

	t.test(
		"only a campaign level has one: never the tutorial, Endless or a room mid-level",
		function()
			for _, stage in Balance.Stages do
				local rooms = stage.rooms or {}
				if stage.tutorial or stage.mode ~= "Rooms" or stage.level == nil then
					t.isNil(MiniBossRules.at(stage, #rooms, #rooms))
				end
			end
			t.isNil(MiniBossRules.slot({}, 5, "BroodSlime"))
		end
	)
end
