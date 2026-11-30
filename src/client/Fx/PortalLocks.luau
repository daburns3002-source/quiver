--!strict
--[[
	A portal its player has not opened stands blacked out under a lock
	(owner, 2026-11-29: "the portals should all have a lock on them and be
	blacked out until they are unlocked by the player").

	Which portals: `Util/PlayPortal.locked`, from this player's own profile,
	the rule PLAY's area list shuts an area by and the server refuses a start
	by (`Run/Lobby.levelOpen`). The lobby is one server's for many players, so
	nothing on the server changes: each client darkens its own copy of the
	doorways (`Workspace.Lobby`'s `Portal_<index>` models), and the changes are
	undone the moment the profile says a portal is open, with no rejoin.

	Locked, a doorway is all one near-black (`Config/Lobby.portalLocked`): its
	texture off and its stone dark, its vortex and its light off, a dark slab
	in the door, and in front of it the game's lock picture
	(`ShopAssets.lock`, the one the area list puts on a locked area). Its name
	sign stays lit. An arch whose area is not in the game yet is drawn the
	same way, the block padlock the server hung on it put away for the
	picture, so every locked portal reads alike. An open one is left exactly
	as the server built it.

	The lock is a picture and not gold blocks because the doorways face south
	with the low sun behind them: in that shade plain gold blocks read as dull
	olive on the black, and made Neon they bloomed into a yellow blob with no
	shape (both seen in Studio, 2026-11-29). A picture on a surface takes no
	light and no bloom, as the vortex it stands in for.

	The lobby can appear late (a run's own server builds one only when the
	trip back fails, `Run/Party.standIn`) and its pieces arrive over several
	frames, so this follows the Workspace: every doorway is looked at again
	as it and its pieces come in. A look only, on this client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local PlayPortal = require(ReplicatedStorage.Shared.Util.PlayPortal)
local SaveSchema = require(ReplicatedStorage.Shared.Util.SaveSchema)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)

local PortalLocks = {}

--[[ What this adds to a locked doorway, in a model of this name inside it. ]]
local EXTRAS = "LockedLook"
--[[ Left as it is: the name sign. ]]
local KEPT: { [string]: boolean } = { Sign = true, SignFrame = true }
--[[ Put away: a stone arch's swirl, and the block padlock the server hangs
     on an arch with no levels, which the picture stands in for. ]]
local HIDDEN: { [string]: boolean } =
	{ SwirlArm = true, Lock = true, Keyhole = true, Shackle = true }
--[[ A stone arch's opening, which goes darker than its stones. ]]
local DOOR: { [string]: boolean } = { Mouth = true, Swirl = true }

--[[ A locked doorway: every property changed, as it was, and what was added. ]]
type Look = {
	was: { [Instance]: { [string]: any } },
	extras: Model?,
}
local looks: { [Model]: Look } = {}
--[[ The lobby's doorways as they come in, and which the profile says are
     locked (nil until a profile has come: nothing is drawn on a guess). ]]
local models: { [Model]: number } = {}
local locked: { boolean }? = nil

local function block(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Parent = parent
	return p
end

--[[ The lock picture, `centre` its middle and +Z the way it faces. ]]
local function picture(centre: CFrame, parent: Instance)
	local across = LobbyConfig.portalLocked.lock
	local plane = block("LockPicture", Vector3.new(across, across, 0.1), centre, parent)
	plane.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(256, 256)
	gui.LightInfluence = 0
	gui.Parent = plane
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ScaleType = Enum.ScaleType.Fit
	image.Image = ShopAssets.lock
	image.Parent = gui
end

--[[ Draws `model` (portal `portal`'s doorway) locked. Safe to ask again: a
     piece that arrived since is darkened too, and nothing is added twice. ]]
function PortalLocks.lock(model: Model, portal: LobbyConfig.Portal?)
	local look = looks[model]
	if not look then
		look = { was = {}, extras = nil }
		looks[model] = look
	end
	local style = LobbyConfig.portalLocked
	local was = look.was
	local function set(instance: Instance, property: string, value: any)
		local kept = was[instance]
		if not kept then
			kept = {}
			was[instance] = kept
		end
		if kept[property] == nil then
			kept[property] = (instance :: any)[property]
		end
		(instance :: any)[property] = value
	end

	local extras = look.extras
	local vortex: BasePart? = nil
	local mouth: BasePart? = nil
	for _, item in model:GetDescendants() do
		if extras and (item == extras or item:IsDescendantOf(extras)) then
			continue
		end
		if item:IsA("BasePart") then
			local name = item.Name
			if name == "Vortex" then
				vortex = item
			elseif name == "Mouth" then
				mouth = item
			end
			if KEPT[name] then
				continue
			elseif HIDDEN[name] then
				set(item, "Transparency", 1)
			elseif item.Transparency < 1 then
				set(item, "Color", if DOOR[name] then style.door else style.frame)
				set(item, "Material", Enum.Material.SmoothPlastic)
				if item:IsA("MeshPart") then
					set(item, "TextureID", "")
				end
			end
		elseif
			-- its light, and its vortex's picture
			item:IsA("PointLight")
			or (item:IsA("SurfaceGui") and item.Parent ~= nil and item.Parent.Name == "Vortex")
		then
			set(item, "Enabled", false)
		end
	end
	if extras then
		return
	end

	local added = Instance.new("Model")
	added.Name = EXTRAS
	if vortex then
		-- an imported doorway: a slab where its vortex was, the lock out front
		local shown = LobbyConfig.portalVortex
		local spec = if portal and portal.name then LobbyConfig.portalModels[portal.name] else nil
		local grow = style.doorGrow * 2
		block(
			"Dark",
			Vector3.new(vortex.Size.X + grow, vortex.Size.Y + grow, vortex.Size.Z),
			vortex.CFrame,
			added
		).Color =
			style.door
		local face = if spec then spec.size.Z / 2 - (spec.vortexForward or shown.forward) else 2
		picture(vortex.CFrame * CFrame.new(0, 0, face + style.lockOut), added)
	elseif mouth then
		--[[ A stone arch: over the middle of its opening (straight sides,
		     which the mouth is, under a round top), at its stones' faces. ]]
		picture(mouth.CFrame * CFrame.new(0, mouth.Size.Y / 2 - 1, style.archOut), added)
	else
		-- its pieces have not come in yet: asked again when they do
		added:Destroy()
		return
	end
	added.Parent = model
	look.extras = added
end

--[[ Puts `model` back exactly as the server built it. ]]
function PortalLocks.unlock(model: Model)
	local look = looks[model]
	if not look then
		return
	end
	looks[model] = nil
	for instance, kept in look.was do
		for property, value in kept do
			(instance :: any)[property] = value
		end
	end
	if look.extras then
		look.extras:Destroy()
	end
end

function PortalLocks.isLocked(model: Model): boolean
	return looks[model] ~= nil
end

local function refresh()
	for model in models do
		if not model:IsDescendantOf(Workspace) then
			-- gone with its lobby
			models[model] = nil
			looks[model] = nil
		end
	end
	local list = locked
	if not list then
		return
	end
	for model, index in models do
		if list[index] then
			PortalLocks.lock(model, LobbyConfig.portals[index])
		else
			PortalLocks.unlock(model)
		end
	end
end

--[[ The player's profile, as it comes and on every change (`Main`). ]]
function PortalLocks.setProfile(profile: SaveSchema.Profile)
	locked = PlayPortal.locked(LobbyConfig.portals, profile.levelsBeaten, profile.bossesBeaten)
	refresh()
end

function PortalLocks.start()
	-- one look per burst of arriving pieces
	local pending = false
	local function soon()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			refresh()
		end)
	end
	local function adopt(child: Instance)
		local index = tonumber(string.match(child.Name, "^Portal_(%d+)$"))
		if index and child:IsA("Model") and not models[child] then
			models[child] = index
			child.DescendantAdded:Connect(soon)
			soon()
		end
	end
	local function watch(child: Instance)
		if child.Name == "Lobby" then
			child.ChildAdded:Connect(adopt)
			for _, inside in child:GetChildren() do
				adopt(inside)
			end
		end
	end
	Workspace.ChildAdded:Connect(watch)
	for _, child in Workspace:GetChildren() do
		watch(child)
	end
end

return PortalLocks
