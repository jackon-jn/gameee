--!strict
-- The drawing sheet of the special places (SpecialSites): it turns local measures into rows, one row a part. Rows are
-- plain numbers and CFrames with no instance in them, so the whole layout can be checked under Lune without Studio. A
-- row says what the piece is for (`role`, the greybox colour) and which tone of its place it takes later (`tone`).
-- Local frame: -Z looks out of the front of the place, +Z goes in, +X is to the right of somebody looking out.
local Sheet = {}

export type Shape = "Block" | "Wedge" | "CornerWedge" | "Cylinder"
export type Role = "Wall" | "Walk" | "Route" | "Use" | "Danger" | "Mass" | "Frame"
export type Row = {
	name: string,
	role: Role,
	tone: string,
	shape: Shape,
	size: Vector3,
	cf: CFrame,
	solid: boolean,
	use: string?, -- what an interaction spot becomes
	reach: number?, -- how far under a readable out of reach its prompt sits
	lamp: number?, -- range of a small light in the piece
	flame: number?, -- size of a flame on the piece
	glow: boolean?, -- a thin inlay that glows by itself: the cracks in the lava, nothing else
}
export type Extra = {
	turn: number?, -- degrees round the upright axis
	tilt: number?, -- degrees over the local X axis, + tips the top toward the back
	lean: number?, -- degrees over the local Z axis, + tips the top to the left
	up: number?, -- studs along its own leaning axis: what stands on top of another leaning piece
	loose: boolean?, -- true: nobody walks on it or into it
	use: string?,
	reach: number?,
	lamp: number?,
	flame: number?,
	glow: boolean?,
}
export type Door = { at: number, w: number, h: number }
export type Site = { name: string, centre: Vector2, radius: number, tones: { [string]: Color3 }, rows: { Row } }
export type Ground = (number, number) -> number
export type Keep = { at: Vector2, r: number, flat: boolean? }

local TRAIL_STEP = 48 -- studs between two flags of a trail: the next one is always in sight

-- A steady "random" number for piece i, so every run builds the same place.
function Sheet.pick(i: number, salt: number, low: number, high: number): number
	local n = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
	return low + (n - math.floor(n)) * (high - low)
end

-- How the ground lies under a piece `wide` across and `long` along `dir`: the plane that fits it best (height in the
-- middle, rise a stud along and across), how far the ground stands over and under that plane, and its lowest point.
-- One sample a stud: basalt is drawn in lumps of about a stud every 4, on flat ground too, so a few rays miss them.
function Sheet.lie(ground: Ground, at: Vector2, dir: Vector2, wide: number, long: number)
	local side = Vector2.new(-dir.Y, dir.X)
	local w, l = math.ceil(wide / 2), math.ceil(long / 2)
	local spots, count, sum, alongs, sides, along2, side2 = {}, 0, 0, 0, 0, 0, 0
	local lowest = math.huge
	for a = -l, l do
		for b = -w, w do
			local p = at + dir * a + side * b
			local y = ground(p.X, p.Y)
			table.insert(spots, { a, b, y })
			count += 1
			sum += y
			alongs += a * y
			sides += b * y
			along2 += a * a
			side2 += b * b
			lowest = math.min(lowest, y)
		end
	end
	local middle, along, across = sum / count, alongs / along2, sides / side2
	local over, under = 0, 0
	for _, s in spots do
		local off = s[3] - (middle + along * s[1] + across * s[2])
		over, under = math.max(over, off), math.max(under, -off)
	end
	return { middle = middle, along = along, across = across, over = over, under = under, lowest = lowest }
end

function Sheet.new(frame: CFrame, rows: { Row })
	local S = {}

	local function add(name: string, role: Role, tone: string, shape: Shape, size: Vector3, cf: CFrame, extra: Extra?)
		local e: Extra = extra or {}
		table.insert(rows, {
			name = name,
			role = role,
			tone = tone,
			shape = shape,
			size = size,
			cf = frame * cf,
			solid = not e.loose,
			use = e.use,
			reach = e.reach,
			lamp = e.lamp,
			flame = e.flame,
			glow = e.glow,
		})
	end
	-- The middle of a piece that stands on (x, y, z): it turns and leans about its foot.
	local function stand(x: number, y: number, z: number, height: number, extra: Extra?): CFrame
		local e: Extra = extra or {}
		return CFrame.new(x, y, z)
			* CFrame.Angles(0, math.rad(e.turn or 0), 0)
			* CFrame.Angles(math.rad(e.tilt or 0), 0, math.rad(e.lean or 0))
			* CFrame.new(0, (e.up or 0) + height / 2, 0)
	end

	-- A block standing on (x, y, z), its size as width (X), height, depth (Z).
	function S.box(
		name: string,
		role: Role,
		tone: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		extra: Extra?
	)
		add(name, role, tone, "Block", Vector3.new(w, h, d), stand(x, y, z, h, extra), extra)
	end
	-- A slope standing on (x, y, z), low in front and high at the back.
	function S.wedge(
		name: string,
		role: Role,
		tone: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		extra: Extra?
	)
		add(name, role, tone, "Wedge", Vector3.new(w, h, d), stand(x, y, z, h, extra), extra)
	end
	-- A point standing on (x, y, z), its peak over one corner: the broken tip of a crystal.
	function S.tip(
		name: string,
		role: Role,
		tone: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		extra: Extra?
	)
		add(name, role, tone, "CornerWedge", Vector3.new(w, h, d), stand(x, y, z, h, extra), extra)
	end
	-- An upright round shaft standing on (x, y, z).
	function S.drum(
		name: string,
		role: Role,
		tone: string,
		x: number,
		y: number,
		z: number,
		h: number,
		width: number,
		extra: Extra?
	)
		local cf = stand(x, y, z, h, extra) * CFrame.Angles(0, 0, math.pi / 2)
		add(name, role, tone, "Cylinder", Vector3.new(h, width, width), cf, extra)
	end
	-- A straight piece from one point to another: a root, a brace, a jetty deck.
	function S.beam(
		name: string,
		role: Role,
		tone: string,
		from: Vector3,
		to: Vector3,
		w: number,
		thick: number,
		extra: Extra?
	)
		local size = Vector3.new(w, thick, (to - from).Magnitude)
		add(name, role, tone, "Block", size, CFrame.lookAt((from + to) / 2, to), extra)
	end
	-- A wall between two points of the floor, with at most one door (`at` from the first point to its middle).
	function S.wall(name: string, tone: string, a: Vector3, b: Vector3, height: number, thick: number, door: Door?)
		local long = (b - a).Magnitude
		local along = CFrame.lookAt(a, b)
		local function piece(from: number, to: number, low: number, high: number)
			if to - from > 0.05 and high - low > 0.05 then
				local cf = along * CFrame.new(0, (low + high) / 2, -(from + to) / 2)
				add(name, "Wall", tone, "Block", Vector3.new(thick, high - low, to - from), cf)
			end
		end
		if door then
			piece(0, door.at - door.w / 2, 0, height)
			piece(door.at - door.w / 2, door.at + door.w / 2, door.h, height)
			piece(door.at + door.w / 2, long, 0, height)
		else
			piece(0, long, 0, height)
		end
	end
	-- A fluted drum of a column from one point to another: three square shafts through each other, 30 degrees apart.
	-- Wide and low it is a crown of leaves.
	function S.flute(name: string, role: Role, tone: string, from: Vector3, to: Vector3, width: number, extra: Extra?)
		local way = to - from
		local up = if math.abs(way.Unit.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
		for k = 0, 2 do
			local cf = CFrame.lookAt((from + to) / 2, to, up) * CFrame.Angles(0, 0, math.rad(k * 30))
			add(name, role, tone, "Block", Vector3.new(width * 0.8, width * 0.8, way.Magnitude), cf, extra)
		end
	end
	-- Something to use: a tablet, a bench, an ore.
	function S.spot(
		name: string,
		use: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		tone: string?
	)
		S.box(name, "Use", tone or "accent", x, y, z, w, h, d, { use = use })
	end
	-- A chest, the same at every place, so everybody knows it: a box with a lid and two bands.
	function S.chest(name: string, x: number, y: number, z: number, wood: string, band: string)
		S.spot(name, "SeaChest", x, y, z, 4, 2.1, 3, wood)
		S.box("ChestLid", "Wall", band, x, y + 2.1, z, 4.2, 0.9, 3.2, { loose = true })
		for _, side in { -1.2, 1.2 } do
			S.box("ChestBand", "Wall", band, x + side, y, z, 0.6, 2.16, 3.3, { loose = true })
		end
	end
	-- A plant of three sharp leaves; nobody bumps into it.
	function S.tuft(name: string, tone: string, x: number, y: number, z: number, tall: number, turn: number)
		for k = 0, 2 do
			S.tip(name, "Wall", tone, x, y, z, tall * 0.4, tall * (1 - k * 0.15), tall * 0.4, {
				turn = turn + k * 120,
				lean = 24,
				loose = true,
			})
		end
	end
	return S
end

-- A marked way over open ground: flags that lie on the highest bumps under them and reach below the lowest, so none
-- floats or drowns, and a post at every second one, on alternating sides. No flag and no post stands inside a `keep`
-- circle (a Waystone, a tree); in a `flat` one the flags stay.
function Sheet.trail(rows: { Row }, ground: Ground, points: { Vector2 }, keep: { Keep })
	local S = Sheet.new(CFrame.identity, rows)
	local laid = 0
	local function free(p: Vector2, post: boolean): boolean
		for _, circle in keep do
			if (post or not circle.flat) and (p - circle.at).Magnitude <= circle.r then
				return false
			end
		end
		return true
	end
	for i = 2, #points do
		local from, to = points[i - 1], points[i]
		local long, dir = (to - from).Magnitude, (to - from).Unit
		-- A flag on every turn, the rest evenly between: nobody cuts a corner over a steep edge.
		local steps = math.ceil(long / TRAIL_STEP)
		for step = 0, if i == #points then steps else steps - 1 do
			local p = from + dir * (long * step / steps)
			if free(p, false) then
				laid += 1
				local side = Vector2.new(-dir.Y, dir.X)
				local lie = Sheet.lie(ground, p, dir, 8, 12)
				local forward = Vector3.new(dir.X, lie.along, dir.Y).Unit
				local right = Vector3.new(side.X, lie.across, side.Y).Unit
				local up = right:Cross(forward)
				local thick = (lie.over + lie.under) * up.Y + 0.4
				local top = Vector3.new(p.X, lie.middle + lie.over + 0.1, p.Y)
				table.insert(rows, {
					name = "TrailFlag",
					role = "Route" :: Role,
					tone = "path",
					shape = "Block" :: "Block",
					size = Vector3.new(8, thick, 12),
					cf = CFrame.lookAt(top, top + forward, up) * CFrame.new(0, -thick / 2, 0),
					solid = true,
				})
				local off = side * (if laid % 4 == 0 then 9 else -9)
				if laid % 2 == 0 and free(p + off, true) then
					local tall = Sheet.pick(laid, 1, 6, 10)
					local x, z = p.X + off.X, p.Y + off.Y
					S.box("TrailPost", "Wall", "base", x, ground(x, z) - 2, z, 2.4, tall + 2, 2.4, {
						turn = Sheet.pick(laid, 2, 0, 90),
						lean = Sheet.pick(laid, 3, -6, 6),
					})
				end
			end
		end
	end
end

return Sheet
