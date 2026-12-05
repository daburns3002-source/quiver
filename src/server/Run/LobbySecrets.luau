--!strict
--[[
	The lobby's four secrets and the SECRETS tablet (`Config/Secrets`),
	built by `Lobby.build` once the lobby stands, so each is put where the
	built lobby really is: rays find the terrace wall's face for the code
	and the floor under the button, the stowaway and the tablet.

	- The carved code: the server's secret word (`Data/CodeList`, the entry
	  marked `secret`), in the pixel font, low on the terrace's front wall
	  near its east end, a shade darker than the stone. Typing it in CODES
	  is the find (`Data/Codes`).
	- The hidden button: a mossy stone button at the foot of the east wall's
	  ruined column. Stepped on, it sinks, the fountain spills gold for
	  everyone to see, and the one who stepped on it is paid once a reward
	  day (`Data/Secrets.daily`).
	- The stowaway: a little Bloblin peeking round the Dex Hall's back
	  corner. Walked up to, it squeaks and hops to the other corner; the
	  first time is the find.
	- The fountain's wish: three laps round the fountain's rim the same way
	  without stepping out of the ring round it; a chime and the fountain's
	  sparkle, coins once a reward day.

	Every check is the server's, from each player's own position, a tenth of
	a second apart. The tablet's words are each player's own, written by
	their client from the profile (`Fx/SecretsFx`).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CodeList = require(script.Parent.Parent.Data.CodeList)
local DataSecrets = require(script.Parent.Parent.Data.Secrets)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local PixelFont = require(ReplicatedStorage.Shared.Config.PixelFont)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Rewards = require(script.Parent.Parent.Data.Rewards)
local SecretRules = require(ReplicatedStorage.Shared.Util.SecretRules)
local SecretsConfig = require(ReplicatedStorage.Shared.Config.Secrets)
local Wallet = require(script.Parent.Parent.Data.Wallet)

local log = Log.forTag("LobbySecrets")

local fx = Remotes.event(Remotes.SecretFx)

local LobbySecrets = {}

local ORIGIN = LobbyConfig.origin
local FLOOR = 0.1
local CONFIG = SecretsConfig.lobby
local TICK = 0.1

local STONE_DARK = Color3.fromRGB(96, 92, 88)
local STONE = Color3.fromRGB(150, 146, 138)
local MOSS = Color3.fromRGB(86, 132, 58)

local folder: Folder? = nil
local button: { cap: BasePart, at: Vector3, rest: CFrame }? = nil
local stowaway: { model: Model, spots: { CFrame }, spot: number }? = nil
local polling: RBXScriptConnection? = nil

--[[ Per player: the fountain's laps so far (the last angle and the turn
     added up), and when each touch may count again. ]]
local laps: { [Player]: { angle: number, total: number } } = {}
local nextTouch: { [Player]: { [string]: number } } = {}

local function world(at: Vector2, y: number): Vector3
	return ORIGIN + Vector3.new(at.X, y, at.Y)
end

local function block(
	name: string,
	size: Vector3,
	cframe: CFrame,
	colour: Color3,
	parent: Instance,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = colour
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

--[[ What a straight ray from `from` along `along` meets first in the
     lobby that can be seen: the invisible walls and anything see-through
     are looked past. Nil if nothing is met. ]]
local function cast(from: Vector3, along: Vector3, lobby: Instance): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	params.RespectCanCollide = false
	local start = from
	for _ = 1, 12 do
		local result = Workspace:Raycast(start, along - (start - from), params)
		if not result then
			return nil
		end
		local part = result.Instance
		if not (part:IsA("BasePart") and part.Transparency > 0.6) then
			return result
		end
		start = result.Position + along.Unit * 0.05
	end
	return nil
end

--[[ The floor's height under `at` (studs above the lobby's origin): what
     a ray down meets, or the courtyard's floor where it meets only the
     lawn below the balustrade (the courtyard's own tiles are not in the
     query). ]]
local function floorAt(at: Vector2, lobby: Instance): number
	local hit = cast(world(at, 40), Vector3.new(0, -80, 0), lobby)
	local y = if hit then hit.Position.Y - ORIGIN.Y else FLOOR
	return if y < FLOOR - 1 then FLOOR else y
end

local function codeWord(): string?
	for word, code in CodeList do
		if (code :: any).secret == "CarvedCode" then
			return word
		end
	end
	return nil
end

--[[ The code, carved: each glyph row's runs of pixels as one block, a
     shade darker than the wall it is cut into, standing a hair proud. ]]
local function carve(lobby: Instance, parent: Instance)
	local word = codeWord()
	if not word then
		return
	end
	local across = LobbyConfig.terraceAcross / 2
	local x = across - 14
	local front = LobbyConfig.terrace.Y + LobbyConfig.rowDepth / 2
	local from = world(Vector2.new(x, front + 20), FLOOR + CONFIG.codeLift + 1)
	local hit = cast(from, Vector3.new(0, 0, -40), lobby)
	if not hit then
		log.warn("no terrace wall for the carved code")
		return
	end
	local pixel = CONFIG.codePixel
	local wallColour = if hit.Instance:IsA("BasePart") then hit.Instance.Color else STONE
	local colour = wallColour:Lerp(Color3.new(0, 0, 0), 0.45)
	local face = hit.Position
	local normal = hit.Normal
	local up = Vector3.yAxis
	local right = up:Cross(normal).Unit
	local width = 0
	for index = 1, #word do
		width += PixelFont.width + (if index > 1 then PixelFont.gap else 0)
	end
	local code = Instance.new("Model")
	code.Name = "CarvedCode"
	local leftEdge = face - right * (width * pixel / 2)
	local column = 0
	for index = 1, #word do
		local glyph = PixelFont.glyphs[string.sub(word, index, index)]
		if glyph then
			for row, line in glyph do
				local run = 0
				for col = 1, PixelFont.width + 1 do
					local on = col <= PixelFont.width and string.sub(line, col, col) == "#"
					if on then
						run += 1
					elseif run > 0 then
						local first = col - run
						local middle = column + first - 1 + run / 2
						local y = FLOOR + CONFIG.codeLift + (PixelFont.height - row + 0.5) * pixel
						local spot = leftEdge + right * (middle * pixel) + normal * 0.03
						block(
							"Pixel",
							Vector3.new(run * pixel, pixel, 0.08),
							CFrame.lookAt(
								Vector3.new(spot.X, ORIGIN.Y + y, spot.Z),
								Vector3.new(spot.X, ORIGIN.Y + y, spot.Z) + normal
							),
							colour,
							code,
							Enum.Material.Slate
						)
						run = 0
					end
				end
			end
		end
		column += PixelFont.width + PixelFont.gap
	end
	code.Parent = parent
end

--[[ The stone button at the foot of the east wall's middle column, on the
     courtyard's side of it. ]]
local function buildButton(lobby: Instance, parent: Instance)
	local columnAt: Vector2? = nil
	for _, column in LobbyConfig.courtyard.columns do
		if column.at.X > 0 and math.abs(column.at.Y) < 30 then
			columnAt = column.at
		end
	end
	if not columnAt then
		return
	end
	local at = columnAt + Vector2.new(-3.6, 1.8)
	local y = floorAt(at, lobby)
	local model = Instance.new("Model")
	model.Name = "HiddenButton"
	block(
		"Plate",
		Vector3.new(1.8, 0.16, 1.8),
		CFrame.new(world(at, y + 0.08)),
		STONE_DARK,
		model,
		Enum.Material.Slate
	)
	local rest = CFrame.new(world(at, y + 0.28))
	local cap: BasePart =
		block("Cap", Vector3.new(1.2, 0.26, 1.2), rest, STONE, model, Enum.Material.Slate)
	block("Moss", Vector3.new(0.5, 0.06, 0.4), rest * CFrame.new(-0.25, 0.16, 0.3), MOSS, cap)
	block("Moss", Vector3.new(0.3, 0.06, 0.5), rest * CFrame.new(0.4, 0.16, -0.2), MOSS, cap)
	model.Parent = parent
	button = { cap = cap, at = world(at, y), rest = rest }
end

--[[ The little Bloblin: a green voxel slime with a gold crown, a hand
     tall, at one of the Dex Hall's back corners. ]]
local function bloblinModel(): Model
	local model = Instance.new("Model")
	model.Name = "Stowaway"
	local green = Color3.fromRGB(110, 196, 72)
	local body = block("Body", Vector3.new(1.4, 0.9, 1.3), CFrame.new(0, 0.45, 0), green, model)
	block(
		"Top",
		Vector3.new(1, 0.3, 0.9),
		CFrame.new(0, 1.05, 0),
		green:Lerp(Color3.new(1, 1, 1), 0.15),
		model
	)
	block(
		"Crown",
		Vector3.new(0.6, 0.18, 0.5),
		CFrame.new(0, 1.29, 0),
		Color3.fromRGB(240, 186, 40),
		model
	)
	for _, x in { -0.2, 0.2 } do
		block(
			"Point",
			Vector3.new(0.14, 0.2, 0.14),
			CFrame.new(x, 1.47, -0.15),
			Color3.fromRGB(240, 186, 40),
			model
		)
	end
	for _, x in { -0.3, 0.3 } do
		block(
			"Eye",
			Vector3.new(0.2, 0.28, 0.06),
			CFrame.new(x, 0.55, -0.68),
			Color3.fromRGB(255, 250, 225),
			model,
			Enum.Material.Neon
		)
	end
	block(
		"Mouth",
		Vector3.new(0.26, 0.08, 0.05),
		CFrame.new(0, 0.3, -0.675),
		Color3.fromRGB(40, 70, 30),
		model
	)
	model.PrimaryPart = body
	return model
end

local function hall(): Vector2?
	for _, station in LobbyConfig.stations do
		if station.piece == "DexHall" then
			return station.at
		end
	end
	return nil
end

local function buildStowaway(lobby: Instance, parent: Instance)
	local at = hall()
	local spec = LobbyConfig.buildings.DexHall
	if not at or not spec then
		return
	end
	local scale = LobbyConfig.buildingScale
	local halfAcross = spec.size.X * scale / 2
	local halfDeep = spec.size.Z * scale / 2
	local yaw = LobbyConfig.facing(at)
	local spots = {}
	for _, side in { 1, -1 } do
		-- behind the hall (its local -Z), at a back corner, turned to peek out
		local spot = at
			+ LobbyConfig.turnedOffset(
				at,
				Vector2.new(side * (halfAcross - 2.5), -(halfDeep + 1.6))
			)
		local y = floorAt(spot, lobby)
		table.insert(spots, CFrame.new(world(spot, y)) * CFrame.Angles(0, yaw + side * 0.5, 0))
	end
	local model = bloblinModel()
	model:PivotTo(spots[1] * CFrame.new(0, 0.45, 0))
	model.Parent = parent
	stowaway = { model = model, spots = spots, spot = 1 }
end

--[[ The SECRETS tablet beside the Dex Hall: a stone slab on a plinth with
     a page for the client to write on. ]]
local function buildTablet(lobby: Instance, parent: Instance)
	local at = hall()
	local spec = LobbyConfig.buildings.DexHall
	if not at or not spec then
		return
	end
	local scale = LobbyConfig.buildingScale
	local halfAcross = spec.size.X * scale / 2
	local halfDeep = spec.size.Z * scale / 2
	local yaw = LobbyConfig.facing(at)
	local spot = at + LobbyConfig.turnedOffset(at, Vector2.new(-(halfAcross + 5), halfDeep - 5))
	local y = floorAt(spot, lobby)
	local base = CFrame.new(world(spot, y)) * CFrame.Angles(0, yaw, 0)
	local model = Instance.new("Model")
	model.Name = "SecretTablet"
	block(
		"Plinth",
		Vector3.new(8, 1, 2.8),
		base * CFrame.new(0, 0.5, 0),
		STONE_DARK,
		model,
		Enum.Material.Slate
	)
	local slab = block(
		"Slab",
		Vector3.new(7.2, 9.4, 1.2),
		base * CFrame.new(0, 5.7, 0),
		STONE,
		model,
		Enum.Material.Slate
	)
	block(
		"Cap",
		Vector3.new(7.8, 0.6, 1.6),
		base * CFrame.new(0, 10.7, 0),
		STONE_DARK,
		model,
		Enum.Material.Slate
	)
	block("Moss", Vector3.new(2, 0.12, 1.3), base * CFrame.new(-2.2, 11.06, 0.05), MOSS, model)
	slab.CanCollide = true
	slab.CanQuery = true
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Page"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.4
	gui.Parent = slab
	local function label(name: string, top: number, h: number, size: number, text: string)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0.06, top)
		l.Size = UDim2.fromScale(0.88, h)
		l.Font = Enum.Font.FredokaOne
		l.TextSize = size
		l.TextColor3 = Color3.fromRGB(255, 236, 190)
		l.TextStrokeColor3 = Color3.fromRGB(50, 40, 30)
		l.TextStrokeTransparency = 0.2
		l.Text = text
		l.Parent = gui
	end
	label("Title", 0.03, 0.1, 58, "SECRETS")
	label("Count", 0.13, 0.08, 42, string.format("0/%d", #SecretsConfig.order))
	for index in SecretsConfig.order do
		label("Line" .. index, 0.23 + (index - 1) * 0.09, 0.08, 34, "???")
	end
	model.Parent = parent
end

local function canTouch(player: Player, key: string, now: number, wait: number): boolean
	local mine = nextTouch[player]
	if not mine then
		mine = {}
		nextTouch[player] = mine
	end
	if (mine[key] or 0) > now then
		return false
	end
	mine[key] = now + wait
	return true
end

local function press(player: Player, now: number)
	local stone = button
	if not stone or not canTouch(player, "Button", now, 3) then
		return
	end
	stone.cap.CFrame = stone.rest * CFrame.new(0, -0.18, 0)
	task.delay(1.2, function()
		if stone.cap.Parent then
			stone.cap.CFrame = stone.rest
		end
	end)
	fx:FireAllClients("Button", world(LobbyConfig.middle, FLOOR))
	DataSecrets.found(player, "HiddenButton")
	if DataSecrets.daily(player, "HiddenButton") then
		Wallet.addCoins(player, CONFIG.buttonCoins, "Secret", "HiddenButton")
		Rewards.say(
			player,
			string.format("THE FOUNTAIN SPILLS GOLD! +%d COINS", CONFIG.buttonCoins)
		)
		Wallet.send(player)
	end
end

local function startle(player: Player, now: number)
	local hiding = stowaway
	if not hiding or not canTouch(player, "Stowaway", now, 4) then
		return
	end
	local from = hiding.model:GetPivot().Position
	fx:FireAllClients("Stowaway", from)
	DataSecrets.found(player, "Stowaway")
	hiding.spot = hiding.spot % #hiding.spots + 1
	local to = hiding.spots[hiding.spot]
	task.delay(0.5, function()
		if hiding.model.Parent then
			hiding.model:PivotTo(to * CFrame.new(0, 0.45, 0))
		end
	end)
end

local function wish(player: Player)
	fx:FireAllClients("Wish", world(LobbyConfig.middle, FLOOR))
	DataSecrets.found(player, "FountainWish")
	if DataSecrets.daily(player, "FountainWish") then
		Wallet.addCoins(player, CONFIG.wishCoins, "Secret", "FountainWish")
		Rewards.say(player, string.format("A WISH COMES TRUE! +%d COINS", CONFIG.wishCoins))
		Wallet.send(player)
	end
end

local function lap(player: Player, flat: Vector2)
	local middle = LobbyConfig.middle
	local offset = flat - middle
	local inner = LobbyConfig.fountain / 2
	local distance = offset.Magnitude
	if distance < inner or distance > inner + CONFIG.wishBand then
		laps[player] = nil
		return
	end
	local angle = math.atan2(offset.Y, offset.X)
	local going = laps[player]
	if not going then
		laps[player] = { angle = angle, total = 0 }
		return
	end
	going.total += SecretRules.turn(going.angle, angle)
	going.angle = angle
	if SecretRules.wished(going.total) then
		laps[player] = nil
		wish(player)
	end
end

local function poll()
	local now = os.clock()
	local stone = button
	local hiding = stowaway
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			laps[player] = nil
			continue
		end
		local relative = root.Position - ORIGIN
		if
			math.abs(relative.X) > LobbyConfig.size.X
			or math.abs(relative.Z) > LobbyConfig.size.Y
		then
			laps[player] = nil
			continue
		end
		local flat = Vector2.new(relative.X, relative.Z)
		if stone then
			local feet = Vector2.new(stone.at.X - ORIGIN.X, stone.at.Z - ORIGIN.Z)
			if
				(flat - feet).Magnitude <= CONFIG.buttonReach
				and math.abs(root.Position.Y - stone.at.Y) < 5
			then
				press(player, now)
			end
		end
		if hiding then
			-- along the floor: a player's root stands well above it
			local spot = hiding.model:GetPivot().Position
			local apart = Vector2.new(root.Position.X - spot.X, root.Position.Z - spot.Z)
			if
				apart.Magnitude <= CONFIG.stowawayReach
				and math.abs(root.Position.Y - spot.Y) < 6
			then
				startle(player, now)
			end
		end
		lap(player, flat)
	end
end

--[[ Called by `Lobby.build` with the lobby's folder, once it stands in
     the world. Building again (a stand-in lobby) replaces the last. ]]
function LobbySecrets.build(lobby: Instance)
	local old = folder
	if old then
		old:Destroy()
	end
	local made = Instance.new("Folder")
	made.Name = "Secrets"
	button = nil
	stowaway = nil
	local ok, problem = pcall(function()
		carve(lobby, made)
		buildButton(lobby, made)
		buildStowaway(lobby, made)
		buildTablet(lobby, made)
	end)
	if not ok then
		log.warn("the lobby's secrets: %s", tostring(problem))
	end
	made.Parent = lobby
	folder = made

	if not polling then
		local since = 0
		polling = RunService.Heartbeat:Connect(function(deltaTime: number)
			since += deltaTime
			if since < TICK then
				return
			end
			since = 0
			poll()
		end)
		Players.PlayerRemoving:Connect(function(player)
			laps[player] = nil
			nextTouch[player] = nil
		end)
	end
end

return LobbySecrets
