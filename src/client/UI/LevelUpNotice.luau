--!strict
--[[
	The word that a class has levelled up, and what it gave (owner,
	2026-12-06: "every time that the player levels up they need a reward
	and notification that they leveled up").

	A class's XP is paid when a run ends (`Config/ClassLevels`), and every
	level gives something: a gift from 2 to 9, the golden weapon at 10, and
	+3% attack and health each. `present` says so, in order: the level-up
	card (`ClassLevelPlate.levelUp`), then each free crate or egg with its
	own reveal, then a golden weapon's card. The end screens call it once
	their plate's bar has played; `start` listens for the one level-up with
	no end screen, a run left for the lobby (`Remotes.ClassLevelUp`), which
	levelled without a word before.

	The level inside a run is another thing (`Config/Progression`): its
	LEVEL UP! is the card draft, which is its reward.

	Presentation only: the server has paid everything already.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ClassLevelRules = require(ReplicatedStorage.Shared.Util.ClassLevelRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local ClassLevelPlate = require(script.Parent.ClassLevelPlate)
local Reveal = require(script.Parent.Reveal)
local UnlockSound = require(script.Parent.Parent.Fx.UnlockSound)

local LevelUpNotice = {}

--[[ In the lobby: how long it waits for the lobby to be up before it shows
     anyway, and the beat it gives the lobby first. ]]
local PATIENCE = 12
local SETTLE = 0.4

--[[ Says `gain` over `layer`. `clear` is asked before each piece: it waits
     until nothing else is up, and answers false when `layer` is no longer
     the place to show it (the end screen has gone). Yields; call it in its
     own thread. ]]
local function show(layer: ScreenGui, gain: ClassLevelRules.Gain, clear: () -> boolean)
	local notice = ClassLevelRules.notice(gain)
	if notice then
		if not clear() then
			return
		end
		local closed = false
		local card = ClassLevelPlate.levelUp(layer, notice, function()
			closed = true
		end)
		while not closed and card.Parent do
			task.wait(0.1)
		end
	end
	--[[ A level's free crate or egg (`Config/ClassLevels.gifts`), opened by
	     the server already: each with its own reveal, one after the other. ]]
	local prizes: { any } = gain.prizes or {}
	for _, prize in prizes do
		if not clear() then
			return
		end
		if type(prize) == "table" and type(prize.results) == "table" then
			if prize.kind == "Egg" and type(prize.key) == "string" then
				Reveal.eggs(prize.key, prize.results)
			elseif prize.kind == "Crate" and type(prize.key) == "number" then
				Reveal.crates(prize.key, prize.results)
			end
			task.wait(0.2)
		end
	end
	local weapon = gain.weapon
	if weapon and clear() then
		ClassLevelPlate.unlock(layer, weapon)
	end
end

function LevelUpNotice.present(layer: ScreenGui, gain: ClassLevelRules.Gain, clear: () -> boolean)
	--[[ Its gifts' Dex lines wait for their pictures (`Reveal.owe`), over
	     the card the player closes first. ]]
	local gifts = gain.prizes
	local owed = if type(gifts) == "table" and #gifts > 0 then Reveal.owe(120) else nil
	local ok, problem = pcall(function()
		show(layer, gain, clear)
	end)
	if owed then
		owed()
	end
	if not ok then
		warn("[LevelUpNotice] " .. tostring(problem))
	end
end

function LevelUpNotice.start()
	local player = Players.LocalPlayer
	local screen = Instance.new("ScreenGui")
	screen.Name = "LevelUpNotice"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	-- over the lobby's screens, as the end screens' card is over theirs
	screen.DisplayOrder = 140
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = player:WaitForChild("PlayerGui")

	Remotes.event(Remotes.ClassLevelUp).OnClientEvent:Connect(function(gain: unknown)
		if type(gain) ~= "table" then
			return
		end
		-- its crates, eggs and golden weapon are shown here, with their own sounds
		UnlockSound.cover(gain)
		task.spawn(function()
			task.wait(SETTLE)
			local deadline = os.clock() + PATIENCE
			LevelUpNotice.present(screen, gain :: any, function()
				while
					os.clock() < deadline
					and (Workspace:GetAttribute("InLobby") ~= true or Reveal.busy())
				do
					task.wait(0.1)
				end
				while Reveal.busy() do
					task.wait(0.1)
				end
				return true
			end)
		end)
	end)
end

return LevelUpNotice
