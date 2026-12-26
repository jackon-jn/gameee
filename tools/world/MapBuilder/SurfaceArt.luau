--!strict
-- Anime pass on the special surface places: adds the shapes the greybox lacks (silhouettes, frames, close-up finds)
-- and moves nothing that is there. Each place gets one folder `SpecialArt` inside its own folder, cleared on each run,
-- so a step can run again. Run after the place's own builder and after the road steps (its ground is raycast):
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("SurfaceArt", "Noctis")   one place
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("SurfaceArt", "check")    PASS or FAIL for each place
-- Everything is a flat painted colour in three values (dark foot, body, light cap): no photo textures. The shapes come
-- from a sine roll, not from Random, so a second run and a run outside Studio draw the same picture.
type Colours = { [string]: Color3 }
type Place = { path: { string }, seed: number, draw: () -> (), own: boolean? }

local SMOOTH = Enum.Material.SmoothPlastic
local rgb = Color3.fromRGB
local v3 = Vector3.new
local REPLACED = "SurfaceArtReplaced" -- in ServerStorage: the greybox pieces the art stands in for

-- a colour in another value: 0.75 is the dark foot, 1.12 the light cap
local function tone(color: Color3, k: number): Color3
	return Color3.new(math.min(color.R * k, 0.95), math.min(color.G * k, 0.95), math.min(color.B * k, 0.95))
end

return function(Kit: any, only: string?): string
	local CapitalParts = (require :: any)(script.Parent.CapitalParts)
	local Hearth = (require :: any)(script.Parent.Hearth)
	local GlowConfig = Kit.shared("GlowConfig")
	local GLOW: Color3 = GlowConfig.NIGHT_LAMP
	local SHADOW_MIN: number = Kit.shared("VisualDirection").SHADOW_MIN_SIZE
	local kits = { "GameeeKit", "FoliageKit", "HubHeroKit" }
	local ServerStorage = game:GetService("ServerStorage")

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(v3(x, 900, z), v3(0, -1400, 0), params)
		assert(hit, `SurfaceArt: no terrain at {x}, {z}`)
		return hit.Position.Y
	end
	-- the lowest ground under a round foot, less a little: what stands on it never shows daylight under an edge
	local function foot(x: number, z: number, radius: number): number
		local low = ground(x, z)
		for i = 0, 7 do
			local a = i * math.pi / 4
			low = math.min(low, ground(x + radius * math.cos(a), z + radius * math.sin(a)))
		end
		return low - 0.6
	end

	-- the pen: every shape goes into `home`
	local home: Instance = workspace
	local site: any = workspace -- the folder of the place being drawn
	local seed, rolls = 0, 0
	local function roll(low: number, high: number): number
		rolls += 1
		return low + (math.sin(rolls * 12.9898 + seed) * 43758.5453) % 1 * (high - low)
	end
	local function paint(p: BasePart, name: string, cf: CFrame, color: Color3, hit: boolean?): any
		local s = p.Size
		p.Name, p.CFrame, p.Color, p.Anchored = name, cf, color, true
		p.Material, p.MaterialVariant = SMOOTH, ""
		p.CanCollide, p.CanTouch, p.CanQuery = hit == true, false, hit == true
		p.CastShadow = math.max(s.X, s.Y, s.Z) >= SHADOW_MIN
		p.Parent = home
		return p
	end
	local function block(name: string, size: Vector3, cf: CFrame, color: Color3, hit: boolean?): Part
		local p = Instance.new("Part")
		p.Size = size
		return paint(p, name, cf, color, hit)
	end
	-- high at its +Z end
	local function slope(name: string, size: Vector3, cf: CFrame, color: Color3, hit: boolean?): BasePart
		local p = Instance.new("WedgePart")
		p.Size = size
		return paint(p, name, cf, color, hit)
	end
	-- a round of `width` along the Y of `cf`
	local function drum(name: string, height: number, width: number, cf: CFrame, color: Color3, hit: boolean?): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = v3(height, width, width)
		return paint(p, name, cf * CFrame.Angles(0, 0, math.pi / 2), color, hit)
	end
	-- a pointed roof on the frame `eaves`
	local function peak(name: string, eaves: CFrame, across: number, high: number, color: Color3)
		for _, p in CapitalParts.spire(home, name, eaves, across, high) do
			paint(p, name, p.CFrame, color)
		end
	end
	-- a kit model on the frame `at` (its foot), painted by the names of its parts; an unnamed part is left out
	local function piece(model: string, at: CFrame, scale: number, colours: Colours, hit: boolean?): { BasePart }
		local source: any
		for _, kit in kits do
			local found = ServerStorage:FindFirstChild(kit)
			source = source or (found and found:FindFirstChild(model))
		end
		assert(source, `SurfaceArt: no kit model {model}`)
		local box, size = source:GetBoundingBox()
		local base = CFrame.new(box.Position - v3(0, size.Y / 2, 0))
		local out = {}
		for _, d in source:GetDescendants() do
			local color = colours[d.Name]
			if d:IsA("BasePart") and color then
				local p = d:Clone()
				local rel = base:Inverse() * d.CFrame
				p.Size = d.Size * scale
				paint(p, `{model}_{d.Name}`, at * CFrame.new(rel.Position * scale) * rel.Rotation, color, hit)
				table.insert(out, p)
			end
		end
		return out
	end
	-- a hewn rock of any size: one kit boulder pulled to it, so no two and no face is square
	local stone: BasePart = (ServerStorage :: any).GameeeKit.Boulder_C:FindFirstChildWhichIsA("MeshPart", true)
	local function rock(size: Vector3, cf: CFrame, color: Color3, hit: boolean?): BasePart
		local p = stone:Clone()
		p:ClearAllChildren()
		p.Size = size
		return paint(p, "Boulder_C_Rock", cf, color, hit)
	end
	-- a rock standing in the ground, a quarter of it below
	local function boulder(x: number, z: number, size: Vector3, color: Color3, lean: number?, hit: boolean?): BasePart
		local y = foot(x, z, math.min(size.X, size.Z) * 0.4) + size.Y * 0.3
		return rock(size, CFrame.new(x, y, z) * CFrame.Angles(lean or 0, roll(0, 6.28), (lean or 0) * 0.6), color, hit)
	end
	-- a small lamp body: cloth-dim by day, lit at night (tag NightGlow); `range` adds its light
	local function glow(name: string, size: Vector3, cf: CFrame, range: number?): Part
		local p = block(name, size, cf, rgb(224, 172, 104))
		Kit.tag(p, "NightGlow", { GlowColor = GLOW })
		if range then
			Kit.light(p, GLOW, range, 1.2)
		end
		return p
	end
	-- names for what is seen past the streaming radius: a Persistent model with the skyline's flat copy
	local function far(name: string, draw: () -> ())
		local back, model = home, Instance.new("Model")
		model.Name = name
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		model:AddTag("Skyline")
		model.Parent = home
		home = model
		draw()
		home = back
	end

	-- Noctis Dominion -----------------------------------------------------------------------------------------------
	local NIGHT, SLATE, MIST = rgb(58, 56, 66), rgb(92, 84, 112), rgb(118, 114, 144)
	local IRON, DEADWOOD = rgb(40, 38, 46), rgb(66, 58, 70)
	-- a needle tower, 6 to 8 times as high as wide: foot, two shafts, courses, steep roof; `near` adds the corner piers
	-- and the lancet windows, `broken` leaves the upper shaft open and jagged
	local function needle(at: CFrame, w: number, h: number, body: Color3, roof: Color3, near: boolean, broken: boolean?)
		block("TowerFoot", v3(w * 1.36, h * 0.07, w * 1.36), at * CFrame.new(0, h * 0.035, 0), tone(body, 0.75), near)
		block("TowerShaft", v3(w, h * 0.44, w), at * CFrame.new(0, h * 0.22, 0), body, near)
		block("TowerCourse", v3(w * 1.16, h * 0.014, w * 1.16), at * CFrame.new(0, h * 0.44, 0), tone(body, 1.4))
		if broken then
			for i, cut in { { 0.2, 0.5 }, { 0.11, 0.3 }, { 0.24, 0.2 } } do
				local side = at * CFrame.new(0, h * (0.44 + cut[1] / 2), 0) * CFrame.Angles(0, i * math.pi / 2, 0)
				slope("TowerBreak", v3(w * 0.22, h * cut[1], w * 0.84), side * CFrame.new(w * 0.36, 0, 0), body)
			end
		else
			block("TowerShaft", v3(w * 0.78, h * 0.18, w * 0.78), at * CFrame.new(0, h * 0.53, 0), tone(body, 1.1))
			block("TowerCourse", v3(w * 0.96, h * 0.014, w * 0.96), at * CFrame.new(0, h * 0.62, 0), tone(body, 1.4))
			peak("TowerRoof", at * CFrame.new(0, h * 0.627, 0), w * 0.94, h * 0.373, roof)
		end
		if not near then
			return
		end
		for i = 0, 3 do
			local tall = h * (0.36 + 0.07 * (i % 2))
			local corner = at * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(w * 0.52, 0, w * 0.52)
			block("TowerPier", v3(w * 0.24, tall, w * 0.24), corner * CFrame.new(0, tall / 2, 0), tone(body, 0.86))
			local point = corner * CFrame.new(0, tall + h * 0.05, 0) * CFrame.Angles(0, math.pi, 0)
			slope("PierPoint", v3(w * 0.24, h * 0.1, w * 0.24), point, tone(roof, 0.86))
		end
		for i = 0, 1 do
			local face = at * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, h * 0.34, w * 0.5)
			glow("TowerWindow", v3(w * 0.2, h * 0.09, 0.4), face)
			block("WindowHood", v3(w * 0.32, h * 0.012, 1), face * CFrame.new(0, h * 0.052, 0), tone(body, 1.4))
		end
	end
	local function noctis()
		-- the entrance: two needles beside the ramp's foot and a pointed arch that frames the cathedral; its tip is gone
		for i, side in { -1, 1 } do
			local x, z = -2584, 424 + side * 29
			needle(CFrame.new(x, foot(x, z, 8), z), 11, if i == 1 then 92 else 80, NIGHT, SLATE, true)
		end
		local gate = CFrame.new(-2584, ground(-2584, 424) + 30, 424) * CFrame.Angles(0, math.pi / 2, 0)
		for _, side in { -1, 1 } do
			for i = 0, if side == 1 then 2 else 3 do
				local a = math.rad(7.5 + 15 * i)
				local at = gate * CFrame.new(side * (46 * math.cos(a) - 23), 46 * math.sin(a), 0)
				local arc = at * CFrame.Angles(0, 0, side * a)
				block("ArchRib", v3(3.4, 12.6, 3.6), arc, tone(NIGHT, 1.1))
				local hook = arc * CFrame.new(side * 2.6, 0, 0) * CFrame.Angles(0, side * math.pi / 2, 0)
				slope("ArchHook", v3(1.4, 3.4, 2.2), hook, IRON)
			end
		end

		-- the find beside the way: the last wall of an older church with most of its rose window
		local wall = CFrame.new(-2668, ground(-2668, 520), 520) * CFrame.Angles(0, math.pi / 2 + 0.25, 0)
		block("ChurchWall", v3(34, 11, 5), wall * CFrame.new(0, 4.5, 0), tone(NIGHT, 0.95), true)
		block("ChurchSill", v3(36, 1.2, 6.4), wall * CFrame.new(0, 10, 0), tone(NIGHT, 1.5))
		slope("ChurchWall", v3(5, 24, 10), wall * CFrame.new(-14, 22, 0) * CFrame.Angles(0, -math.pi / 2, 0), NIGHT)
		slope("ChurchWall", v3(5, 9, 8), wall * CFrame.new(14, 14.5, 0) * CFrame.Angles(0, math.pi / 2, 0), NIGHT)
		local rose = wall * CFrame.new(0, 23, 0)
		for i = 0, 9 do
			local arc = rose * CFrame.Angles(0, 0, i * math.pi / 5)
			if i ~= 1 and i ~= 2 then
				block("RoseRing", v3(2.6, 7.6, 3.4), arc * CFrame.new(11, 0, 0), tone(NIGHT, 1.25))
			end
			if i % 2 == 0 and i ~= 2 then
				block("RoseSpoke", v3(9, 0.9, 1.2), arc * CFrame.new(5.6, 0, 0), IRON)
			end
		end
		drum("RoseHeart", 1.8, 4, rose * CFrame.Angles(math.pi / 2, 0, 0), SLATE)
		for _, shard in { { -2648, 540, 0.4 }, { -2650, 502, 1.7 } } do
			local at = CFrame.new(shard[1], ground(shard[1], shard[2]) + 1, shard[2]) * CFrame.Angles(0, shard[3], 0.12)
			block("RoseRing", v3(2.6, 3.4, 7.6), at, tone(NIGHT, 1.25))
		end

		-- three depths of needles: dark and detailed beside the ramp, then mist-coloured ones behind it all
		for i, t in
			{ { -2700, 326, 17, 132 }, { -2648, 254, 12, 84 }, { -2716, 566, 19, 148 }, { -2768, 668, 15, 112 } }
		do
			local at = CFrame.new(t[1], foot(t[1], t[2], t[3] * 0.7), t[2]) * CFrame.Angles(0, roll(-0.3, 0.3), 0)
			needle(at, t[3], t[4], tone(NIGHT, roll(0.95, 1.2)), SLATE, true, i == 2)
		end
		far("NoctisNeedles", function()
			for _, t in
				{
					{ -3236, 96, 22, 158 },
					{ -3262, 176, 32, 244 },
					{ -3290, 246, 24, 180 },
					{ -3304, 620, 26, 198 },
					{ -3262, 694, 35, 268 },
					{ -3226, 774, 21, 150 },
				}
			do
				local at = CFrame.new(t[1], foot(t[1], t[2], t[3] * 0.7), t[2]) * CFrame.Angles(0, roll(-0.5, 0.5), 0)
				needle(at, t[3], t[4], MIST, tone(MIST, 0.86), false)
			end
		end)

		-- the rock the precinct stands on: organ-pipe columns of unlike height in groups, and piers 24 to 40 studs apart
		local cliff = rgb(86, 94, 112)
		local function pipes(x: number, z: number, along: Vector3, n: number)
			for i = 1, n do
				local p = v3(x, 0, z) + along * ((i - (n + 1) / 2) * 7.5) + v3(roll(-2, 2), 0, roll(-2, 2))
				local tall = roll(34, 60) * (if i % 2 == 0 then 1.25 else 1)
				local lean = CFrame.Angles(roll(-0.05, 0.05), roll(0, 6.28), roll(-0.05, 0.05))
				local size = v3(roll(10, 14), tall, roll(9, 12))
				rock(size, CFrame.new(p.X, foot(p.X, p.Z, 5) + tall * 0.36, p.Z) * lean, tone(cliff, roll(0.72, 1.08)))
			end
		end
		local X, Z = Vector3.xAxis, Vector3.zAxis
		for _, g in { { 316, 4 }, { 372, 3 }, { 476, 3 }, { 532, 5 }, { 592, 3 } } do
			pipes(-2846, g[1], Z, g[2])
		end
		for _, g in { { -2884, 4 }, { -2952, 3 }, { -3020, 5 }, { -3104, 4 }, { -3172, 3 } } do
			pipes(g[1], 616, X, g[2])
		end
		for _, g in { { -2876, 3 }, { -2934, 4 }, { -3108, 5 }, { -3180, 3 } } do
			pipes(g[1], 288, X, g[2])
		end
		for _, p in { { -2846, 344 }, { -2844, 396 }, { -2844, 452 }, { -2846, 502 }, { -2846, 564 } } do
			local base = foot(p[1], p[2], 6)
			local at = CFrame.new(p[1], base, p[2]) * CFrame.Angles(0, -math.pi / 2, 0)
			block("PlinthPier", v3(8, 30, 14), at * CFrame.new(0, 15, 0), tone(NIGHT, 0.9))
			slope("PlinthPier", v3(8, 12, 14), at * CFrame.new(0, 36, 0), tone(NIGHT, 1.15))
			block("PierCourse", v3(9, 1.2, 15), at * CFrame.new(0, 29.6, 0), tone(NIGHT, 1.5))
		end

		-- the way in: lamps on alternate sides, 24 to 40 studs apart; every second one throws light
		for i, l in
			{
				{ -2562, 402 },
				{ -2536, 436 },
				{ -2508, 392 },
				{ -2476, 440 },
				{ -2446, 390 },
				{ -2410, 438 },
			}
		do
			local x, z = l[1], l[2]
			local at = CFrame.new(x, foot(x, z, 1.5), z)
				* CFrame.Angles(0, if z > 415 then math.pi / 2 else -math.pi / 2, 0)
			block("LampFoot", v3(2.6, 2.4, 2.6), at * CFrame.new(0, 1.2, 0), tone(NIGHT, 0.8), true)
			block("LampPost", v3(0.8, 13, 0.8), at * CFrame.new(0, 7.5, 0), IRON, true)
			block("LampArm", v3(3.4, 0.6, 0.6), at * CFrame.new(1.4, 13.2, 0), IRON)
			glow("LampGlass", v3(1.5, 2.2, 1.5), at * CFrame.new(2.6, 11.6, 0), if i % 2 == 1 then 26 else nil)
			block("LampCap", v3(2.2, 0.7, 2.2), at * CFrame.new(2.6, 13, 0), IRON)
		end
		-- the field of leaning markers, its broken iron fence and the bare trees
		for _, m in
			{
				{ -2640, 486 },
				{ -2622, 500 },
				{ -2606, 482 },
				{ -2590, 508 },
				{ -2574, 492 },
				{ -2628, 372 },
				{ -2608, 358 },
				{ -2588, 376 },
				{ -2570, 350 },
			}
		do
			local tall, wide = roll(6, 10), roll(3, 4.4)
			local lean = CFrame.Angles(roll(-0.18, 0.18), roll(-0.5, 0.5) + math.pi / 2, roll(-0.16, 0.16))
			local at = CFrame.new(m[1], ground(m[1], m[2]) - 1.2, m[2]) * lean
			local color = tone(rgb(104, 100, 116), roll(0.8, 1.15))
			block("Marker", v3(wide, tall, 1.3), at * CFrame.new(0, tall / 2, 0), color)
			for _, side in { -1, 1 } do
				local half = at * CFrame.new(side * wide / 4, tall + wide * 0.3, 0)
				local turn = CFrame.Angles(0, side * -math.pi / 2, 0)
				slope("MarkerHead", v3(1.3, wide * 0.6, wide / 2), half * turn, tone(color, 1.12))
			end
		end
		for _, f in
			{ { -2636, 462, 0 }, { -2608, 464, 0.12 }, { -2622, 390, 0 }, { -2594, 392, -0.1 }, { -2566, 528, 1.4 } }
		do
			local at = CFrame.new(f[1], ground(f[1], f[2]), f[2]) * CFrame.Angles(0, f[3], roll(-0.06, 0.06))
			for _, y in { 1.6, 4.8 } do
				block("FenceRail", v3(15, 0.4, 0.4), at * CFrame.new(0, y, 0), IRON)
			end
			for i = 0, 4 do
				local bar = at * CFrame.new(i * 3.4 - 6.8, 2.8, 0) * CFrame.Angles(0, 0, roll(-0.06, 0.06))
				block("FenceBar", v3(0.5, 7.4 + roll(-0.8, 0.8), 0.5), bar, IRON)
			end
		end
		for _, t in
			{
				{ -2528, 372, 1.5 },
				{ -2494, 466, 1.15 },
				{ -2690, 486, 1.35 },
				{ -2700, 372, 1.1 },
				{ -2596, 560, 0.9 },
			}
		do
			local at = CFrame.new(t[1], foot(t[1], t[2], 3), t[2]) * CFrame.Angles(roll(-0.06, 0.06), roll(0, 6.28), 0)
			piece("DeadTree_A", at, t[3], { Bark = DEADWOOD })
		end
	end

	-- Sunscar Plateau -----------------------------------------------------------------------------------------------
	local GOLD, OCHRE, RED = rgb(224, 184, 112), rgb(188, 116, 70), rgb(166, 86, 56)
	local CARVED, CLAY, SALT, ROPE = rgb(122, 70, 46), rgb(178, 98, 62), rgb(226, 210, 194), rgb(150, 122, 84)
	local function jar(x: number, z: number, s: number, color: Color3)
		local at = CFrame.new(x, ground(x, z) - 0.2, z) * CFrame.Angles(roll(-0.05, 0.05), 0, roll(-0.05, 0.05))
		drum("Jar", 2.6 * s, 2.3 * s, at * CFrame.new(0, 1.3 * s, 0), color)
		drum("Jar", 0.6 * s, 1.7 * s, at * CFrame.new(0, 2.8 * s, 0), tone(color, 0.8))
		drum("Jar", 0.5 * s, 1.3 * s, at * CFrame.new(0, 3.3 * s, 0), tone(color, 1.15))
	end
	local function basket(x: number, z: number, s: number)
		local at = CFrame.new(x, ground(x, z) - 0.1, z)
		drum("Basket", 1.6 * s, 2.4 * s, at * CFrame.new(0, 0.8 * s, 0), ROPE)
		drum("Dates", 0.4 * s, 2 * s, at * CFrame.new(0, 1.7 * s, 0), rgb(98, 52, 40))
	end
	local function saltStack(at: CFrame)
		for i, s in { { 0, 0, 0 }, { 3.1, 0, 0.3 }, { 1.4, 1.9, 0 }, { 0.6, 0, 2.6 } } do
			local turn = CFrame.new(s[1], s[2] + 0.95, s[3]) * CFrame.Angles(0, roll(-0.2, 0.2), 0)
			block("SaltBlock", v3(2.9, 1.9, 2.2), at * turn, tone(SALT, if i == 3 then 1.06 else 0.94))
		end
	end
	-- one course of worn rock: two boxes an eighth of a turn apart, so the outline is eight-sided
	local function course(name: string, size: Vector3, cf: CFrame, color: Color3)
		block(name, size, cf, color, true)
		block(
			name,
			v3(size.X * 0.8, size.Y * 0.94, size.Z * 0.8),
			cf * CFrame.Angles(0, math.pi / 4, 0),
			tone(color, 1.06)
		)
	end
	local function awning(at: CFrame, w: number, d: number, high: number, cloth: Color3)
		for i = 0, 3 do
			local sag = CFrame.new((i - 1.5) * w / 4, high - (if i == 0 or i == 3 then 0 else 0.7), 0)
			local tilt = CFrame.Angles(0.14, 0, if i == 0 then -0.18 elseif i == 3 then 0.18 else 0)
			block("AwningCloth", v3(w / 4 + 0.15, 0.25, d), at * sag * tilt, if i % 2 == 0 then cloth else SALT)
		end
		for _, side in { -1, 1 } do
			for _, back in { -1, 1 } do
				local post = CFrame.new(side * w * 0.48, high / 2, back * d * 0.44) * CFrame.Angles(0, 0, side * 0.05)
				block("AwningPost", v3(0.6, high + 0.8, 0.6), at * post, tone(CARVED, 0.8), true)
			end
		end
	end
	local function plateau()
		-- the oasis: what the stalls sell and store, close enough to look at
		for _, j in
			{
				{ 2981, 8, 1.3 },
				{ 2983.5, 10.5, 0.9 },
				{ 2979.5, 11, 0.7 },
				{ 2969, 45, 1.2 },
				{ 2966, 47, 0.8 },
				{ 2879, 85, 1.1 },
			}
		do
			jar(j[1], j[2], j[3], if j[3] > 1 then CLAY else OCHRE)
		end
		for _, b in { { 2977, 18, 1.2 }, { 2974, 20, 1 }, { 2958, 46, 1.1 }, { 2888, 86, 1.2 }, { 2891, 84.5, 0.9 } } do
			basket(b[1], b[2], b[3])
		end
		-- the seal's line: low carved stones, a stride apart, from the seal stone towards the needle
		for i = 1, 6 do
			local x, z = 2966 - i * 21, -12 - i * 26.5
			local high = 6.4 - i * 0.5
			local y = foot(x, z, 1.5)
			local at = CFrame.new(x, y + high / 2, z)
				* CFrame.Angles(roll(-0.09, 0.09), 2.47 + roll(-0.1, 0.1), roll(-0.1, 0.1))
			block("LineStone", v3(3, high, 1.8), at, tone(OCHRE, 0.9), true)
			slope(
				"LineStoneCap",
				v3(1.8, 1.4, 3),
				at * CFrame.new(0, high / 2 + 0.7, 0) * CFrame.Angles(0, math.pi / 2, 0),
				GOLD
			)
			block("LineMark", v3(1.5, 0.4, 2), at * CFrame.new(0, high * 0.22, 0), CARVED)
			block("LineMark", v3(0.4, high * 0.4, 2), at * CFrame.new(0, 0, 0), CARVED)
		end
		-- the east end: a wind-cut window of banded rock that frames the sea stacks on the way to the lookout
		local x, z = 3236, 96
		local at = CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, math.rad(74), 0)
		local bands = { RED, OCHRE, GOLD, rgb(212, 154, 88), RED, OCHRE }
		for _, leg in
			{
				{ -27, { { 21, 9 }, { 17, 8 }, { 12, 10 }, { 14, 7 }, { 11, 8 } } },
				{ 26, { { 15, 7 }, { 12, 10 }, { 9, 9 }, { 11, 7 }, { 10, 7 } } },
			}
		do
			local side = leg[1] :: number
			local low = foot(
				at.Position.X + math.cos(math.rad(74)) * side,
				at.Position.Z - math.sin(math.rad(74)) * side,
				9
			) - at.Position.Y
			for i, c in leg[2] :: any do
				local lean = side * -0.012 * i * i
				local cf = at
					* CFrame.new(side + lean, low + c[2] / 2, roll(-0.8, 0.8))
					* CFrame.Angles(0, roll(-0.3, 0.3), 0)
				course("WindGateRock", v3(c[1], c[2] + 0.3, c[1] * 0.8), cf, bands[i])
				low += c[2]
			end
		end
		for i, s in
			{
				{ -21, 40, 20, 8, 0.34 },
				{ -7, 45, 20, 8, 0.12 },
				{ 8, 45.5, 19, 7, -0.1 },
				{ 20, 41, 17, 8, -0.36 },
				{ -5, 50, 23, 6, 0.05 },
			}
		do
			local cf = at
				* CFrame.new(s[1], s[2], roll(-0.6, 0.6))
				* CFrame.Angles(roll(-0.05, 0.05), roll(-0.08, 0.08), s[5])
			local color = bands[if i == 5 then 3 else i % 2 + 1]
			rock(v3(s[3] * 1.25, s[4] * 1.5, 15 - i * 0.5), cf, color, true)
			block(
				"WindGateRock",
				v3(s[3], s[4] * 0.5, 11 - i * 0.5),
				cf * CFrame.new(0, -s[4] * 0.3, 0),
				tone(color, 0.86)
			)
		end
		for _, r in
			{
				{ 3222, 66, 9 },
				{ 3245, 130, 7 },
				{ 3228, 134, 4 },
				{ 3231, 60, 5 },
				{ 3196, 40, 11 },
				{ 3281, 214, 9 },
				{ 3188, 170, 6 },
			}
		do
			boulder(
				r[1],
				r[2],
				v3(r[3] * 1.3, r[3], r[3] * 1.1),
				if r[3] > 6 then rgb(178, 106, 70) else GOLD,
				0.15,
				r[3] > 6
			)
		end
		-- the salt watch by the lookout: an awning, its load, and the rope pulley that brings it up the cliff
		awning(CFrame.new(3296, ground(3296, 188), 188) * CFrame.Angles(0, -0.5, 0), 15, 11, 9.4, RED)
		saltStack(CFrame.new(3294, ground(3294, 189) - 0.2, 189) * CFrame.Angles(0, 0.4, 0))
		saltStack(CFrame.new(3281, ground(3281, 182) - 0.2, 182) * CFrame.Angles(0, 1.1, 0))
		for _, j in { { 3301, 183, 1.3 }, { 3303.5, 185, 0.9 }, { 3290, 196, 1.1 } } do
			jar(j[1], j[2], j[3], CLAY)
		end
		basket(3300, 193, 1.2)
		local crane = CFrame.new(3344, ground(3344, 120) - 0.4, 120) * CFrame.Angles(0, math.pi / 2, 0)
		local wood = tone(CARVED, 0.85)
		for _, side in { -1, 1 } do
			block(
				"PulleyLeg",
				v3(1.1, 17, 1.1),
				crane * CFrame.new(side * 2.6, 8, 0) * CFrame.Angles(0, 0, side * 0.3),
				wood,
				true
			)
		end
		block("PulleyBeam", v3(1.2, 1.2, 24), crane * CFrame.new(0, 16, 3) * CFrame.Angles(0.12, 0, 0), wood)
		block("PulleyStay", v3(0.25, 0.25, 19), crane * CFrame.new(0, 8.4, -9.6) * CFrame.Angles(-1.05, 0, 0), ROPE)
		drum("PulleyWheel", 0.7, 3.4, crane * CFrame.new(0, 16.4, 13) * CFrame.Angles(0, 0, math.pi / 2), OCHRE)
		block("PulleyRope", v3(0.25, 9, 0.25), crane * CFrame.new(0, 11.6, 14.6), ROPE)
		block("PulleyLoad", v3(4, 0.4, 4), crane * CFrame.new(0, 7, 14.6), wood)
		saltStack(crane * CFrame.new(-1.4, 7.1, 14))
		-- the salt sled at the pan's road side
		local sx, sz = 2530, -590
		local sled = CFrame.new(sx, foot(sx, sz, 5) + 0.7, sz) * CFrame.Angles(0, 0.7, 0)
		for _, side in { -1, 1 } do
			block("SledRunner", v3(0.6, 0.8, 11), sled * CFrame.new(side * 2.4, 0.4, 0), wood)
			block(
				"SledRunner",
				v3(0.6, 0.8, 3),
				sled * CFrame.new(side * 2.4, 1.1, 6.4) * CFrame.Angles(-0.6, 0, 0),
				wood
			)
		end
		block("SledBed", v3(6, 0.5, 10), sled * CFrame.new(0, 1.1, 0), OCHRE)
		saltStack(sled * CFrame.new(-1.4, 1.3, -2.4))
		saltStack(sled * CFrame.new(-1.4, 1.3, 1.6))
	end

	-- Northern snowfield --------------------------------------------------------------------------------------------
	local SNOW, ROCK = rgb(232, 238, 246), rgb(104, 108, 120)
	local TIMBER, PINE = rgb(96, 74, 66), rgb(62, 92, 86)
	local FLAGS = { rgb(176, 78, 64), rgb(214, 178, 96), rgb(92, 126, 152), rgb(226, 218, 200), rgb(104, 138, 112) }
	-- a rope of small flags from a to b, hanging `sag` in the middle
	local function flags(a: Vector3, b: Vector3, sag: number, count: number)
		local SPANS = 4
		local function along(t: number): Vector3
			return a:Lerp(b, t) - v3(0, sag * 4 * t * (1 - t), 0)
		end
		for i = 1, SPANS do
			local p, q = along((i - 1) / SPANS), along(i / SPANS)
			block("FlagRope", v3(0.18, 0.18, (q - p).Magnitude + 0.1), CFrame.lookAt((p + q) / 2, q), TIMBER)
		end
		for i = 1, count do
			local t = (i - 0.5) / count
			local p = along(t)
			local face = CFrame.lookAt(p, v3(b.X, p.Y, b.Z)) * CFrame.Angles(0, math.pi / 2, roll(-0.12, 0.12))
			block("Flag", v3(1.7, 2.1, 0.12), face * CFrame.new(0, -1.15, 0), FLAGS[i % #FLAGS + 1])
		end
	end
	-- a pine with snow on its upper sides: the same mesh again in white, lifted and narrower, so each skirt keeps
	-- a green hem
	local function snowPine(x: number, z: number, s: number)
		local at = CFrame.new(x, foot(x, z, 1.5), z) * CFrame.Angles(0, roll(0, 6.28), roll(-0.04, 0.04))
		piece("Pine_A", at, s, { Bark = TIMBER, Pine = PINE }, true)
		for _, snow in piece("Pine_A", at * CFrame.new(0, 1.8 * s, 0), s, { Pine = SNOW }) do
			snow.Size *= v3(0.88, 1, 0.88)
		end
	end
	local function cairn(x: number, z: number, s: number, n: number): Vector3
		local y = foot(x, z, 3 * s)
		for i = 1, n do
			local k = 1 - (i - 1) / (n + 0.6)
			local size = v3(9 * k * s, (5.4 * k + 1) * s, 8 * k * s)
			rock(
				size,
				CFrame.new(x + roll(-0.3, 0.3), y + size.Y * 0.44, z) * CFrame.Angles(0, i * 1.9, 0),
				tone(ROCK, 0.8 + i * 0.09),
				i < 3
			)
			y += size.Y * 0.74
		end
		rock(v3(4, 1.5, 3.8) * s * (2 / n + 0.3), CFrame.new(x, y + 0.5 * s, z), SNOW)
		return v3(x, y, z)
	end
	-- a snow hut: stone plinth, low timber walls, a steep roof with snow on it, a dark door and small warm windows
	local function hut(x: number, z: number, yaw: number, w: number, d: number): CFrame
		local WALL, OVER, PITCH = 7.6, 3, math.rad(57)
		local low, high = foot(x, z, math.max(w, d) * 0.6), ground(x, z)
		for i = 0, 7 do
			local a = i * math.pi / 4
			high = math.max(high, ground(x + w * 0.5 * math.cos(a), z + d * 0.5 * math.sin(a)))
		end
		local floor = CFrame.new(x, high, z) * CFrame.Angles(0, yaw, 0)
		local tall = high - low + 0.8
		block("HutPlinth", v3(w + 2.4, tall, d + 2.4), floor * CFrame.new(0, 0.8 - tall / 2, 0), tone(ROCK, 0.85), true)
		block("HutWall", v3(w, WALL, d), floor * CFrame.new(0, WALL / 2 + 0.6, 0), TIMBER, true)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				block(
					"HutPost",
					v3(1.2, WALL + 0.6, 1.2),
					floor * CFrame.new(sx * w / 2, WALL / 2 + 0.7, sz * d / 2),
					tone(TIMBER, 0.72)
				)
			end
			block(
				"HutBeam",
				v3(0.5, 0.8, d + 1),
				floor * CFrame.new(sx * (w / 2 + 0.1), WALL * 0.52, 0),
				tone(TIMBER, 1.25)
			)
		end
		local eaves = WALL + 0.6
		local rise = w / 2 * math.tan(PITCH)
		for _, sz in { -1, 1 } do
			for _, sx in { -1, 1 } do
				local gable = floor
					* CFrame.new(sx * w / 4, eaves + rise / 2, sz * (d / 2 - 0.4))
					* CFrame.Angles(0, -sx * math.pi / 2, 0)
				slope("HutGable", v3(0.8, rise, w / 2), gable, tone(TIMBER, 1.12))
			end
			-- the crossed barge boards
			for _, sx in { -1, 1 } do
				local long = (w / 2 + OVER + 1.6) / math.cos(PITCH)
				local mid = CFrame.new(
					sx * (w / 2 + OVER - 1.6) / 2,
					eaves + rise - (w / 2 + OVER - 1.6) / 2 * math.tan(PITCH),
					sz * (d / 2 + 2.6)
				)
				block("HutBarge", v3(long, 1, 0.5), floor * mid * CFrame.Angles(0, 0, -sx * PITCH), tone(TIMBER, 1.3))
			end
		end
		for _, sx in { -1, 1 } do
			local reach = w / 2 + OVER
			local long = reach / math.cos(PITCH)
			local mid = CFrame.new(sx * reach / 2, eaves + rise - reach / 2 * math.tan(PITCH), 0)
				* CFrame.Angles(0, 0, -sx * PITCH)
			block("HutRoof", v3(long, 0.7, d + 5), floor * mid * CFrame.new(0, 0.4, 0), tone(TIMBER, 0.7), true)
			-- the snow lies in three lengths of unlike reach, so its lower edge is uneven
			for i = -1, 1 do
				local cover = long * roll(0.74, 0.96)
				local lie = CFrame.new(-sx * (long - cover) / 2, 1.3, i * (d + 4.4) / 3)
				block(
					"HutSnow",
					v3(cover, roll(1, 1.5), (d + 4.4) / 3 + 0.1),
					floor * mid * lie,
					if i == 0 then SNOW else tone(SNOW, 0.97)
				)
			end
		end
		block(
			"HutRidge",
			v3(1.9, 1.1, d + 5.2),
			floor * CFrame.new(0, eaves + rise + 1.6, 0) * CFrame.Angles(0, 0, 0),
			SNOW
		)
		local front = floor * CFrame.new(0, 0, d / 2)
		block("HutDoorFrame", v3(4.8, 6.6, 0.5), front * CFrame.new(-w * 0.18, 3.8, 0.15), tone(TIMBER, 1.35))
		block("HutDoor", v3(3.6, 5.8, 0.5), front * CFrame.new(-w * 0.18, 3.5, 0.3), tone(TIMBER, 0.55))
		block("HutStep", v3(6, 0.7, 2.6), front * CFrame.new(-w * 0.18, 0.2, 2), ROCK, true)
		glow("HutWindow", v3(1.8, 2, 0.4), front * CFrame.new(w * 0.27, 4.6, 0.1))
		glow("HutWindow", v3(1.5, 1.9, 0.4), front * CFrame.new(0, eaves + rise * 0.34, -0.1))
		glow("HutWindow", v3(0.4, 1.8, 1.8), floor * CFrame.new(w / 2, 4.6, 0))
		local stack = floor * CFrame.new(-w * 0.24, eaves + rise * 0.72 + 1.2, -d * 0.2)
		block("HutChimney", v3(2.4, rise * 0.9, 2.4), stack, ROCK)
		block("HutChimneySnow", v3(2.9, 0.8, 2.9), stack * CFrame.new(0, rise * 0.45 + 0.2, 0), SNOW)
		return floor
	end
	-- the hollow lies under the snow line, so its bare rock gets a patch of snow with a ragged edge: material only, box
	-- (-1032, 276, -3388) to (-792, 428, -3148). The ground as it was is kept once in ServerStorage; mode "undo" puts it back
	local PATCH_MIN, PATCH_MAX = v3(-1032, 276, -3388), v3(-792, 428, -3148)
	local PATCH_KEPT = "SurfaceArtSnowGround"
	local function snowGround()
		local terrain = workspace.Terrain
		local region = Region3.new(PATCH_MIN, PATCH_MAX)
		if not ServerStorage:FindFirstChild(PATCH_KEPT) then
			local low, high = PATCH_MIN / 4, PATCH_MAX / 4 - v3(1, 1, 1)
			local kept = terrain:CopyRegion(
				Region3int16.new(Vector3int16.new(low.X, low.Y, low.Z), Vector3int16.new(high.X, high.Y, high.Z))
			)
			kept.Name, kept.Parent = PATCH_KEPT, ServerStorage
		end
		local channels = terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy" })
		local mats, occ = channels.SolidMaterial, channels.SolidOccupancy
		for i = 1, #mats do
			for k = 1, #mats[1][1] do
				local x, z = PATCH_MIN.X + (i - 0.5) * 4, PATCH_MIN.Z + (k - 0.5) * 4
				local far2 = (x + 912) ^ 2 + (z + 3268) ^ 2
				local reach = 84 + 34 * math.noise(x / 26, z / 26, 4.7)
				local y = if far2 < reach ^ 2 then ground(x, z) else 0
				local steep = math.max(math.abs(ground(x + 4, z) - y), math.abs(ground(x, z + 4) - y)) / 4
				if y > 0 and steep < 1.5 then
					for j = 1, #mats[1] do
						if occ[i][j][k] > 0 and PATCH_MIN.Y + j * 4 > y - 6 then
							mats[i][j][k] = Enum.Material.Snow
						end
					end
				end
			end
		end
		terrain:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occ })
	end
	local function snowfield()
		snowGround()
		-- the camp in the hollow under the ridge: three huts round a fire bowl
		local main = hut(-908, -3291, 0.35, 15, 13)
		local store = hut(-938, -3264, 1.45, 11, 11)
		hut(-893, -3259, -0.75, 10, 10)
		-- the great cairn and its mast on the crest: the mark seen from the plains
		local top = Vector3.zero
		far("SnowMast", function()
			top = cairn(-867, -3279, 2.3, 6)
			block("Mast", v3(1.3, 34, 1.3), CFrame.new(top + v3(0, 13, 0)), TIMBER)
			for i, high in { 28, 21 } do
				block(
					"MastArm",
					v3(9 - i * 2, 0.8, 0.8),
					CFrame.new(top + v3(0, high, 0)) * CFrame.Angles(0, i, 0),
					TIMBER
				)
			end
			for i = 0, 3 do
				local color = FLAGS[i % #FLAGS + 1]
				block(
					"MastBanner",
					v3(0.25, 6 - i * 0.6, 4.6 - i * 0.7),
					CFrame.new(top + v3(0, 26 - i * 5.4, 2.8 - i * 0.35)) * CFrame.Angles(roll(-0.1, 0.1), 0, 0),
					color
				)
			end
		end)
		local mast = top + v3(0, 27, 0)
		flags(mast, (main * CFrame.new(0, 21.5, 7)).Position, 6, 9)
		flags(mast, v3(-893, ground(-893, -3259) + 19, -3259), 5, 8)
		flags((main * CFrame.new(0, 21.5, -6)).Position, (store * CFrame.new(0, 18, 4)).Position, 5, 9)
		-- the way up from the south, marked by poles with a red band above the snow
		for i, m in
			{ { -884, -3196 }, { -902, -3203 }, { -889, -3220 }, { -911, -3224 }, { -901, -3240 }, { -923, -3240 } }
		do
			local pole = CFrame.new(m[1], foot(m[1], m[2], 0.6), m[2])
				* CFrame.Angles(roll(-0.08, 0.08), 0, roll(-0.08, 0.08))
			block("MarkerPole", v3(0.7, 11, 0.7), pole * CFrame.new(0, 5.4, 0), TIMBER, true)
			block("MarkerBand", v3(0.95, 1.5, 0.95), pole * CFrame.new(0, 9, 0), FLAGS[1])
			rock(v3(2.6, 1, 2.6), pole * CFrame.new(0, 0.7, 0), SNOW)
			if i % 2 == 0 then
				block(
					"MarkerCloth",
					v3(2.4, 1.4, 0.12),
					pole * CFrame.new(1.4, 10, 0) * CFrame.Angles(0, 0, -0.15),
					FLAGS[2]
				)
			end
		end
		cairn(-877, -3207, 0.75, 4)
		cairn(-929, -3231, 0.9, 5)
		cairn(-958, -3290, 1.1, 5)
		-- the fire bowl, the sled and the wood pile: the things to look at up close
		local fx, fz = -914, -3269
		local bowl = CFrame.new(fx, foot(fx, fz, 2.5) + 0.4, fz)
		local hearth = piece(
			"Campfire_A",
			bowl,
			1.2,
			{ Ash = rgb(70, 64, 66), Rock = tone(ROCK, 0.9), Bark = tone(TIMBER, 0.8) }
		)[1]
		Hearth.flame(hearth, 1.6)
		for _, e in hearth:GetDescendants() do -- two emitters are enough for one fire; far ones may be switched off
			if e.Name == "Core" then
				e:Destroy()
			elseif e:IsA("ParticleEmitter") then
				e:AddTag("StandingFx")
			end
		end
		Kit.tag(Kit.light(hearth, GlowConfig.FLAME, 26, 1.1), "TorchFlicker")
		for i = 0, 3 do
			local a = i * 1.5 + 0.4
			local x, z = fx + 6.5 * math.cos(a), fz + 6.5 * math.sin(a)
			rock(
				v3(3.4, 2, 2.4),
				CFrame.new(x, foot(x, z, 1) + 1.1, z) * CFrame.Angles(0, -a, 0),
				if i % 2 == 0 then ROCK else tone(ROCK, 1.2),
				true
			)
		end
		local sx, sz = -924, -3256
		local sled = CFrame.new(sx, foot(sx, sz, 4) + 1, sz) * CFrame.Angles(0, 2.3, 0)
		for _, side in { -1, 1 } do
			block("SledRunner", v3(0.4, 0.6, 9), sled * CFrame.new(side * 1.7, 0.3, 0), tone(TIMBER, 1.4))
			block(
				"SledRunner",
				v3(0.4, 0.6, 2.6),
				sled * CFrame.new(side * 1.7, 1, 5.3) * CFrame.Angles(-0.7, 0, 0),
				tone(TIMBER, 1.4)
			)
			block("SledRail", v3(0.35, 0.35, 7), sled * CFrame.new(side * 1.8, 2.6, -0.6), TIMBER)
		end
		block("SledBed", v3(4.2, 0.4, 7.6), sled * CFrame.new(0, 1, -0.2), tone(TIMBER, 1.2))
		rock(v3(3.6, 2.6, 3.4), sled * CFrame.new(0, 2.3, -1.6), rgb(150, 126, 96))
		rock(v3(3, 2, 2.8), sled * CFrame.new(0.2, 2, 1.4), FLAGS[3])
		for i = 0, 5 do
			local log = main
				* CFrame.new(-9.6, 1 + math.floor(i / 3) * 1.25, -3.4 + (i % 3) * 1.4 + math.floor(i / 3) * 0.6)
			drum(
				"LogPile",
				6,
				1.3,
				log * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, 0, 0),
				if i % 2 == 0 then tone(TIMBER, 1.3) else TIMBER
			)
		end
		-- the wood that closes the hollow, tallest at the back
		for _, t in
			{
				{ -951, -3246, 0.8 },
				{ -962, -3262, 1.05 },
				{ -946, -3297, 0.95 },
				{ -930, -3310, 1.15 },
				{ -902, -3318, 1 },
				{ -884, -3303, 0.85 },
				{ -873, -3252, 0.75 },
				{ -934, -3218, 0.6 },
				{ -866, -3215, 0.65 },
			}
		do
			snowPine(t[1], t[2], t[3])
		end
		-- drifts against the plinths and boulders with snow on them: no wall ends in a straight line
		for _, s in
			{
				{ -897, -3300, 9 },
				{ -919, -3299, 8 },
				{ -944, -3272, 8 },
				{ -930, -3256, 6 },
				{ -886, -3265, 7 },
				{ -899, -3251, 6 },
				{ -926, -3245, 7 },
				{ -880, -3292, 11 },
				{ -953, -3280, 10 },
			}
		do
			local x, z, w = s[1], s[2], s[3]
			rock(
				v3(w * 1.5, w * 0.42, w),
				CFrame.new(x, foot(x, z, w * 0.4) + w * 0.12, z) * CFrame.Angles(0, roll(0, 3), 0),
				if w % 2 == 0 then SNOW else tone(SNOW, 0.94)
			)
		end
		for _, r in { { -876, -3240, 7 }, { -944, -3236, 6 }, { -889, -3281, 5 }, { -872, -3226, 5 } } do
			local stoneAt = boulder(r[1], r[2], v3(r[3] * 1.2, r[3], r[3]), tone(ROCK, 0.85), 0.1, true)
			rock(v3(r[3], r[3] * 0.4, r[3] * 0.85), stoneAt.CFrame + v3(0, r[3] * 0.38, 0), SNOW)
		end
	end

	-- The wild sites and ruins --------------------------------------------------------------------------------------
	local OLD, MOSS, IVY, CLOTH = rgb(168, 158, 138), rgb(118, 124, 102), rgb(98, 130, 62), rgb(142, 62, 58)
	-- the place's own greybox pieces of these names, also those slim_buildings moved into its "Slim" model
	local function pieces(names: string): { any }
		local found = {}
		for _, d in site:GetDescendants() do
			if d:IsA("BasePart") and string.match(d.Name, names) and not d:IsDescendantOf(home) then
				table.insert(found, d)
			end
		end
		return found
	end
	-- a greybox piece the art stands in for goes to ServerStorage; mode "undo" brings it back
	local function replace(names: string)
		local kept = Kit.folder(Kit.folder(ServerStorage, REPLACED), site.Name)
		local found = pieces(names)
		for _, d in found do
			assert(#d:GetTags() == 0, `SurfaceArt: {d.Name} carries a tag, it stays`)
		end
		if #found > 0 then
			for _, d in kept:GetChildren() do
				if string.match(d.Name, names) then
					d:Destroy() -- an older copy, from before the place's builder ran again
				end
			end
		end
		for _, d in found do
			d.Parent = kept
		end
	end
	-- a greybox piece that stays, in a painted colour
	local function repaint(names: string, color: Color3): { any }
		local found = pieces(names)
		for _, d in found do
			d.Material, d.MaterialVariant, d.Color = SMOOTH, "", color
		end
		assert(#found > 0, `SurfaceArt: no {names} in {site.Name}`)
		return found
	end
	-- WorldSites' own frame of a wild site: its centre at the arena's height, -Z toward the hub
	local function wild(): CFrame
		for _, s in Kit.shared("WorldLayout").WILD_SITES do
			if s.id == site.Name then
				local pad = site.Parent:GetAttribute(`{s.id}PadY`)
				local at = v3(s.at.X, pad or ground(s.at.X, s.at.Y), s.at.Y)
				return CFrame.lookAt(at, v3(0, at.Y, 0))
			end
		end
		error(`SurfaceArt: {site.Name} is no wild site`)
	end
	-- `at` moved straight down (or up) onto the lowest ground under a foot of `radius`
	local function seat(at: CFrame, radius: number): CFrame
		return at + v3(0, foot(at.X, at.Z, radius) - at.Y, 0)
	end

	-- a column on its base; a broken one ends in two splinters
	local function pillar(at: CFrame, h: number, w: number, color: Color3, whole: boolean?)
		drum("PillarBase", 2, w * 1.5, at * CFrame.new(0, 0.7, 0), tone(color, 0.7), true)
		drum("PillarShaft", h * 0.6, w, at * CFrame.new(0, h * 0.3, 0), tone(color, 0.9), true)
		drum("PillarShaft", h * 0.42, w * 0.9, at * CFrame.new(0, h * 0.79, 0), color, true)
		drum("PillarRing", 0.9, w * 1.14, at * CFrame.new(0, h * 0.6, 0), tone(color, 1.14))
		if whole then
			block("PillarCap", v3(w * 1.5, 1.8, w * 1.5), at * CFrame.new(0, h + 0.9, 0), tone(color, 1.12), true)
			return
		end
		local spin = roll(0, 6)
		for side = 0, 1 do
			local cut = at * CFrame.new(0, h + w * (0.44 - side * 0.2), 0) * CFrame.Angles(0, spin + side * 2.6, 0)
			slope("PillarBreak", v3(w * 0.6, w * (0.9 - side * 0.4), w * 0.62), cut * CFrame.new(0, 0, 0.3), color)
		end
	end
	-- a wall along X whose top falls in broken courses from `high` at -X to `low`, ivy on its front (-Z)
	local function ruinWall(at: CFrame, length: number, high: number, low: number, thick: number, color: Color3)
		local n = math.max(2, math.round(length / 6.5))
		local w = length / n
		for i = 1, n do
			local share = (i - 1) / (n - 1)
			local h = high + (low - high) * share ^ 0.8 + roll(-0.8, 0.8)
			local x = -length / 2 + (i - 0.5) * w
			block(
				"WallCourse",
				v3(w, h + 1, thick),
				at * CFrame.new(x, h / 2 - 0.5, 0),
				tone(color, roll(0.88, 1.02)),
				true
			)
			local rise = math.min((high - low) / n, 5) * roll(0.6, 1)
			local top = at * CFrame.new(x, h + rise / 2, 0) * CFrame.Angles(0, -math.pi / 2, 0)
			slope("WallBreak", v3(thick * 0.94, rise, w), top, tone(color, 1.1))
		end
		block("WallFoot", v3(length + 1.4, 2.6, thick + 1.8), at * CFrame.new(0, 0.6, 0), tone(color, 0.68), true)
		block(
			"WallString",
			v3(length * 0.62, 0.8, thick + 0.9),
			at * CFrame.new(-length * 0.19, low + 1, 0),
			tone(color, 1.16)
		)
		for i = 1, 2 do
			local x, y = roll(-0.42, 0.1) * length, roll(0.3, 0.7) * high
			rock(
				v3(roll(4, 7), high * 0.6, 1.5),
				at * CFrame.new(x, y, -thick / 2),
				tone(IVY, if i == 1 then 0.8 else 1.05)
			)
		end
	end
	-- uneven slabs round a round floor, so its edge never reads as one clean cut
	local function brokenRim(cx: number, cz: number, radius: number, top: number, n: number, color: Color3)
		for i = 1, n do
			local a = (i + roll(-0.3, 0.3)) / n * 2 * math.pi
			local r = radius + roll(-2, 3)
			local at = CFrame.new(cx + r * math.cos(a), top - 0.35 + roll(-0.1, 0.15), cz + r * math.sin(a))
			local tilt = CFrame.Angles(roll(-0.05, 0.05), -a + roll(-0.4, 0.4), roll(-0.05, 0.05))
			block("RimSlab", v3(roll(5, 11), 1.3, roll(5, 10)), at * tilt, tone(color, roll(0.78, 1.1)))
		end
	end
	-- a banner of torn cloth hanging down from `top`
	local function tornBanner(top: CFrame, w: number, h: number, color: Color3)
		block("Cloth", v3(w, h, 0.25), top * CFrame.new(0, -h / 2, 0), color)
		block("Cloth", v3(w * 0.5, h * 0.96, 0.3), top * CFrame.new(-w * 0.12, -h * 0.5, -0.05), tone(color, 1.16))
		for i, side in { -1, 1 } do
			local tail = top
				* CFrame.new(side * w / 4, -h - w * (0.2 + i * 0.12), 0)
				* CFrame.Angles(math.pi, side * math.pi / 2, 0)
			slope("Cloth", v3(0.25, w * (0.4 + i * 0.24), w / 2), tail, tone(color, 0.82))
		end
		block("ClothRod", v3(w + 1.6, 0.4, 0.5), top, tone(OLD, 0.45))
	end
	-- a matte crystal: a square prism under a point, on the frame of its foot
	local function shard(at: CFrame, w: number, h: number, color: Color3)
		block("Shard", v3(w, h * 0.72, w), at * CFrame.new(0, h * 0.36, 0), color)
		peak("Shard", at * CFrame.new(0, h * 0.72, 0), w, h * 0.28, tone(color, 1.24))
	end
	-- a root or horn in `n` pieces that bends by `bend` a piece and thins to `thin` of its first width
	local function limb(
		at: CFrame,
		n: number,
		long: number,
		wide: number,
		thin: number,
		bend: CFrame,
		color: Color3,
		hit: boolean?
	)
		for i = 1, n do
			local w = wide * (1 + (thin - 1) * (i - 1) / math.max(1, n - 1))
			block(
				"Limb",
				v3(w * 0.92, long * 1.1, w * 0.92),
				at * CFrame.new(0, long / 2, 0),
				tone(color, 0.8 + 0.3 * i / n),
				hit
			)
			at = at * CFrame.new(0, long, 0) * bend
		end
	end
	-- one bending length through `points` of the frame `at`, thinning from `wide` to `thin`: a root, a rope, a horn
	local function cord(at: CFrame, points: { Vector3 }, wide: number, thin: number, color: Color3, hit: boolean?)
		for i = 1, #points - 1 do
			local a, b = at * points[i], at * points[i + 1]
			local w = wide + (thin - wide) * (i - 1) / math.max(1, #points - 2)
			local along = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.pi / 2, 0, 0)
			drum("Cord", (b - a).Magnitude + w * 0.5, w, along, tone(color, 0.86 + 0.2 * (i % 2)), hit)
		end
	end
	-- the trap chests look like the good ones do: a barrel lid, iron bands
	local function trapChests()
		for _, chest in site:GetChildren() do
			if chest.Name == "TrapChest" then
				for _, d in chest:GetChildren() do
					if d:IsA("BasePart") then
						d.Material, d.MaterialVariant = SMOOTH, ""
						d.Color = if d.Name == "Lid" then rgb(124, 86, 56) else rgb(98, 68, 48)
					end
				end
				local lid = (chest :: any).Lid.CFrame
				drum(
					"ChestLid",
					5,
					3.5,
					lid * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
					rgb(124, 86, 56)
				)
				for _, x in { -1.7, 1.7 } do
					drum(
						"ChestBand",
						0.5,
						3.8,
						lid * CFrame.new(x, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
						rgb(58, 54, 58)
					)
					block("ChestBand", v3(0.5, 3, 3.7), lid * CFrame.new(x, -2.1, 0), rgb(58, 54, 58))
				end
				block("ChestLock", v3(1.1, 1.3, 0.4), lid * CFrame.new(0, -0.9, -1.9), rgb(156, 126, 74))
			end
		end
	end

	-- West trap ruin: a round court. Its columns fall in height round the ring like a stair, to half of a great arch.
	local function trapWest()
		local cx, cz = -790, -340
		local top = ground(cx, cz) + 0.4
		replace("^BrokenWall$")
		replace("^BrokenColumn$")
		replace("^Obelisk")
		repaint("^Floor$", rgb(126, 120, 108))
		trapChests()
		brokenRim(cx, cz, 59, top, 22, rgb(140, 132, 116))
		for i, ring in { { 92, 1.12 }, { 62, 0.94 }, { 30, 1.2 } } do
			drum("Paving", 0.16, ring[1], CFrame.new(cx, top + 0.08 * i - 0.04, cz), tone(rgb(138, 130, 114), ring[2]))
		end
		-- the way in is on the hub's side (east); the ring starts tall behind the chests and winds down past it
		for i = 0, 9 do
			local a = math.rad(200 + i * 31)
			local x, z = cx + 43 * math.cos(a), cz + 43 * math.sin(a)
			local h = 27 - i * 2.4
			pillar(CFrame.new(x, foot(x, z, 3) + 0.4, z), h, 4.6, tone(OLD, 1 - 0.02 * i), i < 3)
		end
		-- the arch behind it all: one leg whole, the crown broken off
		local arch = CFrame.new(cx - 51, foot(cx - 51, cz - 2, 8), cz - 2) * CFrame.Angles(0, math.pi / 2 + 0.2, 0)
		for _, side in { -1, 1 } do
			local tall = if side == -1 then 30 else 17
			block("ArchFoot", v3(11, 3, 11), arch * CFrame.new(side * 20, 1, 0), tone(OLD, 0.68), true)
			block("ArchLeg", v3(8, tall, 8), arch * CFrame.new(side * 20, tall / 2, 0), tone(OLD, 0.92), true)
		end
		slope("PillarBreak", v3(7.6, 7, 7.6), arch * CFrame.new(20, 20.4, 0) * CFrame.Angles(0, 0.6, 0), OLD)
		for i = 0, 5 do
			local a = math.rad(7 + 17 * i)
			local at = arch * CFrame.new(-21 * math.cos(a) + 1, 30 + 21 * math.sin(a), 0) * CFrame.Angles(0, 0, -a)
			block("ArchStone", v3(6.4, 7, 7), at, tone(OLD, 0.94 + 0.05 * i))
		end
		rock(v3(5, 20, 8.6), arch * CFrame.new(-21.5, 31, -2), tone(IVY, 0.85))
		rock(v3(11, 5, 8), arch * CFrame.new(-8, 51.5, 0), IVY)
		local fallen = arch * CFrame.new(6, 1.4, -11) * CFrame.Angles(0.2, 0.7, 0.1)
		block("ArchStone", v3(5, 5, 6.4), fallen, tone(OLD, 0.84), true)
		block(
			"ArchStone",
			v3(4.6, 4, 5),
			fallen * CFrame.new(-8, 0, 4) * CFrame.Angles(0.5, 0.6, 0),
			tone(OLD, 0.98),
			true
		)
		-- up close: violet stone that has grown through the floor behind the chests
		for _, s in
			{
				{ 0, -14, 3, 13, 0.1 },
				{ -4, -12, 2.2, 8, -0.4 },
				{ 4.4, -13, 2.4, 9.5, 0.42 },
				{ 1.4, -10.6, 1.4, 4.6, 0.5 },
				{ -2, -17, 2, 7, -0.2 },
			}
		do
			local at = CFrame.new(cx + s[1], top - 0.8, cz + s[2]) * CFrame.Angles(-s[5] * 0.5, s[1], -s[5])
			shard(at, s[3], s[4], tone(rgb(118, 96, 152), roll(0.8, 1.1)))
		end
		local heart =
			block("ShardGlow", v3(1.2, 1.2, 1.2), CFrame.new(cx + 0.6, top + 0.8, cz - 11.4), rgb(176, 140, 214))
		Kit.light(heart, rgb(178, 132, 226), 22, 1.4)
		for _, r in { { 26, 30, 5 }, { -30, 26, 6 }, { 34, -30, 4 }, { -24, -40, 5 } } do
			rock(
				v3(r[3] * 2.2, 0.9, r[3] * 1.8),
				CFrame.new(cx + r[1], top + 0.1, cz + r[2]),
				tone(MOSS, roll(0.9, 1.1))
			)
		end
	end

	-- East trap ruin: a square keep. Two walls and a split corner tower; a row of piers has toppled into the next.
	local function trapEast()
		local cx, cz = 1000, 333
		local top = ground(cx, cz) + 0.4
		replace("^BrokenWall$")
		replace("^BrokenColumn$")
		replace("^Obelisk")
		repaint("^Floor$", rgb(118, 108, 100))
		trapChests()
		local STONE = rgb(158, 142, 124)
		brokenRim(cx, cz, 59, top, 22, tone(STONE, 0.88))
		-- the frame of the keep: -Z looks back to the hub, the walls stand behind the chests
		local keep = CFrame.new(cx, top, cz) * CFrame.Angles(0, math.pi / 2 + 0.2, 0)
		for ix = -2, 2 do
			for iz = -2, 2 do
				if (ix + iz) % 2 == 0 and math.abs(ix) + math.abs(iz) < 4 then
					local at = keep * CFrame.new(ix * 16, 0.02, iz * 16) * CFrame.Angles(0, roll(-0.03, 0.03), 0)
					block("Paving", v3(15.6, 0.2, 15.6), at, tone(STONE, roll(0.8, 1.06)))
				end
			end
		end
		ruinWall(keep * CFrame.new(-4, 0, 42), 52, 22, 5, 4.6, STONE)
		ruinWall(keep * CFrame.new(-40, 0, 16) * CFrame.Angles(0, -math.pi / 2, 0), 34, 16, 4, 4.2, tone(STONE, 0.94))
		-- the tower in their corner: battered sides, a split top
		local tower = keep * CFrame.new(-38, -1, 40)
		block("TowerFoot", v3(20, 5, 20), tower * CFrame.new(0, 1.6, 0), tone(STONE, 0.66), true)
		block("TowerBody", v3(16, 32, 16), tower * CFrame.new(0, 18, 0), tone(STONE, 0.88), true)
		block("TowerBody", v3(14, 13, 14), tower * CFrame.new(0, 40, 0), STONE, true)
		block("TowerCourse", v3(17.4, 1.4, 17.4), tower * CFrame.new(0, 34, 0), tone(STONE, 1.18))
		slope("TowerBreak", v3(14, 18, 8), tower * CFrame.new(0, 55, 3), tone(STONE, 1.04))
		slope("TowerBreak", v3(7, 8, 6), tower * CFrame.new(3.4, 50, -4) * CFrame.Angles(0, 2.6, 0), tone(STONE, 0.9))
		for _, side in { -1, 1 } do
			slope("TowerPier", v3(3, 28, 4), tower * CFrame.new(side * 6, 15, -9.6), tone(STONE, 0.78))
		end
		block("TowerSlit", v3(2.2, 9, 0.6), tower * CFrame.new(0, 21, -8), rgb(58, 48, 50))
		tornBanner(tower * CFrame.new(8.8, 42, -1) * CFrame.Angles(0, -math.pi / 2, 0), 5, 13, CLOTH)
		-- piers that fell one against the next
		for i, lean in { 0, 0.3, 0.62, 0.98, 1.45 } do
			local h, base = 17, keep * CFrame.new(40 - (i - 1) * 0.4, 0, 28 - (i - 1) * 13)
			local pier = base * CFrame.Angles(-lean, 0, 0) * CFrame.new(0, h / 2 - 1 + lean * 1.4, 0)
			block("Pier", v3(5, h, 5), pier, tone(STONE, 0.84 + 0.05 * i), true)
			block("PierCap", v3(6.6, 1.8, 6.6), pier * CFrame.new(0, h / 2, 0), tone(STONE, 1.16))
			block("PierFoot", v3(7, 1.6, 7), base * CFrame.new(0, 0.5, 0), tone(STONE, 0.66), true)
		end
		-- up close: red roots have broken through the floor round the chests
		local ROOT = rgb(104, 48, 52)
		for _, r in { { -11, 13, 0.4, 5, 3 }, { 12, 14, 2.9, 5, 2.6 }, { -2, 18, 1.6, 6, 3.4 }, { 15, 2, 3.6, 4, 2 } } do
			local at = keep * CFrame.new(r[1], -1.6, r[2]) * CFrame.Angles(0, r[3], 0) * CFrame.Angles(0, 0, 0.5)
			limb(at, r[4], 4.2, r[5], 0.25, CFrame.Angles(0.12, 0, -0.5), ROOT)
		end
		local heart = rock(v3(3, 2.4, 3), keep * CFrame.new(1, 0.6, 15), rgb(190, 84, 78))
		Kit.light(heart, rgb(232, 96, 84), 22, 1.4)
		for _, r in { { 24, -20, 5 }, { -22, -26, 6 }, { 8, 34, 5 } } do
			rock(v3(r[3] * 2.2, 0.9, r[3] * 1.8), keep * CFrame.new(r[1], 0.1, r[2]), tone(MOSS, roll(0.85, 1.05)))
		end
	end

	-- Cinder Scar: basalt columns in groups that lean out from the fight; cracks that run crooked and die out
	local function cinderScar()
		local BASALT, CRUST, ASH = rgb(58, 54, 56), rgb(82, 54, 46), rgb(120, 110, 108)
		local f = wild()
		replace("^Spike%d$")
		replace("^Shard%d$")
		repaint("^Arena$", rgb(72, 66, 66))
		repaint("^Altar$", rgb(64, 58, 60))
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2 + 0.2
			local tall = ({ 52, 30, 78, 40, 62, 26, 88, 44 })[i + 1]
			local out = f * CFrame.Angles(0, -a, 0) * CFrame.new(66, 0, 0) -- +X points away from the centre
			local cluster = { { 0, 0, 7, 1 }, { 2.5, 5.4, 5.6, 0.66 }, { 1, -5, 5, 0.46 }, { 6, 1.4, 6, 0.8 } }
			for k = 1, if i % 3 == 1 then 3 else 4 do
				local c = cluster[k]
				local side = if i % 2 == 0 then 1 else -1
				local w, h = c[3] * roll(0.9, 1.15), math.max(tall * c[4], 22)
				local at = seat(out * CFrame.new(c[1], 0, c[2] * side), 4)
					* CFrame.Angles(0, 0, -roll(0.03, 0.09) - 0.02 * i / 7)
					* CFrame.Angles(0, roll(0, 1.5), 0)
				local color = tone(BASALT, 0.84 + 0.12 * k)
				block("Column", v3(w, h, w), at * CFrame.new(0, h / 2, 0), color, true)
				block(
					"Column",
					v3(w * 0.98, h * 0.93, w * 0.98),
					at * CFrame.new(0, h * 0.465, 0) * CFrame.Angles(0, math.pi / 4, 0),
					tone(color, 1.16),
					true
				)
				slope(
					"ColumnBreak",
					v3(w * 0.9, w * roll(0.4, 0.9), w * 0.9),
					at * CFrame.new(0, h + w * 0.2, 0),
					tone(ASH, 0.8)
				)
			end
			rock(v3(13, 5, 11), seat(out * CFrame.new(-1, 0, 0), 5) * CFrame.new(0, 1.2, 0), tone(BASALT, 0.7))
		end
		for i = 1, 5 do
			local a = i * 1.26
			local at = f * CFrame.new(math.cos(a) * 26, 2, math.sin(a) * 26) * CFrame.Angles(0, a, 0)
			-- the burning zone over it stays 3 x 44: the crack keeps to it, thick at its own end and thin at the other
			local flip = if i % 2 == 0 then 1 else -1
			for k = -2, 2 do
				local wide = 3.4 - 0.45 * (k * flip + 2) + roll(-0.2, 0.2)
				local seg = at * CFrame.new((k % 2 - 0.5) * 1.1, 0, k * 8.6) * CFrame.Angles(0, (k % 2 - 0.5) * 0.34, 0)
				block("CrackCrust", v3(wide + 2.2, 0.26, 9.4), seg, CRUST)
				block("CrackGlow", v3(wide, 0.34, 9.2), seg, rgb(168, 74, 30))
				local ember = block("CrackEmber", v3(wide * 0.36, 0.42, 9), seg, rgb(255, 140, 70))
				ember.Material = Enum.Material.Neon -- a rift: thin, and only where it burns
				if k % 2 == 0 then
					local lip = seg * CFrame.new((wide / 2 + 1.6) * (if k == 0 then -1 else 1), 0.1, roll(-3, 3))
					rock(v3(2.6, 1.5, 5.4), lip * CFrame.Angles(0, roll(-0.4, 0.4), 0), tone(BASALT, roll(0.8, 1.3)))
				end
			end
			for _, crack in repaint(`^Fissure{i}$`, rgb(168, 74, 30)) do
				crack.Size, crack.CFrame = v3(1.2, 0.3, 30), at -- its sparks still rise from here
				crack.Transparency = 0
				for _, e in crack:GetChildren() do
					if e:IsA("ParticleEmitter") then
						e:AddTag("StandingFx")
					end
				end
			end
		end
		-- the floor's four straight sides disappear under crust and boulders
		for side = 0, 3 do
			local edge = f * CFrame.Angles(0, side * math.pi / 2, 0)
			for k = -2, 2 do
				if not (side == 0 and k == 0) then -- the way in stays open
					local at = edge * CFrame.new(k * 24 + roll(-4, 4), 0.4, -60 + roll(-1, 2))
					rock(
						v3(roll(17, 25), 3.6, roll(8, 13)),
						at * CFrame.Angles(0, roll(-0.2, 0.2), 0),
						tone(BASALT, roll(0.85, 1.25))
					)
				end
			end
		end
		for _, p in { { 34, -20, 22 }, { -30, 34, 26 }, { -38, -30, 18 }, { 30, 38, 20 }, { 4, 46, 16 } } do
			local at = f * CFrame.new(p[1], 1.9, p[2]) * CFrame.Angles(0, roll(0, 3), 0)
			rock(v3(p[3], 0.7, p[3] * 0.7), at, tone(rgb(72, 66, 66), roll(0.78, 1.3)))
		end
		-- the altar: horns at its corners, an ember line round its foot
		for i = 0, 3 do
			local horn = f * CFrame.Angles(0, math.pi / 4 + i * math.pi / 2, 0) * CFrame.new(0, 1.6, -10.4)
			limb(horn * CFrame.Angles(0.34, 0, 0), 4, 3.7, 2.8, 0.25, CFrame.Angles(-0.36, 0, 0), tone(BASALT, 1.2))
		end
		block("AltarStep", v3(18, 1.6, 18), f * CFrame.new(0, 2.6, 0), tone(BASALT, 1.3), true)
		block("AltarTop", v3(15, 0.8, 15), f * CFrame.new(0, 6.7, 0), tone(BASALT, 1.6))
	end

	-- Barrow Camp: a henge of leaning stones, two pairs still carrying their lintels; a grass barrow under one tall
	-- stone that splits into two horns
	local function barrow()
		local MENHIR, TURF = rgb(116, 118, 122), rgb(122, 146, 84)
		local f = wild()
		replace("^Stone%d+$")
		replace("^KingStone$")
		replace("^Tent%d$")
		repaint("^Mound$", TURF)
		repaint("^MoundDoor$", rgb(44, 42, 50))
		repaint("^DoorPost", tone(MENHIR, 0.86))
		repaint("^DoorLintel$", tone(MENHIR, 1.08))
		repaint("^RackPost", rgb(96, 72, 54))
		repaint("^RackBar", rgb(112, 84, 60))
		repaint("^Hide%d$", rgb(176, 140, 106))
		local capped = { [7] = true, [8] = true, [10] = true, [11] = true } -- the pairs left and right of the way in
		for i = 0, 11 do
			if i ~= 3 then
				local a = i / 12 * math.pi * 2
				local out = f * CFrame.Angles(0, -a, 0) * CFrame.new(44, 0, 0) -- +X points away from the fire
				local w, thick, h = 6 * roll(0.9, 1.15), 4 * roll(0.9, 1.2), if capped[i] then 25 else 17 + (i * 5) % 11
				local lean = if capped[i] then 0 else roll(-0.13, 0.13)
				local at = seat(out, 3) * CFrame.Angles(lean * 0.6, 0, lean)
				local color = tone(MENHIR, roll(0.82, 1.06))
				block("Menhir", v3(thick, h * 0.62, w), at * CFrame.new(0, h * 0.31, 0), tone(color, 0.9), true)
				block("Menhir", v3(thick * 0.88, h * 0.44, w * 0.86), at * CFrame.new(0.1, h * 0.78, 0.2), color, true)
				if not capped[i] then
					local cut = at
						* CFrame.new(0.1, h + w * 0.2, 0.2)
						* CFrame.Angles(0, if i % 2 == 0 then 0 else math.pi, 0)
					slope("MenhirTop", v3(thick * 0.88, w * 0.46, w * 0.86), cut, tone(color, 1.14))
				end
				if i % 2 == 0 then -- every second one is overgrown
					rock(v3(thick * 2.1, 3.2, w * 1.5), at * CFrame.new(0, 0.7, 0), tone(MOSS, roll(0.8, 1)))
					slope(
						"MenhirMoss",
						v3(w * 0.7, h * 0.34, 0.5),
						at * CFrame.new(-thick / 2 - 0.2, h * 0.22, 0) * CFrame.Angles(0, math.pi / 2, 0),
						tone(MOSS, 1.05)
					)
				end
			end
		end
		for _, i in { 7.5, 10.5 } do
			local out = f * CFrame.Angles(0, -i / 12 * math.pi * 2, 0) * CFrame.new(42.5, 0, 0)
			local at = seat(out, 12) * CFrame.new(0, 26.4, 0) * CFrame.Angles(0.02, 0, 0)
			block("HengeLintel", v3(5.4, 3.6, 29), at, tone(MENHIR, 1.02), true)
			block("HengeLintel", v3(5.8, 1, 27), at * CFrame.new(0, 2, 0), tone(MENHIR, 1.2))
			tornBanner(at * CFrame.new(-2.9, -0.6, roll(-3, 3)) * CFrame.Angles(0, math.pi / 2, 0), 3.4, 8, CLOTH)
		end
		-- the barrow: grass over it all, a kerb of stones, the passage walls running out from its door
		-- the mound itself keeps its size (its top is out of every boss's reach); turf rounds it off, nothing to stand on
		for _, t in
			{
				{ 0, 25, 64, 48, 24, 25, 0, 1 },
				{ 0, 30, 76, 54, 16, 40, 0, 1.12 },
				{ -22, 6, 68, 27, 54, 38, 0.3, 0.86 },
				{ 22, 5, 69, 28, 56, 40, -0.3, 0.92 },
				{ -15, 13, 57, 22, 26, 13, 0.25, 0.94 },
				{ 14, 10, 58, 24, 22, 12, -0.2, 1.04 },
				{ -34, 0, 74, 26, 28, 34, 0.7, 0.78 },
				{ 35, 0, 76, 28, 24, 36, -0.5, 0.84 },
			}
		do
			rock(v3(t[4], t[5], t[6]), f * CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0), tone(TURF, t[8]))
		end
		slope("MoundBank", v3(37, 14, 9), f * CFrame.new(0, 23, 50.6), tone(TURF, 1.16)) -- grass runs down to the door
		-- a face of laid stone round the door, stepping down to both sides
		for k = 0, 7 do
			local x = (k - 3.5) * 4.9
			for layer = 0, 2 do
				if layer * 6 < 19 - math.abs(k - 3.5) * 3.4 and (math.abs(x) > 6 or layer == 2) then
					local at = f * CFrame.new(x + layer * 0.8, layer * 6 + 2, 54.6 + roll(-0.3, 0.3))
					block("BarrowFace", v3(4.8, 6, 2.6), at, tone(MENHIR, roll(0.84, 1.16)))
				end
			end
		end
		for _, side in { -1, 1 } do
			for k = 0, 2 do
				local at = f * CFrame.new(side * (8.6 + k * 1.6), 0, 51 - k * 4.4) * CFrame.Angles(0, -side * 0.34, 0)
				block(
					"PassageStone",
					v3(2.6, 11 - k * 3, 4.6),
					at * CFrame.new(0, 4.4 - k * 1.5, 0),
					tone(MENHIR, 0.8 + 0.13 * k),
					true
				)
			end
			for k = 1, 4 do
				local at = f * CFrame.new(side * (13 + k * 6), 0, 57 + k * 3.4)
				block(
					"Kerb",
					v3(6, roll(5, 8), 3),
					seat(at, 3) * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, side * 0.5, roll(-0.1, 0.1)),
					tone(MENHIR, roll(0.8, 1.1))
				)
			end
		end
		block(
			"DoorCap",
			v3(18, 3.4, 6.4),
			f * CFrame.new(0, 14.4, 53.2) * CFrame.Angles(0, 0, 0.05),
			tone(MENHIR, 0.92),
			true
		)
		rock(v3(20, 6, 8), f * CFrame.new(0, 17.6, 55), tone(TURF, 1.1))
		-- the horned stone: one shaft, split from a third of the way up
		local king = f * CFrame.new(0, 24, 78)
		block(
			"KingStone",
			v3(17, 14, 13),
			king * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0.2, 0),
			tone(MENHIR, 0.62),
			true
		)
		block("KingStone", v3(14, 24, 10.6), king * CFrame.new(0, 17, 0), tone(MENHIR, 0.74), true)
		block("KingStone", v3(12.6, 18, 9.4), king * CFrame.new(0, 36, 0), tone(MENHIR, 0.86), true)
		for _, horn in { { -1, 12.4 }, { 1, 9 } } do -- one horn is shorter: its end broke off
			local side = horn[1]
			local at = king * CFrame.new(side * 3.4, 42, 0) * CFrame.Angles(0, 0, -side * 0.62)
			limb(at, 5, horn[2], 8.6, 0.3, CFrame.Angles(0, 0, side * 0.24), tone(MENHIR, 1), true)
		end
		block("KingBand", v3(13.4, 1.6, 10.2), king * CFrame.new(0, 34, 0), CLOTH)
		block("KingBand", v3(13.2, 1, 10), king * CFrame.new(0, 31.4, 0), tone(CLOTH, 0.8))
		for k = -1, 1 do
			tornBanner(king * CFrame.new(k * 4, 33, -5.3), 2.6, 9 + (k * k) * 4, tone(CLOTH, 1 + 0.1 * k))
		end
		for k = 0, 2 do -- the old cut signs on its face
			block(
				"KingSign",
				v3(4.6 - k, 0.9, 0.5),
				king * CFrame.new(0, 12 + k * 3.4, -4.8) * CFrame.Angles(0, 0, 0.5 - k * 0.5),
				rgb(58, 58, 66)
			)
		end
		-- the hunters: three tents that differ, seats and a ring of stones round the fire
		for i = 1, 3 do
			local a = 2.2 + i * 0.5
			local at = seat(f * CFrame.new(math.cos(a) * 26, 0, math.sin(a) * 26), 4)
				* CFrame.Angles(0, a + math.pi / 2 + roll(-0.2, 0.2), 0)
			local cloth = ({ rgb(188, 158, 116), rgb(150, 92, 72), rgb(172, 146, 112) })[i]
			piece("Tent_A", at, 0.92 + 0.12 * (i % 2), { Canvas = cloth, Wood = rgb(98, 72, 54) }, true)
		end
		local fire = f * CFrame.new(6, 0, 6)
		for k = 0, 8 do
			local at = fire * CFrame.Angles(0, k * 0.7, 0) * CFrame.new(3.6 + (k % 2) * 0.4, 0.5, 0)
			block(
				"FireStone",
				v3(1.8, 1.7, 2.2),
				at * CFrame.Angles(0, roll(-0.3, 0.3), 0),
				tone(MENHIR, 0.7 + 0.1 * (k % 4))
			)
		end
		for _, seatAt in { { 9, 0, 0.1 }, { -1, 9, 1.7 }, { -5, -8, 2.6 } } do
			local at = fire * CFrame.new(seatAt[1], 0.9, seatAt[2]) * CFrame.Angles(0, seatAt[3], 0)
			drum("LogSeat", 7, 1.9, at * CFrame.Angles(math.pi / 2, 0, 0), rgb(104, 76, 56))
		end
		for k = 0, 7 do -- trodden earth and moss, so the floor is not one green
			local at = f * CFrame.Angles(0, k * 2.4, 0) * CFrame.new(9 + k * 3.6, 0, 0)
			local w = roll(8, 15)
			rock(
				v3(w, 0.8, w * 0.7),
				seat(at, 3) * CFrame.new(0, 0.55, 0),
				tone(if k < 5 then rgb(140, 116, 84) else MOSS, roll(0.9, 1.1))
			)
		end
	end

	-- Ashen Ossuary: a horned dragon on its back, its ribs curving in over the way through it
	local function ossuary()
		local BONE, SHADE = rgb(196, 182, 154), rgb(152, 136, 118)
		local f = wild()
		replace("^Rib%d%-?%d$")
		replace("^Vertebra%d$")
		replace("^Spine%d$")
		replace("^Skull$")
		replace("^Tooth")
		for i = 0, 9 do
			local z = -54 + i * 12
			local size = 0.7 + 0.5 * math.sin((i + 0.6) / 10 * math.pi)
			local top = 4 + math.sin(i / 9 * math.pi) * 3
			local at = seat(f * CFrame.new(roll(-0.8, 0.8), 0, z), 5)
				* CFrame.Angles(roll(-0.05, 0.05), roll(-0.08, 0.08), roll(-0.06, 0.06))
			if i ~= 4 then -- the chest stands in this gap
				drum(
					"Vertebra",
					7,
					9 * size,
					at * CFrame.new(0, top - 3, 0) * CFrame.Angles(math.pi / 2, 0, 0),
					SHADE,
					true
				)
				drum(
					"Vertebra",
					4.4,
					10.6 * size,
					at * CFrame.new(0, top - 2.7, 0) * CFrame.Angles(math.pi / 2, 0, 0),
					BONE,
					true
				)
				slope("VertebraFin", v3(2, 8.5 * size, 6), at * CFrame.new(0, top + 4 * size, 0.6), tone(BONE, 1.08))
				for _, side in { -1, 1 } do
					local wing = at
						* CFrame.new(side * 6.4 * size, top - 3.4, 0)
						* CFrame.Angles(0, side * math.pi / 2, 0)
						* CFrame.Angles(math.pi, 0, 0)
					slope("VertebraWing", v3(3.6, 3, 6 * size), wing, tone(SHADE, 1.1))
				end
			end
			if i >= 2 and i <= 8 then
				for _, side in { -1, 1 } do
					local whole = not ((i == 4 and side == 1) or (i == 7 and side == -1))
					local h = (40 + math.sin(i / 9 * math.pi) * 24) * roll(0.92, 1.06)
					local foot2 = seat(f * CFrame.new(side * 14, 0, z + roll(-1, 1)), 3)
						* CFrame.Angles(roll(-0.12, 0.05), 0, -side * 0.34)
					limb(
						foot2 * CFrame.new(0, -1.5, 0),
						if whole then 6 else 3,
						h / 5.2,
						4.8,
						if whole then 0.3 else 0.72,
						CFrame.Angles(0, 0, side * 0.215),
						BONE,
						true
					)
					if (i + side) % 4 == 1 then
						rock(v3(10, 3.4, 9), foot2 * CFrame.new(0, 0.6, 0), rgb(134, 124, 118))
					end
				end
			end
		end
		-- the skull: brow, snout, open jaw, and the horns that show from the road
		local skull = seat(f * CFrame.new(0, 0, -68), 7) * CFrame.Angles(0, 0, 0.05)
		rock(v3(23, 17, 22), skull * CFrame.new(0, 9, 2), BONE, true)
		block(
			"SkullSnout",
			v3(12, 5, 20),
			skull * CFrame.new(0, 8, -14) * CFrame.Angles(-0.1, 0, 0),
			tone(BONE, 0.94),
			true
		)
		slope(
			"SkullSnout",
			v3(11, 5, 19),
			skull * CFrame.new(0, 12.6, -13) * CFrame.Angles(-0.1, 0, 0),
			tone(BONE, 1.1),
			true
		)
		slope( -- the snout runs out to a beak
			"SkullBeak",
			v3(9.6, 6.4, 8),
			skull * CFrame.new(0, 7.6, -27) * CFrame.Angles(-0.1, 0, 0),
			tone(BONE, 1.02),
			true
		)
		block(
			"SkullRidge",
			v3(2.4, 2, 22),
			skull * CFrame.new(0, 15.4, -9) * CFrame.Angles(-0.3, 0, 0),
			tone(BONE, 1.15)
		)
		block("SkullJaw", v3(11, 2.6, 24), skull * CFrame.new(0, 1.4, -11) * CFrame.Angles(0.05, 0, 0), SHADE, true)
		for _, side in { -1, 1 } do
			local eye = skull * CFrame.new(side * 9.2, 11, -5.4) * CFrame.Angles(0, side * 0.5, side * 0.2)
			rock(v3(3.4, 5.2, 6), eye, rgb(52, 46, 50))
			slope(
				"SkullBrow",
				v3(5, 3.4, 9),
				eye * CFrame.new(0, 3.6, 0.6) * CFrame.Angles(-0.2, 0, 0),
				tone(BONE, 1.08)
			)
			block("SkullNostril", v3(1, 1.6, 2.6), skull * CFrame.new(side * 5.7, 9.8, -21), rgb(62, 54, 56))
			local horn = skull * CFrame.new(side * 7.6, 14, 7) * CFrame.Angles(0.95, 0, side * -0.34)
			limb(horn, 7, 7.4, 6, 0.16, CFrame.Angles(-0.2, 0, side * -0.05), tone(SHADE, 0.92), true)
			limb(
				skull * CFrame.new(side * 10, 7, 6) * CFrame.Angles(0.9, 0, side * -0.8),
				4,
				4.4,
				3.4,
				0.24,
				CFrame.Angles(-0.25, 0, 0),
				SHADE
			)
			for k = 0, 4 do
				local long = if k == 0 then 6.4 else roll(3, 4.4)
				local tooth = skull
					* CFrame.new(side * 5.1, 6.4 - long / 2, -22.4 + k * 4.2)
					* CFrame.Angles(math.pi, 0, 0)
				slope("Tooth", v3(1.3, long, 1.9), tooth, tone(BONE, 1.12))
			end
		end
		-- ash blown up against it, loose bones
		for k = 0, 9 do
			local side = if k % 2 == 0 then 1 else -1
			local at = seat(f * CFrame.new(side * roll(17, 30), 0, -70 + k * 14.4), 5)
			rock(
				v3(roll(12, 22), roll(2, 4), roll(9, 15)),
				at * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, roll(0, 3), 0),
				tone(rgb(128, 118, 114), roll(0.84, 1.12))
			)
			if k % 3 == 0 then
				local bone = at * CFrame.new(-side * 5, 1.4, 3) * CFrame.Angles(math.pi / 2, 0, roll(0, 3))
				drum("LooseBone", 7, 1.2, bone, tone(BONE, 0.92))
				block("LooseBone", v3(2.1, 1.4, 1.7), bone * CFrame.new(0, 3.5, 0), tone(BONE, 1.05))
				block("LooseBone", v3(2.1, 1.4, 1.7), bone * CFrame.new(0, -3.5, 0), tone(BONE, 1.05))
			end
		end
	end

	-- Wyvern Roost: four crags of stacked hewn rock, the tallest flaring out under a ragged nest with its eggs
	local function roost()
		local CRAG = rgb(134, 116, 104)
		local f = wild()
		replace("^Spire")
		replace("^Twig%d$")
		repaint("^Nest$", rgb(92, 72, 56))
		repaint("^Bone%d$", rgb(210, 200, 178))
		-- foot x, z, width at the foot, height, rocks; the updraft at (-26, -10) keeps its air
		for i, s in { { 0, 0, 44, 270, 7 }, { 27, 15, 32, 164, 5 }, { -23, 20, 26, 112, 4 }, { 10, -28, 24, 84, 3 } } do
			local base = seat(f * CFrame.new(s[1], 0, s[2]), s[3] * 0.4)
			local tall = f.Position.Y + s[4] - base.Position.Y
			for k = 1, s[5] do
				local share = (k - 1) / (s[5] - 1)
				local w = s[3] * (1 - 0.42 * share)
				local long = tall / s[5]
				local at = base
					* CFrame.new(roll(-1.4, 1.4), long * (k - 0.5), roll(-1.4, 1.4))
					* CFrame.Angles(roll(-0.05, 0.05), i + k * 1.9, 0)
				rock(
					v3(w, long * 1.5, w * 0.94),
					at,
					tone(CRAG, (0.74 + 0.36 * share) * (if k % 2 == 0 then 1.06 else 0.94)),
					true
				)
				if k < s[5] and (i + k) % 3 ~= 0 then -- a lit ledge where the next rock steps back
					local ledge = base
						* CFrame.new(0, long * (k + 0.06), 0)
						* CFrame.Angles(0, i * 2 + k, 0)
						* CFrame.new(w * 0.32, 0, 0)
					rock(v3(w * 0.5, 4.6, w * 0.7), ledge, tone(rgb(158, 142, 120), roll(0.95, 1.12)))
				end
			end
		end
		local top = f * CFrame.new(0, 271, 0)
		rock(v3(36, 26, 36), top * CFrame.new(0, -13.4, 0), tone(CRAG, 1.02), true)
		for i = 0, 23 do -- two rings of branches, each thrown its own way
			local ring, a = i % 2, i / 24 * 2 * math.pi
			local at = top * CFrame.Angles(0, -a, 0) * CFrame.new(18.4 + ring * 2.4, 0.4 + ring * 1.9, 0)
			local lie = CFrame.Angles(math.pi / 2 + roll(-0.36, 0.36), 0, roll(-0.4, 0.4))
			local wide = roll(1.1, 1.9)
			block("NestBranch", v3(wide, roll(14, 21), wide), at * lie, tone(rgb(116, 90, 66), roll(0.72, 1.16)))
		end
		for i = 0, 7 do -- and the ones that stick out over the edge
			local at = top * CFrame.Angles(0, i * 0.8 + roll(-0.2, 0.2), 0) * CFrame.new(23, 1.6, 0)
			block(
				"NestBranch",
				v3(1, roll(9, 15), 1),
				at * CFrame.Angles(0, 0, -math.pi / 2 + roll(0.1, 0.5)),
				rgb(82, 64, 52)
			)
		end
		for k, e in { { -8, -7, 5.4, 0.16 }, { -12.4, -3, 4.8, -0.3 }, { -6.4, -12.4, 4.4, 0.4 } } do
			local egg = top * CFrame.new(e[1], e[3] * 0.6, e[2]) * CFrame.Angles(e[4], 0, e[4])
			local shell = Instance.new("Part")
			shell.Shape, shell.Size = Enum.PartType.Ball, v3(e[3], e[3], e[3])
			paint(shell, "Egg", egg, tone(rgb(166, 178, 196), 0.84 + 0.08 * k))
			drum("EggBand", 0.5, e[3] * 1.02, egg, rgb(116, 104, 140))
		end
		-- at the foot: a gate of two fallen crags on the hub's side, claw marks on the great spire
		for _, side in { -1, 1 } do
			local at = seat(f * CFrame.new(side * 17, 0, -62), 6) * CFrame.Angles(0, side * 0.3, side * 0.34)
			rock(v3(15, 46, 13), at * CFrame.new(0, 14, 0), tone(CRAG, if side == 1 then 0.8 else 0.92), true)
			rock(v3(24, 9, 20), at * CFrame.new(side * 3, 1, 0), tone(CRAG, 0.68))
		end
		local keystone = seat(f * CFrame.new(0, 0, -62), 6)
		rock(v3(25, 10, 12), keystone * CFrame.new(1, 37, 0) * CFrame.Angles(0, 0, 0.16), tone(CRAG, 1.06), true)
		for k = -1, 1 do
			local mark = f * CFrame.new(k * 3.4 - 4, 38 - math.abs(k) * 4, -23.4) * CFrame.Angles(0.06, 0, -0.3)
			block("ClawMark", v3(1.1, 22 - math.abs(k) * 5, 6), mark, rgb(66, 54, 54))
		end
	end

	-- Hollowroot Undercroft: a pointed doorway in three orders under a broken gable, held in the fist of a great root
	local function undercroft()
		local STONE, ROOT = rgb(142, 136, 124), rgb(98, 78, 62)
		local f = wild()
		replace("^ArchTip$")
		replace("^Pinnacle")
		replace("^Band$")
		repaint("^Facade$", tone(STONE, 0.78))
		repaint("^Buttress", tone(STONE, 0.9))
		repaint("^DoorDark$", rgb(40, 36, 46))
		repaint("^Threshold$", tone(STONE, 0.94))
		repaint("^Stair$", tone(STONE, 1.08))
		repaint("^Banner", CLOTH)
		-- the doorway: its spring at 18, its point at 34
		for order = 0, 2 do
			local x, out = 8.6 + order * 2.1, -4.6 - (2 - order) * 0.2 - order * 0.9
			local color = tone(STONE, 0.86 + 0.14 * order)
			for _, side in { -1, 1 } do
				drum("DoorShaft", 18, 1.9, f * CFrame.new(side * x, 9, out), color, order == 2)
				block("DoorCapital", v3(2.6, 1.3, 2.4), f * CFrame.new(side * x, 18.4, out), tone(STONE, 1.2))
				local from = v3(side * x, 19, out)
				for k = 1, 4 do -- a two-centred arch: each side is an arc about the other side's foot
					local a = k / 4 * math.rad(60)
					local to = v3(side * (2 * x * math.cos(a) - x), 19 + 2 * x * math.sin(a), out)
					local mid = (from + to) / 2
					local at = f * CFrame.new(mid) * CFrame.Angles(0, 0, math.atan2(to.Y - from.Y, to.X - from.X))
					block("DoorArch", v3((to - from).Magnitude + 0.7, 2, 1.9), at, tone(color, 0.96 + 0.03 * k))
					from = to
				end
			end
		end
		slope(
			"DoorPoint",
			v3(1.2, 16, 8.8),
			f * CFrame.new(-4.4, 26.2, -4.7) * CFrame.Angles(0, math.pi / 2, 0),
			rgb(40, 36, 46)
		)
		slope(
			"DoorPoint",
			v3(1.2, 16, 8.8),
			f * CFrame.new(4.4, 26.2, -4.7) * CFrame.Angles(0, -math.pi / 2, 0),
			rgb(40, 36, 46)
		)
		-- the gable: one side whole, the other broken in steps
		slope(
			"Gable",
			v3(7, 26, 26),
			f * CFrame.new(-13, 53, 0) * CFrame.Angles(0, math.pi / 2, 0),
			tone(STONE, 0.86),
			true
		)
		for k = 0, 3 do
			local h = 21 - k * 5.6 + roll(-1, 1)
			block(
				"Gable",
				v3(6.4, h, 6.6),
				f * CFrame.new(3.2 + k * 6.3, 40 + h / 2, 0),
				tone(STONE, 0.8 + 0.06 * k),
				true
			)
		end
		block("GableCourse", v3(53, 1.8, 9.4), f * CFrame.new(0, 40.4, 0), tone(STONE, 1.14))
		drum("GableEye", 0.8, 9, f * CFrame.new(-5, 48, -3.4) * CFrame.Angles(math.pi / 2, 0, 0), tone(STONE, 1.16))
		drum("GableEye", 0.9, 6.6, f * CFrame.new(-5, 48, -3.6) * CFrame.Angles(math.pi / 2, 0, 0), rgb(48, 44, 56))
		for _, side in { -1, 1 } do
			local tower = f * CFrame.new(side * 30, 0, 0)
			for k, y in { 20, 38 } do
				block("ButtressCourse", v3(11.2, 1.4, 13.2), tower * CFrame.new(0, y, 0), tone(STONE, 1.16))
				slope("ButtressStep", v3(8 - k, 7, 4), tower * CFrame.new(0, y - 6, -7.8), tone(STONE, 1.02 + 0.04 * k))
			end
			if side == -1 then
				peak("Pinnacle", tower * CFrame.new(0, 54, 0), 11, 26, rgb(88, 86, 98))
			else
				slope("PinnacleBreak", v3(10, 9, 12), tower * CFrame.new(0, 58.4, 0), tone(STONE, 1.04))
			end
		end
		-- the root: it comes over the gable from the slope behind and closes five fingers on the front
		local wrist = f * CFrame.new(12, 60, 16)
		rock(v3(34, 24, 30), wrist * CFrame.new(0, -4, 6), tone(ROOT, 0.8))
		for i, r in
			{ { 29, 36, 30, 7.4 }, { 20, 24, 14.6, 6.2 }, { 11, 9, 17, 5.4 }, { 0, -8, -19, 5.6 }, { 34, 42, 41, 6.4 } }
		do
			local low = foot((f * v3(r[3], 0, -15)).X, (f * v3(r[3], 0, -15)).Z, 2) - f.Position.Y - 1
			cord(f, {
				v3(r[1] * 0.6 + 6, 58, 18),
				v3(r[1], 67 - 4 * (i % 2), 5),
				v3((r[1] + r[2]) / 2, 60 - 3 * i, -6),
				v3(r[2], 40 + 2 * i, -9),
				v3((r[2] + r[3]) / 2 + roll(-2, 2), 24, -10 - roll(0, 2)),
				v3(r[3], 9, -11),
				v3(r[3] + roll(-3, 3), low, -16),
			}, r[4], r[4] * 0.45, tone(ROOT, 0.9 + 0.07 * i), true)
		end
		for _, m in { { -20, 41, 16 }, { 9, 66, 14 }, { 30, 55, 12 }, { -30, 20.8, 9 } } do
			rock(v3(m[3], 4.4, 9), f * CFrame.new(m[1], m[2], 0), tone(IVY, roll(0.8, 1)))
		end
		for _, side in { -1, 1 } do
			for k = 0, 3 do
				local at = seat(f * CFrame.new(side * (15 + k * 9), 0, -14 - k * 4), 4)
					* CFrame.Angles(0, roll(0, 3), 0)
				rock(
					v3(roll(8, 13), roll(5, 8), roll(7, 11)),
					at * CFrame.new(0, 1.2, 0),
					tone(if k % 2 == 0 then MOSS else STONE, roll(0.75, 0.95))
				)
			end
		end
	end

	local PLACES: { [string]: Place } = {
		Noctis = { path = { "OpenWorld", "Landmarks", "Noctis" }, seed = 1, draw = noctis },
		Plateau = { path = { "SandstonePlateau" }, seed = 2, draw = plateau },
		Snowfield = { path = { "OpenWorld", "POIs", "SnowCamp" }, seed = 3, draw = snowfield, own = true },
		TrapWest = { path = { "OpenWorld", "POIs", "TrapRuinsWest" }, seed = 5, draw = trapWest },
		TrapEast = { path = { "OpenWorld", "POIs", "TrapRuinsEast" }, seed = 6, draw = trapEast },
		Arena = { path = { "OpenWorld", "WildSites", "CinderScar" }, seed = 7, draw = cinderScar },
		Barrow = { path = { "OpenWorld", "WildSites", "BarrowCamp" }, seed = 8, draw = barrow },
		Ossuary = { path = { "OpenWorld", "WildSites", "AshenOssuary" }, seed = 9, draw = ossuary },
		Roost = { path = { "OpenWorld", "WildSites", "WyvernRoost" }, seed = 10, draw = roost },
		Undercroft = { path = { "OpenWorld", "WildSites", "HollowrootGate" }, seed = 11, draw = undercroft },
	}

	if only == "undo" then
		local kept, back = ServerStorage:FindFirstChild(PATCH_KEPT), 0
		if kept then
			local low = PATCH_MIN / 4
			workspace.Terrain:PasteRegion(kept, Vector3int16.new(low.X, low.Y, low.Z), true)
			kept:Destroy()
		end
		local replaced, world = ServerStorage:FindFirstChild(REPLACED), (workspace :: any).Map.OpenWorld
		for _, old in if replaced then replaced:GetChildren() else {} do
			local place = world.POIs:FindFirstChild(old.Name) or world.WildSites:FindFirstChild(old.Name)
			assert(place, `SurfaceArt: {old.Name} is gone, its greybox stays in ServerStorage`)
			for _, d in old:GetChildren() do
				d.Parent = place
				back += 1
			end
			place.SpecialArt:ClearAllChildren()
			old:Destroy()
		end
		return `SurfaceArt: the snowfield's ground {if kept then "is as it was" else "was never changed"}, {back} greybox pieces are back; `
			.. "repainted pieces get their old look from their own builder"
	end

	local map: any = workspace:FindFirstChild("Map")
	local report = {}
	for name, place in PLACES do
		if only and only ~= name then
			continue
		end
		local at: any = map
		for i, step in place.path do
			local found = at and at:FindFirstChild(step)
			-- `own`: a place no other builder makes
			at = if found == nil and place.own and i == #place.path then Kit.folder(at, step) else found
		end
		assert(at, `SurfaceArt: no {table.concat(place.path, ".")}; run its own builder first`)
		local owner, up = nil, at
		while up and owner == nil do
			owner, up = up:GetAttribute("Owner"), up.Parent
		end
		assert(owner == "jackon-jn", `SurfaceArt: {name} belongs to {owner}`)
		local folder = Kit.folder(at, "SpecialArt")
		folder:ClearAllChildren()
		home, site, seed, rolls = folder, at, place.seed, 0
		place.draw()
		table.insert(report, `{name}: {Kit.tally(folder)}`)
		Kit.flush()
	end
	assert(#report > 0, `SurfaceArt: no place {only}`)
	table.sort(report)
	return table.concat(report, "; ")
end
