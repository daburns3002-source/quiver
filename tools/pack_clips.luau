--[[
	Packs every `src/shared/Config/ModelClips/<Model>.luau` in place: the
	tables a generator wrote become one string read by `Util/ClipPack`
	(docs/PERFORMANCE.md, "Packed clips").

	    lune run tools/pack_clips.luau            # pack whatever is not packed yet
	    lune run tools/pack_clips.luau --check    # say what is not packed; change nothing

	Run it after any generator that writes that folder (`glb_clips_to_luau.py`,
	`pet_motions.py`); `tools/check.sh` fails on a module left unpacked. To
	read a clip's numbers again, regenerate the module from the model's own
	files: a packed module is not for reading.

	Before a file is replaced, the new source is loaded as the game would load
	it and what it returns is compared with the tables the old source
	returned: every key, string and number the same (numbers by `==`, and by
	sign for a zero). A module that does not come back the same is left as it
	was and the run fails.

	Lune is not one of the project's rokit tools: this used 0.11.0.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ClipPack = require("../src/shared/Util/ClipPack")

local DIR = "src/shared/Config/ModelClips"
local MARK = "ClipPack.unpack("

--[[ `bytes` as a Luau string literal's inside: printable characters as they
     are, a quote and a backslash by their short escapes, the rest as decimal
     escapes, as short as the next character lets them be. Three digits
     before a digit, as Luau needs, and before a letter a to f as well:
     selene 0.32 reads such a letter as one more digit of the escape and
     warns that it is past 255. ]]
local function literal(bytes: string): string
	local out = table.create(#bytes)
	local n = #bytes
	for i = 1, n do
		local byte = string.byte(bytes, i)
		if byte == 34 or byte == 92 then
			out[i] = "\\" .. string.char(byte)
		elseif byte >= 32 and byte <= 126 then
			out[i] = string.char(byte)
		else
			local nextByte = if i < n then string.byte(bytes, i + 1) else 0
			local digit = nextByte >= 48 and nextByte <= 57
			local hex = (nextByte >= 65 and nextByte <= 70) or (nextByte >= 97 and nextByte <= 102)
			if digit or hex then
				out[i] = string.format("\\%03d", byte)
			else
				out[i] = "\\" .. tostring(byte)
			end
		end
	end
	return table.concat(out)
end

local function same(a: any, b: any, path: string): string?
	if type(a) ~= type(b) then
		return `{path}: a {type(a)} became a {type(b)}`
	end
	if type(a) == "number" then
		if a ~= b or (a == 0 and 1 / a ~= 1 / b) then
			return `{path}: {a} became {b}`
		end
		return nil
	end
	if type(a) ~= "table" then
		return if a == b then nil else `{path}: {tostring(a)} became {tostring(b)}`
	end
	for key, value in a do
		local problem = same(value, b[key], `{path}.{tostring(key)}`)
		if problem then
			return problem
		end
	end
	for key in b do
		if a[key] == nil then
			return `{path}.{tostring(key)}: not in the original`
		end
	end
	return nil
end

--[[ What a module's source returns. `script` and `require` are stood in for
     so a packed module's own `require(script.Parent...)` finds `ClipPack`. ]]
local function run(source: string, name: string): any
	local chain: any = setmetatable({}, {
		__index = function(self)
			return self
		end,
	})
	local load = luau.load(source, {
		debugName = name,
		environment = {
			script = chain,
			require = function()
				return ClipPack
			end,
		},
	})
	return load()
end

local function header(source: string): string
	local from = string.find(source, "--[[", 1, true)
	local to = from and string.find(source, "]]", from, true)
	if not from or not to then
		return ""
	end
	local body = string.sub(source, from + 4, to - 1)
	return (string.gsub(body, "^%s*\n", ""))
end

local checkOnly = table.find(process.args, "--check") ~= nil
local packed, skipped, failed = 0, 0, 0
local before, after = 0, 0
local names = fs.readDir(DIR)
table.sort(names)
for _, file in names do
	if not string.match(file, "%.luau$") then
		continue
	end
	local path = `{DIR}/{file}`
	local source = fs.readFile(path)
	if string.find(source, MARK, 1, true) then
		skipped += 1
		continue
	end
	if checkOnly then
		print(`not packed: {path}`)
		failed += 1
		continue
	end
	local model = string.sub(file, 1, -6)
	local original = run(source, model)
	local bytes = ClipPack.pack(original)
	local text = table.concat({
		"--!strict",
		"--[[",
		`\t{model}'s clips, packed by tools/pack_clips.luau: the tables its generator`,
		"\twrote, as one string that `Util/ClipPack` unpacks into those same tables",
		"\tthe first time the model is used. Never hand-edit: regenerate with the",
		"\ttool named below, then pack again.",
		"",
		(string.gsub(header(source), "%s+$", "")),
		"]]",
		"",
		"local ClipPack = require(script.Parent.Parent.Parent.Util.ClipPack)",
		"",
		`return ClipPack.unpack("{literal(bytes)}")`,
		"",
	}, "\n")
	local problem = same(original, run(text, model), model)
	if problem then
		print(`NOT THE SAME, left as it was: {problem}`)
		failed += 1
		continue
	end
	fs.writeFile(path, text)
	packed += 1
	before += #source
	after += #text
end

print(
	`packed {packed} ({before} bytes of source to {after}), already packed {skipped}, failed {failed}`
)
if failed > 0 then
	process.exit(1)
end
