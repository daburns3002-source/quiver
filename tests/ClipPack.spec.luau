--!strict
--[[
	Packed clips (`Util/ClipPack`, `tools/pack_clips.luau`; owner, 2026-12-09:
	"everything needs to be compacted more so everything will load faster"):
	what is packed comes back the same, number for number, and every clip
	module in the game unpacks into a model's shape. That each one is packed
	is `tools/check.sh`'s to say (a running game cannot read a script's
	source), and that each holds what its generator wrote is checked by
	`tools/pack_clips.luau` before it replaces a file.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClipPack = require(ReplicatedStorage.Shared.Util.ClipPack)
local TestRunner = require(script.Parent.TestRunner)

--[[ Nil when `a` and `b` are the same all the way down (numbers by `==` and,
     for a zero, by sign), else where they first differ. ]]
local function differs(a: any, b: any, path: string): string?
	if type(a) ~= type(b) then
		return `{path}: a {type(a)} and a {type(b)}`
	end
	if type(a) == "number" then
		if a ~= b or (a == 0 and 1 / a ~= 1 / b) then
			return `{path}: {a} and {b}`
		end
		return nil
	end
	if type(a) ~= "table" then
		return if a == b then nil else `{path}: {tostring(a)} and {tostring(b)}`
	end
	for key, value in a do
		local found = differs(value, b[key], `{path}.{tostring(key)}`)
		if found then
			return found
		end
	end
	for key in b do
		if a[key] == nil then
			return `{path}.{tostring(key)}: only in the second`
		end
	end
	return nil
end

local function round(value: any): any
	return ClipPack.unpack(ClipPack.pack(value))
end

return function(t: TestRunner.Helper)
	t.test("a model's shape comes back the same", function()
		local model = {
			joints = {
				{ name = "Root", parent = "", rest = { 0, 0, 0, 0, 0, 0, 1, 1, 1, 1 } },
				{ name = "Body", parent = "Root", rest = { 0, 0.4773, 0, 0, 0, 0, 1, 1, 1, 1 } },
			},
			parts = {
				Body = {
					joint = "Body",
					cframe = { 0, 0.4773, 0, 0, 0, 0, 1 },
					size = { 0.99951, 0.95459, 0.85791 },
				},
			},
			clips = {
				Attack = {
					length = 1.5,
					loops = false,
					joints = {
						Body = {
							pos = {
								times = { 0, 0.18, 1.5 },
								values = { 0, 0, 0, 0, 0.2, 0, 0, -0.03, 0 },
							},
						},
					},
				},
				Idle = { length = 2.6, joints = {} },
			},
		}
		local back = round(model)
		t.equal(differs(model, back, "model"), nil)
		t.isTrue(table.isfrozen(back), "frozen, as a clip module's table was")
		t.equal(back.clips.Attack.loops, false, "a false is kept, not dropped")
	end)

	t.test("no number is rounded", function()
		local lists = {
			{ 0.1, 0.2, 0.3, -0.7, 0.123456 },
			{ 127, -128, 5 },
			{ 32767, -32768 },
			{ 2147483647, -2147483647 },
			{ 12345.6789, -0.0001 },
			-- written to more places than are kept as whole numbers: kept as doubles
			{ 0.1234567, 1 / 3, math.pi },
			{ 1e300, -1e-300, 2 ^ 53 },
			{ -0, 0 },
			{ math.huge, -math.huge },
		}
		for index, list in lists do
			t.equal(differs(list, round(list), `list {index}`), nil)
		end
		local back = round({ 0 / 0 })
		t.isTrue(back[1] ~= back[1], "a NaN stays one")
	end)

	t.test("a list of numbers costs as little as its largest needs", function()
		local small = #ClipPack.pack({ 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8 })
		local wide = #ClipPack.pack({ 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 300.8 })
		local raw = #ClipPack.pack({ 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, math.pi })
		t.equal(wide - small, 8, "a byte each, then two")
		t.equal(raw - small, 56, "eight each when one will not divide back")
	end)

	t.test("a name is written once", function()
		local one = #ClipPack.pack({ { name = "LongJointName" } })
		local two = #ClipPack.pack({ { name = "LongJointName" }, { name = "LongJointName" } })
		t.isTrue(two - one < #"LongJointName", "the second is a reference")
	end)

	t.test("what it cannot pack, and what is not packed, is an error", function()
		t.isFalse((pcall(ClipPack.pack, { [1] = 1, name = "mixed" })))
		t.isFalse((pcall(ClipPack.pack, { run = function() end })))
		t.isFalse((pcall(ClipPack.unpack, "return {}")))
		t.isFalse((pcall(ClipPack.unpack, ClipPack.pack({ 1, 2, 3 }) .. "x")), "bytes left over")
	end)

	t.test("every clip module unpacks into a model", function()
		local folder = ReplicatedStorage.Shared.Config:FindFirstChild("ModelClips")
		t.notNil(folder, "Config/ModelClips")
		if not folder then
			return
		end
		local modules = 0
		for _, module in folder:GetChildren() do
			if not module:IsA("ModuleScript") then
				continue
			end
			modules += 1
			local ok, model = pcall(require :: any, module)
			t.isTrue(ok, `{module.Name} loads`)
			if not ok then
				continue
			end
			-- an effect that only stands there (FxBlastArrows) has parts and nothing else
			t.isTrue(type(model.joints) == "table", `{module.Name} has its joints`)
			t.isTrue(
				type(model.parts) == "table" and next(model.parts) ~= nil,
				`{module.Name} has parts`
			)
			t.isTrue(type(model.clips) == "table", `{module.Name} has its clips`)
			for name, clip in model.clips do
				t.isTrue(
					type(clip.length) == "number" and clip.length > 0,
					`{module.Name}.{name} has a length`
				)
				for joint, tracks in clip.joints do
					for kind, track in tracks do
						local per = if kind == "rot" then 4 else 3
						t.equal(
							#track.values,
							#track.times * per,
							`{module.Name}.{name}.{joint}.{kind}: {per} values a time`
						)
					end
				end
			end
		end
		t.isTrue(modules >= 150, "the folder's modules were found")
	end)
end
