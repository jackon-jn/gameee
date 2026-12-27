--!strict
-- The shapes of the swamp trail (SwampTrail places them): giant clovers, a ribcage with its spine, jellyfish and the
-- crowned slime. Blocks and wedges; a stretched ball (a block with a Sphere mesh, 400 triangles) only for a round body.
local V3 = Vector3.new

local LEAF, LEAF_DARK, LEAF_PALE = Color3.fromRGB(40, 122, 76), Color3.fromRGB(24, 74, 48), Color3.fromRGB(58, 150, 90)
local STEM, LINE = Color3.fromRGB(40, 96, 62), Color3.fromRGB(206, 255, 246)
local VEIN_NIGHT = Color3.fromRGB(78, 158, 152) -- a leaf without a lit rim glows weaker, or it reads as a bare cross
local AXIS = math.rad(42) -- half the angle of a leaflet's point; under 45 leaves a gap between two leaflets
local THICK, FOLD, LIFT = 0.5, 0.1, 0.12
local MOST_CLOVER = 9200 -- triangles, with their flowers
local LOWEST_LEAF = 12 -- studs over the path
local BONE, BONE_SHADE, MOSS = Color3.fromRGB(176, 172, 148), Color3.fromRGB(140, 136, 118), Color3.fromRGB(92, 124, 62)
local PAIRS, STEP, SPAN, TALL = 8, 17, 23, 45 -- the ribs: how many, studs apart, half width, height
local GOLD, DARK = Color3.fromRGB(240, 190, 70), Color3.fromRGB(24, 34, 30)

return function(Kit: any, Site: any): any
	local Art = {}

	local function skin(part: BasePart, color: Color3, material: Enum.Material?): BasePart
		part.Material, part.MaterialVariant = material or Enum.Material.SmoothPlastic, ""
		part.Color = color
		return part
	end
	local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): BasePart
		return skin(Kit.part(parent, name, size, cf, "HPaper", false), color)
	end
	local function round(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): BasePart
		local ball = block(parent, name, size, cf, color)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = ball
		return ball
	end
	-- A bone from a to b: two crossed blocks.
	local function bone(parent: Instance, name: string, a: Vector3, b: Vector3, w: number, color: Color3, long: number?)
		local cf = CFrame.lookAt((a + b) / 2, b, V3(0.01, 1, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
		local size = V3(w, (b - a).Magnitude * (long or 1.12), w)
		block(parent, name, size, cf, color).Material = Enum.Material.Limestone
		block(parent, name, size * 0.985, cf * CFrame.Angles(0, math.pi / 4, 0), color).Material =
			Enum.Material.Limestone
	end

	-- A clover's leaflet lies in its frame's XZ plane and points to -Z. `tri` is a right triangle of it: the corner `c`,
	-- then `a` and `b`, as (across, along).
	local function tri(m: Model, frame: CFrame, c: Vector2, a: Vector2, b: Vector2, thick: number, color: Color3)
		local function at(p: Vector2): Vector3
			return V3(p.X, 0, -p.Y)
		end
		local long, high = at(c) - at(a), at(b) - at(c)
		local up, back = high.Unit, long.Unit
		local cf = CFrame.fromMatrix((at(a) + at(b)) / 2, up:Cross(back), up, back)
		local part = Kit.wedge(m, "Leaf", V3(thick, high.Magnitude, long.Magnitude), frame * cf, "HPaper", false)
		skin(part, color)
	end
	local function disc(m: Model, frame: CFrame, x: number, y: number, r: number)
		local leaf = Kit.column(m, "Leaf", Vector3.zero, THICK, 2 * r, "HPaper", false)
		leaf.CFrame = frame * CFrame.new(x, 0, -y) * CFrame.Angles(0, 0, math.pi / 2)
		skin(leaf, LEAF)
	end
	local function glow(line: BasePart, kind: number)
		line.CastShadow = false
		Kit.tag(line, "NightGlow", { GlowColor = if kind == 2 then LINE else VEIN_NIGHT })
		if kind == 2 then
			Kit.tag(line, "Pulse", { PulseLow = 0, PulseHigh = 0.5, PulsePeriod = 5 })
		end
	end
	local function lit(m: Model, frame: CFrame, a: Vector2, b: Vector2, w: number, up: number, kind: number)
		local d = b - a
		local cf = frame
			* CFrame.new((a.X + b.X) / 2, up, -(a.Y + b.Y) / 2)
			* CFrame.Angles(0, -math.atan2(d.X, d.Y), 0)
		glow(block(m, "Line", V3(w, 0.16, d.Magnitude + w * 0.6), cf, LINE), kind)
	end

	-- kind 1 and 2: a true heart, two discs and the point, folded a little along its midrib; 0: one disc and a notch
	local function leaflet(m: Model, frame: CFrame, r: number, kind: number)
		local mesh = Site.mesh("Env_CloverLeaf")
		if mesh then -- its stem end is at the frame, its lobes have radius 3
			local s = r / 3
			local at = frame * CFrame.new(0, -0.32 * s, -mesh.Z / 2 * s)
			local leaf = Site.place(m, "Env_CloverLeaf", at, V3(s, s, s))
			leaf.Clover.Color = if kind == 0 then LEAF else LEAF:Lerp(LEAF_PALE, 0.6)
			glow(leaf.Line, kind)
			if kind == 2 then
				glow(leaf.Rim, kind)
			else
				leaf.Rim:Destroy()
			end
			return
		end
		local V2 = Vector2.new
		local sn, cs = math.sin(AXIS), math.cos(AXIS)
		if kind == 0 then
			local big = 1.5 * r
			local d = big / sn
			local side = d * cs
			disc(m, frame, 0, d, big)
			for _, s in { -1, 1 } do
				tri(m, frame, V2(0, side * cs), Vector2.zero, V2(s * side * sn, side * cs), THICK, LEAF)
				local notch = V2(0, d + 0.97 * big)
				tri(m, frame, notch, V2(0, d + 0.3 * big), notch + V2(s * 0.24 * big, 0), THICK * 1.12, LEAF_DARK)
			end
			lit(m, frame, V2(0, -0.9), V2(0, d + 0.3 * big), math.min(0.35, 0.1 * r), THICK / 2 + 0.12, kind)
			return
		end
		local c = 0.82 * r
		local d = (r + c * cs) / sn
		local side = d * cs + c * sn
		local notch = d + math.sqrt(r * r - c * c)
		for _, s in { -1, 1 } do
			local half = frame * CFrame.Angles(0, 0, s * FOLD)
			tri(m, half, V2(0, side * cs), Vector2.zero, V2(s * side * sn, side * cs), THICK, LEAF)
			disc(m, half, s * c, d, r)
			local top = V2(0, 1.95 * r) -- the lighter top face
			tri(m, half * CFrame.new(0, 0.06, 0), top, V2(0, 0.3 * r), top + V2(s * 1.25 * r, 0), THICK, LEAF_PALE)
			if kind == 2 then -- the rim, 1.5 studs inside the edge
				local inset = 1.5
				local function at(a: number): Vector2
					return V2(s * (c + (r - inset) * math.cos(a)), d + (r - inset) * math.sin(a))
				end
				local rim =
					{ V2(0, inset / sn), at(-AXIS), at(math.rad(38)), at(math.rad(105)), V2(0, notch - inset * 0.8) }
				for i = 1, #rim - 1 do
					lit(m, half, rim[i], rim[i + 1], 0.22, THICK / 2 + 0.08, kind)
				end
			end
		end
		local tip = notch - (if kind == 2 then 1.2 else 0.3)
		lit(m, frame, V2(0, -0.9), V2(0, tip), math.min(0.3, 0.1 * r), THICK / 2 + 0.12, kind)
	end

	-- The clovers of LandmarkLayout, leaning to who comes down the path. `path(z)` is the path's x at z, `off` how far
	-- a place is from its middle.
	function Art.clovers(parent: Instance, list: { any }, path: (number) -> number, off: (number, number) -> number)
		for i, clover in list do
			local m = Site.model(parent, "Clover")
			local x, z = clover.at.X, clover.at.Y
			local ground = Site.ground(x, z)
			local foot = math.max(ground, Site.ground(path(z), z)) -- the leaves clear the path, not a dip beside it
			local h = clover.height + foot - ground
			Site.post(m, "Stem", 0.9 + clover.lobe * 0.1, h + 1.5, CFrame.new(x, ground + (h - 1.5) / 2, z), "HPaper")
			for _, stem in m:GetChildren() do
				skin(stem :: BasePart, STEM)
			end
			local head = CFrame.new(x, ground + h, z)
				* CFrame.Angles(0, math.atan2(path(z - 30) - x, -30), 0)
				* CFrame.Angles(({ 1.2, 1.12, 1.28 })[(i - 1) % 3 + 1], 0, 0)
				* CFrame.Angles(0, math.pi / 4 + ({ 0.12, -0.2, 0.25, -0.1 })[(i - 1) % 4 + 1], 0)
			for k = 0, 3 do
				local frame = head
					* CFrame.Angles(0, k * math.pi / 2, 0)
					* CFrame.new(0, 0, -0.7)
					* CFrame.Angles(LIFT, 0, 0)
				leaflet(m, frame, clover.lobe, clover.kind)
			end
			for _, leaf in m:GetDescendants() do
				if leaf:IsA("BasePart") and leaf.Name ~= "Stem" then
					local s = leaf.Size / 2 * (if leaf:IsA("MeshPart") then 0.84 else 1) -- a heart has round corners
					for c = 0, 7 do
						local corner = V3(
							if c % 2 == 0 then s.X else -s.X,
							if c // 2 % 2 == 0 then s.Y else -s.Y,
							if c < 4 then s.Z else -s.Z
						)
						local p = leaf.CFrame * corner
						local over = p.Y - Site.ground(path(p.Z), p.Z)
						assert(
							over >= LOWEST_LEAF or off(p.X, p.Z) > 9,
							`clover {i} hangs {math.floor(over)} over the path`
						)
					end
				end
			end
		end
		local flowers = 978
		local triangles = flowers
		for _, d in parent:GetDescendants() do
			if d:IsA("BasePart") then
				triangles += d:GetAttribute("Tris") or if d:IsA("WedgePart")
					then 8
					elseif (d :: Part).Shape == Enum.PartType.Cylinder then 96
					else 12
			end
		end
		assert(triangles <= MOST_CLOVER, `the clovers take {triangles} triangles`)
	end

	-- The ribcage of something huge, lying along X with its tail to +X; `off` as above. Nothing of it collides.
	function Art.ribcage(parent: Instance, centre: Vector2, off: (number, number) -> number)
		local m = Site.model(parent, "Ribcage")
		local function ground(x: number): number -- smoothed, so the spine does not follow every bump
			return (Site.ground(x - STEP, centre.Y) + Site.ground(x, centre.Y) + Site.ground(x + STEP, centre.Y)) / 3
		end
		local function girth(i: number): number
			local t = math.clamp((i + 0.5) / PAIRS, 0.1, 0.9)
			return 0.64 + 0.45 * math.sin(math.pi * t)
		end
		local spine: { { at: Vector3, w: number } } = {}
		for i = -4, PAIRS + 5 do
			local x = centre.X + (i - (PAIRS - 1) / 2) * STEP
			local past = i - PAIRS + 1 -- the tail bends aside and comes down to the ground; the neck dips and breaks off
			local k = if past > 0 then 0.62 - 0.08 * past elseif i < 0 then 0.6 + 0.05 * i else girth(i)
			local top = if past > 0 then 0.86 - 0.16 * past elseif i < 0 then 0.84 + 0.1 * i else k
			local side = if past > 0 then 1.3 * past * past else 0
			table.insert(spine, { at = V3(x, ground(x) + TALL * top, centre.Y + side), w = 9 * k })
		end
		for n = 1, #spine - 1 do
			local a, b, w = spine[n].at, spine[n + 1].at, spine[n].w
			local along = (b - a).Unit
			local mesh = Site.mesh("Env_Vertebra")
			if mesh then -- ring, bone and fin in one; its axis is 2.91 above its foot
				local at = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -2.91 * w / 4, 0)
				Site.place(m, "Env_Vertebra", at, V3(w / 4, w / 4, (b - a).Magnitude * 1.04 / mesh.Z))
			else
				bone(m, "Vertebra", a, b, w, BONE_SHADE, 1.04)
				bone(m, "Vertebra", a - along * 2.2, a + along * 2.2, w * 1.32, BONE, 1)
				local high = w * 1.5
				local fin = CFrame.lookAt(a, b) * CFrame.new(0, w * 0.4 + high / 2, 0) * CFrame.Angles(0.3, 0, 0)
				skin(Kit.wedge(m, "Fin", V3(1.8, high, w * 0.9), fin, "HPaper", false), BONE, Enum.Material.Limestone)
			end
			if n % 2 == 0 then
				local lid = CFrame.lookAt(a, b) * CFrame.new(1.2, w * 0.52, 2)
				Site.post(m, "Moss", w * 1.15, w * 0.45, lid, "HRock", false)
			end
		end
		for i = 0, PAIRS - 1 do
			local from = spine[i + 5].at
			local k = girth(i)
			local tall, wide = TALL * k, SPAN * k
			for _, s in { -1, 1 } do
				local points = {}
				local broken = (i == 2 and s == 1) or (i == 6 and s == -1)
				local piece = if broken then "Env_RibBroken" else "Env_Rib"
				local mesh = Site.mesh(piece)
				local bow = if mesh then 0 else 2.5 -- the mesh lies in one plane
				for j = 0, 9 do
					local a = math.rad(8 + 152 * j / 9)
					local out = if a > math.pi / 2 then math.max(math.sin(a), 0.8) else math.sin(a) -- never closes in
					local x, z = from.X + bow * math.sin(a), from.Z + s * wide * out
					local y = from.Y - tall / 2 * (1 - math.cos(a)) - 2
					points[j + 1] = V3(x, if j == 9 then Site.ground(x, z) - 2 else y, z)
				end
				local last = if broken then 5 else 9
				if mesh then -- modelled for a half width of 12.5, its middle 7.22 from the spine, its top 0.96 over the arc
					local foot = V3(from.X, points[last + 1].Y, from.Z + s * wide * 7.22 / 12.5)
					local high = points[1].Y - foot.Y
					local size = V3(wide / 12.5, high / (mesh.Y - 0.96), 1.6 * (0.7 + 0.3 * k))
					Site.place(m, piece, CFrame.new(foot) * CFrame.Angles(0, -s * math.pi / 2, 0), size)
				end
				for j = 1, last do
					local w = (4.8 - 0.26 * j) * (0.7 + 0.3 * k)
					if not mesh then
						local color = if j % 4 == 0 then BONE:Lerp(BONE_SHADE, 0.5) else BONE
						bone(m, "Rib", points[j], points[j + 1], w, color)
					end
					local low = points[j + 1]
					assert(
						off(low.X, low.Z) - w / 2 >= 9 or low.Y - Site.ground(low.X, low.Z) > 20,
						`rib {i} stands in the path`
					)
				end
				if (i + s) % 3 == 0 then -- a sleeve of moss
					local at = CFrame.lookAt((points[3] + points[4]) / 2, points[4]) * CFrame.Angles(math.pi / 2, 0, 0)
					Site.post(m, "Moss", 4.4 * (0.7 + 0.3 * k), 6, at, "HRock", false)
				end
				for j = 2, 4 do -- strands of moss hang from the ribs
					local long = 5 + (i * 3 + j * 5 + s) % 6
					local at = CFrame.new(points[j + 1] - V3(0, long / 2 + 1, 0)) * CFrame.Angles(math.pi, i + j, 0)
					skin(Kit.wedge(m, "Moss", V3(0.35, long, 2.4), at, "HRock", false), MOSS, Enum.Material.Grass)
				end
			end
		end
		for _, d in m:GetChildren() do
			if d.Name == "Moss" then
				skin(d :: BasePart, MOSS, Enum.Material.Grass)
			end
		end
	end

	-- A jellyfish `s` times 13 studs wide whose bell hangs at `at`; it bobs and turns (client HubFx, Hover).
	function Art.jellyfish(
		parent: Instance,
		at: Vector3,
		s: number,
		tint: Color3,
		hover: { [string]: number }
	): BasePart
		local m = Site.model(parent, "Jellyfish")
		local cf = CFrame.new(at)
		round(m, "Bell", V3(13, 9, 13) * s, cf, tint).Transparency = 0.45
		local core =
			round(m, "Core", V3(6, 4.4, 6) * s, cf * CFrame.new(0, -0.4 * s, 0), tint:Lerp(Color3.new(1, 1, 1), 0.5))
		core.CastShadow = false
		for n, turn in { 0, math.pi / 4 } do -- the skirt
			local skirt = V3(9.6, 0.9, 9.6) * s * (if n == 1 then 1 else 0.985)
			block(m, "Skirt", skirt, cf * CFrame.new(0, -3.1 * s, 0) * CFrame.Angles(0, turn, 0), tint).Transparency =
				0.35
		end
		for k = 0, 3 do -- tentacles that taper and wave
			local b = k * math.pi / 2 + 0.4
			local last = V3(math.cos(b) * 3.6, -3.4, math.sin(b) * 3.6)
			for j = 1, 5 do
				local wave = math.sin(j * 1.25 + k * 1.7) * 1.1
				local reach = 3.6 - j * 0.35
				local next = V3(
					math.cos(b) * reach - math.sin(b) * wave,
					-3.4 - j * 3.1,
					math.sin(b) * reach + math.cos(b) * wave
				)
				bone(m, "Tentacle", at + last * s, at + next * s, (1.15 - 0.19 * j) * s, tint, 1.08)
				last = next
			end
		end
		for _, d in m:GetChildren() do
			if d.Name == "Tentacle" then
				skin(d :: BasePart, tint).Transparency = 0.25
			end
		end
		m.WorldPivot = cf
		Kit.tag(m, "Hover", hover)
		return core
	end

	-- The crowned slime on its own lily pad; `cf` is the pad's middle on the water, and it looks to -Z.
	function Art.slime(parent: Instance, cf: CFrame)
		local pad = Kit.column(parent, "SlimePad", cf.Position - V3(0, 0.3, 0), 0.8, 24, "HPaper", false)
		skin(pad, Color3.fromRGB(58, 128, 78))
		local m = Site.model(parent, "CrownedSlime")
		round(m, "Body", V3(16, 12.5, 15), cf * CFrame.new(0, 5.2, 0), Color3.fromRGB(120, 214, 96)).Transparency = 0.12
		for _, s in { -1, 1 } do
			local eye = Kit.column(m, "Eye", Vector3.zero, 1, 2.5, "HPaper", false)
			eye.CFrame = cf * CFrame.new(s * 3, 6, -6.7) * CFrame.Angles(0, math.pi / 2 - s * 0.35, 0)
			skin(eye, DARK)
			block(m, "Glint", V3(0.7, 0.7, 0.3), cf * CFrame.new(s * 3 + 0.5, 6.6, -7.3), Color3.new(1, 1, 1))
		end
		block(m, "Mouth", V3(1.9, 0.4, 0.5), cf * CFrame.new(0, 4.4, -7.3), DARK)
		local crown = cf * CFrame.new(0.6, 11.6, 0.4) * CFrame.Angles(0.06, 0, -0.1)
		block(m, "Crown", V3(5.6, 1.8, 5.6), crown, GOLD)
		block(m, "Crown", V3(5.6, 1.8, 5.6) * 0.985, crown * CFrame.Angles(0, math.pi / 4, 0), GOLD)
		for k = 0, 5 do
			local tip = crown
				* CFrame.Angles(0, k * math.pi / 3, 0)
				* CFrame.new(2.7, 1.5, 0)
				* CFrame.Angles(math.pi / 4, 0, 0)
			block(m, "Crown", V3(0.7, 2, 2), tip, GOLD)
		end
		m.WorldPivot = cf
		Kit.tag(m, "Hover", { HoverAmp = 0.4, HoverPeriod = 2.6 })
	end

	return Art
end
