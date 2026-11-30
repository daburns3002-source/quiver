--!strict
--[[
	Plays the game's sound effects (`Config/Sounds`) on this client.

	Each sound is one `Sound` in SoundService, played with
	`SoundService:PlayLocalSound`, so plays overlap rather than cut each
	other off. A sound cut from a sprite (`region`) plays its own slice of
	the shared file with `Sound:Play()` instead, which keeps to its playback
	region, so a replay restarts it. A sound with no id yet is silent, so every hook is wired
	before the audio is uploaded. Presentation only.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Log = require(ReplicatedStorage.Shared.Util.Log)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

local Options = require(script.Parent.Parent.Options)

local SoundFx = {}

local log = Log.forTag("SoundFx")
local instances: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
--[[ The loops playing now, by their own volume. ]]
local looping: { [Sound]: number } = {}
local random = Random.new()

local function instanceFor(name: string, config: Sounds.Sound): Sound
	local existing = instances[name]
	if existing then
		return existing
	end
	local sound = Instance.new("Sound")
	sound.Name = "Sfx_" .. name
	sound.SoundId = config.id
	sound.Volume = config.volume
	local region = config.region
	if region then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(region[1], region[1] + region[2])
	end
	sound.Parent = SoundService
	instances[name] = sound
	return sound
end

--[[ Plays `name` once, unless it has no id yet or played less than its
     `minGap` ago. ]]
function SoundFx.play(name: string)
	local config = Sounds[name]
	if not config then
		log.warn("no sound named %s", name)
		return
	end
	if config.id == "" then
		return
	end
	local now = os.clock()
	if now - (lastPlayed[name] or -math.huge) < config.minGap then
		return
	end
	lastPlayed[name] = now

	local sound = instanceFor(name, config)
	-- at the player's own sound volume (`Options`, the settings screen)
	sound.Volume = config.volume * Options.sound()
	sound.PlaybackSpeed = (config.speed or 1)
		* (1 + random:NextNumber(-config.pitchJitter, config.pitchJitter))
	if config.region then
		sound:Play()
	else
		SoundService:PlayLocalSound(sound)
	end
end

--[[ Plays `name` over and over (a sprite sound loops its own region) until
     the function it returns is called; nothing for a sound with no id yet. ]]
function SoundFx.loop(name: string): () -> ()
	local config = Sounds[name]
	if not config or config.id == "" then
		return function() end
	end
	local sound = instanceFor(name, config)
	sound.Volume = config.volume * Options.sound()
	looping[sound] = config.volume
	sound.Looped = true
	local region = config.region
	if region then
		sound.LoopRegion = NumberRange.new(region[1], region[1] + region[2])
	end
	sound:Play()
	return function()
		looping[sound] = nil
		sound:Stop()
	end
end

--[[ A loop already playing follows the sound volume as it is changed. ]]
Options.watch("sound", function()
	for sound, volume in looping do
		sound.Volume = volume * Options.sound()
	end
end)

--[[ The first word of the names only a fight plays: the cards' and pets'
     effects, the enemies and the bosses, 206 of the 248 sounds. ]]
local FIGHT = { fx = true, pet = true, enemy = true, boss = true }
--[[ Seconds the fight's sounds wait in the lobby for the lobby's own
     pictures, models and sounds to go first. ]]
local FIGHT_WAIT = 20

--[[ Loads every sound with an id, so the first play is not late: all at
     once where a fight is on or coming (a run's own server, a run under
     way). In the lobby, where no fight can start for a while, the menus',
     shops' and footsteps' sounds first and the fight's `FIGHT_WAIT` seconds
     later (2026-11-29, `docs/PERFORMANCE.md`), sooner if a run starts. A
     sound played before its turn is made then, as any sound is (`play`). ]]
function SoundFx.preload()
	local first: { string } = {}
	local later: { string } = {}
	for name, config in Sounds do
		if config.id ~= "" then
			local word = string.match(name, "^[^_]+")
			table.insert(if word and FIGHT[word] then later else first, name)
		end
	end
	local function load(names: { string })
		local list: { Instance } = {}
		for _, name in names do
			table.insert(list, instanceFor(name, Sounds[name]))
		end
		if #list > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(list)
			end)
		end
	end
	local function fightNear(): boolean
		return Workspace:GetAttribute("RunServer") == true
			or Workspace:GetAttribute("InLobby") == false
	end
	task.spawn(function()
		if fightNear() then
			task.spawn(load, later)
			load(first)
			return
		end
		load(first)
		local deadline = os.clock() + FIGHT_WAIT
		while os.clock() < deadline and not fightNear() do
			task.wait(0.25)
		end
		load(later)
	end)
end

return SoundFx
