--!strict
--[[
	Where a gamepad's selection stands (owner, 2026-12-01: "do in depth run
	throughs on console and make sure there are no bugs").

	A console has no pointer. A button is pressed by having it selected and
	pressing A, and Roblox moves that selection by its own rules: to the
	nearest button left when the selected one goes, whatever is drawn over
	it. On the title that was the SETTINGS gear hidden under the picture
	(the title asked for its own button one frame before it was visible), so
	A never began the adventure. After a panel closed it was a HUD button,
	and with anything selected the left stick steers the selection, not the
	character.

	So one place decides, every frame, by `Util/PadRules`:

	- A screen that is open has the selection, the topmost if several are:
	  it is put on that screen's own button and brought back if it leaves.
	  B presses the screen's way out (`PadFocus.cancel`, which the kit's X
	  and the station screens' back arrow call for themselves).
	- With nothing open the selection is nothing, so the stick walks and A
	  jumps or dashes.
	- In the lobby the D-pad puts it on the lobby's own buttons, PLAY first
	  (`PadFocus.menu`), and B gives the character back.

	Only while a gamepad is what the player last touched (`PadFocus.inUse`):
	a mouse or a finger never sees a selection box.

	A screen takes part by naming its frame: `PadFocus.screen(root, ...)`,
	or just by having the kit's X on it.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local PadRules = require(ReplicatedStorage.Shared.Util.PadRules)

local PadFocus = {}

type Entry = {
	root: GuiObject,
	-- the screen is open while this shows: its way out, or the frame itself
	anchor: GuiObject,
	cancelButton: GuiObject?,
	cancel: (() -> ())?,
	-- the screen said what B does itself: the kit's X does not change it
	named: boolean,
	first: (() -> GuiObject?)?,
	-- where the selection last stood on it, and the middle of that button
	last: GuiObject?,
	lastAt: Vector2?,
	seq: number,
	-- when a search for a button last found none (`os.clock`)
	emptyAt: number,
	-- when its lists were last made unselectable (`unlist`)
	listedAt: number,
}

type Hint = {
	image: ImageLabel,
	key: Enum.KeyCode,
}

--[[ How long a screen with nothing to select is left alone before it is
     searched again: the search walks the whole screen. ]]
local SEARCH_EVERY = 0.25
--[[ The share of the screen's height that counts as one row when a screen
     names no first button (`PadRules.first`). ]]
local ROW = 0.08

local DPAD = {
	[Enum.KeyCode.DPadUp] = true,
	[Enum.KeyCode.DPadDown] = true,
	[Enum.KeyCode.DPadLeft] = true,
	[Enum.KeyCode.DPadRight] = true,
	[Enum.KeyCode.ButtonSelect] = true,
}

local entries: { Entry } = {}
local hints: { Hint } = {}
local seq = 0
local pad: boolean? = nil
-- the selection this module last made, taken back when the gamepad is put down
local owned: GuiObject? = nil
-- the lobby's buttons have the selection (the D-pad asked)
local inMenu = false
-- the D-pad asked this frame; answered on the next, after Roblox has spent the press
local menuAsked = false
local menuFirst: (() -> GuiObject?)? = nil
local menuHeld: (() -> boolean)? = nil
local hintsShown: boolean? = nil
local started = false

--[[ Whether the player is steering with a gamepad: the last device they
     touched was one, and on a television from the first frame. Unlike
     `GetLastInputType`, a window coming to the front does not count. ]]
function PadFocus.inUse(): boolean
	--[[ Studio only: a `DevPad` attribute on the Workspace (true) plays as a
	     gamepad whatever is touched, to look at the selection and the button
	     hints with a mouse in hand, as `DevTier` plays a phone's budgets
	     (`Device`). For real presses use Studio's Controller Emulator
	     (`docs/CONSOLE.md`). ]]
	if RunService:IsStudio() and Workspace:GetAttribute("DevPad") == true then
		return true
	end
	local now = pad
	if now ~= nil then
		return now
	end
	local starts = PadRules.startsOnPad(
		GuiService:IsTenFootInterface(),
		UserInputService.GamepadEnabled,
		UserInputService.KeyboardEnabled,
		UserInputService.MouseEnabled,
		UserInputService.TouchEnabled,
		UserInputService:GetLastInputType().Name
	)
	pad = starts
	return starts
end

local function screenOf(item: Instance): ScreenGui?
	return item:FindFirstAncestorWhichIsA("ScreenGui")
end

--[[ Drawn: visible all the way up, on a screen that is on. ]]
local function shown(item: GuiObject): boolean
	local at: Instance? = item
	while at do
		if at:IsA("GuiObject") then
			if not at.Visible then
				return false
			end
		elseif at:IsA("ScreenGui") then
			return at.Enabled and at.Parent ~= nil and at.Parent:IsA("PlayerGui")
		end
		at = at.Parent
	end
	return false
end

--[[ The D-pad does not carry the selection off a screen onto the HUD
     behind it: Roblox stops at the frame's edge. ]]
local function fence(root: GuiObject)
	root.SelectionGroup = true
	root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
end

local function entryFor(root: GuiObject): Entry
	for _, entry in entries do
		if entry.root == root then
			return entry
		end
	end
	seq += 1
	local entry: Entry = {
		root = root,
		anchor = root,
		cancelButton = nil,
		cancel = nil,
		named = false,
		first = nil,
		last = nil,
		lastAt = nil,
		seq = seq,
		emptyAt = -math.huge,
		listedAt = -math.huge,
	}
	table.insert(entries, entry)
	return entry
end

--[[ Names `root` as a screen: while it shows, the selection lives on it.
     `first` says where it starts (else the first button in reading order
     that is not the way out); `cancel` is what B does, for a screen with no
     X of the kit's. Naming a frame again changes what was said. ]]
function PadFocus.screen(
	root: GuiObject,
	options: { first: (() -> GuiObject?)?, cancel: (() -> ())? }?
)
	local entry = entryFor(root)
	if options then
		entry.first = options.first or entry.first
		if options.cancel then
			entry.cancel = options.cancel
			entry.named = true
		end
	end
	-- put up again: over whatever else is on its layer, and from its first button
	seq += 1
	entry.seq = seq
	entry.emptyAt = -math.huge
	entry.last = nil
	entry.lastAt = nil
	fence(root)
end

--[[ `button` is the way out of the screen on `root`, and `action` what it
     does: B presses it, and the screen counts as open while it shows. The
     kit's X (`Chunky.close`) and the station screens' back arrow call this
     themselves. ]]
function PadFocus.cancel(root: GuiObject, button: GuiObject, action: () -> ())
	local entry = entryFor(root)
	entry.anchor = button
	entry.cancelButton = button
	if not entry.named then
		entry.cancel = action
	end
	seq += 1
	entry.seq = seq
	entry.emptyAt = -math.huge
	fence(root)
end

--[[ The lobby's own buttons: `first` is where the D-pad puts the
     selection, `held` whether something has the player (a cutscene, class
     select) so that it may not. ]]
function PadFocus.menu(first: () -> GuiObject?, held: () -> boolean)
	menuFirst = first
	menuHeld = held
end

--[[ A picture of `key` as the connected gamepad draws it, on `holder`'s top
     right corner, shown only while a gamepad is in use: which button opens
     this. `scale` is its height against the holder's. ]]
function PadFocus.hint(holder: GuiObject, key: Enum.KeyCode, scale: number?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "PadHint"
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(1, 0)
	image.Size = UDim2.fromScale(scale or 0.5, scale or 0.5)
	image.SizeConstraint = Enum.SizeConstraint.RelativeYY
	image.ZIndex = holder.ZIndex + 60
	image.Image = UserInputService:GetImageForKeyCode(key)
	image.Visible = PadFocus.inUse()
	image.Parent = holder
	table.insert(hints, { image = image, key = key })
	return image
end

--[[ What the words on screen should call `key` on the controller in hand:
     "A" on most, "X" on a PlayStation (`PadRules.word`). ]]
function PadFocus.word(key: Enum.KeyCode): string
	local fallback = string.gsub(key.Name, "^Button", "")
	local ok, name = pcall(function(): string
		return UserInputService:GetStringForKeyCode(key)
	end)
	return PadRules.word(if ok then name else "", fallback)
end

local function prune()
	for index = #entries, 1, -1 do
		local entry = entries[index]
		if not entry.root:IsDescendantOf(game) then
			table.remove(entries, index)
		elseif not entry.anchor:IsDescendantOf(game) then
			-- its X was redrawn away and not put back: the frame alone says
			entry.anchor = entry.root
			entry.cancelButton = nil
		end
	end
	for index = #hints, 1, -1 do
		if not hints[index].image:IsDescendantOf(game) then
			table.remove(hints, index)
		end
	end
end

--[[ The open screen that has the controller, by `PadRules.top`. ]]
local function topEntry(): Entry?
	local open: { Entry } = {}
	for _, entry in entries do
		if shown(entry.anchor) and shown(entry.root) then
			table.insert(open, entry)
		end
	end
	if #open == 0 then
		return nil
	end
	local described: { PadRules.Open } = {}
	for index, entry in open do
		local depth = 0
		for other, against in open do
			if other ~= index and entry.root:IsDescendantOf(against.root) then
				depth += 1
			end
		end
		local screen = screenOf(entry.root)
		described[index] = {
			order = if screen then screen.DisplayOrder else 0,
			depth = depth,
			seq = entry.seq,
		}
	end
	local best = PadRules.top(described)
	return if best then open[best] else nil
end

local function selectable(item: Instance): boolean
	return (item:IsA("GuiButton") or item:IsA("TextBox")) and item.Selectable and shown(item)
end

--[[ Where the selection goes on `entry`: where it last stood, the button
     the screen named, else the first in reading order. ]]
local function pick(entry: Entry): GuiObject?
	local last = entry.last
	if last and (last == entry.root or last:IsDescendantOf(entry.root)) and selectable(last) then
		return last
	end
	entry.last = nil
	local stood = entry.lastAt
	local named = if stood then nil else entry.first and entry.first()
	if named and named:IsDescendantOf(game) then
		if selectable(named) then
			return named
		end
		-- the kit's buttons are a frame with the pressable part inside
		for _, inside in named:GetDescendants() do
			if selectable(inside) then
				return inside :: GuiObject
			end
		end
	end
	local now = os.clock()
	if now - entry.emptyAt < SEARCH_EVERY then
		return nil
	end
	local found: { GuiObject } = {}
	local choices: { PadRules.Choice } = {}
	local way = entry.cancelButton
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	for _, inside in entry.root:GetDescendants() do
		if selectable(inside) then
			local item = inside :: GuiObject
			local at, size = item.AbsolutePosition, item.AbsoluteSize
			if PadRules.backdrop(size.X, size.Y, view.X, view.Y) then
				-- the dimmer behind a panel: a pointer's, never a selection's
				item.Selectable = false
				continue
			end
			table.insert(found, item)
			table.insert(choices, {
				x = at.X,
				y = at.Y,
				w = size.X,
				h = size.Y,
				cancel = way ~= nil and (item == way or item:IsDescendantOf(way)),
			})
		end
	end
	--[[ Drawn again under the selection (a claim taken, a tab changed): the
	     button now where it stood, not the top of the screen. ]]
	local best = if stood
		then PadRules.nearest(choices, stood.X, stood.Y)
		else PadRules.first(choices, math.max(view.Y * ROW, 1))
	if not best then
		entry.emptyAt = now
		return nil
	end
	return found[best]
end

--[[ A scrolling list is not something to select: Roblox would stop the
     selection on the list itself, where A does nothing and the D-pad has to
     be pressed again to get in (the Gear screen's grid, console pass
     2026-12-01). With the list unselectable the selection goes straight to
     the buttons in it, and Roblox scrolls to the one selected. ]]
local function unlist(entry: Entry)
	local now = os.clock()
	if now - entry.listedAt < SEARCH_EVERY then
		return
	end
	entry.listedAt = now
	for _, inside in entry.root:GetDescendants() do
		if inside:IsA("ScrollingFrame") and inside.Selectable then
			inside.Selectable = false
		end
	end
end

local function set(target: GuiObject?)
	owned = target
	if GuiService.SelectedObject ~= target then
		GuiService.SelectedObject = target
	end
end

local function inLobby(): boolean
	return Workspace:GetAttribute("InLobby") == true
end

--[[ Whether a screen has the controller, or the lobby's buttons do: a key
     that means something while walking (the station's open, the run's
     MENU) is not that key now. ]]
function PadFocus.busy(): boolean
	return inMenu or GuiService.MenuIsOpen or topEntry() ~= nil
end

local function step()
	prune()
	local using = PadFocus.inUse()
	if hintsShown ~= using then
		hintsShown = using
		for _, hint in hints do
			hint.image.Image = UserInputService:GetImageForKeyCode(hint.key)
			hint.image.Visible = using
		end
	end
	local selected = GuiService.SelectedObject
	if not using then
		-- a mouse or a finger: only what was put here for a gamepad is taken back
		if owned and selected == owned then
			GuiService.SelectedObject = nil
		end
		owned = nil
		inMenu = false
		menuAsked = false
		return
	end
	--[[ Typing a code, or in Roblox's own menu (START): the controller is
	     theirs until they are left. ]]
	if UserInputService:GetFocusedTextBox() or GuiService.MenuIsOpen then
		return
	end
	local top = topEntry()
	if top then
		inMenu = false
		menuAsked = false
		unlist(top)
		if selected and selected:IsA("ScrollingFrame") then
			selected.Selectable = false
			GuiService.SelectedObject = nil
			selected = nil
		end
		if
			selected
			and (selected == top.root or selected:IsDescendantOf(top.root))
			and shown(selected)
		then
			top.last = selected
			top.lastAt = selected.AbsolutePosition + selected.AbsoluteSize / 2
			owned = selected
			return
		end
		local target = pick(top)
		if target or selected then
			set(target)
		end
		return
	end
	local held = if menuHeld then menuHeld() else true
	if menuAsked then
		menuAsked = false
		if PadRules.mayMenu(true, inLobby(), false, held) then
			local target = if menuFirst then menuFirst() else nil
			if target and selectable(target) then
				inMenu = true
				set(target)
				return
			end
		end
	end
	if inMenu then
		if not PadRules.mayMenu(true, inLobby(), false, held) then
			inMenu = false
		elseif selected and shown(selected) then
			owned = selected
			return
		else
			-- the button it stood on was redrawn: back to the first
			local target = if menuFirst then menuFirst() else nil
			if target and selectable(target) then
				set(target)
				return
			end
			inMenu = false
		end
	end
	if selected then
		set(nil)
	end
end

function PadFocus.start()
	if started then
		return
	end
	started = true
	UserInputService.LastInputTypeChanged:Connect(function(last: Enum.UserInputType)
		pad = PadRules.mode(PadFocus.inUse(), last.Name)
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local using = PadRules.mode(PadFocus.inUse(), input.UserInputType.Name)
		pad = using
		-- Roblox's own menu has B and the D-pad while it is open
		if not using or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.ButtonB then
			local top = topEntry()
			local what = PadRules.back(top ~= nil, top ~= nil and top.cancel ~= nil, inMenu)
			if what == "close" and top and top.cancel then
				top.cancel()
			elseif what == "leave" then
				inMenu = false
				set(nil)
			end
		elseif DPAD[key] and not inMenu then
			menuAsked = true
		end
	end)
	UserInputService.GamepadConnected:Connect(function()
		-- another make of controller draws its buttons differently
		hintsShown = nil
	end)
	-- after every screen has drawn this frame
	RunService:BindToRenderStep("PadFocus", Enum.RenderPriority.Last.Value + 1, step)
end

return PadFocus
