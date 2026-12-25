--!strict
-- The cave table: every level is reached on foot, no two spaces cut into each other, the light goes on the way in, and
-- every level's landmark keeps off its ore and its ways in.
local CaveLayout = require(script.Parent.CaveLayout)
local MiningConfig = require(script.Parent.MiningConfig)
local WorldLayout = require(script.Parent.WorldLayout)

local STEEP = 0.6 -- rise over run a player still walks up with ease
local EPS = 0.01

local function flat(v: Vector3): Vector2
	return Vector2.new(v.X, v.Z)
end

local function zoneOf(id: string): any
	for _, zone in WorldLayout.ZONES do
		if zone.id == id then
			return zone
		end
	end
	error(`no zone for {id}`)
end

return function()
	for _, cave in CaveLayout.CAVES do
		local zone = zoneOf(cave.id)
		assert(zone.name == cave.name and zone.layer == "Underground", `{cave.id}'s zone`)
		local mouth = CaveLayout.mouth(cave)
		assert(CaveLayout.gloomAt(mouth) == 0, `daylight at the mouth of {cave.id}`)
		assert(CaveLayout.reach(mouth + Vector3.yAxis) < 100, `{cave.id} without its rock finds no ground below`)
		-- the world map writes a landmark down with the zone of the same name
		local landmark = (WorldLayout.POI :: any)[cave.id:sub(1, 1):lower() .. cave.id:sub(2)]
		assert(landmark == Vector2.new(mouth.X, mouth.Z), `{cave.id}'s landmark`)

		local function near(at: Vector3)
			assert((at - cave.rooms[2].at).Magnitude + 60 < 400, `{cave.id} is wider than caveAt looks`)
			assert(at.Y > -300, `{cave.id} reaches into the underground layer`)
		end

		local deepest = 0
		for i, room in cave.rooms do
			near(room.at)
			local middle = room.at + Vector3.new(0, room.tall / 2, 0)
			assert(
				CaveLayout.caveAt(middle) == cave and CaveLayout.roomAt(middle) == room,
				`{cave.id} room {i} is found`
			)
			assert(CaveLayout.gloomAt(middle) == 1, `{cave.id} room {i} is dark`)
			assert(
				CaveLayout.caveAt(room.at + Vector3.new(0, room.tall + 3, 0)) ~= cave,
				`{cave.id} room {i}: its roof`
			)
			for _, corner in { Vector3.new(room.radius, 0, room.radius), Vector3.new(-room.radius, 0, -room.radius) } do
				local at = room.at + corner
				assert(at.X > zone.min.X and at.X < zone.max.X, `{cave.id} room {i} leaves its zone`)
				assert(at.Z > zone.min.Z and at.Z < zone.max.Z, `{cave.id} room {i} leaves its zone`)
			end
			assert(room.at.Y > zone.min.Y and room.at.Y + room.tall < zone.max.Y, `{cave.id} room {i} leaves its zone`)
			for j = i + 1, #cave.rooms do
				local other = cave.rooms[j]
				local wall = 2 * CaveLayout.WALL
				assert(
					flat(room.at - other.at).Magnitude > room.radius + other.radius + wall
						or room.at.Y > other.at.Y + other.tall + wall
						or other.at.Y > room.at.Y + room.tall + wall,
					`{cave.id}: rooms {i} and {j} share a wall`
				)
			end
			deepest = math.max(deepest, room.level)
		end
		assert(deepest == 3, `{cave.id} has three levels`)

		-- Walk every tunnel; what it links is open to a player who starts at the mouth.
		local open: { [any]: boolean } = {}
		for n, tunnel in cave.tunnels do
			local function endsOn(at: Vector3): any
				for _, room in cave.rooms do
					if flat(at - room.at).Magnitude < room.radius and math.abs(at.Y - room.at.Y) < EPS then
						return room
					end
				end
				return nil
			end
			local from, to = endsOn(tunnel.points[1]), endsOn(tunnel.points[#tunnel.points])
			assert(to, `{cave.id} tunnel {n} ends on a room's floor`)
			assert(if n == 1 then not from else open[from], `{cave.id} tunnel {n} starts where a player can stand`)
			open[to] = true
			for i, point in tunnel.points do
				near(point)
				if i > 1 then
					local step = point - tunnel.points[i - 1]
					assert(math.abs(step.Y) / flat(step).Magnitude < STEEP, `{cave.id} tunnel {n} is too steep at {i}`)
				end
			end
			-- Only the rooms it links may open into it: anywhere else the rock between must hold.
			for i = 2, #tunnel.points do
				for s = 0, 10 do
					local at = tunnel.points[i - 1]:Lerp(tunnel.points[i], s / 10)
					for r, room in cave.rooms do
						if room ~= from and room ~= to then
							assert(
								flat(at - room.at).Magnitude > room.radius + tunnel.half + CaveLayout.WALL
									or at.Y > room.at.Y + room.tall + CaveLayout.WALL
									or at.Y + tunnel.half * 2 + CaveLayout.WALL < room.at.Y,
								`{cave.id} tunnel {n} cuts into room {r}`
							)
						end
					end
				end
			end
		end
		for i, room in cave.rooms do
			assert(open[room], `{cave.id} room {i} has no way in`)
		end

		assert(#cave.landmarks == 3, `{cave.id} has a landmark per level`)
		for n, mark in cave.landmarks do
			assert(mark.level == n, `{cave.id} landmark {n} is for level {n}`)
			assert(
				CaveLayout.onLandmark(mark.at + Vector3.new(0, 5, 0))
					and not CaveLayout.onLandmark(mark.at + Vector3.new(mark.radius + 1, 0, 0)),
				`{cave.id} landmark {n} keeps herbs off itself only`
			)
			local home: any = nil
			for _, room in cave.rooms do
				if
					room.level == n
					and math.abs(mark.at.Y - room.at.Y) < EPS
					and flat(mark.at - room.at).Magnitude + mark.radius <= room.radius
				then
					home = room
				end
			end
			assert(home, `{cave.id} landmark {n} stands inside its room`)
			for _, spot in MiningConfig.SPOTS do
				-- a spot's level is that of the room that holds it
				for _, room in cave.rooms do
					if
						room.level == n
						and (spot.at - flat(room.at)).Magnitude < room.radius
						and spot.from > room.at.Y
						and spot.from < room.at.Y + room.tall
					then
						assert(
							(spot.at - flat(mark.at)).Magnitude - mark.radius >= 12,
							`{cave.id} landmark {n} crowds the ore at {spot.at}`
						)
					end
				end
			end
			for t, tunnel in cave.tunnels do
				for _, at in { tunnel.points[1], tunnel.points[#tunnel.points] } do
					if math.abs(at.Y - home.at.Y) < EPS and flat(at - home.at).Magnitude < home.radius then
						assert(
							flat(at - mark.at).Magnitude > mark.radius + tunnel.half,
							`{cave.id} landmark {n} blocks tunnel {t}`
						)
					end
				end
			end
		end
	end

	assert(
		CaveLayout.caveAt(Vector3.new(0, 60, 0)) == nil and CaveLayout.gloomAt(Vector3.new(0, 60, 0)) == 0,
		"the hub"
	)
end
