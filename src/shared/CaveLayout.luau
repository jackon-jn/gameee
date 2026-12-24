--!strict
-- The two places to mine under the ground (docs/MVP-SPEC.md, Gathering): Whisperdeep Cave in the cliff under the hub
-- mountain, and the abandoned Sablevein Mine in the ridge above Riverbend. Each goes down three levels, and a deeper
-- level holds rarer ore. Every y is a floor. The builder (tools/world/MapBuilder/WorldCaves.luau) carves them from this
-- table, and the client takes the daylight away inside. Pure data and math.
local CaveLayout = {}

local V3 = Vector3.new

-- A room's floor is a flat disc. A tunnel's floor runs through its points; it is `half` wide either side and 2 x half
-- high, and starts and ends on a room's floor, never at its centre, so no floor is cut by a sloping one.
export type Room = { level: number, at: Vector3, radius: number, tall: number }
export type Tunnel = { half: number, points: { Vector3 } }
-- The one thing that tells a level from the others: `at` is on its room's floor, `radius` holds all of it.
export type Landmark = { level: number, at: Vector3, radius: number }
export type Cave = {
	id: string,
	name: string,
	kind: "cave" | "mine",
	rooms: { Room },
	tunnels: { Tunnel },
	landmarks: { Landmark },
}

CaveLayout.WALL = 8 -- studs of rock round every room and tunnel: under the ground's own rock there is only empty space
CaveLayout.PORCH, CaveLayout.DUSK = 15, 60 -- studs in from the mouth where the daylight starts to go, and where it is gone
local OVER = 2 -- studs above a roof that still count as inside: more, and the hillside over a mouth would go dark too

-- The first point of the first tunnel is the mouth.
CaveLayout.CAVES = {
	{
		id = "WhisperdeepCave",
		name = "Whisperdeep Cave",
		kind = "cave",
		rooms = {
			{ level = 1, at = V3(-172, 8, -800), radius = 26, tall = 26 },
			{ level = 2, at = V3(-120, -42, -895), radius = 28, tall = 28 },
			{ level = 3, at = V3(-165, -96, -790), radius = 32, tall = 32 },
		},
		tunnels = {
			{ half = 9, points = { V3(-292, 14, -790), V3(-250, 14, -795), V3(-194, 8, -800) } },
			{ half = 10, points = { V3(-153, 8, -788), V3(-118, -4, -765), V3(-85, -20, -815), V3(-110, -42, -873) } },
			{
				half = 10,
				points = { V3(-144, -42, -897), V3(-195, -58, -890), V3(-225, -74, -840), V3(-187, -96, -808) },
			},
		},
		landmarks = {
			{ level = 1, at = V3(-172, 8, -800), radius = 5 }, -- the moss chimney's mound
			{ level = 2, at = V3(-112.35, -42, -916.85), radius = 4.8 }, -- the giant mushroom, beside its Glowcaps
			{ level = 3, at = V3(-165, -96, -790), radius = 11.5 }, -- the pool and its crystals
		},
	},
	{
		id = "SableveinMine",
		name = "Sablevein Mine",
		kind = "mine",
		rooms = {
			{ level = 1, at = V3(232, 106, 1688), radius = 22, tall = 18 },
			{ level = 2, at = V3(345, 50, 1835), radius = 24, tall = 20 },
			{ level = 3, at = V3(190, -2, 1850), radius = 30, tall = 40 },
			-- the worked-out ends of the side drifts
			{ level = 1, at = V3(306, 106, 1646), radius = 12, tall = 12 },
			{ level = 2, at = V3(262, 50, 1863), radius = 12, tall = 12 },
		},
		tunnels = {
			{ half = 7, points = { V3(128, 106, 1604), V3(217, 106, 1676) } },
			{ half = 7, points = { V3(246, 106, 1702), V3(290, 84, 1742), V3(325, 64, 1785), V3(338, 50, 1816) } },
			{ half = 7, points = { V3(345, 50, 1857), V3(310, 30, 1905), V3(250, 10, 1900), V3(213, -2, 1869) } },
			{ half = 6, points = { V3(250, 106, 1680), V3(300, 106, 1650) } },
			{ half = 6, points = { V3(325, 50, 1842), V3(270, 50, 1860) } },
		},
		landmarks = {
			{ level = 1, at = V3(231.3, 106, 1688.8), radius = 3.3 }, -- the ore cart, on the rails
			{ level = 2, at = V3(362, 50, 1841), radius = 5.5 }, -- the collapsed gallery
			{ level = 3, at = V3(165, -2, 1845), radius = 4.4 }, -- the blue crystals
		},
	},
} :: { Cave }

-- True when a point stands in the tunnel between two floor points, or in its rock.
local function inTunnel(at: Vector3, a: Vector3, b: Vector3, half: number): boolean
	local along = Vector2.new(b.X - a.X, b.Z - a.Z)
	local off = Vector2.new(at.X - a.X, at.Z - a.Z)
	local u = math.clamp(off:Dot(along) / along:Dot(along), 0, 1)
	local up = at.Y - (a.Y + (b.Y - a.Y) * u)
	return (off - along * u).Magnitude < half + CaveLayout.WALL and up > -CaveLayout.WALL and up < half * 2 + OVER
end

function CaveLayout.mouth(cave: Cave): Vector3
	return cave.tunnels[1].points[1]
end

-- The room whose open space a point is in, or nil.
function CaveLayout.roomAt(at: Vector3): Room?
	for _, cave in CaveLayout.CAVES do
		for _, room in cave.rooms do
			local off = at - room.at
			if Vector2.new(off.X, off.Z).Magnitude < room.radius and off.Y > 0 and off.Y < room.tall then
				return room
			end
		end
	end
	return nil
end

-- The cave a point is in, its walls included, or nil.
function CaveLayout.caveAt(at: Vector3): Cave?
	for _, cave in CaveLayout.CAVES do
		if (at - cave.rooms[2].at).Magnitude < 400 then -- the spec checks that this holds the whole cave
			for _, room in cave.rooms do
				local off = at - room.at
				local flat = Vector2.new(off.X, off.Z).Magnitude
				if flat < room.radius + CaveLayout.WALL and off.Y > -CaveLayout.WALL and off.Y < room.tall + OVER then
					return cave
				end
			end
			for _, tunnel in cave.tunnels do
				for i = 2, #tunnel.points do
					if inTunnel(at, tunnel.points[i - 1], tunnel.points[i], tunnel.half) then
						return cave
					end
				end
			end
		end
	end
	return nil
end

-- How far under a point to look for the ground something stands on. In a cave only down to its floor: where the cave is
-- not carved yet that finds nothing, and not the floor of the abyss far below.
function CaveLayout.reach(from: Vector3): number
	return if CaveLayout.caveAt(from) then 30 else 1000
end

-- How little of the day reaches a point, 0 to 1: it goes on the way in from a cave's mouth.
function CaveLayout.gloomAt(at: Vector3): number
	local cave = CaveLayout.caveAt(at)
	if not cave then
		return 0
	end
	local mouth, inside = cave.tunnels[1].points[1], cave.tunnels[1].points[2]
	local into = (at - mouth):Dot((inside - mouth).Unit)
	return math.clamp((into - CaveLayout.PORCH) / (CaveLayout.DUSK - CaveLayout.PORCH), 0, 1)
end

-- Whether `at` is on or over a level's landmark, where nothing is to grow.
function CaveLayout.onLandmark(at: Vector3): boolean
	for _, cave in CaveLayout.CAVES do
		for _, mark in cave.landmarks do
			local off = at - mark.at
			if Vector2.new(off.X, off.Z).Magnitude < mark.radius and math.abs(off.Y) < 20 then
				return true
			end
		end
	end
	return false
end

return CaveLayout
