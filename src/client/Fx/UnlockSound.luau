--!strict
--[[
	Plays a skin's unlock as if it had been opened (owner, 2026-12-06:
	"anytime a skin is unlocked even if it's not a chest or egg, it should
	still play the sound as if it was opened"; the sounds and their order
	are `Util/UnlockSounds`).

	It watches the profile: a weapon or pet that was not held before and is
	now has been unlocked, however it came. A chest or egg being opened
	says so itself, so nothing is added while a reveal is up (`busy`, asked
	a beat after the profile lands so a reveal started by the same server
	answer is seen), nor for an item a screen has said it will reveal later
	(`cover`: the end screens' prizes, a class level's gifts). One sound for
	a profile that brings several at once.

	A look-and-listen only: nothing here gives anything.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local UnlockSounds = require(ReplicatedStorage.Shared.Util.UnlockSounds)

local SoundFx = require(script.Parent.SoundFx)

local UnlockSound = {}

--[[ Seconds: how long after the profile lands it asks whether a reveal has
     taken the item; how long a covered item stays covered; and how long
     after the first profile of a visit nothing counts as new (what joining
     settles, a class's owed golden weapon, comes in a second profile). ]]
local HOLD = 1
local COVER_FOR = 60
local SETTLE = 6

local covered: { [string]: number } = {}

--[[ A screen will reveal these itself, with its own sound: say nothing for
     them. Takes anything `UnlockSounds.named` reads (a run's summary, a
     class level's gain). ]]
function UnlockSound.cover(value: unknown)
	local till = os.clock() + COVER_FOR
	for _, key in UnlockSounds.named(value) do
		covered[key] = till
	end
end

--[[ The sound of `key` being unlocked, as its chest or egg would sound. ]]
function UnlockSound.play(kind: UnlockSounds.Kind, key: string)
	for _, cue in UnlockSounds.cues(kind, key) do
		if cue.at <= 0 then
			SoundFx.play(cue.sound)
		else
			task.delay(cue.at, SoundFx.play, cue.sound)
		end
	end
end

--[[ `busy` answers whether a chest or egg is being opened right now. ]]
function UnlockSound.start(busy: () -> boolean)
	local known: { weapons: { [string]: any }, pets: { [string]: any } }? = nil
	local since = 0
	Remotes.event(Remotes.ProfileChanged).OnClientEvent:Connect(function(profile: unknown)
		if type(profile) ~= "table" then
			return
		end
		local now = profile :: any
		local weapons: { [string]: any } = if type(now.weapons) == "table" then now.weapons else {}
		local pets: { [string]: any } = if type(now.pets) == "table" then now.pets else {}
		local before = known
		known = { weapons = table.clone(weapons), pets = table.clone(pets) }
		if not before then
			since = os.clock()
			return
		end
		local fresh = UnlockSounds.fresh(before, { weapons = weapons, pets = pets })
		if #fresh == 0 or os.clock() - since < SETTLE then
			return
		end
		task.delay(HOLD, function()
			if busy() then
				return
			end
			for _, item in fresh do
				if (covered[item.key] or 0) < os.clock() then
					UnlockSound.play(item.kind, item.key)
					return
				end
			end
		end)
	end)
end

return UnlockSound
