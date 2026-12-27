--!strict
-- Shared helpers for the Hub* builders: cleared Map.SpawnHub sections, ring walls, octagons, lights, furniture
-- props and the generic two-storey building (walls with real openings, glass, stairs, upper floor, gabled roof).
-- Positions are world studs (north = -Z). A "bearing" is degrees clockwise from north (0 N, 90 E, 180 S, 270 W).
local HK = require(script.Parent.HubHeroKit)

local P = {}

local V3 = Vector3.new
local rad = math.rad
local WARM = Color3.fromRGB(255, 206, 130)
P.WARM = WARM
P.THICK = 2

function P.polar(r: number, deg: number): Vector2
	local a = rad(deg)
	return Vector2.new(r * math.sin(a), -r * math.cos(a))
end

-- CFrame at (x, y, z) whose front (-Z) faces `bearing`.
function P.cf(x: number, y: number, z: number, bearing: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, -rad(bearing or 0), 0)
end

-- Workspace.Map.SpawnHub.<name>, created if missing and emptied so a builder can run again.
function P.section(Kit: any, name: string): Folder
	local f = Kit.folder(Kit.area("SpawnHub", "jackon-jn"), name)
	Kit.clear(f)
	f:SetAttribute("SanctuaryLift", nil) -- rebuilt on flat ground: VillageLift has to lift it again
	return f
end

function P.countParts(folder: Instance): number
	local n = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

-- A part placed relative to a base frame.
function P.rel(
	Kit: any,
	parent: Instance,
	name: string,
	base: CFrame,
	off: Vector3,
	size: Vector3,
	look: string,
	collide: boolean?
): Part
	return Kit.part(parent, name, size, base * CFrame.new(off), look, collide)
end

-- Box centred at `pos`, turned to `bearing`.
function P.box(
	Kit: any,
	parent: Instance,
	name: string,
	pos: Vector3,
	size: Vector3,
	bearing: number?,
	look: string,
	collide: boolean?
): Part
	return Kit.part(parent, name, size, P.cf(pos.X, pos.Y, pos.Z, bearing), look, collide)
end

-- A beam between two points (any slope), `w` x `t` in section.
function P.beam(
	Kit: any,
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	t: number,
	look: string,
	collide: boolean?
): Part
	local len = (b - a).Magnitude
	return Kit.part(parent, name, V3(w, t, len), CFrame.lookAt((a + b) / 2, b), look, collide)
end

-- Ring of tangent boxes (a round wall or slab) of `n` pieces at radius r. skip(angle) leaves gaps (doors).
function P.ring(
	Kit: any,
	parent: Instance,
	name: string,
	c: Vector2,
	r: number,
	y0: number,
	h: number,
	thick: number,
	n: number,
	look: string,
	collide: boolean?,
	skip: ((number) -> boolean)?
)
	local arc = 2 * math.pi * r / n * 1.05
	for i = 0, n - 1 do
		local a = 360 * i / n
		if not (skip and skip(a)) then
			local p = P.polar(r, a)
			local cf = CFrame.new(c.X + p.X, y0 + h / 2, c.Y + p.Y) * CFrame.Angles(0, rad(90 - a), 0)
			Kit.part(parent, name, V3(thick, h, arc), cf, look, collide)
		end
	end
end

-- Regular octagon prism (across the flats) from four turned boxes; returns the piece whose top is exactly y1.
function P.octagon(
	Kit: any,
	parent: Instance,
	name: string,
	c: Vector2,
	y0: number,
	y1: number,
	across: number,
	look: string,
	collide: boolean?
): Part
	local s = across / (1 + math.sqrt(2))
	local first: Part? = nil
	for i = 0, 3 do
		local top = y1 - i * 0.004 -- different tops so no two faces share a plane
		local cf = CFrame.new(c.X, (y0 + top) / 2, c.Y) * CFrame.Angles(0, rad(45 * i), 0)
		local p = Kit.part(parent, name, V3(across, top - y0, s), cf, look, collide)
		first = first or p
	end
	return first :: Part
end

-- Tags a BasePart as a window or lantern that the Ambience client lights at night.
function P.night(part: Instance, color: Color3?): Instance
	part:AddTag("NightGlow")
	part:SetAttribute("GlowColor", color or WARM)
	return part
end

-- Hanging or standing lantern: a glowing ball with a point light, switched by NightGlow. With hangTo (the height
-- of the ceiling above) it hangs on an iron chain up to it.
function P.lantern(Kit: any, parent: Instance, pos: Vector3, range: number?, color: Color3?, hangTo: number?): Part
	local b = Kit.ball(parent, "Lantern", pos, 1.8, "Glow", false)
	P.night(b, color)
	Kit.light(b, color or WARM, range or 30, 1.1)
	if hangTo then
		local top = pos.Y + 0.8
		Kit.part(
			parent,
			"LanternChain",
			Vector3.new(0.25, hangTo - top, 0.25),
			CFrame.new(pos.X, (top + hangTo) / 2, pos.Z),
			"Iron",
			false
		)
	end
	return b
end

-- A cel flame the size of a legacy Fire of this Size (MapBuilder/Hearth); WorldHearth adds its two-layer light.
function P.fire(part: BasePart, size: number)
	(require :: any)(script.Parent.Hearth).flame(part, size)
end

-- A chimney's smoke over the top of `part`: size 1 for a house, 2 for a forge stack.
function P.smoke(part: BasePart, size: number)
	(require :: any)(script.Parent.Hearth).smoke(part, size)
end

function P.sparks(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 8
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(4, 8)
	e.Size = NumberSequence.new(0.35, 0)
	e.LightEmission = 1
	e.Color = ColorSequence.new(Color3.fromRGB(255, 200, 90))
	e.EmissionDirection = Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(25, 25)
	e.Parent = part
	part:AddTag("StandingFx") -- client Rays runs only the nearest few on a phone
end

-- Small text sign on a part's front (-Z) face.
function P.signText(part: BasePart, text: string, color: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.Antique
	label.TextColor3 = color or Color3.fromRGB(246, 214, 130)
	label.Parent = gui
	gui.Parent = part
end

-- Props. `b` is the base frame on the floor; the front of a prop faces local -Z. -------------------------------

function P.table(Kit: any, parent: Instance, b: CFrame, w: number, d: number, h: number)
	P.rel(Kit, parent, "TableTop", b, V3(0, h - 0.35, 0), V3(w, 0.7, d), "Wood")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			P.rel(
				Kit,
				parent,
				"TableLeg",
				b,
				V3(sx * (w / 2 - 0.5), (h - 0.7) / 2, sz * (d / 2 - 0.5)),
				V3(0.7, h - 0.7, 0.7),
				"Timber"
			)
		end
	end
end

function P.chair(Kit: any, parent: Instance, b: CFrame)
	P.rel(Kit, parent, "ChairSeat", b, V3(0, 1.6, 0), V3(2.2, 0.4, 2.2), "Wood", false)
	P.rel(Kit, parent, "ChairLegs", b, V3(0, 0.8, 0), V3(1.6, 1.6, 1.6), "Timber", false)
	P.rel(Kit, parent, "ChairBack", b, V3(0, 3, 1), V3(2.2, 2.4, 0.4), "Wood", false)
end

function P.counter(Kit: any, parent: Instance, b: CFrame, w: number, d: number, h: number, topLook: string): Part
	P.rel(Kit, parent, "CounterBody", b, V3(0, (h - 0.6) / 2, 0), V3(w, h - 0.6, d), "Timber")
	return P.rel(Kit, parent, "CounterTop", b, V3(0, h - 0.3, 0), V3(w + 0.8, 0.6, d + 0.8), topLook)
end

function P.shelf(Kit: any, parent: Instance, b: CFrame, w: number, h: number, rows: number, seed: number)
	local rng = Random.new(seed)
	P.rel(Kit, parent, "ShelfBack", b, V3(0, h / 2, 0.3), V3(w, h, 0.6), "Timber")
	for k = 0, rows - 1 do
		local y = 0.4 + k * (h - 0.8) / math.max(1, rows - 1)
		P.rel(Kit, parent, "ShelfBoard", b, V3(0, y, -0.8), V3(w, 0.4, 2.2), "Wood")
		for j = 1, math.floor(w / 2.4) do
			local jar = P.rel(
				Kit,
				parent,
				"Jar",
				b,
				V3(-w / 2 + (j - 0.5) * 2.4, y + 1, -0.8),
				V3(1.2, 1.6, 1.2),
				"Glass",
				false
			)
			jar.Color = Color3.fromHSV(rng:NextNumber(), 0.55, 0.9)
		end
	end
end

function P.crate(Kit: any, parent: Instance, b: CFrame, s: number)
	P.rel(Kit, parent, "Crate", b, V3(0, s / 2, 0), V3(s, s, s), "Wood")
	P.rel(Kit, parent, "CrateBand", b, V3(0, s / 2, 0), V3(s + 0.2, 0.5, s + 0.2), "Timber", false)
end

function P.barrel(Kit: any, parent: Instance, b: CFrame, h: number, d: number)
	Kit.column(parent, "Barrel", b.Position, h, d, "Wood")
	for _, f in { 0.25, 0.75 } do
		Kit.column(parent, "BarrelBand", b.Position + V3(0, h * f, 0), 0.4, d + 0.15, "Iron", false)
	end
end

function P.bed(Kit: any, parent: Instance, b: CFrame)
	P.rel(Kit, parent, "BedFrame", b, V3(0, 0.7, 0), V3(5, 1.4, 9), "Wood")
	P.rel(Kit, parent, "Mattress", b, V3(0, 1.7, -0.3), V3(4.4, 0.8, 8.2), "Cloth", false)
	P.rel(Kit, parent, "Pillow", b, V3(0, 2.3, 3), V3(3, 0.6, 1.6), "Paper", false)
	P.rel(Kit, parent, "Headboard", b, V3(0, 2.2, 4.4), V3(5, 3.2, 0.5), "Timber")
end

function P.rug(Kit: any, parent: Instance, b: CFrame, w: number, d: number, look: string)
	P.rel(Kit, parent, "Rug", b, V3(0, 0.08, 0), V3(w, 0.16, d), look, false)
	P.rel(Kit, parent, "RugTrim", b, V3(0, 0.1, 0), V3(w - 1.6, 0.16, d - 1.6), "Gold", false)
	P.rel(Kit, parent, "RugCore", b, V3(0, 0.12, 0), V3(w - 3, 0.16, d - 3), look, false)
end

-- Weapon rack against a wall: two posts, two rails and hanging blades.
function P.rack(Kit: any, parent: Instance, b: CFrame, w: number): Part
	P.rel(Kit, parent, "RackPost", b, V3(-w / 2, 4, 0), V3(0.8, 8, 0.8), "Timber")
	P.rel(Kit, parent, "RackPost", b, V3(w / 2, 4, 0), V3(0.8, 8, 0.8), "Timber")
	local rail = P.rel(Kit, parent, "RackRail", b, V3(0, 6.5, 0), V3(w, 0.7, 0.7), "Timber")
	P.rel(Kit, parent, "RackRail", b, V3(0, 3, 0), V3(w, 0.7, 0.7), "Timber")
	for j = 1, math.floor(w / 2.2) do
		local x = -w / 2 + (j - 0.5) * 2.2 + 0.6
		P.rel(Kit, parent, "Blade", b, V3(x, 4.7, -0.5), V3(0.35, 4.2, 0.12), "Iron", false)
		P.rel(Kit, parent, "Hilt", b, V3(x, 6.9, -0.5), V3(1.2, 0.3, 0.3), "Gold", false)
	end
	return rail
end

-- Stone hearth against a wall with a glowing fire box; returns the glow part (tag it where the system needs).
function P.hearth(Kit: any, parent: Instance, b: CFrame, w: number, h: number): Part
	P.rel(Kit, parent, "HearthBody", b, V3(0, h / 2, 0), V3(w, h, 5), "DarkStone")
	P.rel(Kit, parent, "HearthMantle", b, V3(0, h + 0.4, -0.3), V3(w + 1.6, 0.8, 5.8), "Stone")
	local glow = P.rel(Kit, parent, "HearthFire", b, V3(0, h * 0.32, -2.55), V3(w * 0.6, h * 0.42, 0.3), "Lava", false)
	P.fire(glow, 6)
	Kit.light(glow, Color3.fromRGB(255, 140, 60), 34, 1.6)
	P.rel(Kit, parent, "HearthLogs", b, V3(0, 0.9, -2.2), V3(w * 0.5, 0.9, 1), "Bark", false)
	return glow
end

-- The generic building ----------------------------------------------------------------------------------------

local function spots(len: number, avoid: number?, half: number, step: number): { number }
	local out = {}
	local n = math.max(1, math.floor((len - 12) / step))
	for i = 1, n do
		local at = len * i / (n + 1)
		if not (avoid and math.abs(at - avoid) < half) then
			table.insert(out, at)
		end
	end
	return out
end

-- Builds a walled, roofed, two-storey building and returns its context (floors, stair hole, rects).
-- s: { name, c, size, height, door = "N"|"S", doorSize, wall, roof, ground?, ridge?, sign? }
function P.building(Kit: any, parent: Instance, s: any): any
	local T = P.THICK
	local m = Kit.model(parent, s.name)
	local x0, z0 = s.c.X - s.size.X / 2, s.c.Y - s.size.Y / 2
	local x1, z1 = x0 + s.size.X, z0 + s.size.Y
	local cx, cz = s.c.X, s.c.Y
	local doorW, doorH = s.doorSize.X, s.doorSize.Y
	local G = s.ground or math.max(doorH + 4, math.round(s.height * 0.52))
	local U = s.height - G
	local top = 0.5 + s.height
	local f2 = 0.5 + G

	Kit.box(m, "Foundation", V3(x0 - 1.5, -1.5, z0 - 1.5), V3(x1 + 1.5, 0.5, z1 + 1.5), "DarkStone")
	Kit.box(m, "Floor", V3(x0 + T, 0.5, z0 + T), V3(x1 - T, 0.6, z1 - T), "Wood")

	-- Stair: along the east wall (z axis) when the hall is deep enough, else along the back wall (x axis).
	local steps = math.max(1, math.round(G - 0.1))
	local L = steps * 1.6
	local SW = 12.5
	local D, W = (z1 - z0) - 2 * T, (x1 - x0) - 2 * T
	local backIsNorth = s.door == "S"
	local hole: any
	local rail: any
	if D >= L + 4 then
		local zFoot = if backIsNorth then z1 - 3 else z0 + 3
		local dirZ = if backIsNorth then -1 else 1
		local xc = x1 - T - SW / 2
		Kit.stairs(m, "Stair", V3(xc, 0.6, zFoot), V3(0, 0, dirZ), G - 0.1, SW, "Wood", 1.6)
		local za, zb = zFoot, zFoot + dirZ * L
		hole = { x0 = x1 - T - SW, x1 = x1 - T, z0 = math.min(za, zb), z1 = math.max(za, zb) }
		rail = { a = V3(hole.x0 - 0.2, f2, hole.z0), b = V3(hole.x0 - 0.2, f2, hole.z1) }
	else
		assert(W >= L + 4, `{s.name}: no room for the stair`)
		local zc = if backIsNorth then z0 + T + SW / 2 else z1 - T - SW / 2
		Kit.stairs(m, "Stair", V3(x0 + 3, 0.6, zc), V3(1, 0, 0), G - 0.1, SW, "Wood", 1.6)
		hole = { x0 = x0 + 3, x1 = x0 + 3 + L, z0 = zc - SW / 2, z1 = zc + SW / 2 }
		local zr = if backIsNorth then hole.z1 + 0.2 else hole.z0 - 0.2
		rail = { a = V3(hole.x0, f2, zr), b = V3(hole.x1, f2, zr) }
	end

	-- Openings: the door on its side, windows elsewhere.
	local gO: any = { N = {}, S = {}, W = {}, E = {} }
	local uO: any = { N = {}, S = {}, W = {}, E = {} }
	table.insert(gO[s.door], { at = (x1 - x0) / 2, w = doorW, h = doorH })
	local wh = math.max(4, math.min(9, U - 6))
	local wallLen = { N = x1 - x0, S = x1 - x0, W = z1 - z0 - 2 * T, E = z1 - z0 - 2 * T }
	local panes: { { side: string, at: number, y: number, h: number } } = {}
	for _, side in { "N", "S", "W", "E" } do
		local avoid = if side == s.door then wallLen[side] / 2 else nil
		for _, at in spots(wallLen[side], avoid, doorW / 2 + 7, 20) do
			table.insert(gO[side], { at = at, w = 8, h = 10, sill = 8 })
			table.insert(panes, { side = side, at = at, y = 0.5 + 8, h = 10 })
			if U >= 10 then
				table.insert(uO[side], { at = at, w = 8, h = wh, sill = 3 })
				table.insert(panes, { side = side, at = at, y = f2 + 3, h = wh })
			end
		end
	end
	Kit.room(m, "Wall", x0, z0, x1, z1, 0.5, G, T, s.wall, gO)
	Kit.room(m, "UpperWall", x0, z0, x1, z1, f2, U, T, s.wall, uO)
	Kit.slab(m, "Floor2", { x0 = x0 + T, z0 = z0 + T, x1 = x1 - T, z1 = z1 - T }, f2, 1.2, "Wood", hole)
	P.rel(
		Kit,
		m,
		"StairRail",
		CFrame.new(),
		(rail.a + rail.b) / 2 + V3(0, 1.8, 0),
		V3(math.max(0.4, math.abs(rail.b.X - rail.a.X)), 3.6, math.max(0.4, math.abs(rail.b.Z - rail.a.Z))),
		"Timber"
	)

	-- Glass, sills and mullions.
	for _, p in panes do
		local alongX = p.side == "N" or p.side == "S"
		local px, pz
		if p.side == "N" then
			px, pz = x0 + p.at, z0 + T / 2
		elseif p.side == "S" then
			px, pz = x0 + p.at, z1 - T / 2
		elseif p.side == "W" then
			px, pz = x0 + T / 2, z0 + T + p.at
		else
			px, pz = x1 - T / 2, z0 + T + p.at
		end
		local py = p.y + p.h / 2
		local pane = Kit.part(
			m,
			"Window",
			if alongX then V3(7.8, p.h, 0.5) else V3(0.5, p.h, 7.8),
			CFrame.new(px, py, pz),
			"Glass"
		)
		P.night(pane)
		local face = ({ N = 0, S = math.pi, W = math.pi / 2, E = -math.pi / 2 })[p.side]
		local lan = if p.h >= 9 then "HubLancetTall" else "HubLancetShort"
		HK.place(lan, m, CFrame.new(px, p.y - 1, pz) * CFrame.Angles(0, face, 0), nil, "WindowSurround")
		Kit.part(
			m,
			"Sill",
			if alongX then V3(9.6, 0.8, T + 1.2) else V3(T + 1.2, 0.8, 9.6),
			CFrame.new(px, p.y - 0.4, pz),
			"Timber"
		)
		Kit.part(
			m,
			"Mullion",
			if alongX then V3(0.4, p.h, 0.7) else V3(0.7, p.h, 0.4),
			CFrame.new(px, py, pz),
			"Timber",
			false
		)
	end

	-- Corner posts and the floor band.
	for _, px in { x0, x1 } do
		for _, pz in { z0, z1 } do
			Kit.box(m, "Corner", V3(px - 1.6, 0.5, pz - 1.6), V3(px + 1.6, top, pz + 1.6), "Timber")
		end
	end
	for _, pz in { z0 + T / 2, z1 - T / 2 } do
		Kit.box(m, "Band", V3(x0, f2 - 0.8, pz - T / 2 - 0.6), V3(x1, f2 + 0.8, pz + T / 2 + 0.6), "Timber")
	end
	for _, px in { x0 + T / 2, x1 - T / 2 } do
		Kit.box(m, "Band", V3(px - T / 2 - 0.6, f2 - 0.8, z0), V3(px + T / 2 + 0.6, f2 + 0.8, z1), "Timber")
	end

	-- Door frame, apron and sign on the door wall.
	local doorZ = if s.door == "N" then z0 + T / 2 else z1 - T / 2
	local out = if s.door == "N" then -1 else 1
	for _, side in { -1, 1 } do
		Kit.box(
			m,
			"Jamb",
			V3(cx + side * (doorW / 2 + 1) - 1, 0.5, doorZ - T / 2 - 0.6),
			V3(cx + side * (doorW / 2 + 1) + 1, 0.5 + doorH, doorZ + T / 2 + 0.6),
			"Timber"
		)
	end
	Kit.box(
		m,
		"Lintel",
		V3(cx - doorW / 2 - 2, 0.5 + doorH, doorZ - T / 2 - 0.6),
		V3(cx + doorW / 2 + 2, 2.5 + doorH, doorZ + T / 2 + 0.6),
		"Timber"
	)
	Kit.box(
		m,
		"Apron",
		V3(cx - doorW / 2 - 3, -1, doorZ + (if out > 0 then 0 else -7)),
		V3(cx + doorW / 2 + 3, 0.5, doorZ + (if out > 0 then 7 else 0)),
		"Stone"
	)
	local signH = math.max(1.5, math.min(3, G - doorH - 1.5))
	local sign = Kit.part(
		m,
		"Sign",
		V3(math.min(doorW + 8, 28), signH, 0.8),
		CFrame.lookAt(
			V3(cx, 0.5 + doorH + 2.5 + signH / 2, doorZ + out * (T / 2 + 0.9)),
			V3(cx, 0.5 + doorH + 2.5 + signH / 2, doorZ + out * 20)
		),
		"Wood",
		false
	)
	P.signText(sign, s.sign or s.name)

	-- Roof: the wedge halves stay as the collision, the sculpted shingled roof is drawn over them.
	local ridge = s.ridge or math.round(math.min(x1 - x0, z1 - z0) * 0.3)
	Kit.gable(m, "Roof", { x0 = x0, z0 = z0, x1 = x1, z1 = z1 }, top, ridge, 3, s.roof)
	for _, c in m:GetChildren() do
		if c.Name == "Roof" and c:IsA("BasePart") then
			c.Transparency = 1
			c.CastShadow = false
		end
	end
	local long, short = math.max(x1 - x0, z1 - z0), math.min(x1 - x0, z1 - z0)
	HK.place(
		"HubRoofGable",
		m,
		CFrame.new(cx, top, cz) * CFrame.Angles(0, if x1 - x0 >= z1 - z0 then 0 else math.pi / 2, 0),
		V3((long + 6) / 46, ridge / 12, (short + 6) / 36),
		"RoofShingles"
	)

	-- Buttresses on the corners, and the kingdom banners either side of the door.
	for _, cxn in { { x0, z0, 0.75 }, { x1, z0, -0.75 }, { x0, z1, 0.25 }, { x1, z1, -0.25 } } do
		HK.place(
			"HubButtress",
			m,
			CFrame.new(cxn[1], 0.5, cxn[2]) * CFrame.Angles(0, math.pi * cxn[3] * 2 + math.pi, 0),
			V3(0.8, math.max(0.5, G / 28), 0.8),
			"Buttress"
		)
	end
	local kingdom = ({
		Blacksmith = "Draconic",
		PotionShop = "Sylvana",
		MountStable = "Solarian",
		Tavern = "Noctis",
		GuildHall = "Astral",
	})[s.name]
	if kingdom then
		local face = if s.door == "S" then math.pi else 0
		for _, sd in { -1, 1 } do
			local banner = HK.place(
				`HubBanner{kingdom}`,
				m,
				CFrame.new(cx + sd * (doorW / 2 + 6), 0.5, doorZ + out * (T / 2 + 0.9)) * CFrame.Angles(0, face, 0),
				nil,
				"Banner"
			)
			-- the kit's origin is the banner's top bar: hang it with the hem up to 3 above the floor, its top under the floor band
			local box, size = banner:GetBoundingBox()
			local hem = math.min(3, f2 - 1 - 0.5 - size.Y)
			assert(hem >= 0.5, `HubParts: {s.name} ground floor too low for its banner`)
			local lift = 0.5 + hem - (box.Position.Y - size.Y / 2)
			for _, p in banner:GetChildren() do
				if p:IsA("BasePart") then
					p.CFrame += Vector3.new(0, lift, 0)
				end
			end
		end
	end

	-- A lantern on each floor.
	P.lantern(Kit, m, V3(cx - 8, f2 - 3.5, cz), 40)
	P.lantern(Kit, m, V3(cx - 8, top - 3.5, cz), 36)

	return {
		model = m,
		x0 = x0,
		z0 = z0,
		x1 = x1,
		z1 = z1,
		cx = cx,
		cz = cz,
		G = G,
		U = U,
		f1 = 0.6,
		f2 = f2,
		top = top,
		ridge = ridge,
		hole = hole,
		backIsNorth = backIsNorth,
		inner = { x0 = x0 + T, z0 = z0 + T, x1 = x1 - T, z1 = z1 - T },
		doorZ = doorZ,
		out = out,
	}
end

-- Chimney stack through the roof at (x, z), `half` studs square, from the floor to above the ridge.
function P.chimney(Kit: any, parent: Instance, ctx: any, x: number, z: number, half: number)
	Kit.box(
		parent,
		"Chimney",
		V3(x - half, 0.5, z - half),
		V3(x + half, ctx.top + ctx.ridge + 8, z + half),
		"DarkStone"
	)
	Kit.box(
		parent,
		"ChimneyCap",
		V3(x - half - 0.8, ctx.top + ctx.ridge + 8, z - half - 0.8),
		V3(x + half + 0.8, ctx.top + ctx.ridge + 9.5, z + half + 0.8),
		"Stone"
	)
end

return P
