--!strict
--[[
	How the secrets look and sound (`Config/Secrets`), on this client.

	Everything is cubes, in the blocky style: no round sparkles. The
	moments come from the server (`Remotes.SecretFx`): a rock crumbling
	into chips and gold, a hidden chest bursting, the Golden Bloblin's gold
	puff as it pops up, its gems as it is caught and its dust as it gets
	away, the fountain spilling gold for the hidden button, the wish's
	sparkle and chime, and the stowaway's squeak. The Golden Bloblin and a
	gold rush's enemies twinkle with gold cubes while they stand, and the
	Bloblin carries a warm light.

	The SECRETS tablet by the Dex Hall (`Run/LobbySecrets`) is written here
	from this player's own profile: the count, the found ones by name and
	the rest as ???.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SecretRules = require(ReplicatedStorage.Shared.Util.SecretRules)
local Secrets = require(ReplicatedStorage.Shared.Config.Secrets)
local SoundFx = require(script.Parent.SoundFx)

local SecretsFx = {}

local GOLD = Color3.fromRGB(255, 205, 60)
local GOLD_DEEP = Color3.fromRGB(226, 150, 24)
local GEM = Color3.fromRGB(72, 170, 255)
local STONE = Color3.fromRGB(140, 134, 126)
local WOOD = Color3.fromRGB(150, 96, 48)

local layer: Folder? = nil

local function folder(): Folder
	local existing = layer
	if existing and existing.Parent then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = "SecretsFx"
	made.Parent = Workspace
	layer = made
	return made
end

local function cube(size: number, colour: Color3, at: Vector3, neon: boolean): Part
	local part = Instance.new("Part")
	part.Size = Vector3.one * size
	part.Color = colour
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(at)
	part.Parent = folder()
	return part
end

--[[ A cube thrown from `at`: up by `rise`, out by `out` in a random way,
     turning, over `life` seconds, falling at the end and shrinking away. ]]
local function throw(
	at: Vector3,
	size: number,
	colour: Color3,
	neon: boolean,
	out: number,
	rise: number,
	life: number
)
	local part = cube(size, colour, at, neon)
	local angle = math.random() * math.pi * 2
	local away = Vector3.new(math.cos(angle), 0, math.sin(angle))
		* out
		* (0.5 + math.random() * 0.5)
	local spin = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	local up = TweenService:Create(
		part,
		TweenInfo.new(life * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = CFrame.new(at + away * 0.6 + Vector3.new(0, rise, 0)) * spin }
	)
	up:Play()
	up.Completed:Once(function()
		local down = TweenService:Create(
			part,
			TweenInfo.new(life * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{
				CFrame = CFrame.new(at + away + Vector3.new(0, -0.6, 0)) * spin * spin,
				Size = Vector3.one * 0.05,
			}
		)
		down:Play()
		down.Completed:Once(function()
			part:Destroy()
		end)
	end)
end

--[[ A cube rising straight up from `at` and fading: a twinkle. ]]
local function twinkle(at: Vector3, colour: Color3, size: number, rise: number, life: number)
	local part = cube(size, colour, at, true)
	part.CFrame = CFrame.new(at) * CFrame.Angles(0, math.random() * 3, math.pi / 4)
	local tween = TweenService:Create(
		part,
		TweenInfo.new(life, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{
			CFrame = part.CFrame + Vector3.new(0, rise, 0),
			Transparency = 1,
			Size = Vector3.one * size * 0.3,
		}
	)
	tween:Play()
	tween.Completed:Once(function()
		part:Destroy()
	end)
end

local function burst(
	at: Vector3,
	count: number,
	colours: { Color3 },
	neon: boolean,
	out: number,
	rise: number
)
	for index = 1, count do
		throw(
			at,
			0.25 + math.random() * 0.3,
			colours[(index % #colours) + 1],
			neon,
			out,
			rise,
			0.7 + math.random() * 0.4
		)
	end
end

--[[ The fountain's gold: coins arcing out of its top bowl into the pool,
     for `seconds`. ]]
local function spill(middle: Vector3, seconds: number)
	local top = middle + Vector3.new(0, 11, 0)
	task.spawn(function()
		local until_ = os.clock() + seconds
		while os.clock() < until_ do
			for _ = 1, 3 do
				local angle = math.random() * math.pi * 2
				local reach = 3 + math.random() * 7
				local land = middle
					+ Vector3.new(math.cos(angle) * reach, 2.3, math.sin(angle) * reach)
				local coin = cube(0.5, if math.random() < 0.5 then GOLD else GOLD_DEEP, top, true)
				coin.Size = Vector3.new(0.6, 0.14, 0.6)
				local peak = top:Lerp(land, 0.5) + Vector3.new(0, 4 + math.random() * 3, 0)
				local first = TweenService:Create(
					coin,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{
						CFrame = CFrame.new(peak)
							* CFrame.Angles(math.random() * 3, 0, math.random() * 3),
					}
				)
				first:Play()
				first.Completed:Once(function()
					local second = TweenService:Create(
						coin,
						TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
						{
							CFrame = CFrame.new(land) * CFrame.Angles(0, math.random() * 3, 0),
							Transparency = 0.6,
						}
					)
					second:Play()
					second.Completed:Once(function()
						coin:Destroy()
					end)
				end)
			end
			SoundFx.play("xp_pickup")
			task.wait(0.12)
		end
	end)
end

local function onFx(kind: unknown, at: unknown)
	if type(kind) ~= "string" or typeof(at) ~= "Vector3" then
		return
	end
	local where = at :: Vector3
	if kind == "Rock" then
		burst(where, 14, { STONE, STONE:Lerp(Color3.new(1, 1, 1), 0.15) }, false, 5, 3)
		burst(where + Vector3.new(0, 0.5, 0), 10, { GOLD, GOLD_DEEP }, true, 3.5, 4.5)
		SoundFx.play("fx_stone_skin")
		SoundFx.play("crate_open")
	elseif kind == "Chest" then
		burst(where, 8, { WOOD, GOLD_DEEP }, false, 3, 2.5)
		burst(
			where + Vector3.new(0, 0.5, 0),
			12,
			{ GOLD, Color3.fromRGB(255, 240, 160) },
			true,
			3,
			5
		)
		SoundFx.play("crate_open")
	elseif kind == "Caught" then
		burst(where, 14, { GEM, Color3.fromRGB(150, 210, 255) }, true, 4, 5)
		burst(where, 8, { GOLD }, true, 3, 3)
		SoundFx.play("new_item")
	elseif kind == "Escaped" then
		for _ = 1, 10 do
			twinkle(
				where + Vector3.new(math.random() * 2 - 1, math.random(), math.random() * 2 - 1),
				GOLD,
				0.35,
				3,
				0.9
			)
		end
		SoundFx.play("enemy_baby_slime_bite")
	elseif kind == "Bloblin" then
		burst(where, 10, { GOLD, Color3.fromRGB(255, 240, 160) }, true, 2.5, 3)
		SoundFx.play("pet_slime_prince_crown")
	elseif kind == "Rush" then
		SoundFx.play("fx_wishing_star")
	elseif kind == "Button" then
		spill(where, 2.6)
		SoundFx.play("gate_open")
	elseif kind == "Stowaway" then
		for _ = 1, 6 do
			twinkle(where + Vector3.new(0, 1, 0), Color3.fromRGB(255, 250, 225), 0.25, 2, 0.6)
		end
		SoundFx.play("enemy_baby_slime_bite")
	elseif kind == "Wish" then
		for _ = 1, 24 do
			local angle = math.random() * math.pi * 2
			local reach = math.random() * 10
			twinkle(
				where
					+ Vector3.new(
						math.cos(angle) * reach,
						2.4 + math.random() * 2,
						math.sin(angle) * reach
					),
				if math.random() < 0.5 then GOLD else Color3.fromRGB(150, 230, 255),
				0.3,
				4 + math.random() * 3,
				1.4
			)
		end
		SoundFx.play("fx_bell_chime")
	end
end

--[[ The Golden Bloblin and a gold rush's enemies, twinkling while they
     stand: the room's enemy folder, looked at as the client draws. ]]
local lit: { [Model]: boolean } = {}
local function decorate(model: Model)
	if lit[model] then
		return
	end
	if model.Name == Secrets.bloblin.displayName then
		lit[model] = true
		local body = model.PrimaryPart
		if body then
			local light = Instance.new("PointLight")
			light.Color = GOLD
			light.Range = 10
			light.Brightness = 1.6
			light.Parent = body
		end
	elseif model:GetAttribute("GoldRush") then
		lit[model] = true
	end
end

local since = 0
local function sparkle(deltaTime: number)
	since += deltaTime
	if since < 0.12 then
		return
	end
	since = 0
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then
		return
	end
	for _, child in enemies:GetChildren() do
		if not child:IsA("Model") then
			continue
		end
		decorate(child)
		if not lit[child] then
			continue
		end
		local body = child.PrimaryPart
		if not body then
			continue
		end
		local rush = child.Name ~= Secrets.bloblin.displayName
		if rush and math.random() < 0.5 then
			continue
		end
		local half = body.Size / 2
		local spot = body.Position
			+ Vector3.new(
				(math.random() * 2 - 1) * half.X,
				(math.random() * 2 - 1) * half.Y,
				(math.random() * 2 - 1) * half.Z
			)
		twinkle(spot, if math.random() < 0.7 then GOLD else Color3.new(1, 1, 1), 0.22, 1.6, 0.7)
	end
	for model in lit do
		if not model.Parent then
			lit[model] = nil
		end
	end
end

--[[ The tablet: written whenever the profile or the tablet changes. ]]
local found: { [string]: boolean } = {}
local written: Instance? = nil
local writtenCount = -1

local function write()
	local lobby = Workspace:FindFirstChild("Lobby")
	local secrets = lobby and lobby:FindFirstChild("Secrets")
	local tablet = secrets and secrets:FindFirstChild("SecretTablet")
	local slab = tablet and tablet:FindFirstChild("Slab")
	local page = slab and slab:FindFirstChild("Page")
	if not page then
		return
	end
	local count = SecretRules.count(found)
	if page == written and count == writtenCount then
		return
	end
	written = page
	writtenCount = count
	local countLabel = page:FindFirstChild("Count")
	if countLabel and countLabel:IsA("TextLabel") then
		countLabel.Text = string.format("%d/%d", count, #Secrets.order)
	end
	for index, key in Secrets.order do
		local line = page:FindFirstChild("Line" .. index)
		if line and line:IsA("TextLabel") then
			line.Text = if found[key] then Secrets.secrets[key].name else "???"
			line.TextColor3 = if found[key]
				then Color3.fromRGB(255, 220, 120)
				else Color3.fromRGB(190, 180, 160)
		end
	end
end

function SecretsFx.start()
	Remotes.event(Remotes.SecretFx).OnClientEvent:Connect(onFx)
	Remotes.event(Remotes.ProfileChanged).OnClientEvent:Connect(function(profile)
		if type(profile) == "table" and type(profile.secrets) == "table" then
			found = {}
			for key, on in profile.secrets do
				if type(key) == "string" and on == true then
					found[key] = true
				end
			end
			writtenCount = -1
			write()
		end
	end)
	RunService.Heartbeat:Connect(sparkle)
	task.spawn(function()
		while true do
			task.wait(1)
			write()
		end
	end)
end

return SecretsFx
