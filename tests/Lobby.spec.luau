--!strict
--[[
	The lobby (`Config/Lobby`, `Run/Lobby`; owner, 2026-10-25): its two
	working portals lead to Mossy Glade's and Thornwood's runs, the rest are
	locked, ten or more in two rows; the campfire spawn stands in the clearing clear of the stations;
	the stations stand apart (2026-10-26: the gear station "almost overlaps with the blacksmith");
	only a portal's mouth opens its screen, never the spawn or the lawn; a start is the
	server's to grant (`Lobby.levelOpen`): only an area and a level the player has opened,
	from the portal or from the lobby's PLAY screen; and a party is only those standing in
	that portal (`Lobby.startFor`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local LaunchLocks = require(ReplicatedStorage.Shared.Util.LaunchLocks)
local Leaderboard = require(ReplicatedStorage.Shared.Config.Leaderboard)
local Lobby = require(ServerScriptService.Server.Run.Lobby)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local LobbyCourtyard = require(ServerScriptService.Server.Run.LobbyCourtyard)
local PalaceBuildings = require(ReplicatedStorage.Shared.Config.PalaceBuildings)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	--[[ Owner, 2026-11-01: a building to each corner, every one of them
	     facing the middle. Both halves matter -- a corner each is what
	     makes the lawn a circuit rather than a line, and facing the
	     middle is what makes the four read as one place. ]]
	t.test("the four stations stand one to a corner", function()
		local corners = {
			Blacksmith = Vector2.new(-1, -1),
			EggHatchery = Vector2.new(1, -1),
			GearStation = Vector2.new(-1, 1),
			DexHall = Vector2.new(1, 1),
		}
		local found = 0
		for _, station in LobbyConfig.stations do
			local want = corners[station.piece]
			if want then
				found += 1
				t.equal(math.sign(station.at.X), want.X, `{station.piece} east/west`)
				t.equal(math.sign(station.at.Y), want.Y, `{station.piece} north/south`)
			end
		end
		t.equal(found, 4, "all four placed")
	end)

	t.test("every building faces the camera, turned in towards the middle line", function()
		for _, station in LobbyConfig.stations do
			if not LobbyConfig.buildings[station.piece] then
				continue
			end
			local yaw = LobbyConfig.facing(station.at)
			--[[ Its front is local +Z, which a turn about Y sends to
			     (sin, cos): mostly south, and a little towards x = 0. ]]
			local front = Vector2.new(math.sin(yaw), math.cos(yaw))
			t.isTrue(front.Y > 0.9, `{station.piece} turns its back on the camera`)
			t.isTrue(front.X * station.at.X < 0, `{station.piece} turns outward`)
		end
	end)

	--[[ An egg or crate stand sits in front of its station, and has to
	     stay in front of it now the station can be turned any way. ]]
	t.test("every stand stays out front of its own station, whichever corner it is on", function()
		for owner, spots in LobbyConfig.stands do
			local home: Vector2? = nil
			for _, station in LobbyConfig.stations do
				if station.piece == owner then
					home = station.at
				end
			end
			t.notNil(home, owner)
			if not home then
				continue
			end
			local yaw = LobbyConfig.facing(home)
			local front = Vector2.new(math.sin(yaw), math.cos(yaw))
			for _, spot in spots do
				local turned = LobbyConfig.turnedOffset(home, spot.at)
				--[[ Turning moves it, never stretches it. Vector2 holds
				     single-precision floats, so a 24-stud offset carries
				     a few millionths of slack. ]]
				t.isTrue(math.abs(turned.Magnitude - spot.at.Magnitude) < 1e-3, spot.key)
				--[[ And it lands on the side the building looks at. ]]
				t.isTrue(turned:Dot(front) > 0, `{spot.key} is behind the {owner}`)
			end
		end
	end)

	--[[ The two books stay the owner's own models, on whatever hall they sit. ]]
	t.test("the Dex Hall's two book imports name real meshes", function()
		local dex = LobbyConfig.dex
		local seen: { [string]: boolean } = {}
		local pieces: { LobbyConfig.DexPiece } = { dex.roofBook, dex.standBook }
		for _, piece in pieces do
			t.isTrue(piece.mesh:match("^rbxassetid://%d+$") ~= nil, piece.mesh)
			t.isTrue(piece.texture:match("^rbxassetid://%d+$") ~= nil, piece.texture)
			t.isTrue(not seen[piece.mesh], "each is its own mesh")
			seen[piece.mesh] = true
			--[[ The scale is `across` over the import's own width, so a
			     native size of nought would divide by zero. ]]
			t.isTrue(piece.native.X > 0 and piece.native.Y > 0 and piece.native.Z > 0, piece.mesh)
			t.isTrue(piece.across > 0, piece.mesh)
		end
	end)

	--[[ The book rests on the roof rather than floating over it: its own
	     box reaches down past its covers to the tip of the ribbon, so its
	     foot drops below the roof by more than nothing and less than the
	     whole building. ]]
	t.test("the roof book seats on the roof, over the hall it belongs to", function()
		local dex = LobbyConfig.dex
		t.isTrue(dex.roofBook.seat > 0, "floats over the roof")
		t.isTrue(dex.roofBook.seat < dex.hall.ridge, "sunk into the hall")
		t.isTrue(dex.roofBook.across < dex.hall.across, "wider than the hall")
		t.isTrue(dex.roofBook.across > dex.hall.across / 4, "lost on the roof")
		t.isTrue(math.abs(dex.roofBook.forward) < dex.hall.deep / 2, "off the roof")
	end)

	--[[ The stands go on the two pads the hall builds for them: out past
	     its steps, and each one wide enough to hold its stand. ]]
	t.test("the stands stand on their pads, clear of each other", function()
		local dex = LobbyConfig.dex
		t.isTrue(dex.pads.out * 2 > dex.standBook.across * 2, "the two stands meet")
		t.isTrue(dex.pads.forward > dex.hall.deep / 2, "inside the building")
		t.isTrue(dex.pads.top > 0, "sunk into the lawn")
		t.isTrue(dex.pads.size.X >= dex.standBook.across, "the stand overhangs its pad")
	end)

	--[[ The hall's own shape has to be what `buildings.DexHall` says, or
	     the spacing between the stations is measured against a building
	     that is not there. ]]
	t.test("the Dex Hall's footprint matches the building it builds", function()
		local dex = LobbyConfig.dex
		local spec = LobbyConfig.buildings.DexHall
		t.equal(spec.size.X, dex.hall.across, "width")
		t.equal(spec.size.Z, dex.hall.deep, "depth")
		t.isTrue(math.abs(spec.size.Y - dex.hall.ridge) < 0.5, "height")
	end)

	--[[ A mesh id that is wrong leaves a hole where a building should be, and
	     a declared size that is wrong measures the spacing between stations
	     against a building that is not there. ]]
	t.test("every station's model names real meshes and matches its declared size", function()
		for name, spec in LobbyConfig.buildings do
			local design = PalaceBuildings[name]
			t.notNil(design, name)
			if not design then
				continue
			end
			t.isTrue(#design.pieces > 0, `{name} has no pieces`)
			local seen: { [string]: boolean } = {}
			for _, piece in design.pieces do
				t.isTrue(piece.mesh:match("^rbxassetid://%d+$") ~= nil, piece.mesh)
				t.isTrue(not seen[piece.mesh], `{name} uses {piece.mesh} twice`)
				seen[piece.mesh] = true
			end
			t.near(spec.size.Y, design.top, 1e-3, `{name}'s height`)
			t.isTrue(design.front > spec.size.Z / 2, `{name}'s steps stop inside it`)
		end
	end)

	t.test("the Hatch Eggs' floating egg is the only piece that moves", function()
		local bobbing = {}
		for name, design in PalaceBuildings do
			for _, piece in design.pieces do
				if piece.bob then
					table.insert(bobbing, `{name}.{piece.name}`)
				end
			end
		end
		t.equal(#bobbing, 1, "how many pieces bob")
		t.equal(bobbing[1], "EggHatchery.FloatingEgg", "which piece bobs")
	end)

	t.test("the working portals are the first six areas and Endless", function()
		local open = {}
		for _, portal in LobbyConfig.portals do
			if portal.levels then
				t.isTrue(#portal.levels >= 1, `{portal.name}'s portal has no levels`)
				for _, index in portal.levels do
					local stage = Balance.Stages[index]
					t.notNil(stage, `{portal.name}'s portal names a stage that does not exist`)
					t.isTrue(not stage.tutorial, `{portal.name}'s portal plays the tutorial`)
				end
				-- more than the cards hold are a grid, its rows full but the last
				if #portal.levels > LobbyConfig.levelSlots then
					t.isTrue(LobbyConfig.levelColumns >= 1, "a grid needs columns")
				end
				table.insert(open, portal.name)
			end
		end
		t.equal(
			table.concat(open, ","),
			"Mossy Glade,Thornwood,Drowned Village,Bogheart Caverns,Windswept Cliffs,Frostpeak Pass,Endless"
		)
	end)

	t.test("a portal model fits between its neighbours", function()
		for name, spec in LobbyConfig.portalModels do
			t.isTrue(spec.size.X < LobbyConfig.archSpacing, name)
		end
	end)

	--[[ The courtyard's floor ends where the terrace's ledge begins: a gap
	     between them would be a hole down to the forest floor, and the
	     ledge must be wide enough for its row of arches and their piers. ]]
	t.test("the courtyard's floor meets the terrace's front", function()
		local outline = LobbyConfig.courtyard.outline
		local front = LobbyConfig.terrace.Y + LobbyConfig.rowDepth / 2
		local edge = LobbyConfig.courtyard.terraceEdge
		local a, b = outline[edge], outline[edge % #outline + 1]
		for _, corner in { a, b } do
			t.near(corner.Y, front, 1e-3, "a terrace corner is off the ledge's front")
			t.near(
				math.abs(corner.X),
				LobbyConfig.terraceAcross / 2,
				1e-3,
				"a corner is off the ledge's end"
			)
		end
		t.isTrue(
			LobbyConfig.terraceAcross >= LobbyConfig.perRow * LobbyConfig.archSpacing + 3.4,
			"the arcade overhangs its ledge"
		)
		t.isTrue(
			LobbyConfig.terraceSteps < LobbyConfig.terraceAcross,
			"the steps are wider than the ledge"
		)
	end)

	--[[ The spread (owner, 2026-11-12: "a little bigger and more spread
	     out"): the stations stand further from the fountain than the plan's
	     first measure, and not so far that the walk between them is empty. ]]
	t.test("the lobby is spread a little, not a lot", function()
		t.isTrue(LobbyConfig.spread > 1 and LobbyConfig.spread <= 1.4, "the spread")
		local blacksmith = LobbyConfig.stations[1]
		t.equal(blacksmith.piece, "Blacksmith")
		t.near(blacksmith.at.X, -51 * LobbyConfig.spread, 1e-3, "the Blacksmith is not spread")
		t.near(LobbyConfig.spawn.Y, 54 * LobbyConfig.spread, 1e-3, "the spawn is not spread")
	end)

	t.test("at least ten portals, in two rows, every mouth on the lawn", function()
		t.isTrue(#LobbyConfig.portals >= 10, "fewer than ten portals")
		t.equal(LobbyConfig.rows(), 2)
		local half = LobbyConfig.size / 2
		for index in LobbyConfig.portals do
			local at = Lobby.archAt(index)
			t.isTrue(
				math.abs(at.X) < half.X and math.abs(at.Y) < half.Y,
				`portal {index} stands outside the clearing`
			)
			for other in LobbyConfig.portals do
				if other ~= index then
					t.isTrue(
						(Lobby.archAt(other) - at).Magnitude > LobbyConfig.portalReach * 2,
						`portals {index} and {other} overlap`
					)
				end
			end
		end
	end)

	--[[ The owner's layout (2026-11-19): "make the first 5 areas on the
	     bottom row, then the next 5 in the next row. endless should be off
	     to the side". Endless keeps index 11, which `PortalStart` carries. ]]
	t.test("areas 1-5 stand in the front row, 6-10 in the back, Endless in neither", function()
		local rows: { { string } } = { {}, {} }
		local aside: { string } = {}
		for index, portal in LobbyConfig.portals do
			local row = Lobby.rowOf(index)
			table.insert(if row == 0 then aside else rows[row], portal.name or "?")
			if index > 1 and row ~= 0 and row == Lobby.rowOf(index - 1) then
				t.isTrue(
					Lobby.archAt(index).X > Lobby.archAt(index - 1).X,
					`portal {index} is out of order`
				)
			end
		end
		t.equal(
			table.concat(rows[1], ","),
			"Mossy Glade,Thornwood,Drowned Village,Bogheart Caverns,Windswept Cliffs"
		)
		t.equal(
			table.concat(rows[2], ","),
			"Frostpeak Pass,Ember Mines,Obsidian Forge,Shattered Kingdom,Void Rift"
		)
		t.equal(table.concat(aside, ","), "Endless")
		t.equal(LobbyConfig.portals[11].name, "Endless")
	end)

	--[[ "the second 5 area portals should be raised so they are all
	     visible": the back row's ledge stands over the front row's wall,
	     its gold cornice and the leaves along it, and its stairs fit the
	     front ledge with treads a player can stand on. ]]
	t.test(
		"the back row stands clear above the front row's wall, its stairs on the front ledge",
		function()
			local _, front = LobbyConfig.rowCentre(1)
			local _, back = LobbyConfig.rowCentre(2)
			t.isTrue(
				back > front + LobbyConfig.archWall + 2.5,
				"the back row is hidden behind the front's wall"
			)
			local count = math.ceil((back - front) / LobbyConfig.backStep)
			t.isTrue(
				(LobbyConfig.rowDepth - 0.5) / count >= 0.9,
				"the back stairs' treads are too narrow"
			)
		end
	)

	t.test(
		"Endless stands aside on the courtyard floor, clear of the terrace and the buildings",
		function()
			for index, portal in LobbyConfig.portals do
				if portal.aside then
					t.equal(LobbyConfig.archFoot(index), 0)
					-- its footprint, a stud spare all round: the gate from its
					-- line out to its front, or the stone arch's backing
					local spec = LobbyConfig.portalModels[portal.name :: string]
					local across = if spec then spec.size.X else LobbyConfig.archWidth + 6
					local deep = if spec then 1 + spec.size.Z else 0.8
					local at, turn = Lobby.archAt(index), LobbyConfig.archTurn(index)
					local right = Vector2.new(math.cos(turn), -math.sin(turn))
					local ahead = Vector2.new(math.sin(turn), math.cos(turn))
					-- the gate, then a walk up to its door 10 studs wide and
					-- 16 out, so its front faces open floor, not a wall (it
					-- stood first behind the Hatch Eggs, its door to that
					-- building's back wall)
					local spots = {}
					for x = -across / 2 - 1, across / 2 + 1, 0.5 do
						for z = -1, deep + 1, 0.5 do
							table.insert(spots, at + right * x + ahead * z)
						end
					end
					for x = -5, 5, 0.5 do
						for z = deep + 1, deep + 16, 0.5 do
							table.insert(spots, at + right * x + ahead * z)
						end
					end
					for _, spot in spots do
						t.isTrue(
							LobbyCourtyard.inside(spot, 0),
							`{portal.name} reaches the balustrade or the terrace`
						)
						for _, station in LobbyConfig.stations do
							local building = LobbyConfig.buildings[station.piece]
							if building then
								local yaw = LobbyConfig.facing(station.at)
								local s, c = math.sin(yaw), math.cos(yaw)
								local d = spot - station.at
								local size = building.size * LobbyConfig.buildingScale
								local out = math.max(
									math.abs(d.X * c - d.Y * s) - size.X / 2,
									math.abs(d.X * s + d.Y * c) - size.Z / 2
								)
								t.isTrue(out > 0, `{portal.name} stands in {station.piece}`)
							end
						end
					end
				end
			end
		end
	)

	--[[ A mesh id that is wrong (or a stand-in left from before an import)
	     leaves the stone arch where a portal's model should be. ]]
	t.test("every portal model names real meshes and pictures", function()
		local function real(id: string): boolean
			return id:match("^rbxassetid://%d+$") ~= nil
		end
		for name, spec in LobbyConfig.portalModels do
			t.isTrue(real(spec.mesh), `{name}'s mesh {spec.mesh}`)
			t.isTrue(real(spec.vortex), `{name}'s vortex {spec.vortex}`)
			if spec.parts then
				t.equal(spec.texture, "", `{name} is in its own colours`)
				t.equal(spec.parts[1].mesh, spec.mesh, `{name}'s mesh is its first part's`)
				for _, piece in spec.parts do
					t.isTrue(real(piece.mesh), `{name}'s part {piece.mesh}`)
					t.isTrue(
						piece.middle.Y + piece.size.Y / 2 <= spec.size.Y + 1e-3,
						`{name}'s part pokes out`
					)
				end
			else
				t.isTrue(real(spec.texture), `{name}'s texture {spec.texture}`)
			end
		end
		t.notNil(LobbyConfig.portalModels["Endless"], "Endless has its own gate")
	end)

	t.test("the spawn is in the clearing, clear of every station", function()
		local half = LobbyConfig.size / 2
		local spawn = LobbyConfig.spawn
		t.isTrue(math.abs(spawn.X) < half.X and math.abs(spawn.Y) < half.Y, "the spawn is outside")
		for _, station in LobbyConfig.stations do
			t.isTrue(
				(station.at - spawn).Magnitude >= 10,
				`the spawn stands on the {station.piece}`
			)
		end
	end)

	--[[ Measured as each one is actually turned (owner, 2026-11-01: every
	     building faces the middle). A box turned off the square covers
	     more lawn than its own width and depth, so taking `spec.size` as
	     it stands would say two buildings were clear of each other when
	     their corners overlap. ]]
	t.test("every station's footprint stands clear of every other's", function()
		local GAP = 6
		local placed = {}
		for _, station in LobbyConfig.stations do
			local spec = LobbyConfig.buildings[station.piece]
			if spec then
				-- the foundation reaches a stud past the walls
				local size = spec.size * LobbyConfig.buildingScale + Vector3.new(2, 0, 2)
				local yaw = LobbyConfig.facing(station.at)
				local s, c = math.abs(math.sin(yaw)), math.abs(math.cos(yaw))
				local turned = Vector3.new(size.X * c + size.Z * s, size.Y, size.X * s + size.Z * c)
				table.insert(placed, { name = station.piece, at = station.at, size = turned })
			end
		end
		for i, a in placed do
			for j = i + 1, #placed do
				local b = placed[j]
				-- apart along X or along Z, by at least GAP studs
				local apartX = math.abs(a.at.X - b.at.X) - (a.size.X + b.size.X) / 2
				local apartZ = math.abs(a.at.Y - b.at.Y) - (a.size.Z + b.size.Z) / 2
				t.isTrue(
					math.max(apartX, apartZ) >= GAP,
					`the {a.name} and the {b.name} are {math.max(apartX, apartZ)} studs apart`
				)
			end
		end
	end)

	t.test("every egg and crate stand keeps clear of every building", function()
		for owner, spots in LobbyConfig.stands do
			local home, found = Vector2.zero, false
			for _, station in LobbyConfig.stations do
				if station.piece == owner then
					home, found = station.at, true
				end
			end
			t.isTrue(found, `the {owner}'s stands have no station`)
			for _, spot in spots do
				local at = home + spot.at
				local reach = LobbyConfig.standSize / 2
				for _, station in LobbyConfig.stations do
					local spec = LobbyConfig.buildings[station.piece]
					if spec then
						local apartX = math.abs(at.X - station.at.X) - spec.size.X / 2 - 1 - reach
						local apartZ = math.abs(at.Y - station.at.Y) - spec.size.Z / 2 - 1 - reach
						t.isTrue(
							math.max(apartX, apartZ) >= 0,
							`the {spot.key} stand stands in the {station.piece}`
						)
					end
				end
			end
		end
	end)

	--[[ The layout sheet: everything a player walks to stands inside the
	     balustrade, the fountain on the middle line between the rows of
	     buildings, and the arrival circle and the two boards south of it. ]]
	t.test("the courtyard holds everything a player walks to", function()
		for _, station in LobbyConfig.stations do
			local spec = LobbyConfig.buildings[station.piece]
			if spec then
				local yaw = LobbyConfig.facing(station.at)
				local s, c = math.sin(yaw), math.cos(yaw)
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local size = spec.size * LobbyConfig.buildingScale
						local x, z = sx * size.X / 2, sz * size.Z / 2
						local corner = station.at + Vector2.new(x * c + z * s, -x * s + z * c)
						t.isTrue(
							LobbyCourtyard.inside(corner, 2),
							`{station.piece} crosses the balustrade`
						)
					end
				end
			end
		end
		t.isTrue(LobbyCourtyard.inside(LobbyConfig.spawn, 10), "the spawn is outside")
		t.isTrue(LobbyCourtyard.inside(LobbyConfig.middle, 10), "the fountain is outside")
		t.isTrue(LobbyCourtyard.inside(LobbyConfig.leaderboard.at, 2), "a board is outside")
		t.isTrue(LobbyCourtyard.inside(LobbyConfig.endlessLeaderboard.at, 2), "a board is outside")
	end)

	--[[ Owner, 2026-12-06: "There should be farthest adventurer, and
	     highest endless room reached. only 2 leaderboards". ]]
	t.test("the lobby has two boards, each with its name on it", function()
		local boards = {}
		for key in LobbyConfig :: any do
			if string.find(string.lower(key), "leaderboard", 1, true) then
				table.insert(boards, key)
			end
		end
		table.sort(boards)
		t.equal(table.concat(boards, ","), "endlessLeaderboard,leaderboard")
		t.equal(Leaderboard.heading, "FARTHEST ADVENTURER")
		t.equal(Leaderboard.endlessHeading, "HIGHEST ENDLESS FLOOR REACHED")
		-- one each side of the walk, level with each other
		local west, east = LobbyConfig.leaderboard, LobbyConfig.endlessLeaderboard
		t.near(west.at.X, -east.at.X, 1e-3, "the two do not mirror each other")
		t.near(west.at.Y, east.at.Y, 1e-3, "the two are not level")
		--[[ Upright and square to the courtyard (owner, 2026-12-06: "they
		     should not be at an angle like they are now"). ]]
		t.equal(west.turn, 0, "a board is turned")
		t.equal(east.turn, 0, "a board is turned")
		t.isNil((west :: any).lean, "a board leans")
		t.isNil((east :: any).lean, "a board leans")
		--[[ Both whole on a 16:9 screen from the arrival circle: the lobby's
		     first camera is 12 studs behind the spawn with a 70 degree lens
		     (`Camera/TopDownCamera`). ]]
		local edge = east.at.X + east.face.size.X / 2 + 2
		local away = LobbyConfig.spawn.Y + 12 - east.at.Y
		t.isTrue(
			edge / away < math.tan(math.rad(35)) * 16 / 9,
			"a board runs off the side of the screen from where a player arrives"
		)
	end)

	--[[ Owner, 2026-12-06: "find another place for them and they should be
	     solid so players can not walk through them". A solid board must be
	     on nobody's way: off the plaza, off every carpet, off the straight
	     lines a player walks from the arrival circle, out of the buildings
	     and out of the Endless gate's mouth. ]]
	t.test("a board stands on nobody's way", function()
		local function apart(point: Vector2, from: Vector2, to: Vector2): number
			local along = to - from
			local k = math.clamp((point - from):Dot(along) / along:Dot(along), 0, 1)
			return (point - (from + along * k)).Magnitude
		end
		local gate: Vector2? = nil
		for _, portal in LobbyConfig.portals do
			if portal.aside then
				gate = portal.aside.at
			end
		end
		assert(gate, "no gate stands aside")
		local walk = LobbyConfig.courtyard.walkWidth / 2
		for _, board in { LobbyConfig.leaderboard, LobbyConfig.endlessLeaderboard } do
			-- post to post, and a stud beyond
			local half = board.face.size.X / 2 + 3
			for step = 0, 20 do
				local point = board.at + Vector2.new(-half + 2 * half * step / 20, 0)
				t.isTrue(
					(point - LobbyConfig.middle).Magnitude > LobbyConfig.plaza / 2 + 2,
					"a board stands in the plaza"
				)
				t.isTrue(
					apart(point, LobbyConfig.spawn, LobbyConfig.middle) > walk + 2,
					"a board stands on the walk up from the arrival circle"
				)
				t.isTrue(
					apart(point, LobbyConfig.spawn, gate :: Vector2) > 2.5,
					"a board stands between the arrival circle and the Endless gate"
				)
				t.isTrue(
					apart(point, LobbyConfig.middle, gate :: Vector2) > 6,
					"a board stands between the fountain and the Endless gate"
				)
				t.isTrue(
					(point - (gate :: Vector2)).Magnitude > 16,
					"a board stands in the Endless gate's mouth"
				)
				for _, station in LobbyConfig.stations do
					local spec = LobbyConfig.buildings[station.piece]
					if spec and station.at ~= LobbyConfig.middle then
						t.isTrue(
							apart(point, LobbyConfig.middle, station.at) > walk + 3,
							`a board stands on the carpet to {station.piece}`
						)
						t.isTrue(
							apart(point, LobbyConfig.spawn, station.at) > 2.5,
							`a board stands between the arrival circle and {station.piece}`
						)
						-- outside the building itself, turned as it is turned
						local yaw = LobbyConfig.facing(station.at)
						local s, c = math.sin(yaw), math.cos(yaw)
						local d = point - station.at
						local size = spec.size * LobbyConfig.buildingScale
						local x, z = d.X * c - d.Y * s, d.X * s + d.Y * c
						t.isTrue(
							math.abs(x) > size.X / 2 + 4 or math.abs(z) > size.Z / 2 + 4,
							`a board stands against {station.piece}`
						)
					end
				end
			end
		end
	end)

	--[[ Owner, 2026-11-27: the blocky tree goes in the lobby. A few of them
	     on the lawn past the balustrade: none reaching over it, onto the
	     south stairs or into a waterfall, and each tall enough to show its
	     crown over the balustrade from the floor. ]]
	t.test("the blocky trees stand on the lawn, clear of the courtyard", function()
		local spec = LobbyConfig.blockyTree
		t.isTrue(#spec.spots >= 3 and #spec.spots <= 8, "not a few")
		local court = LobbyConfig.courtyard
		for k, spot in spec.spots do
			local crown = spot.tall * spec.native.X / spec.native.Y / 2
			t.isFalse(
				LobbyCourtyard.inside(spot.at, -crown),
				`blocky tree {k} reaches over the balustrade`
			)
			t.isTrue(
				math.abs(spot.at.X) > court.southGap + crown or spot.at.Y < 0,
				`blocky tree {k} stands on the south stairs`
			)
			for _, fall in LobbyConfig.waterfalls do
				t.isTrue(
					(spot.at - fall).Magnitude > crown + 12,
					`blocky tree {k} stands in a waterfall`
				)
			end
			t.isTrue(
				LobbyCourtyard.OUTSIDE + spot.tall
					> LobbyCourtyard.FLOOR + court.balustrade.tall + 4,
				`blocky tree {k} hides below the balustrade`
			)
		end
	end)

	t.test("the fountain, the arrival circle and the walkway read down the middle", function()
		local court = LobbyConfig.courtyard
		t.equal(LobbyConfig.middle.X, 0, "the fountain")
		t.equal(court.arrival.at.X, 0, "the arrival circle")
		t.equal(LobbyConfig.spawn, court.arrival.at, "a player arrives in the circle")
		t.isTrue(
			court.arrival.at.Y - court.arrival.across / 2
				> LobbyConfig.middle.Y + LobbyConfig.plaza / 2,
			"the circle and the plaza overlap"
		)
		t.isTrue(court.plazaInner < LobbyConfig.plaza, "the rings have swapped")
		t.isTrue(LobbyConfig.fountain < court.plazaInner, "the basin covers its ring")
		local west, east = LobbyConfig.leaderboard, LobbyConfig.endlessLeaderboard
		t.isTrue(
			west.at.X + west.face.size.X / 2 + 2.6 < -(court.walkWidth / 2),
			"a board stands on the walkway"
		)
		t.isTrue(
			east.at.X - east.face.size.X / 2 - 2.6 > court.walkWidth / 2,
			"a board stands on the walkway"
		)
	end)

	t.test("each row of arches is centred on the carpet", function()
		for row = 1, LobbyConfig.rows() do
			local sum = 0
			for index in LobbyConfig.portals do
				if Lobby.rowOf(index) == row then
					sum += Lobby.archAt(index).X
				end
			end
			t.near(sum, 0, 1e-3, `row {row}`)
		end
	end)

	t.test("the northern buildings stand clear of the terrace and its steps", function()
		local foot = LobbyConfig.terrace.Y + LobbyConfig.rowDepth / 2 + 0.5
		for _, station in LobbyConfig.stations do
			local spec = LobbyConfig.buildings[station.piece]
			if spec and station.at.Y < 0 then
				local yaw = LobbyConfig.facing(station.at)
				local s, c = math.sin(yaw), math.cos(yaw)
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local size = spec.size * LobbyConfig.buildingScale
						local x, z = sx * size.X / 2, sz * size.Z / 2
						local cornerZ = station.at.Y + (-x * s + z * c)
						t.isTrue(cornerZ > foot, `{station.piece} reaches the terrace`)
					end
				end
			end
		end
	end)

	local origin = LobbyConfig.origin
	--[[ A body standing in arch `index`'s mouth, on its ledge, `ahead`
	     studs further out. ]]
	local function mouthOf(index: number, ahead: number?): Vector3
		local turn = LobbyConfig.archTurn(index)
		local step = Vector2.new(math.sin(turn), math.cos(turn)) * (ahead or 0)
		return Lobby.mouthStand(index) + Vector3.new(step.X, 3, step.Y)
	end

	--[[ Owner, 2026-12-05: "when you go up the stairs to go to the portal
	     you get caught in another portal that you were not trying to
	     touch". ]]
	t.test("a portal opens only from its own ledge, not the stairs or the row below", function()
		for index, portal in LobbyConfig.portals do
			if not portal.levels then
				continue
			end
			local standing = mouthOf(index)
			-- on the steps, well below its ledge
			if LobbyConfig.archFoot(index) > 6 then
				t.isTrue(
					Lobby.portalAt(standing - Vector3.new(0, 6, 0)) ~= index,
					`portal {index} opens from the stairs under its ledge`
				)
			end
			-- the back row's mouths are over the front row's ledge
			local row = LobbyConfig.slotOf(index)
			if row == 2 then
				local under = standing - Vector3.new(0, LobbyConfig.rowRise, 0)
				t.isTrue(
					Lobby.portalAt(under) ~= index,
					`back-row portal {index} opens from the front row's ledge`
				)
			end
			-- and between two neighbours, nothing
			local turn = LobbyConfig.archTurn(index)
			if row >= 1 and turn == 0 then
				local between = standing + Vector3.new(LobbyConfig.archSpacing / 2, 0, 0)
				t.isTrue(Lobby.portalAt(between) == nil, `half way past portal {index} opens one`)
			end
		end
	end)

	t.test("only a portal's mouth opens its screen", function()
		local spawn = origin + Vector3.new(LobbyConfig.spawn.X, 3, LobbyConfig.spawn.Y)
		t.isTrue(Lobby.portalAt(spawn) == nil, "the spawn is inside a portal")
		for index, portal in LobbyConfig.portals do
			local found = Lobby.portalAt(mouthOf(index))
			if portal.levels then
				t.equal(found, index)
			else
				t.isTrue(found == nil, `locked portal {index} opens a screen`)
			end
		end
	end)

	t.test("Mossy Glade's portal holds its five levels, a row of five", function()
		local glade = LobbyConfig.portals[1]
		t.equal(glade.name, "Mossy Glade")
		local levels = glade.levels :: { number }
		-- five since 2026-12-05 (owner: "for area one it should be 5 levels")
		t.equal(#levels, 5)
		t.equal(LobbyConfig.levelColumns, 5)
		t.isTrue(#levels > LobbyConfig.levelSlots, "Mossy Glade's five are not a grid")
		for position, index in levels do
			t.equal(Balance.Stages[index].level, `1-{position}`)
		end
	end)

	--[[ Endless is its own arch, open to everyone while the game is in
	     playtest (owner, 2026-10-28). Before launch it takes `requires =
	     "1-10"` back and this test flips with it (`docs/ENDLESS.md`: with
	     no cards and no gear it is a death at floor 6). The server is the
	     one that decides, so this goes through `Lobby.startFor` rather
	     than the screen. ]]
	t.test(
		"Endless is open in playtest, after 1-10 at launch, and only from its own mouth",
		function()
			local index, portal = nil, nil
			for i, p in LobbyConfig.portals do
				if p.name == "Endless" then
					index, portal = i, p
				end
			end
			assert(index and portal, "no Endless portal")
			t.equal(portal.requires, nil)
			local levels = portal.levels :: { number }
			t.equal(#levels, 1)
			t.equal(Balance.Stages[levels[1]].mode, "Endless")

			local at = mouthOf(index)
			-- the launch switch off (playtest): open to anyone
			t.equal(Lobby.levelOpen(index, 1, nil, nil, false), levels[1])
			t.equal(Lobby.levelOpen(index, 1, { ["1-1"] = true }, nil, false), levels[1])
			-- on (as released, since 2026-11-19): only once 1-10 is beaten
			t.isTrue(
				Lobby.levelOpen(index, 1, { ["1-1"] = true }, nil, true) == nil,
				"Endless before 1-10"
			)
			t.equal(Lobby.levelOpen(index, 1, { ["1-5"] = true }, nil, true), levels[1])
			-- started from its mouth with 1-10 beaten, whichever way the switch is
			t.equal(Lobby.startFor(at, index, 1, { ["1-5"] = true }), levels[1])
			-- and only from its own mouth
			local spawn = origin + Vector3.new(LobbyConfig.spawn.X, 3, LobbyConfig.spawn.Y)
			t.isTrue(
				Lobby.startFor(spawn, index, 1, { ["1-5"] = true }) == nil,
				"Endless started from the campfire"
			)
		end
	)

	t.test("START is granted only for a level the player has opened", function()
		local glade = LobbyConfig.portals[1]
		local levels = glade.levels :: { number }
		local at = mouthOf(1)
		-- nothing beaten: 1-1 only
		t.equal(Lobby.startFor(at, 1, 1, {}), levels[1])
		t.equal(Lobby.startFor(at, 1, 1, nil), levels[1])
		t.isTrue(Lobby.startFor(at, 1, 2, {}) == nil, "started 1-2 with 1-1 unbeaten")
		t.isTrue(Lobby.startFor(at, 1, 5, nil) == nil, "started 1-5 with nothing beaten")
		-- 1-1 to 1-3 beaten: up to 1-4
		local beaten = { ["1-1"] = true, ["1-2"] = true, ["1-3"] = true }
		t.equal(Lobby.startFor(at, 1, 4, beaten), levels[4])
		t.equal(Lobby.startFor(at, 1, 2, beaten), levels[2])
		t.isTrue(Lobby.startFor(at, 1, 5, beaten) == nil, "started 1-5 with 1-4 unbeaten")
	end)

	t.test("START is granted only at that portal, for one of its levels", function()
		local open: number? = nil
		local other: number? = nil
		for index, portal in LobbyConfig.portals do
			if portal.levels then
				if open == nil then
					open = index
				elseif other == nil then
					other = index
				end
			end
		end
		assert(open and other, "two working portals")
		local levels = LobbyConfig.portals[open].levels :: { number }
		local at = mouthOf(open)

		t.equal(Lobby.startFor(at, open, 1), levels[1])
		-- a moment's walk on since the screen opened still counts
		t.equal(Lobby.startFor(mouthOf(open, LobbyConfig.portalReach + 1), open, 1), levels[1])
		-- another portal, from here
		t.isTrue(Lobby.startFor(at, other, 1) == nil, "started a portal the player is not at")
		-- from across the lobby
		local spawn = origin + Vector3.new(LobbyConfig.spawn.X, 3, LobbyConfig.spawn.Y)
		t.isTrue(Lobby.startFor(spawn, open, 1) == nil, "started from the campfire")
		-- a level it does not have, or not a level at all
		t.isTrue(Lobby.startFor(at, open, #levels + 1) == nil, "started a locked level")
		t.isTrue(Lobby.startFor(at, open, 0) == nil, "started level 0")
		t.isTrue(Lobby.startFor(at, open, 1.5) == nil, "started level 1.5")
		t.isTrue(Lobby.startFor(at, open, "1") == nil, "started a string level")
		t.isTrue(Lobby.startFor(at, open, 0 / 0) == nil, "started a NaN level")
		t.isTrue(Lobby.startFor(at, tostring(open), 1) == nil, "started a string portal")
		t.isTrue(Lobby.startFor(at, 99, 1) == nil, "started a portal that does not exist")
		-- a locked arch, stood in front of
		for index, portal in LobbyConfig.portals do
			if not portal.levels then
				t.isTrue(Lobby.startFor(mouthOf(index), index, 1) == nil, `started locked {index}`)
			end
		end
	end)

	--[[ The lobby's PLAY screen starts a run from anywhere in the lobby
	     (owner, 2026-11-14), so the start itself is granted by
	     `Lobby.levelOpen`, with no place in it: only the saved profile
	     decides. A forged area or level gets nothing. ]]
	t.test("a level's stage is named for anyone, a forged one for no one", function()
		--[[ What a run's server fetches ahead with (`Run/Party`): the level
		     its leader's teleport names, before their save says whether
		     they may play it. ]]
		local named = 0
		for index, portal in LobbyConfig.portals do
			local levels = portal.levels
			if not levels then
				t.isNil(Lobby.levelStage(index, 1), `portal {index} is not built`)
				continue
			end
			for level, stage in levels do
				named += 1
				t.equal(Lobby.levelStage(index, level), stage)
			end
			t.isNil(Lobby.levelStage(index, 0), `portal {index} level 0`)
			t.isNil(Lobby.levelStage(index, #levels + 1), `portal {index} past its last`)
			t.isNil(Lobby.levelStage(index, 1.5), `portal {index} level 1.5`)
		end
		-- 5 + 5 + 7 + 7 + 10 + 10 and Endless since 2026-12-05
		t.isTrue(named > 40, "every level was read")
		for _, forged in { "1", true, {}, 0, -1, 1.5, 99, 0 / 0, math.huge } :: { any } do
			t.isNil(Lobby.levelStage(forged, 1), `portal {tostring(forged)}`)
			t.isNil(Lobby.levelStage(1, forged), `level {tostring(forged)}`)
		end
		t.isNil(Lobby.levelStage(nil, nil), "nothing asked")
		-- and it grants nothing: a level not opened is still refused
		local thorn = LobbyConfig.portals[2].levels :: { number }
		t.equal(Lobby.levelStage(2, 10), thorn[10])
		t.isNil(Lobby.levelOpen(2, 10, {}, {}, true), "2-10 with nothing beaten")
	end)

	t.test("PLAY's screen starts only an area and a level the player has opened", function()
		local glade = LobbyConfig.portals[1].levels :: { number }
		-- nothing beaten: 1-1 and no further
		t.equal(Lobby.levelOpen(1, 1, {}, {}), glade[1])
		t.equal(Lobby.levelOpen(1, 1, nil, nil), glade[1])
		t.isTrue(Lobby.levelOpen(1, 2, {}, {}) == nil, "started 1-2 with 1-1 unbeaten")
		t.isTrue(Lobby.levelOpen(1, #glade, nil, nil) == nil, "started the boss level unbeaten")
		t.equal(Lobby.levelOpen(1, 2, { ["1-1"] = true }, {}), glade[2])
		-- not numbers, not whole, not there
		t.isTrue(Lobby.levelOpen(1, #glade + 1, {}, {}) == nil, "started a level past the last")
		t.isTrue(Lobby.levelOpen(1, 0, {}, {}) == nil, "started level 0")
		t.isTrue(Lobby.levelOpen(1, 1.5, {}, {}) == nil, "started level 1.5")
		t.isTrue(Lobby.levelOpen(1, 0 / 0, {}, {}) == nil, "started a NaN level")
		t.isTrue(Lobby.levelOpen("1", 1, {}, {}) == nil, "started a string portal")
		t.isTrue(Lobby.levelOpen(1, "1", {}, {}) == nil, "started a string level")
		t.isTrue(Lobby.levelOpen(nil, nil, {}, {}) == nil, "started nothing")
		t.isTrue(Lobby.levelOpen(0, 1, {}, {}) == nil, "started portal 0")
		t.isTrue(Lobby.levelOpen(99, 1, {}, {}) == nil, "started a portal that does not exist")
		for index, portal in LobbyConfig.portals do
			if not portal.levels then
				t.isTrue(
					Lobby.levelOpen(index, 1, {}, {}) == nil,
					`started the unbuilt area {index}`
				)
			end
		end
	end)

	t.test("at launch a locked area cannot be started, whatever the client asks", function()
		for index, portal in LobbyConfig.portals do
			local levels = portal.levels
			local gate = LaunchLocks.portalGate(portal, true)
			if levels and (gate.requires or gate.boss) then
				local name = portal.name or tostring(index)
				t.isTrue(
					Lobby.levelOpen(index, 1, {}, {}, true) == nil,
					`{name} started while locked`
				)
				t.isTrue(
					Lobby.levelOpen(index, 1, nil, nil, true) == nil,
					`{name} started with no profile`
				)
				-- what it waits on beaten, its first level opens
				local beaten = if gate.requires then { [gate.requires] = true } else {}
				local bosses = if gate.boss then { [gate.boss] = true } else {}
				t.equal(Lobby.levelOpen(index, 1, beaten, bosses, true), levels[1])
			end
		end
		-- and the first area waits on nothing
		local glade = LobbyConfig.portals[1].levels :: { number }
		t.equal(Lobby.levelOpen(1, 1, {}, {}, true), glade[1])
	end)
end
