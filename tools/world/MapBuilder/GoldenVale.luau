--!strict
-- The Golden Vale: rock pillars, a natural arch, turning windmills, half-timbered houses round a dirt square, and round
-- tree groves on the rolling hills west of the hub (numbers in src/shared/GoldenValeConfig). Edit mode, command bar:
--   local B = require(game.ServerStorage.WorldTools.MapBuilder:Clone())
--   B("GoldenVale")            -- builds everything again from scratch in Workspace.Map.GoldenVale (the reset for props)
--   B("GoldenVale", "clear")   -- removes everything it built (the dirt square and roads stay until a terrain rewrite)
--   B("GoldenVale", "hills")   -- writes the rolling hills into the terrain; then run B("GoldenVale") as a second command
--   B("GoldenVale", "flat")    -- writes the old flat meadow back; then run B("GoldenVale") as a second command
-- To remove the vale: "flat", then B("GoldenVale") so everything settles on the old ground, then "clear".
-- Workspace.Map remembers "flat" (attribute ValeFlat), so a later terrain build keeps it until "hills" runs again.
-- Run B("GoldenVale") again after WorldGrass (it repaints the square) or a terrain rewrite (cobbles and grass come back).
-- The second command is needed because a raycast in the call that wrote terrain still sees the old ground.
-- Streaming: keep StreamingEnabled on with Opportunistic out, min 256, target 600. Everything here streams Atomic,
-- except the windmills, pillars and arch, which are Persistent: they are the skyline that guides players. Models that
-- neither move nor hold a night window get a SLIM far mesh (a NightGlow part would keep its model out of SLIM;
-- tools/world/slim_buildings.luau splits those afterwards).
local V3 = Vector3.new
local M = Enum.Material
local MAUVE = Color3.fromRGB(132, 150, 205) -- on Sandstone, whose photo is orange: reads as grey rock with a breath of violet
local LEAF = { Color3.fromRGB(150, 176, 72), Color3.fromRGB(132, 162, 66), Color3.fromRGB(172, 184, 80) }
local LEAF_SHADE = Color3.fromRGB(98, 130, 56) -- the lower clumps
local STONE = Color3.fromRGB(176, 168, 164)
local TILE = Color3.fromRGB(206, 158, 128)
local DOOR = Color3.fromRGB(178, 112, 62)
local PLASTER = Color3.fromRGB(240, 226, 196)
local SEED = 20261222
local HUB_EDGE = -560 -- the hub keeps its own paving east of this x

return function(Kit: any, mode: string?): string
	assert(
		mode == nil or mode == "clear" or mode == "hills" or mode == "flat",
		"GoldenVale: no mode | clear | hills | flat"
	) -- before anything is cleared
	local V = Kit.shared("GoldenValeConfig")
	local Glow = Kit.shared("GlowConfig")
	local HALF = Kit.shared("WorldLayout").HALF
	local builders = script.Parent
	local storage = game:GetService("ServerStorage")

	-- the box the hills touch, in world studs and in WorldTerrain's 256-stud chunks
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for _, h in V.HILLS do
		x0, x1 = math.min(x0, h.x - h.r), math.max(x1, h.x + h.r)
		z0, z1 = math.min(z0, h.z - h.r), math.max(z1, h.z + h.r)
	end
	local function chunk(v: number): number
		return (v + HALF) // 256 + 1
	end

	if mode == "hills" or mode == "flat" then
		local marked = (require :: any)(builders.WorldReground)(Kit, "mark", x0, z0, x1, z1)
		workspace:FindFirstChild("Map"):SetAttribute("ValeFlat", if mode == "flat" then true else nil) -- WorldHeight reads it
		local wrote = (require :: any)(builders.WorldTerrain)(
			Kit,
			"rows",
			chunk(z0),
			chunk(z1),
			"cols",
			chunk(x0),
			chunk(x1)
		)
		return `{marked}; {wrote}`
	end

	local area = Kit.area("GoldenVale", "jackon-jn")
	assert(area:GetAttribute("Owner") == "jackon-jn", "GoldenVale: the area belongs to someone else")
	Kit.clear(area)
	if mode == "clear" then
		return "cleared"
	end
	local settled = (require :: any)(builders.WorldReground)(Kit, "apply")

	local H = (require :: any)(builders.WorldHeight)(Kit)
	local rng = Random.new(SEED)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(V3(x, 900, z), V3(0, -1800, 0), params)
		return if hit then hit.Position.Y else (H.sample(x, z))
	end
	-- the lowest ground on a ring, so nothing wide floats on a slope
	local function footing(x: number, z: number, r: number): number
		local y = ground(x, z)
		for k = 0, 7 do
			local a = k * math.pi / 4
			y = math.min(y, ground(x + math.cos(a) * r, z + math.sin(a) * r))
		end
		return y
	end
	local function stream(m: Model, persistent: boolean, slim: boolean)
		m.ModelStreamingMode = if persistent then Enum.ModelStreamingMode.Persistent else Enum.ModelStreamingMode.Atomic
		if slim then
			local ok, why = pcall(function()
				m.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
			end)
			if not ok then
				warn(`GoldenVale: no SLIM for {m.Name}: {why}`)
			end
		end
	end

	-- A kit model standing on `cf` (its bottom centre), each part scaled by `s`; `tint` recolours by part.
	local kits = {
		storage:FindFirstChild("GameeeKit"),
		storage:FindFirstChild("AevKit"),
		storage:FindFirstChild("HubHeroKit"),
		storage:FindFirstChild("FoliageKit"),
	}
	local function place(parent: Instance, name: string, cf: CFrame, s: Vector3, tint: ((BasePart) -> ())?): Model
		local src: Instance? = nil
		for _, kit in kits do
			src = src or (kit and (kit :: Instance):FindFirstChild(name))
		end
		assert(src, `GoldenVale: no kit asset {name}`)
		local m = src:Clone()
		local box, size = m:GetBoundingBox()
		local base = CFrame.new(box.Position - V3(0, size.Y / 2, 0))
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				local rel = base:ToObjectSpace(p.CFrame)
				local axes = rel.Rotation:VectorToObjectSpace(s)
				p.Size *= V3(math.abs(axes.X), math.abs(axes.Y), math.abs(axes.Z))
				p.CFrame = cf * CFrame.new(rel.Position * s) * rel.Rotation
				p.Anchored = true
				if tint then
					tint(p)
				end
			end
		end
		m.WorldPivot = cf
		m.Parent = parent
		Kit.flush(20)
		return m
	end
	local function rockTint(p: BasePart)
		if p.Name == "Rock" then -- the grass caps keep their green
			p.Material, p.MaterialVariant, p.Color = M.Sandstone, "", MAUVE
		end
	end

	-- pillars and arch
	local rocks = Kit.folder(area, "Rocks")
	for i, s in V.PILLARS do
		local wide = s.wide
		local cf = CFrame.new(s.x, footing(s.x, s.z, 60) - 6, s.z) * CFrame.Angles(0, i * 1.9, 0)
		local m = place(rocks, "Mesa_A", cf, V3(wide, s.tall, wide), rockTint)
		m.Name = `Pillar{i}`
		stream(m, true, true)
	end
	local arch = Kit.model(rocks, "RockArch")
	local a = V.ARCH
	for i = 0, a.rocks - 1 do
		local t = math.pi * i / (a.rocks - 1)
		local z = a.z + math.cos(t) * a.half
		local foot = math.min(i, a.rocks - 1 - i)
		local size = a.rock * (if foot == 0 then 1.35 elseif foot == 1 then 1.15 else 1) * rng:NextNumber(0.92, 1.08)
		local at = V3(a.x + rng:NextNumber(-3, 3), ground(a.x, z) + math.sin(t) * a.rise, z)
		local crown = foot >= (a.rocks - 1) // 2 - 1 -- the top three stay upright and carry grass
		local turn = CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		if not crown then
			turn *= CFrame.Angles(rng:NextNumber(-1.2, 1.2), 0, rng:NextNumber(-1.2, 1.2))
		end
		local m = place(arch, if crown then "Boulder_D" else "Boulder_C", CFrame.new(at) * turn, Vector3.one, rockTint)
		-- to the wanted size, whatever the boulder's own is, centred on the curve
		local e = m:GetExtentsSize()
		m:ScaleTo(size / ((e.X + e.Y + e.Z) / 3))
		m:PivotTo(m:GetPivot() + (at - m:GetBoundingBox().Position))
	end
	stream(arch, true, true)

	-- windows: lit at night by Ambience
	local function lit(p: BasePart)
		Kit.tag(p, "NightGlow", { GlowColor = Glow.NIGHT_WINDOW })
	end
	local function plaster(p: BasePart)
		p.Material, p.MaterialVariant, p.Color = M.Plaster, "", PLASTER -- the photo variant reads as dirty brown
	end
	local function stone(p: BasePart)
		p.Material, p.MaterialVariant, p.Color = M.Limestone, "Aev_IvoryStone", STONE
	end
	local function tiles(p: BasePart)
		p.Material, p.MaterialVariant, p.Color = M.ClayRoofTiles, "Aev_TerracottaRoof", TILE
	end
	local function wood(p: BasePart)
		p.Material, p.MaterialVariant, p.Color = M.WoodPlanks, "", DOOR
	end

	-- a windmill facing east (+Z of its own frame), `k` times its base size
	local function windmill(parent: Instance, x: number, z: number, k: number)
		local origin = CFrame.new(x, ground(x, z) - 0.5, z) * CFrame.Angles(0, math.pi / 2, 0)
		local body = Kit.model(parent, "Windmill")
		local function box(
			name: string,
			sx: number,
			sy: number,
			sz: number,
			cf: CFrame,
			look: string,
			collide: boolean?
		): Part
			local scaled = CFrame.new(cf.Position * k) * cf.Rotation
			return Kit.part(body, name, V3(sx, sy, sz) * k, origin * scaled, look, collide)
		end
		-- one storey: eight leaning panels with a post on every corner
		local function storey(name: string, y0: number, h: number, r0: number, r1: number, look: string, post: number)
			local lean = -math.atan((r0 - r1) / h)
			local mid = (r0 + r1) / 2
			for side = 0, 7 do
				local turn = CFrame.Angles(0, side * math.pi / 4, 0)
				local face = turn * CFrame.new(0, y0 + h / 2, mid) * CFrame.Angles(lean, 0, 0)
				local w = 2 * mid * math.tan(math.pi / 8)
				local panel = box(name, w + 0.6, h, 1.4, face * CFrame.new(0, 0, -0.7), look)
				if look == "HStone" then
					stone(panel)
				else
					plaster(panel)
					box("Rail", w, 0.7, 0.5, face * CFrame.new(0, h / 2 - 0.4, 0.1), "HTimber", false)
					box("Rail", w, 0.7, 0.5, face * CFrame.new(0, -h / 2 + 0.4, 0.1), "HTimber", false)
					if side % 2 == 1 then
						local brace = CFrame.Angles(0, 0, math.atan2(w, h - 1.6) * (if side % 4 == 1 then 1 else -1))
						box(
							"Brace",
							0.6,
							math.sqrt(w * w + (h - 1.6) ^ 2),
							0.4,
							face * CFrame.new(0, 0, 0.1) * brace,
							"HTimber",
							false
						)
					elseif side ~= 4 then
						lit(box("Window", 1.8, 3, 0.4, face * CFrame.new(0, 0.4, 0.15), "HGlass", false))
						box("Sill", 2.8, 0.5, 0.9, face * CFrame.new(0, -1.4, 0.3), "HTimber", false)
					end
				end
				if post > 0 then
					local corner = CFrame.Angles(0, (side + 0.5) * math.pi / 4, 0)
						* CFrame.new(0, y0 + h / 2, mid / math.cos(math.pi / 8))
						* CFrame.Angles(lean, 0, 0)
					box("Post", post, h, post, corner, "HTimber", false)
				end
			end
		end
		storey("Base", -8, 24, 11.5, 10, "HStone", 0)
		storey("Tower", 16, 13, 9.2, 8.2, "HPaper", 1.1)
		storey("Tower", 29, 12, 8.2, 7.2, "HPaper", 1.1)
		for side = 0, 7 do -- the balcony: floor, rail and its struts
			local turn = CFrame.Angles(0, side * math.pi / 4, 0)
			box("Deck", 11, 0.8, 6, turn * CFrame.new(0, 16, 10.4), "HTimber")
			box("Rail", 11, 0.5, 0.5, turn * CFrame.new(0, 19.4, 13.1), "HTimber", false)
			box(
				"Post",
				0.7,
				3.4,
				0.7,
				turn * CFrame.Angles(0, math.pi / 8, 0) * CFrame.new(0, 18, 14.2),
				"HTimber",
				false
			)
			box(
				"Strut",
				0.8,
				5.4,
				0.8,
				turn * CFrame.new(0, 13.8, 11.7) * CFrame.Angles(math.rad(42), 0, 0),
				"HTimber",
				false
			)
		end
		-- the cap: two roof slopes with their ridge along the axle, and timber ends
		for _, s in { -1, 1 } do
			local wedge = Instance.new("WedgePart")
			wedge.Name = "Roof"
			wedge.Anchored = true
			wedge.Size = V3(21, 11, 9.5) * k
			wedge.CFrame = origin
				* CFrame.new(V3(s * 4.75, 46.5, 0) * k)
				* CFrame.Angles(0, if s > 0 then -math.pi / 2 else math.pi / 2, 0)
			Kit.apply(wedge, "HRoof")
			tiles(wedge)
			wedge.Parent = body
		end
		box("CapBeam", 17, 1.2, 19, CFrame.new(0, 41, 0), "HTimber", false)
		box("Axle", 2, 2, 11, CFrame.new(0, 44, 11), "HTimber", false)
		-- the arched door
		box("DoorFrame", 6.6, 10.5, 1, CFrame.new(0, 5, 11.1), "HTimber", false)
		wood(box("Door", 4.6, 7, 1, CFrame.new(0, 4.4, 11.4), "HTimber", false))
		local top =
			box("Door", 1, 4.6, 4.6, CFrame.new(0, 7.9, 11.55) * CFrame.Angles(0, math.pi / 2, 0), "HTimber", false)
		top.Shape = Enum.PartType.Cylinder
		wood(top)
		stream(body, true, false)
		-- a photo spot on the grass in front of the door: a reason to walk up, and the best view of the vale
		local front = origin * V3(0, 0, 24 * k)
		local function rise(dx: number, dz: number): Vector3 -- along the ground, over 6 studs
			local a, b = front - V3(dx, 0, dz) * 3, front + V3(dx, 0, dz) * 3
			return V3(dx * 6, ground(b.X, b.Z) - ground(a.X, a.Z), dz * 6)
		end
		local side, ahead = rise(1, 0), rise(0, 1)
		local pad = Kit.part(
			body,
			"PhotoSpot",
			V3(6, 0.3, 6),
			CFrame.new(front.X, ground(front.X, front.Z) + 0.1, front.Z)
				* CFrame.fromMatrix(Vector3.zero, side.Unit, side:Cross(ahead).Unit * -1), -- lies on the slope
			"HStone",
			false
		)
		stone(pad)
		Kit.tag(pad, "PhotoSpot", { Label = "The Golden Vale" })

		-- the sails are their own model: SLIM skips anything that moves. Its pivot's up axis is the axle, so `Spin` turns it.
		local sails = Kit.model(parent, "WindmillSails")
		local hub = origin * CFrame.new(V3(0, 44, 16.6) * k)
		local function sail(name: string, sx: number, sy: number, sz: number, cf: CFrame, look: string): Part
			return Kit.part(
				sails,
				name,
				V3(sx, sy, sz) * k,
				hub * CFrame.new(cf.Position * k) * cf.Rotation,
				look,
				false
			)
		end
		sail("Hub", 3.4, 3.4, 2.2, CFrame.new(), "HTimber")
		for arm = 0, 3 do
			local turn = CFrame.Angles(0, 0, arm * math.pi / 2 + 0.35)
			sail("Spar", 0.9, 26, 0.7, turn * CFrame.new(0, 13, 0), "HTimber")
			local cloth =
				sail("Cloth", 6.4, 19, 0.3, turn * CFrame.new(3.4, 16, 0.2) * CFrame.Angles(0, 0.16, 0), "HPaper")
			cloth.Material, cloth.Color = M.Fabric, Color3.fromRGB(244, 232, 206)
			for bar = 0, 4 do
				sail(
					"Bar",
					6.8,
					0.4,
					0.5,
					turn * CFrame.new(3.4, 6.7 + bar * 4.6, 0.4) * CFrame.Angles(0, 0.16, 0),
					"HTimber"
				)
			end
		end
		sails.WorldPivot = hub * CFrame.Angles(math.pi / 2, 0, 0)
		Kit.tag(sails, "Hover", { Hover = true, Spin = V.SAIL_SPIN, HoverRange = V.SAIL_RANGE })
		stream(sails, true, false)
		for _, p in sails:GetChildren() do
			if p:IsA("BasePart") then
				p.CastShadow = false -- a turning caster redraws the shadow map every frame
			end
		end
	end
	local mills = Kit.folder(area, "Windmills")
	for _, s in V.WINDMILLS do
		windmill(mills, s.x, s.z, s.scale)
	end
	-- the near windmill joins the hub's vista: a gold pillar and a minimap mark once the Meadowgate stone is unlocked
	local near = V.WINDMILLS[1]
	local vista = Kit.model(mills, "Vista")
	vista.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local mark = Kit.part(
		vista,
		"OldWindmill",
		V3(4, 4, 4),
		CFrame.new(near.x, ground(near.x, near.z) + 40, near.z),
		"HStone",
		false
	)
	mark.Transparency, mark.CanQuery, mark.CanTouch = 1, false, false
	Kit.tag(mark, "VistaLandmark", {
		RevealBy = "Meadowgate",
		Label = "The Old Windmill",
		Hint = "West road, over the golden meadow",
	})

	-- the village: closed half-timbered houses, plaster over a stone ground floor
	local village = Kit.folder(area, "Village")
	for i, h in V.HOUSES do
		local m = Kit.model(village, `House{i}`)
		local x0, x1, z0, z1 = h.x - h.w / 2, h.x + h.w / 2, h.z - h.d / 2, h.z + h.d / 2
		local y = footing(h.x, h.z, h.w / 2)
		local cx, cz = h.x, h.z
		local mid, top = y + 11, y + 21
		stone(Kit.part(m, "Stone", V3(h.w, 15, h.d), CFrame.new(cx, mid - 7.5, cz), "HStone"))
		plaster(Kit.part(m, "Upper", V3(h.w + 2, 10, h.d + 2), CFrame.new(cx, mid + 5, cz), "HPaper"))
		for _, ry in { mid, top - 0.5 } do
			Kit.part(m, "Beam", V3(h.w + 2.8, 1, h.d + 2.8), CFrame.new(cx, ry, cz), "HTimber", false)
		end
		-- posts, windows and braces on the four upper walls
		local walls: { { any } } = {
			{ CFrame.new(cx, mid + 5, z1 + 1), h.w + 2 },
			{ CFrame.new(cx, mid + 5, z0 - 1) * CFrame.Angles(0, math.pi, 0), h.w + 2 },
			{ CFrame.new(x1 + 1, mid + 5, cz) * CFrame.Angles(0, math.pi / 2, 0), h.d + 2 },
			{ CFrame.new(x0 - 1, mid + 5, cz) * CFrame.Angles(0, -math.pi / 2, 0), h.d + 2 },
		}
		for _, wall in walls do
			local cf, w = wall[1] :: CFrame, wall[2] :: number
			local bays = math.round(w / 6)
			local step = w / bays
			for b = 0, bays do
				Kit.part(m, "Post", V3(0.9, 9, 0.8), cf * CFrame.new(-w / 2 + b * step, 0, 0.1), "HTimber", false)
			end
			for b = 1, bays do
				local at = cf * CFrame.new(-w / 2 + (b - 0.5) * step, 0, 0.1)
				if b == 1 or b == bays then
					local turn = CFrame.Angles(0, 0, math.atan2(step, 9) * (if b == 1 then -1 else 1))
					Kit.part(m, "Brace", V3(0.7, math.sqrt(step * step + 81) - 1, 0.5), at * turn, "HTimber", false)
				elseif b % 2 == 0 then
					lit(Kit.part(m, "Window", V3(2.6, 3.6, 0.4), at * CFrame.new(0, 0.6, 0.1), "HGlass", false))
					Kit.part(m, "Sill", V3(3.6, 0.5, 1), at * CFrame.new(0, -1.5, 0.3), "HTimber", false)
				end
			end
		end
		Kit.gable(m, "Roof", { x0 = x0 - 1, z0 = z0 - 1, x1 = x1 + 1, z1 = z1 + 1 }, top, 12, 2.5, "HRoof")
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Material == M.RoofShingles then
				tiles(p)
			end
		end
		stone(Kit.part(m, "Chimney", V3(3.4, 14, 3.4), CFrame.new(cx + h.w * 0.28, top + 7, cz - h.d * 0.2), "HStone"))
		local doorZ = if h.door > 0 then z1 else z0
		Kit.part(m, "DoorFrame", V3(7, 9.5, 1), CFrame.new(cx, y + 4.7, doorZ), "HTimber", false)
		wood(Kit.part(m, "Door", V3(5.2, 8.4, 1.4), CFrame.new(cx, y + 4.2, doorZ), "HTimber", false))
		stream(m, false, false)
	end

	-- the vale's roads are warm packed earth from the hub's edge out: their cobbles turn to Ground, chunk by chunk
	for cx = chunk(x0), chunk(x1) do
		for cz = chunk(z0), chunk(z1) do
			local x, z = (cx - 1) * 256 - HALF, (cz - 1) * 256 - HALF
			local region = Region3.new(V3(x, -64, z), V3(math.min(x + 256, HUB_EDGE), 448, z + 256))
			workspace.Terrain:ReplaceMaterial(region, 4, M.Cobblestone, M.Ground)
			task.wait()
		end
	end

	-- the packed-dirt square: grass turns to earth, column by column, in a ragged circle
	local plaza = V.PLAZA
	for x = plaza.x - plaza.r, plaza.x + plaza.r, 4 do
		for z = plaza.z - plaza.r, plaza.z + plaza.r, 4 do
			local reach = plaza.r * (0.88 + 0.12 * math.noise(x / 11, z / 11, 3.7))
			if (x - plaza.x) ^ 2 + (z - plaza.z) ^ 2 < reach * reach then
				local y = ground(x, z)
				local region = Region3.new(V3(x - 2, y - 8, z - 2), V3(x + 2, y + 4, z + 2)):ExpandToGrid(4)
				workspace.Terrain:ReplaceMaterial(region, 4, M.Grass, M.Ground)
				workspace.Terrain:ReplaceMaterial(region, 4, M.LeafyGrass, M.Ground)
			end
		end
	end
	for _, p in V.PROPS do
		local cf = CFrame.new(p.x, footing(p.x, p.z, 3) - 0.3, p.z) * CFrame.Angles(0, math.rad(p.yaw), 0)
		stream(place(village, p.asset, cf, Vector3.one), false, true)
	end

	-- round clumped trees, never on a road, a pad or a steep bank
	local groves = Kit.folder(area, "Groves")
	local others = OverlapParams.new()
	others.FilterType = Enum.RaycastFilterType.Exclude
	others.FilterDescendantsInstances = { workspace.Terrain, area }
	local function taken(at: Vector2): boolean -- something the open world already planted or built here
		for _, p in workspace:GetPartBoundsInRadius(V3(at.X, ground(at.X, at.Y) + 8, at.Y), 20, others) do
			if p.Transparency < 1 then
				return true
			end
		end
		return false
	end
	local trees = 0
	for i, g in V.GROVES do
		local grove = Kit.model(groves, `Grove{i}`)
		local spots: { Vector2 } = {}
		for _ = 1, 80 do
			if #spots == g.n then
				break
			end
			local r, t = V.GROVE_R * math.sqrt(rng:NextNumber()), rng:NextNumber(0, 2 * math.pi)
			local at = Vector2.new(g.x + math.cos(t) * r, g.z + math.sin(t) * r)
			local free = H.open(at.X, at.Y, 14)
			for _, s in spots do
				free = free and (s - at).Magnitude > 19
			end
			if free and not taken(at) then
				table.insert(spots, at)
			end
		end
		local leaf = LEAF[i % #LEAF + 1]
		for k, at in spots do
			local s = rng:NextNumber(0.75, 1.15)
			local cf = CFrame.new(at.X, footing(at.X, at.Y, 2) - 0.5, at.Y)
				* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			place(grove, ({ "Oak_A", "Oak_C", "Oak_B" })[k % 3 + 1], cf, V3(s, s, s), function(p)
				local n = string.lower(p.Name)
				if string.find(n, "lea") or string.find(n, "canopy") or string.find(n, "foliage") then
					-- plain Grass is matte; the canopy photo variant turns these round clumps dark and glossy
					p.Material, p.MaterialVariant = M.Grass, ""
					p.CastShadow = n ~= "leafdark" -- the inner clumps: their shadow falls inside the outer ones'
					p.Color = if n == "leafdark" then LEAF_SHADE else leaf:Lerp(LEAF[1], rng:NextNumber(0, 0.5))
				end
			end)
			trees += 1
		end
		stream(grove, false, true)
	end

	local parts = 0
	for _, d in area:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d.Material == M.WoodPlanks and not d.CanCollide and math.min(d.Size.X, d.Size.Y, d.Size.Z) < 1.6 then
				d.CastShadow = false -- thin trim on a wall that already casts
			end
		end
	end
	return `{settled}; {#V.PILLARS} pillars, 1 arch, {#V.WINDMILLS} windmills, {#V.HOUSES} houses, {#V.PROPS} props, {trees} trees, {parts} parts`
end
