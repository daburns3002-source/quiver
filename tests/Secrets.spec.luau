--!strict
--[[
	The secrets (`Config/Secrets`, `Util/SecretRules`): which fights hold
	them and what one rolls, the found set's count, the daily ones' day, the
	fountain's laps, the gold rush's coins, and the three secret bodies
	fitting their boxes as every enemy's must (`EnemyDesigns.spec`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local EnemyModel = require(ServerScriptService.Server.Enemies.EnemyModel)
local Season = require(ReplicatedStorage.Shared.Config.Season)
local SecretRules = require(ReplicatedStorage.Shared.Util.SecretRules)
local Secrets = require(ReplicatedStorage.Shared.Config.Secrets)
local TestRunner = require(script.Parent.TestRunner)
local TrailRules = require(ReplicatedStorage.Shared.Util.TrailRules)
local Trails = require(ReplicatedStorage.Shared.Config.Trails)

return function(t: TestRunner.Helper)
	t.test("eight secrets, each named, four in runs and four in the lobby", function()
		t.equal(#Secrets.order, 8)
		local places: { [string]: number } = { Run = 0, Lobby = 0 }
		for _, key in Secrets.order do
			local secret = Secrets.secrets[key]
			local name: string = key
			t.isTrue(secret ~= nil and #secret.name > 0, name)
			places[secret.place] += 1
			t.isTrue(SecretRules.isKey(key))
		end
		t.equal(places.Run, 4)
		t.equal(places.Lobby, 4)
		t.isFalse(SecretRules.isKey("Nope"))
		t.isFalse(SecretRules.isKey(3))
	end)

	t.test("finding every one gives a title and a trail that exist", function()
		t.isTrue(Season.titles[Secrets.title] ~= nil, "the title")
		t.isTrue(Trails.trails[Secrets.trail] ~= nil, "the trail")
		t.isTrue(table.find(Trails.order, Secrets.trail) ~= nil, "listed on TRAILS")
		t.isNil(TrailRules.price(Secrets.trail), "never sold")
		t.equal(TrailRules.howTo(Secrets.trail, {} :: any), "FIND EVERY SECRET")
	end)

	t.test("the count and every one found", function()
		t.equal(SecretRules.count({}), 0)
		t.equal(SecretRules.count({ Stowaway = true, Nope = true }), 1, "only secrets count")
		local all: { [string]: boolean } = {}
		for _, key in Secrets.order do
			all[key] = true
		end
		t.isTrue(SecretRules.all(all))
		local most: { [string]: boolean } = {}
		for key in all do
			if key ~= "GoldRush" then
				most[key] = true
			end
		end
		t.isFalse(SecretRules.all(most))
	end)

	t.test("no secrets in the tutorial, a boss's fight or anything else", function()
		t.isTrue(SecretRules.eligible("Rooms", false, false))
		t.isTrue(SecretRules.eligible("Waves", nil, false))
		t.isTrue(SecretRules.eligible("Endless", nil, false))
		t.isFalse(SecretRules.eligible("Rooms", true, false), "the tutorial")
		t.isFalse(SecretRules.eligible("Waves", false, true), "a boss")
		t.isFalse(SecretRules.eligible(nil, false, false))
		local roll = SecretRules.roll(Random.new(1), false)
		t.isFalse(roll.rock or roll.chest or roll.rush or roll.bloblin)
	end)

	t.test("a fight rolls a rock or a chest, never both, near the chances", function()
		local random = Random.new(20261205)
		local counts: { [string]: number } = { rock = 0, chest = 0, rush = 0, bloblin = 0 }
		local fights = 20000
		for _ = 1, fights do
			local roll = SecretRules.roll(random, true)
			t.isFalse(roll.rock and roll.chest)
			for key in counts do
				if (roll :: any)[key] then
					counts[key] += 1
				end
			end
		end
		for key, n in counts do
			local chance = (Secrets.chances :: any)[key]
			t.near(n / fights, chance, 0.01, key)
		end
	end)

	t.test("a daily secret pays once a reward day", function()
		t.isTrue(SecretRules.dailyOpen(nil, 100))
		t.isTrue(SecretRules.dailyOpen(99, 100))
		t.isFalse(SecretRules.dailyOpen(100, 100))
	end)

	t.test("the wish takes three laps the same way, either way", function()
		local function walk(turns: number, steps: number): number
			local total, angle = 0, 0
			for step = 1, steps do
				local next = turns * 2 * math.pi * step / steps
				total += SecretRules.turn(angle, next)
				angle = next
			end
			return total
		end
		t.isFalse(SecretRules.wished(walk(2.9, 300)))
		t.isTrue(SecretRules.wished(walk(3.02, 300)))
		t.isTrue(SecretRules.wished(walk(-3.02, 300)), "the other way round")
		-- back and forth adds up to nothing
		local total = walk(1.5, 150) + walk(-1.5, 150)
		t.isFalse(SecretRules.wished(total))
		t.near(SecretRules.turn(3, -3), 2 * math.pi - 6, 1e-9, "the short way across the seam")
	end)

	t.test("a gold rush pays three times a kill's coins in all", function()
		t.equal(SecretRules.rushExtra(6, 5), 6 * 5 * (Secrets.rushCoins - 1))
		t.equal(SecretRules.rushExtra(0, 5), 0)
		t.equal(SecretRules.rushExtra(-2, 5), 0)
		t.equal(SecretRules.prizeCoins(250, 0.6), 150)
	end)

	t.test("the secret bodies fit their boxes and can flash", function()
		for _, config in { Secrets.bloblin, Secrets.rock, Secrets.chest } do
			local design = EnemyModel.designFor(config)
			t.isTrue(design ~= nil, config.displayName)
			local half = config.hitboxSize / 2
			local low = Vector3.one * math.huge
			local high = -Vector3.one * math.huge
			local flashes = 0
			for _, spec in design :: any do
				if spec.tint ~= false then
					flashes += 1
				end
				if spec.name == "Shadow" then
					continue
				end
				local cf = EnemyModel.localCFrame(spec)
				local size = spec.size / 2
				for x = -1, 1, 2 do
					for y = -1, 1, 2 do
						for z = -1, 1, 2 do
							local corner = cf * Vector3.new(size.X * x, size.Y * y, size.Z * z)
							low = low:Min(corner)
							high = high:Max(corner)
						end
					end
				end
			end
			t.isTrue(flashes > 0, `{config.displayName} has nothing to flash`)
			t.isTrue(low.X >= -half.X - 1e-3 and high.X <= half.X + 1e-3, `{config.displayName} X`)
			t.isTrue(low.Y >= -half.Y - 1e-3 and high.Y <= half.Y + 1e-3, `{config.displayName} Y`)
			t.isTrue(low.Z >= -half.Z - 1e-3 and high.Z <= half.Z + 1e-3, `{config.displayName} Z`)
			t.isTrue(
				config.secret == "Flee" or config.secret == "Still",
				`{config.displayName} is a secret`
			)
			t.equal(config.xpReward, 0)
			t.equal(config.attackDamage, 0)
		end
	end)
end
