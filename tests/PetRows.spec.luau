--!strict
--[[
	Where pets follow (`Shared/Util/PetRows`; owner, 2026-12-05: "fix the
	clipping on everything", "it happens when i move"): no pet's front
	reaches its owner, no two pets stand in each other, and a small pet is
	exactly where it was before sizes counted.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PetRows = require(ReplicatedStorage.Shared.Util.PetRows)
local TestRunner = require(script.Parent.TestRunner)

local function size(long: number, wide: number): PetRows.Size
	return { front = long / 2, back = long / 2, wide = wide }
end

local SMALL = size(1.6, 1.4)
--[[ The longest and the widest pets drawn 2.4 studs tall (the Floe Pup,
     the Thorn Princess), measured off `Config/PetModels`. ]]
local LONG = size(5.9, 4.6)
local WIDE = size(3.3, 4.5)

--[[ No pet reaches the owner, and no two pets' boxes overlap. ]]
local function clearOfAll(t: TestRunner.Helper, sizes: { PetRows.Size }, label: string)
	local places = PetRows.places(sizes)
	t.equal(#places, #sizes, label)
	for i, at in places do
		t.isTrue(
			at.Z - sizes[i].front >= PetRows.clear - 1e-6,
			`{label}: pet {i} reaches its owner`
		)
		for j = i + 1, #places do
			local other = places[j]
			local apartX = math.abs(at.X - other.X) - (sizes[i].wide + sizes[j].wide) / 2
			local nearer, further = i, j
			if at.Z > other.Z then
				nearer, further = j, i
			end
			local apartZ = (places[further].Z - sizes[further].front)
				- (places[nearer].Z + sizes[nearer].back)
			t.isTrue(
				apartX >= PetRows.gap - 1e-6 or apartZ >= PetRows.gap - 1e-6,
				`{label}: pets {i} and {j} stand in each other`
			)
		end
	end
end

return function(t: TestRunner.Helper)
	t.test("small pets walk where they always did", function()
		local lone = PetRows.places({ SMALL })
		t.equal(lone[1], Vector3.new(0, 0, 2.5))
		local sizes = table.create(6, SMALL)
		local places = PetRows.places(sizes)
		for i, at in places do
			local row = (i - 1) // 4
			local inRow = math.min(4, 6 - row * 4)
			local column = (i - 1) % 4 - (inRow - 1) / 2
			t.near(at.X, column * 2.8, 1e-6, `pet {i} across`)
			t.near(at.Z, 2.5 + row * 2.8, 1e-6, `pet {i} behind`)
		end
	end)

	t.test("a long pet stands back by what its front needs", function()
		local at = PetRows.places({ LONG })[1]
		t.equal(at.X, 0)
		t.near(at.Z - LONG.front, PetRows.clear, 1e-6)
		-- one whose place is not its middle: the front counts, not the length
		local nosey: PetRows.Size = { front = 2.6, back = 0.4, wide = 1 }
		t.near(PetRows.places({ nosey })[1].Z, PetRows.clear + 2.6, 1e-6)
	end)

	t.test("no pet reaches its owner or stands in another, whatever is equipped", function()
		clearOfAll(t, { LONG }, "one long")
		clearOfAll(t, { WIDE, WIDE }, "two wide")
		clearOfAll(t, { LONG, SMALL, WIDE }, "three mixed")
		clearOfAll(t, { SMALL, LONG, WIDE, SMALL, LONG, WIDE, SMALL }, "two rows mixed")
		clearOfAll(t, table.create(9, LONG), "nine long")
	end)

	t.test("a row stays centred behind its owner", function()
		local places = PetRows.places({ WIDE, SMALL, WIDE })
		t.near(places[2].X, 0, 1e-6)
		t.near(places[1].X, -places[3].X, 1e-6)
	end)

	t.test("nothing is closer than a small pet was", function()
		t.isTrue(PetRows.clear < PetRows.behind, "a small pet would be pushed back too")
		t.isTrue(PetRows.clear >= 1, "a pet's nose may reach into an avatar")
	end)
end
