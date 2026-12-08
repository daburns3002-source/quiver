--!strict
--[[
	Where a level's mini boss is and what it is made of (`Config/MiniBosses`):
	pure, so `tests/MiniBoss.spec` holds it without a running game.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local MiniBosses = require(ReplicatedStorage.Shared.Config.MiniBosses)

local MiniBossRules = {}

--[[ The mini boss of room `position` of `stage`, a level of `total` rooms:
     only a campaign level's last room, and only the levels named. Hard
     mode plays the same level, so it has one too. ]]
function MiniBossRules.at(
	stage: Balance.StageConfig,
	position: number,
	total: number
): MiniBosses.Spec?
	if stage.tutorial or stage.mode ~= "Rooms" or stage.level == nil or position ~= total then
		return nil
	end
	return MiniBosses.levels[stage.level]
end

--[[ Which of a fight's `count` spawns, in order from 1, is the mini boss:
     the first of its kind. The roster is cycled through
     (`EnemyManager.spawnWave`). Nil when none of them is that kind. ]]
function MiniBossRules.slot(roster: { Balance.EnemyConfig }, count: number, kind: string): number?
	if #roster == 0 then
		return nil
	end
	for index = 1, count do
		if roster[(index - 1) % #roster + 1].displayName == kind then
			return index
		end
	end
	return nil
end

--[[ The mini boss's own config: the enemy's, grown. An area's own elite
     (`own`) is left as it is. ]]
function MiniBossRules.grown(
	config: Balance.EnemyConfig,
	spec: MiniBosses.Spec
): Balance.EnemyConfig
	if spec.own then
		return config
	end
	--[[ A mini boss with a body of its own: its own archetype, as it is. ]]
	local as = if spec.as then (Balance.Benched :: any)[spec.as] :: Balance.EnemyConfig? else nil
	if as then
		return as
	end
	local grown = table.clone(config)
	grown.hitboxSize = config.hitboxSize * MiniBosses.size
	grown.bodyScale = (config.bodyScale or 1) * MiniBosses.size
	grown.health = config.health * (spec.health or 1)
	grown.moveSpeed = config.moveSpeed * MiniBosses.speed
	grown.attackDamage = config.attackDamage * MiniBosses.damage
	grown.xpReward = config.xpReward * MiniBosses.xp
	return grown
end

return MiniBossRules
