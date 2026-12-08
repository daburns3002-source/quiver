--!strict
--[[
	The Endless guide's card (`Config/EndlessGuide`; owner, 2026-12-07:
	"make sure that there is a tutorial telling the player what endless is
	after they beat area 1. showing them how to get there, how the mode
	works, and about the shop as well").

	Three pages on one panel of the chunky kit (`UI/Chunky`), in the lobby:
	the heading ENDLESS IS OPEN!, the page's own heading and words, which
	page it is, and NEXT (LET'S GO! on the last). Return or Enter presses
	the button too, and a gamepad's A through the selection (`UI/PadFocus`).
	Sized in screen points and fitted to the screen (`RunHudRules.fit`), so
	an upright phone can read and press it.

	`UI/FirstTips` opens it, once ever, when the lobby is free; what it
	says is `Util/EndlessGuideRules.pages`. It decides nothing and sends
	nothing: `done` runs when the last page is closed.

	For a Studio capture, set the ScreenGui's `Preview` attribute to a page
	number to show that page without the profile.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.EndlessGuide)
local EndlessGuideRules = require(ReplicatedStorage.Shared.Util.EndlessGuideRules)
local PromptText = require(ReplicatedStorage.Shared.Util.PromptText)
local RunHudRules = require(ReplicatedStorage.Shared.Util.RunHudRules)
local UiPalette = require(ReplicatedStorage.Shared.Config.UiPalette)

local Chunky = require(script.Parent.Chunky)
local PadFocus = require(script.Parent.PadFocus)
local SoundFx = require(script.Parent.Parent.Fx.SoundFx)

local EndlessGuide = {}

--[[ The panel, in points, and how clear of the screen's edges it stays. ]]
local WIDTH = 560
local HEIGHT = 400
local MARGIN = 12
--[[ How much of the screen the shade takes, and how long the card takes to
     land. ]]
local SHADE = 0.55
local ENTER = 0.28
--[[ Over the first-time tips (205): it is one of them, and the only one
     up while it shows. ]]
local DISPLAY_ORDER = 206
--[[ A press moves on only after a page has been up this long, so the
     press that opened it, or a double press, cannot skip a page unread. ]]
local PRESS_AFTER = 0.5

type Parts = {
	gui: ScreenGui,
	shade: Frame,
	panel: Frame,
	step: TextLabel,
	title: TextLabel,
	words: TextLabel,
	next: Frame,
	done: Frame,
}

local parts: Parts? = nil
local pages = EndlessGuideRules.pages()
local page = 1
local shownAt = 0
local pageAt = 0
local onDone: (() -> ())? = nil

local function outQuad(x: number): number
	return 1 - (1 - x) ^ 2
end

local function show(p: Parts, index: number)
	page = index
	pageAt = os.clock()
	local entry = pages[index]
	p.step.Text = `{index} / {#pages}`
	p.title.Text = entry.title
	p.words.Text = PromptText.rich(entry.words, PromptText.palette(UiPalette.card))
	local last = index >= #pages
	p.next.Visible = not last
	p.done.Visible = last
end

local function close()
	local p = parts
	if not p or not p.gui.Enabled then
		return
	end
	p.gui.Enabled = false
	local callback = onDone
	onDone = nil
	if callback then
		task.spawn(callback)
	end
end

--[[ The button: the next page, or shut on the last. ]]
local function advance()
	local p = parts
	if not p or not p.gui.Enabled or os.clock() - pageAt < PRESS_AFTER then
		return
	end
	if page >= #pages then
		SoundFx.play("card_pick")
		close()
	else
		SoundFx.play("card_click")
		show(p, page + 1)
	end
end

local function build(playerGui: PlayerGui): Parts
	local gui = Instance.new("ScreenGui")
	gui.Name = "EndlessGuide"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = DISPLAY_ORDER
	gui.Enabled = false

	-- takes every press, so nothing under the card is pressed through it
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BorderSizePixel = 0
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.Active = true
	shade.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	panel.BackgroundTransparency = 1
	panel.Parent = gui
	local sheet = Chunky.pointSheet(panel, WIDTH, HEIGHT)
	local w, h = sheet.w, sheet.h
	Chunky.panel(sheet, 0, 0, w, h - 12)
	Chunky.ribbon(sheet, Config.heading, 0, 0, w, 110)

	local step = Chunky.text(panel, "", Chunky.inkSoft, 0)
	step.Name = "Step"
	Chunky.put(sheet, step, w / 2 - 100, 132, 200, 40)

	local title = Chunky.text(panel, "", Chunky.ink, 0)
	title.Name = "PageTitle"
	Chunky.put(sheet, title, 60, 178, w - 120, 78)

	local words = Chunky.text(panel, "", Chunky.ink, 0)
	words.Name = "Words"
	words.RichText = true
	words.TextWrapped = true
	words.TextYAlignment = Enum.TextYAlignment.Center
	Chunky.put(sheet, words, 70, 276, w - 140, 330)
	-- big enough to read at a glance, never bigger than the heading over them
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 44
	limit.MinTextSize = 10
	limit.Parent = words

	local bw, bh = 500, 120
	local nextButton =
		Chunky.button(sheet, Config.next, Chunky.green, w / 2 - bw / 2, h - 176, bw, bh, advance)
	nextButton.Name = "Next"
	local doneButton =
		Chunky.button(sheet, Config.done, Chunky.gold, w / 2 - bw / 2, h - 176, bw, bh, advance)
	doneButton.Name = "Done"
	doneButton.Visible = false

	-- a gamepad's selection starts on the button that shows
	PadFocus.screen(panel, {
		first = function(): GuiObject?
			local showing = if doneButton.Visible then doneButton else nextButton
			return showing:FindFirstChildWhichIsA("GuiButton", true)
		end,
	})

	gui.Parent = playerGui
	return {
		gui = gui,
		shade = shade,
		panel = panel,
		step = step,
		title = title,
		words = words,
		next = nextButton,
		done = doneButton,
	}
end

--[[ Fitted to the screen it is on now. ]]
local function fit(p: Parts)
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local scale = RunHudRules.fit(view, WIDTH, HEIGHT, MARGIN)
	p.panel.Size = UDim2.fromOffset(WIDTH * scale, HEIGHT * scale)
end

--[[ The card rises into place as the shade comes up. ]]
local function pose(p: Parts, now: number)
	local enter = math.clamp((now - shownAt) / ENTER, 0, 1)
	local eased = outQuad(enter)
	p.shade.BackgroundTransparency = 1 - SHADE * eased
	p.panel.Position = UDim2.fromScale(0.5, 0.56 - 0.06 * eased)
end

--[[ Whether the card is up. ]]
function EndlessGuide.isOpen(): boolean
	local p = parts
	return p ~= nil and p.gui.Enabled
end

--[[ Opens the card on its first page (or `from`); `done` runs once, when
     the last page is closed. One already up is left as it is, and `done`
     runs at once when the card cannot be drawn. ]]
function EndlessGuide.open(done: (() -> ())?, from: number?)
	local p = parts
	if not p or p.gui.Enabled then
		if done and not (p and p.gui.Enabled) then
			task.spawn(done)
		end
		return
	end
	onDone = done
	fit(p)
	show(p, math.clamp(from or 1, 1, #pages))
	shownAt = os.clock()
	pose(p, shownAt)
	p.gui.Enabled = true
end

function EndlessGuide.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local existing = playerGui:FindFirstChild("EndlessGuide")
	if existing then
		existing:Destroy()
	end
	local made = build(playerGui)
	parts = made

	UserInputService.InputBegan:Connect(function(input: InputObject)
		local key = input.KeyCode
		if made.gui.Enabled and (key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter) then
			advance()
		end
	end)
	made.gui:GetAttributeChangedSignal("Preview"):Connect(function()
		local from = made.gui:GetAttribute("Preview")
		if type(from) == "number" and from >= 1 then
			EndlessGuide.open(nil, from)
		end
	end)
	RunService.RenderStepped:Connect(function()
		if made.gui.Enabled then
			fit(made)
			pose(made, os.clock())
		end
	end)
end

return EndlessGuide
