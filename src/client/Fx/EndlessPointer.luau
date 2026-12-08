--!strict
--[[
	The way to the Endless gate, after the Endless guide has been read
	(`Config/EndlessGuide`; owner, 2026-12-07: "showing them how to get
	there"): a blocky gold arrow bobs over the gate's mouth with ENDLESS
	under it, and a row of gold tiles on the floor runs from the player
	toward it (`Fx/GoldPointer`, as the way to the first egg is drawn). It
	goes when the player reaches the gate, leaves the lobby, or its time is
	up (`Util/EndlessGuideRules.pointing`). Only on this client, a look
	only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.EndlessGuide)
local EndlessGuideRules = require(ReplicatedStorage.Shared.Util.EndlessGuideRules)
local GoldPointer = require(script.Parent.GoldPointer)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)

local EndlessPointer = {}

--[[ When the guide closed (`os.clock`), nil while the path is not wanted. ]]
local began: number? = nil

--[[ The gate's mouth on the lobby floor, nil if the lobby has no Endless
     gate. ]]
local function gate(): Vector3?
	for index, portal in LobbyConfig.portals do
		if portal.name == "Endless" then
			local mouth = LobbyConfig.mouthAt(index)
			return LobbyConfig.origin + Vector3.new(mouth.X, LobbyConfig.archFoot(index), mouth.Y)
		end
	end
	return nil
end

--[[ The guide has closed: the path shows from now. ]]
function EndlessPointer.begin()
	began = os.clock()
end

function EndlessPointer.start()
	local target = gate()
	if not target then
		return
	end
	local player = Players.LocalPlayer
	local pointer: GoldPointer.Pointer? = nil

	RunService.RenderStepped:Connect(function()
		local from = began
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local wanted = false
		if from and root and Workspace:GetAttribute("InLobby") == true then
			local away = (root.Position - target) * Vector3.new(1, 0, 1)
			wanted = EndlessGuideRules.pointing(os.clock() - from, away.Magnitude)
		end
		if not wanted then
			-- reached, left or timed out: it does not come back
			if from and root then
				began = nil
			end
			if pointer then
				pointer:destroy()
				pointer = nil
			end
			return
		end
		local shown = pointer
			or GoldPointer.new({ name = "EndlessPointer", words = Config.pointer.words })
		pointer = shown
		shown:pose(target + Vector3.new(0, Config.pointer.height, 0), root, os.clock())
	end)
end

return EndlessPointer
