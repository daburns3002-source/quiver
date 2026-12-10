--!strict
--[[
	A model's clips as one packed string instead of Luau tables (owner,
	2026-12-09: "everything needs to be compacted more so everything will
	load faster").

	`Config/ModelClips` was 6.6 MB of the 10.2 MB of compiled shared code
	every client is sent at every join, and every portal is a join: a clip is
	a long list of numbers, and a number in a table costs an instruction and
	an eight-byte constant. Here a list of numbers is kept as whole numbers of
	one, two or four bytes with the count of decimal places they were written
	to, and every name is written once.

	**Nothing is rounded.** A number written `0.4773` in the source is the
	double nearest to 4773 / 10000, and dividing 4773 by 10000 gives that same
	double, so `unpack(pack(value))` is the value it was given, number for
	number. `pack` checks every number that way as it goes and keeps as a
	whole double any list that does not come back exactly;
	`tools/pack_clips.luau` then unpacks what it wrote and compares it with
	the tables it read before it replaces a file.

	Pure: `tests/ClipPack.spec`. A clip module is read on the first use of its
	model (`Fx/ModelAnimator`, `Enemies/EnemyManager`), so that is when its
	string is unpacked: once, into the same tables the module used to hold.

	The layout, little-endian:
	- `CP1`
	- the names: a count (u16), then each as a length (u16) and its bytes
	- one value: a tag (u8), then
	  0 false, 1 true
	  2 a number (f64)
	  3 a string (u16, its place among the names, from 0)
	  4 a list of numbers: a count (u32), decimal places (u8, or 255 for whole
	    doubles), bytes each (u8: 1, 2, 4, or 8 for doubles), the numbers
	  5 a list: a count (u32), then its values
	  6 a table by name: a count (u16), then each key (u16, as 3) and value
]]

local ClipPack = {}

local MAGIC = "CP1"
local RAW = 255
local MOST_PLACES = 6
--[[ Ten to each count of places, written out: the same divisor wherever this runs. ]]
local SCALES = table.freeze({ 1, 10, 100, 1000, 10000, 100000, 1000000 })

local FALSE, TRUE, NUMBER, STRING, NUMBERS, LIST, MAP = 0, 1, 2, 3, 4, 5, 6

--[[ Whether `value` is a list (keys 1..n and nothing else), and whether
     every one of its values is a number. An empty table is a list. ]]
local function listOf(value: { [any]: any }): (boolean, boolean)
	local count = 0
	local numbers = true
	for key, item in value do
		if type(key) ~= "number" then
			return false, false
		end
		count += 1
		if type(item) ~= "number" then
			numbers = false
		end
	end
	return count == #value, numbers
end

--[[ The fewest decimal places (0 to `MOST_PLACES`) at which every number of
     `list` is a whole number that divides back to itself exactly, and the
     bytes the largest needs; nil when there is none (a number written to
     more places, an infinity, a NaN, a minus zero). ]]
local function places(list: { number }): (number?, number?)
	for digits = 0, MOST_PLACES do
		local scale = SCALES[digits + 1]
		local most = 0
		local ok = true
		for _, value in list do
			local whole = math.round(value * scale)
			if
				value ~= value
				or math.abs(whole) > 2147483647
				or whole / scale ~= value
				or (value == 0 and 1 / value < 0)
			then
				ok = false
				break
			end
			most = math.max(most, if whole < 0 then -whole - 1 else whole)
		end
		if ok then
			return digits, if most <= 127 then 1 elseif most <= 32767 then 2 else 4
		end
	end
	return nil, nil
end

--[[ `value` (booleans, numbers, strings, lists, and tables keyed by
     strings) as the packed bytes `unpack` reads. Errors on anything else: a
     clip module holds nothing else. ]]
function ClipPack.pack(value: any): string
	local names: { string } = {}
	local index: { [string]: number } = {}
	local function name(text: string): number
		local at = index[text]
		if not at then
			assert(#text <= 65535, "ClipPack: a name too long")
			table.insert(names, text)
			at = #names - 1
			index[text] = at
		end
		return at :: number
	end

	local parts: { string } = {}
	local function put(format: string, ...: any)
		table.insert(parts, string.pack(format, ...))
	end
	local function write(item: any)
		local kind = type(item)
		if kind == "boolean" then
			put("<B", if item then TRUE else FALSE)
		elseif kind == "number" then
			put("<Bd", NUMBER, item)
		elseif kind == "string" then
			put("<BH", STRING, name(item))
		elseif kind == "table" then
			local isList, numbers = listOf(item)
			if isList and numbers and #item > 0 then
				local digits, bytes = places(item)
				if digits and bytes then
					put("<BI4BB", NUMBERS, #item, digits, bytes)
					local scale = SCALES[digits + 1]
					local format = if bytes == 1 then "<b" elseif bytes == 2 then "<h" else "<i4"
					for _, number in item do
						put(format, math.round(number * scale))
					end
				else
					put("<BI4BB", NUMBERS, #item, RAW, 8)
					for _, number in item do
						put("<d", number)
					end
				end
			elseif isList then
				put("<BI4", LIST, #item)
				for _, inner in item do
					write(inner)
				end
			else
				local keys: { string } = {}
				for key in item do
					assert(
						type(key) == "string",
						"ClipPack: a table keyed by both names and numbers"
					)
					table.insert(keys, key)
				end
				table.sort(keys)
				assert(#keys <= 65535, "ClipPack: a table too wide")
				put("<BH", MAP, #keys)
				for _, key in keys do
					put("<H", name(key))
					write(item[key])
				end
			end
		else
			error(`ClipPack: cannot pack a {kind}`)
		end
	end
	write(value)

	assert(#names <= 65535, "ClipPack: too many names")
	local head: { string } = { MAGIC, string.pack("<H", #names) }
	for _, text in names do
		table.insert(head, string.pack("<H", #text))
		table.insert(head, text)
	end
	return table.concat(head) .. table.concat(parts)
end

--[[ The value `pack` was given, built again: the same tables, strings and
     numbers. The outermost table is frozen, as a clip module's was. ]]
function ClipPack.unpack(data: string): any
	assert(string.sub(data, 1, #MAGIC) == MAGIC, "ClipPack: not packed clips")
	local bytes = buffer.fromstring(data)
	local at = #MAGIC

	local count = buffer.readu16(bytes, at)
	at += 2
	local names: { string } = table.create(count)
	for i = 1, count do
		local length = buffer.readu16(bytes, at)
		names[i] = buffer.readstring(bytes, at + 2, length)
		at += 2 + length
	end

	local function read(): any
		local tag = buffer.readu8(bytes, at)
		at += 1
		if tag == FALSE then
			return false
		elseif tag == TRUE then
			return true
		elseif tag == NUMBER then
			local number = buffer.readf64(bytes, at)
			at += 8
			return number
		elseif tag == STRING then
			local text = names[buffer.readu16(bytes, at) + 1]
			at += 2
			return text
		elseif tag == NUMBERS then
			local length = buffer.readu32(bytes, at)
			local digits = buffer.readu8(bytes, at + 4)
			local width = buffer.readu8(bytes, at + 5)
			at += 6
			local list: { number } = table.create(length)
			if digits == RAW then
				for i = 1, length do
					list[i] = buffer.readf64(bytes, at)
					at += 8
				end
			else
				local scale = SCALES[digits + 1]
				if width == 1 then
					for i = 1, length do
						list[i] = buffer.readi8(bytes, at) / scale
						at += 1
					end
				elseif width == 2 then
					for i = 1, length do
						list[i] = buffer.readi16(bytes, at) / scale
						at += 2
					end
				else
					for i = 1, length do
						list[i] = buffer.readi32(bytes, at) / scale
						at += 4
					end
				end
			end
			return list
		elseif tag == LIST then
			local length = buffer.readu32(bytes, at)
			at += 4
			local list: { any } = table.create(length)
			for i = 1, length do
				list[i] = read()
			end
			return list
		elseif tag == MAP then
			local length = buffer.readu16(bytes, at)
			at += 2
			local map: { [string]: any } = {}
			for _ = 1, length do
				local key = names[buffer.readu16(bytes, at) + 1]
				at += 2
				map[key] = read()
			end
			return map
		end
		error(`ClipPack: unknown tag {tag}`)
	end

	local value = read()
	assert(at == buffer.len(bytes), "ClipPack: bytes left over")
	if type(value) == "table" then
		table.freeze(value)
	end
	return value
end

return ClipPack
