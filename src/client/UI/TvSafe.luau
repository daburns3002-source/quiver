--!strict
--[[
	The HUD's edge pieces, moved in from the edge of a television (owner,
	2026-12-01, after the console pass: "Yes, fix them").

	A television may cut off the outer few percent of the picture (overscan),
	and the game's corner pieces sit 8 to 16 pixels from the edge: SKIP, the
	coin and gem pills, PLAY, MENU, SETTINGS, PARTY. On the ten-foot interface
	(a console) each of those screens gets a margin of `PadRules.TV_MARGIN` of
	the screen on every side, as a `UIPadding` on the screen itself, so its
	own layout is untouched: everything on it is drawn a touch smaller and
	inside the margin.

	Only screens whose pieces stand at an edge and that draw nothing that must
	reach it. The fight's bars are centred and stay; a dimmer or a cutscene
	must still fill the screen and is never given a margin.

	Whether a console already reports a safe area of its own is not known
	(Studio's emulation reports none beyond the top bar); if one does, this
	margin is added to it, which costs a little room and nothing else.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PadRules = require(ReplicatedStorage.Shared.Util.PadRules)

local TvSafe = {}

--[[ The screens with a piece at the edge, by name. ]]
local EDGE: { [string]: boolean } = {
	LobbyHud = true,
	ControlMenu = true,
	SettingsScreen = true,
	TutorialSkip = true,
	StorySkip = true,
	PartyButton = true,
	RewardsButton = true,
	BadgesButton = true,
	PlaytimeButton = true,
}

local started = false

local function pad(screen: Instance)
	if not screen:IsA("ScreenGui") or not EDGE[screen.Name] or screen:FindFirstChild("TvSafe") then
		return
	end
	local margin = UDim.new(PadRules.TV_MARGIN, 0)
	local padding = Instance.new("UIPadding")
	padding.Name = "TvSafe"
	padding.PaddingLeft = margin
	padding.PaddingRight = margin
	padding.PaddingTop = margin
	padding.PaddingBottom = margin
	padding.Parent = screen
end

function TvSafe.start()
	if started or not GuiService:IsTenFootInterface() then
		return
	end
	started = true
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, screen in playerGui:GetChildren() do
		pad(screen)
	end
	-- the story's SKIP is made when the story plays
	playerGui.ChildAdded:Connect(pad)
end

return TvSafe
