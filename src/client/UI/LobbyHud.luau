--!strict
--[[
	The lobby's own HUD (Fable's loop review item 3, owner-approved
	2026-11-11): the coin and gem pills pinned to the top, a PLAY button that
	opens the choice of area and then level, and the fight HUD (health, skill
	tray, XP bar and level) put away while in the lobby.

	Laid out in points, not on the 16:9 sheet, so an upright phone (the game
	is locked portrait) gets buttons a finger can hit. On a touch layout PLAY
	is the middle of the bottom bar (`UI/LobbyBar`, owner, 2026-12-02), with
	REWARDS, BADGES, PARTY and SHOP beside it and the station button just
	above it (`UI/StationScreen`'s prompt), and settings is a cog under the
	wallet (owner, 2026-12-06: SHOP took its place in the bar). Sizes in
	`Config/LobbyHud`.

	PLAY opens the area list (`UI/AreaScreen`; owner, 2026-11-14: "there
	should be a screen where they can choose the area and then the level"),
	which leads to that area's level screen (`UI/PortalScreen`), whose PLAY
	asks the server for the run. The character is not moved.

	The green + beside the gem pill opens the STORE (`UI/RobuxStore`).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local AreaScreen = require(script.Parent.AreaScreen)
local Chunky = require(script.Parent.Chunky)
local Config = require(ReplicatedStorage.Shared.Config.LobbyHud)
local LobbyBar = require(script.Parent.LobbyBar)
local PadFocus = require(script.Parent.PadFocus)
local PortalScreen = require(script.Parent.PortalScreen)
local RobuxStore = require(script.Parent.RobuxStore)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local SettingsScreen = require(script.Parent.SettingsScreen)
local StationScreen = require(script.Parent.StationScreen)

local LobbyHud = {}

--[[ The fight HUD's screens, put away in the lobby and given back as it is
     left. Their own modules never hide them, so giving back is safe. ]]
local FIGHT_HUD = { "HealthBar", "RunBanner", "SkillBar" }
--[[ The fight's bottom bars, put away under VICTORY or DEFEAT as well: they
     peeked out under the panel (polish playthrough, 2026-11-13). The dash
     bar puts itself away (`UI/DashBar`). ]]
local UNDER_END = { "HealthBar", "SkillBar" }

local started = false

function LobbyHud.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "LobbyHud"
	gui.ResetOnSpawn = false
	-- below Roblox's own top bar and inside the notch
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 110
	gui.Enabled = false
	gui.Parent = playerGui

	--[[ Chunky lays out in sheet pixels; these sheets are the whole screen
	     in points (`Chunky.pointSheet`, two sheet pixels to the point). ]]
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundTransparency = 1
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.Parent = gui
	local wallet = Instance.new("Frame")
	wallet.Name = "Wallet"
	wallet.BackgroundTransparency = 1
	wallet.Size = UDim2.fromScale(1, 1)
	wallet.Parent = canvas

	local profile: SaveSchema.Profile? = nil
	local k = 2
	local g = Config.gutter
	local drawn = Vector2.zero
	local barDrawn = false
	local function sheetOn(frame: Frame): Chunky.Sheet
		local size = gui.AbsoluteSize
		return Chunky.pointSheet(frame, math.max(size.X, 1), math.max(size.Y, 1))
	end
	--[[ The pills: top right on a touch layout (the run HUD's MENU keeps the
	     left), top left on a wide one, where Roblox's player list has the
	     right and the station screens' own wallet stands. The STORE's + sits
	     just past the gem pill, inside the same corner. ]]
	local function drawWallet()
		wallet:ClearAllChildren()
		local sheet = sheetOn(wallet)
		local touch = StationScreen.touchLayout(gui)
		local h = (
			if touch then Config.pillHeight else math.clamp(gui.AbsoluteSize.Y * 0.055, 44, 60)
		) * k
		local x = if touch then sheet.w - g * k - h * 7.5 else g * k
		local p = profile
		Chunky.wallet(sheet, if p then p.coins else 0, if p then p.gems else 0, x, g * k / 2, h)
		local plus = Chunky.button(
			sheet,
			"+",
			Chunky.green,
			x + h * 6.5,
			g * k / 2 + h * 0.04,
			h * 0.96,
			h * 0.92,
			function()
				RobuxStore.open("GEMS")
			end
		)
		plus.Name = "StorePlus"
		if touch then
			--[[ Settings, which SHOP took the bar's place of: a cog on a
			     round piece under the +, a finger's size. ]]
			local holder = Instance.new("Frame")
			holder.Name = "Settings"
			holder.BackgroundTransparency = 1
			holder.ZIndex = 10
			Chunky.put(sheet, holder, x + h * 6.5, g * k / 2 + h * 1.18, h, h)
			local face = Instance.new("Frame")
			face.Name = "Face"
			face.BorderSizePixel = 0
			face.Size = UDim2.fromScale(1, 1)
			face.ZIndex = 11
			face.Parent = holder
			Chunky.light(face, Chunky.panelTop)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = face
			Chunky.outline(face, 4)
			local inside = Instance.new("Frame")
			inside.BackgroundTransparency = 1
			inside.Position, inside.Size = UDim2.fromScale(0.13, 0.13), UDim2.fromScale(0.74, 0.74)
			inside.ZIndex = 12
			inside.Parent = face
			SettingsScreen.cog(inside)
			Chunky.press(holder, SettingsScreen.toggle)
		end
		-- one short glyph: its box grows so it reads as large as the amounts
		local words = plus:FindFirstChild("Words", true)
		if words and words:IsA("TextLabel") then
			words.Position, words.Size = UDim2.fromScale(0, -0.2), UDim2.fromScale(1, 1.3)
		end
	end
	local function draw()
		drawn = gui.AbsoluteSize
		for _, child in canvas:GetChildren() do
			if child ~= wallet then
				child:Destroy()
			end
		end
		local sheet = sheetOn(canvas)
		barDrawn = StationScreen.touchLayout(gui)
		local play: Frame
		if barDrawn then
			-- the middle of the bottom bar, under the station button
			play = LobbyBar.draw(sheet, AreaScreen.open)
		else
			-- bottom left: a tablet's JUMP and SPRINT have the right corner
			local h = math.clamp(gui.AbsoluteSize.Y * 0.09, 64, 96) * k
			play = Chunky.button(
				sheet,
				"PLAY",
				Chunky.green,
				g * k,
				sheet.h - g * k - h,
				h * 3.2,
				h,
				AreaScreen.open
			)
			play.Name = "Play"
		end
		-- a gamepad's D-pad brings the selection here (`UI/PadFocus`)
		PadFocus.hint(play, Enum.KeyCode.DPadUp, 0.5)
		drawWallet()
	end
	PadFocus.menu(function(): GuiObject?
		local play = canvas:FindFirstChild("Play")
		if play and play:IsA("GuiObject") and play.Visible then
			return play:FindFirstChildWhichIsA("TextButton", true)
		end
		return nil
	end, function(): boolean
		return not gui.Enabled
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	draw()
	StationScreen.onProfile(function(next)
		profile = next
		drawWallet()
	end)

	local wasLobby = false
	local wasEnded = false
	RunService.RenderStepped:Connect(function()
		local inLobby = Workspace:GetAttribute("InLobby") == true
		local cutscene = playerGui:FindFirstChild("IntroCutscene") ~= nil
			or playerGui:FindFirstChild("StoryCutscene") ~= nil
		gui.Enabled = inLobby
			and not cutscene
			and player:GetAttribute("ClassSelecting") ~= true
			and player:GetAttribute("InStation") ~= true
			and not PortalScreen.isOpen()
		-- a hidden screen may not have known its size when it was drawn
		if gui.Enabled and gui.AbsoluteSize ~= drawn then
			draw()
		end
		local playButton = canvas:FindFirstChild("Play") :: GuiObject?
		if playButton then
			-- already standing in a portal: its own level screen is the way on
			playButton.Visible = player:GetAttribute("Portal") == nil
		end
		if gui.Enabled and barDrawn then
			LobbyBar.update(profile)
		end
		if inLobby or wasLobby then
			for _, name in FIGHT_HUD do
				local screen = playerGui:FindFirstChild(name)
				if screen and screen:IsA("ScreenGui") then
					if inLobby then
						screen.Enabled = false
					elseif wasLobby then
						screen.Enabled = true
					end
				end
			end
		end
		wasLobby = inLobby
		local ended = not inLobby and playerGui:FindFirstChild("EndScreen") ~= nil
		if ended or wasEnded then
			for _, name in UNDER_END do
				local screen = playerGui:FindFirstChild(name)
				if screen and screen:IsA("ScreenGui") then
					-- back on once, when TRY AGAIN or NEXT LEVEL goes on
					screen.Enabled = not ended
				end
			end
		end
		wasEnded = ended
	end)
end

return LobbyHud
