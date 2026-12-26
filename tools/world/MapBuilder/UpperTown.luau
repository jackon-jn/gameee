--!strict
-- The upper town: tall gabled roofs that step up behind the capital's west wall, with two arched bridges, so the
-- arrival hill sees wall, town and Book Tower as three layers. Outlines only: nobody enters these houses. They stand
-- on ground no street, door or story spot uses, and off the hill's line of sight to the clock tower.
-- Map.SpawnHub.UpperTown is one Persistent model, because the hill is farther away than streaming reaches.
-- tools/map/capital_check.luau checks this table without Studio.
-- Run: require(ServerStorage.WorldTools.MapBuilder:Clone())("UpperTown")
local CapitalParts = require(script.Parent.CapitalParts)

local C = Color3.fromRGB
local V3 = Vector3.new

type Finish = CapitalParts.Finish
-- Flat painted walls, so the roofs stay the loudest shape: warm ivory, a cooler grey stone and ochre.
local WALLS: { [string]: Finish } = {
	ivory = { look = "CreamPlaster", tone = C(214, 206, 192) },
	stone = { look = "CreamPlaster", tone = C(178, 176, 176) },
	ochre = { look = "CreamPlaster", tone = C(214, 184, 146) },
}
local ROOFS: { [string]: Finish } = {
	slate = { look = "SlateRoof", tone = C(236, 236, 240) },
	plum = { look = "SlateRoof", tone = C(255, 178, 186) },
	terracotta = { look = "TerracottaRoof", tone = C(240, 224, 214) },
}
local PLINTH: Finish = { look = "CreamPlaster", tone = C(142, 136, 130) }
local TRIM: Finish = { look = "CreamPlaster", tone = C(244, 238, 226) }
local TIMBER: Finish = { look = "DarkTimber", tone = C(255, 255, 255) }

-- One mass: middle, turn in degrees (about 0: the long eave looks at the hill, about 90: the gable does), length along
-- the ridge, depth, the ridge's world height, roof pitch, tones. `timber`: a jettied half-timbered top storey.
-- `chimney`: its place along the ridge (-0.5 to 0.5). `spire`: the height of a stair turret at one corner. `hidden`:
-- the wall and nearer roofs hide its hill side up to the gable (6 studs of mass 2's wall show), so that side gets no
-- window row. `avenue`: windows on the side that looks at the gate street, where a player sees that side: the
-- places of two along the wall, and of any more in the gable or lower down.
type Mass = {
	x: number,
	z: number,
	turn: number,
	long: number,
	deep: number,
	ridge: number,
	pitch: number,
	roof: string,
	wall: string,
	timber: boolean?,
	chimney: number?,
	spire: number?,
	hidden: boolean?,
	avenue: { number }?,
}
local M: { Mass } = {
	-- north of the gate, in front of the Book Tower's foot: three steps up from the wall
	{
		x = -507,
		z = -392,
		turn = 84,
		long = 30,
		deep = 26,
		ridge = 104,
		pitch = 56,
		roof = "slate",
		wall = "stone",
		hidden = true,
		avenue = { -0.3, 0.29 },
	},
	{
		x = -452,
		z = -322,
		turn = -5,
		long = 40,
		deep = 28,
		ridge = 98,
		pitch = 50,
		roof = "terracotta",
		wall = "ivory",
		timber = true,
		chimney = 0.3,
		hidden = true,
		avenue = { -0.3, 0.29 },
	},
	{
		x = -450,
		z = -506,
		turn = 97,
		long = 34,
		deep = 28,
		ridge = 122,
		pitch = 58,
		roof = "plum",
		wall = "ochre",
		timber = true,
	},
	{
		x = -398,
		z = -405,
		turn = 4,
		long = 36,
		deep = 30,
		ridge = 134,
		pitch = 52,
		roof = "slate",
		wall = "ivory",
		chimney = -0.32,
	},
	{
		x = -384,
		z = -322,
		turn = 88,
		long = 34,
		deep = 30,
		ridge = 146,
		pitch = 60,
		roof = "slate",
		wall = "stone",
		spire = 178,
		avenue = { -0.22, 0.29 },
	},
	{
		x = -335,
		z = -462,
		turn = 80,
		long = 34,
		deep = 36,
		ridge = 156,
		pitch = 57,
		roof = "terracotta",
		wall = "ivory",
		timber = true,
		chimney = 0.2,
	},
	{
		x = -304,
		z = -226,
		turn = -4,
		long = 36,
		deep = 26,
		ridge = 136,
		pitch = 54,
		roof = "plum",
		wall = "ochre",
		timber = true,
		chimney = -0.3,
		avenue = { -0.3, 0.29 },
	},
	-- south of it: a loose pair right of the clock tower, then a tight group joined by a bridge
	{
		x = -506,
		z = 142,
		turn = 93,
		long = 30,
		deep = 28,
		ridge = 112,
		pitch = 57,
		roof = "terracotta",
		wall = "ivory",
		timber = true,
		chimney = 0.25,
		avenue = { -0.3, 0.29, -0.22, 0.2 }, -- one end of the street sees its left half, the other its right half
	},
	{
		x = -512,
		z = 214,
		turn = 3,
		long = 34,
		deep = 26,
		ridge = 98,
		pitch = 48,
		roof = "slate",
		wall = "stone",
		chimney = -0.3,
		hidden = true,
		avenue = { -0.16, 0.29, -0.16 }, -- the street's west end sees only the left part of this wall
	},
	{
		x = -486,
		z = 286,
		turn = 86,
		long = 34,
		deep = 30,
		ridge = 132,
		pitch = 58,
		roof = "plum",
		wall = "ivory",
		spire = 164,
		avenue = { 0.2, 0.42 },
	},
	{
		x = -484,
		z = 402,
		turn = -6,
		long = 36,
		deep = 28,
		ridge = 120,
		pitch = 50,
		roof = "slate",
		wall = "ochre",
		timber = true,
		chimney = 0.34,
	},
	{
		x = -381,
		z = 389,
		turn = 82,
		long = 36,
		deep = 34,
		ridge = 144,
		pitch = 54,
		roof = "terracotta",
		wall = "stone",
		timber = true,
		chimney = -0.2,
		avenue = { -0.3, 0.29 },
	},
	{
		x = -486,
		z = 506,
		turn = 100,
		long = 30,
		deep = 26,
		ridge = 108,
		pitch = 60,
		roof = "terracotta",
		wall = "ivory",
	},
	{
		x = -254,
		z = 500,
		turn = 5,
		long = 44,
		deep = 32,
		ridge = 133,
		pitch = 50,
		roof = "slate",
		wall = "ivory",
		chimney = 0.3,
		avenue = { -0.3, 0.29 },
	},
}
-- An arched bridge between two masses: their places in the table and the deck's height.
local BRIDGES = { { from = 4, to = 5, y = 106 }, { from = 10, to = 11, y = 92 } }

return function(Kit: any): string
	local H = Kit.shared("HubLayout")
	local Glow = Kit.shared("GlowConfig")
	local P = require(script.Parent.HubParts)
	local folder = P.section(Kit, "UpperTown")
	local town: Model = Kit.model(folder, "UpperTownOutline")
	town.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local function box(name: string, size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return CapitalParts.paint(Kit, Kit.part(town, name, size, cf, finish.look, collide or false), finish)
	end
	-- A slope whose high side looks along the frame's +Z.
	local function slope(name: string, size: Vector3, cf: CFrame, finish: Finish): BasePart
		return CapitalParts.paint(Kit, Kit.wedge(town, name, size, cf, finish.look, false), finish)
	end
	local function pane(size: Vector3, cf: CFrame)
		local glass = Kit.part(town, "Window", size, cf, "Glass", false)
		glass.Color = Glow.DAY_GLASS.color
		glass.CastShadow = false
		P.night(glass, Glow.NIGHT_WINDOW)
	end

	local function faces(plan: Mass): boolean -- its gable looks at the hill
		return math.abs(plan.turn) > 45
	end
	local function build(plan: Mass, index: number)
		local at = CFrame.new(plan.x, 0, plan.z) * CFrame.Angles(0, math.rad(plan.turn), 0) -- the ridge runs along Z
		local long, deep = plan.long, plan.deep
		local wall, roof = WALLS[plan.wall], ROOFS[plan.roof]
		local low, high = math.huge, -math.huge
		for _, corner in { V3(1, 0, 1), V3(1, 0, -1), V3(-1, 0, 1), V3(-1, 0, -1) } do
			local p = at * (corner * V3(deep / 2 + 2, 0, long / 2 + 2))
			local y = H.groundY(p.X, p.Z)
			low, high = math.min(low, y), math.max(high, y)
		end
		-- from the ground up: a dark plinth deep in the slope, the body, a storey that leans out, the roof
		local foot, plinth = low - 4, high + 10
		local rise = deep / 2 * math.tan(math.rad(plan.pitch))
		local eave = plan.ridge - rise
		local jetty = if plan.timber then 14 else 0
		local out = if plan.timber then 3 else 0
		box(
			"TerracePlinth",
			V3(deep + 4, plinth - foot, long + 4),
			at * CFrame.new(0, (plinth + foot) / 2, 0),
			PLINTH,
			true
		)
		local top = eave - jetty
		box("HouseBody", V3(deep, top - plinth, long), at * CFrame.new(0, (top + plinth) / 2, 0), wall, true)
		if plan.timber then
			box("JettyBeam", V3(deep + 4, 1.8, long + 4), at * CFrame.new(0, top, 0), TIMBER)
			box("JettyStorey", V3(deep + out, jetty, long + out), at * CFrame.new(0, top + jetty / 2, 0), wall)
		else
			box("CorniceBand", V3(deep + 1.6, 2.4, long + 1.6), at * CFrame.new(0, top - 1.2, 0), TRIM)
		end
		-- the gable walls are two slopes just inside the roof, and the roof is two slabs that hang over all four edges
		local slant = math.rad(plan.pitch)
		local slab = (deep / 2 + 4) / math.cos(slant)
		for _, side in { -1, 1 } do
			local facing = at * CFrame.Angles(0, -side * math.pi / 2, 0)
			slope("GableWall", V3(long + out, rise, deep / 2), facing * CFrame.new(0, eave + rise / 2, -deep / 4), wall)
			local tilt = facing * CFrame.new(0, plan.ridge, 0) * CFrame.Angles(-slant, 0, 0)
			box("RoofSlab", V3(long + 7, 2, slab), tilt * CFrame.new(0, 0, -slab / 2), roof)
		end
		box("RoofRidge", V3(2.6, 2.2, long + 8), at * CFrame.new(0, plan.ridge + 1, 0), TIMBER)
		if plan.chimney then
			local stack = at * CFrame.new(deep * 0.2, plan.ridge, plan.chimney * long)
			local down = (deep * 0.2 + 2.2) * math.tan(slant) + 1 -- its outer edge reaches into the slab under it
			box("Chimney", V3(4.4, 8 + down, 5.4), stack * CFrame.new(0, 4 - down / 2, 0), WALLS.stone)
			box("ChimneyCap", V3(5.6, 1.6, 6.6), stack * CFrame.new(0, 8.4, 0), PLINTH)
		end

		-- the side that looks at the hill, and the one that looks at the streets: three panes each, two in the upper row
		-- and one in the gable, or under an eave a third in that row (hill) or lower down (streets)
		local gable = faces(plan)
		local width = if gable then deep else long
		local function front(ends: boolean, side: number): CFrame -- a gable end, or a wall under the eaves; -Z is out
			return if ends
				then at * CFrame.Angles(0, if side < 0 then 0 else math.pi, 0) * CFrame.new(0, 0, -long / 2)
				else at * CFrame.Angles(0, -side * math.pi / 2, 0) * CFrame.new(0, 0, -deep / 2)
		end
		for _, side in { -1, 1 } do
			local face = front(gable, side)
			local row, middle = eave - 7, if index % 2 == 0 then 0.02 else -0.06
			if side > 0 or not plan.hidden then
				for _, along in { -0.3, 0.29 } do
					pane(V3(3.4, 6.4, 0.8), face * CFrame.new(along * width, row, -out / 2))
				end
			end
			if gable then
				pane(V3(3, 6, 0.8), face * CFrame.new(0, eave + rise * 0.34, -out / 2))
			elseif side > 0 then
				pane(V3(3.2, 7, 0.8), face * CFrame.new(-0.22 * width, row - 20, 0))
			elseif not plan.hidden then
				pane(V3(3.4, 6.4, 0.8), face * CFrame.new(middle * width, row, -out / 2))
			end
		end
		if plan.avenue then
			local toward = if plan.z < 0 then 1 else -1 -- the street runs along z 0
			local face = front(not gable, if gable then -toward else toward)
			local span, row = if gable then long else deep, eave - 7
			if gable then
				row -= 3 -- a player below sees less of a wall under the overhanging roof
			end
			for i, along in plan.avenue do
				if i <= 2 then
					pane(V3(3.4, 6.4, 0.8), face * CFrame.new(along * span, row, -out / 2))
				else
					local y, z = if gable then row - 17 else eave + rise * 0.34, if gable then 0 else -out / 2
					pane(V3(3.2, 6.4, 0.8), face * CFrame.new(along * span, y, z))
				end
			end
		end
		if plan.spire then
			local corner = at * CFrame.new(-deep / 2 + 1, 0, if gable then -long / 2 + 1 else long / 2 - 1)
			local eaves = plan.spire - 20
			box("StairTurret", V3(9, eaves - foot, 9), corner * CFrame.new(0, (eaves + foot) / 2, 0), wall, true)
			box("TurretEave", V3(12, 1.6, 12), corner * CFrame.new(0, eaves, 0), TIMBER)
			for _, part in CapitalParts.spire(town, "TurretRoof", corner * CFrame.new(0, eaves + 0.8, 0), 14, 20) do
				CapitalParts.paint(Kit, part, roof)
			end
			pane(V3(9.6, 6, 2.6), corner * CFrame.new(0, eaves - 9, 0))
		end
	end
	for i, plan in M do
		build(plan, i)
	end

	-- A flat deck on two brackets that meet in a low arch, with a pale parapet: seen from below and far away only.
	for _, bridge in BRIDGES do
		local a, b = M[bridge.from], M[bridge.to]
		local from, to = V3(a.x, bridge.y, a.z), V3(b.x, bridge.y, b.z)
		local along = CFrame.lookAt((from + to) / 2, to)
		local near, far = if faces(a) then a.deep else a.long, if faces(b) then b.deep else b.long
		local span = (to - from).Magnitude - (near + far) / 2 + 2
		along *= CFrame.new(0, 0, (far - near) / 4) -- the middle of the gap, not of the two houses
		box("BridgeDeck", V3(9, 4, span), along, WALLS.stone)
		box("BridgeParapet", V3(10.4, 1.6, span), along * CFrame.new(0, 5.2, 0), TRIM)
		for _, side in { -1, 1 } do
			box("BridgeWall", V3(1.4, 4, span), along * CFrame.new(side * 4.2, 3, 0), WALLS.stone)
			local half = along
				* CFrame.new(0, -2, side * span / 4)
				* CFrame.Angles(0, if side > 0 then 0 else math.pi, 0)
			slope(
				"BridgeArch",
				V3(8, span * 0.32, span / 2),
				half * CFrame.new(0, -span * 0.16, 0) * CFrame.Angles(0, 0, math.pi),
				WALLS.stone
			)
		end
	end
	return CapitalParts.tally({ folder })
end
