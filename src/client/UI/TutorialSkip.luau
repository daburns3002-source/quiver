--!strict
--[[
	SKIP TUTORIAL (owner, 2026-11-11): the tutorial plays on every join until
	Mossy Glade 1-1 is beaten (`Config/Tutorial.untilBeaten`), and a player who
	has already won it once (`SaveSchema` `tutorialDone`) gets this button in
	its top right corner. It asks for the lobby the way BACK TO LOBBY does
	(`Remotes.RunLobby`); the server decides, and nothing is credited.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local CurrentStage = require(ReplicatedStorage.Shared.Util.CurrentStage)
local Kit = require(script.Parent.Kit)
local PadFocus = require(script.Parent.PadFocus)
local PadRules = require(ReplicatedStorage.Shared.Util.PadRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RunPaused = require(script.Parent.Parent.RunPaused)

local TutorialSkip = {}

local WORDS = "SKIP TUTORIAL"
-- what it says to a gamepad, beside the picture of its B
local WORDS_PAD = "HOLD TO SKIP"

-- pixels: at least a thumb's 48 tall on a phone
local WIDTH = 230
local HEIGHT = 52
local MARGIN = 12

local done = false
local asked = false
-- the tutorial is over (won or lost): its end screen has the way on
local over = false
local refresh: (() -> ())? = nil

Remotes.event(Remotes.ProfileChanged).OnClientEvent:Connect(function(profile)
	if type(profile) == "table" then
		done = (profile :: any).tutorialDone == true
		if refresh then
			refresh()
		end
	end
end)

function TutorialSkip.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "TutorialSkip"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	-- with the fight's HUD: under the draft (100) and every covering screen
	gui.DisplayOrder = 20
	gui.Enabled = false
	gui.Parent = playerGui

	local function skip()
		if asked then
			return
		end
		asked = true
		gui.Enabled = false
		Remotes.event(Remotes.RunLobby):FireServer()
	end
	local button = Kit.button(gui, WORDS, Kit.slate, skip)
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -MARGIN, 0, MARGIN)
	button.Size = UDim2.fromOffset(WIDTH, HEIGHT)

	--[[ A gamepad holds B (owner, 2026-12-01, after the console pass): the
	     button says so, shows the controller's own B, and fills along its
	     foot while B is held (`PadRules.HOLD`). A hold, because a tap of B
	     is the way out of every other screen. ]]
	PadFocus.hint(button, Enum.KeyCode.ButtonB, 0.7)
	local fill = Instance.new("Frame")
	fill.Name = "Hold"
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Position = UDim2.fromScale(0.05, 0.94)
	fill.Size = UDim2.fromScale(0, 0.1)
	fill.Visible = false
	fill.ZIndex = 60
	fill.Parent = button
	local label = button:FindFirstChildWhichIsA("TextLabel", true)
	local heldSince: number? = nil
	local saidPad: boolean? = nil
	UserInputService.InputBegan:Connect(function(input: InputObject)
		--[[ Not from under the cards or a tip: a pointer cannot press SKIP
		     there either (they take its clicks), and the run would be left
		     with a hand still owed. ]]
		if
			input.KeyCode == Enum.KeyCode.ButtonB
			and gui.Enabled
			and not asked
			and not PadFocus.busy()
			and not RunPaused.get()
		then
			heldSince = os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonB then
			heldSince = nil
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not gui.Enabled then
			heldSince = nil
			fill.Visible = false
			return
		end
		local pad = PadFocus.inUse()
		if label and saidPad ~= pad then
			saidPad = pad
			label.Text = if pad then WORDS_PAD else WORDS
		end
		local since = heldSince
		if not since then
			fill.Visible = false
			return
		end
		local share = PadRules.held(since, os.clock())
		fill.Visible = true
		fill.Size = UDim2.fromScale(0.9 * share, 0.1)
		if share >= 1 then
			heldSince = nil
			fill.Visible = false
			skip()
		end
	end)

	--[[ Never the gamepad's selection: A is the dash, and a selected SKIP
	     would leave the tutorial on the first dash (a Return key did, in the
	     playtest; `docs/FIXES.md`). ]]
	for _, item in gui:GetDescendants() do
		if item:IsA("GuiObject") then
			item.Selectable = false
		end
	end

	local function update()
		local inTutorial = CurrentStage.index() == Balance.tutorialStage
			and Workspace:GetAttribute("InLobby") ~= true
		if not inTutorial then
			asked = false
		end
		gui.Enabled = inTutorial and done and not asked and not over
	end
	refresh = update
	Workspace:GetAttributeChangedSignal("Stage"):Connect(update)
	Workspace:GetAttributeChangedSignal("InLobby"):Connect(update)
	update()
end

--[[ The run's state, as `Remotes.RunStateChanged` tells it. ]]
function TutorialSkip.onRunStateChanged(state: string)
	over = state == "Complete" or state == "Dead"
	if refresh then
		refresh()
	end
end

return TutorialSkip
