--!strict
-- What stands in the Southern Sea's open water (SeaLayout.POIS) into Workspace.Map.OpenWorld.Deep: bell buoys, the
-- Inkdeep Light, paper reefs, the wreck of the Marginalia, the Sunken Cloister and the Drowned Scriptorium. Read off
-- the built terrain, so run it after WorldSea "rows". Anchored, safe to rerun, same result each time (seeded).
-- Every underwater piece carries a few warm lights: below y -100 nothing else shows it.
local WARM = Color3.fromRGB(255, 200, 120)
local INK = Color3.fromRGB(150, 175, 255)
local PROBE = Vector3.new(0, -900, 0) -- from y 400 past the Inkdeep's floor

return function(Kit: any): string
	local S = Kit.shared("SeaLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Deep")
	if old then
		old:Destroy()
	end
	local root = Kit.folder(area, "Deep")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 400, z), PROBE, params)
		return if hit then hit.Position.Y else (S.groundAt(x, z))
	end
	-- the lowest ground of a ring, so a plinth or a column never hangs over a slope
	local function lowest(x: number, z: number, r: number): number
		local y = ground(x, z)
		for a = 0, 3 do
			y = math.min(y, ground(x + r * math.cos(a * math.pi / 2), z + r * math.sin(a * math.pi / 2)))
		end
		return y
	end
	local function lamp(model: Model, at: Vector3, size: number, color: Color3, range: number): BasePart
		local ball = Kit.ball(model, "Lamp", at, size, "Firelight", false)
		ball.Color = color
		Kit.light(ball, color, range, 2)
		return ball
	end

	local build: { [string]: (Model, Vector2, Random) -> () } = {}

	-- A gilded bell in a small frame on a float; the lantern under its cap comes on at night (NightGlow).
	function build.Buoy(model, c)
		local y = S.SEA_Y
		local float = Kit.column(model, "Float", Vector3.new(c.X, y - 1.5, c.Y), 3, 11, "HTimber", true)
		Kit.column(model, "Rim", Vector3.new(c.X, y - 0.2, c.Y), 0.9, 11.8, "BanCrimson", false)
		for a = 0, 3 do
			local t = math.pi / 4 + a * math.pi / 2
			local foot = Vector3.new(c.X + 3.6 * math.cos(t), y + 1.5, c.Y + 3.6 * math.sin(t))
			local head = Vector3.new(c.X + 1.4 * math.cos(t), y + 12, c.Y + 1.4 * math.sin(t))
			local cf = CFrame.lookAt((foot + head) / 2, head)
			Kit.part(model, "Post", Vector3.new(0.6, 0.6, (head - foot).Magnitude), cf, "HIron", false)
		end
		Kit.column(model, "Bell", Vector3.new(c.X, y + 5, c.Y), 3, 3, "HGold", false)
		local lantern = Kit.ball(model, "Lantern", Vector3.new(c.X, y + 13, c.Y), 2.4, "Firelight", false)
		Kit.light(lantern, WARM, 45, 2)
		Kit.tag(lantern, "NightGlow", { GlowColor = WARM })
		Kit.column(model, "Cap", Vector3.new(c.X, y + 14.2, c.Y), 0.8, 3.6, "HGold", false)
		model.PrimaryPart = float
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		Kit.tag(model, "Hover", { Hover = true, HoverAmp = 0.8, HoverPeriod = 4.5, HoverRange = 500 })
	end

	-- The Inkdeep Light: a lighthouse on the corner stack, and a sea wind up its south face (as WorldCoast's).
	function build.Beacon(model, c)
		local y = lowest(c.X, c.Y, 12)
		Kit.part(model, "Plinth", Vector3.new(26, 10, 26), CFrame.new(c.X, y + 1, c.Y), "DarkAshlar", true)
		Kit.column(model, "Tower", Vector3.new(c.X, y + 6, c.Y), 62, 15, "Marble", true)
		Kit.column(model, "Band", Vector3.new(c.X, y + 30, c.Y), 2, 16, "HGold", false)
		Kit.column(model, "Gallery", Vector3.new(c.X, y + 68, c.Y), 2.5, 21, "DarkAshlar", false)
		Kit.column(model, "Lantern", Vector3.new(c.X, y + 70.5, c.Y), 9, 10, "Crystal", false)
		lamp(model, Vector3.new(c.X, y + 75, c.Y), 6, WARM, 60)
		Kit.ball(model, "Dome", Vector3.new(c.X, y + 79.5, c.Y), 11, "HGold", false)
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- the mark for the whole eastern sea

		local near, far, low, high = c.Y + 28, c.Y + 72, S.SEA_Y - 10, y + 24
		local mid = Vector3.new(c.X, (low + high) / 2, (near + far) / 2)
		local wind =
			Kit.part(model, "SeaWind", Vector3.new(28, high - low, far - near), CFrame.new(mid), "Glass", false)
		wind.Transparency = 1
		wind.CanQuery = false
		wind.CanTouch = false
		Kit.tag(wind, "Updraft", { Power = 80 })
		local ring = Kit.column(model, "WindRing", Vector3.new(c.X, S.SEA_Y, far - 14), 0.4, 22, "Glass", false)
		ring.Color = Color3.fromRGB(180, 240, 255)
		Kit.tag(ring, "Pulse", { PulseLow = 0.3, PulseHigh = 0.8, PulsePeriod = 2 })
	end

	-- Corals like opened fans of paper, and quill spikes between them.
	function build.Reef(model, c, rng)
		local looks = { "HPaper", "BanCrimson", "BanEmber", "InlayTeal" }
		for i = 1, 8 do
			local a, d = rng:NextNumber(0, 2 * math.pi), 40 * math.sqrt(rng:NextNumber())
			local x, z = c.X + d * math.cos(a), c.Y + d * math.sin(a)
			local at = CFrame.new(x, ground(x, z) - 0.5, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
			local tall, look = rng:NextNumber(8, 17), looks[rng:NextInteger(1, #looks)]
			for leaf = -1, 1 do
				local blade = at
					* CFrame.Angles(0, leaf * 0.5, leaf * math.rad(24))
					* CFrame.new(0, tall * (0.5 - 0.06 * math.abs(leaf)), 0)
				Kit.part(model, "Fan", Vector3.new(tall * 0.42, tall, 0.5), blade, look, false)
			end
			if i % 2 == 0 then
				local lean = CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3))
				local spike = at * CFrame.new(5, 0, 3) * lean * CFrame.new(0, tall * 0.7, 0)
				Kit.part(model, "Quill", Vector3.new(0.9, tall * 1.4, 0.9), spike, "BanIvory", false)
			end
		end
		lamp(model, Vector3.new(c.X, ground(c.X, c.Y) + 5, c.Y), 2, WARM, 40)
	end

	-- The Marginalia: a ship that carried books, broken in two along the shelf; its sail is a torn page.
	function build.Wreck(model, c)
		local inward = (S.INKDEEP.c - c).Unit
		local base = CFrame.lookAt(
			Vector3.new(c.X, lowest(c.X, c.Y, 14) + 2, c.Y),
			Vector3.new(c.X - inward.Y, lowest(c.X, c.Y, 14) + 2, c.Y + inward.X)
		)
		for half, s in { 1, -1 } do
			-- each half lies on its own side, bow and stern 6 studs apart
			local hull = base * CFrame.new(0, 0, s * 26) * CFrame.Angles(0, half * 0.12, s * math.rad(13))
			Kit.part(model, "Keel", Vector3.new(3, 3, 42), hull, "HTimber", true)
			Kit.part(model, "Hold", Vector3.new(15, 1, 38), hull * CFrame.new(0, 2, 0), "Wood", true)
			for rib = -2, 2 do
				local taper = 1 - 0.12 * math.max(0, rib * s) -- narrower toward the ends
				for _, side in { 1, -1 } do
					local cf = hull * CFrame.new(side * 9.5 * taper, 8, rib * 9) * CFrame.Angles(0, 0, -side * 0.22)
					Kit.part(model, "Rib", Vector3.new(1.4, 17, 1.4), cf, "HTimber", false)
				end
			end
			for _, side in { 1, -1 } do
				for strake = 0, if side == s then 2 else 1 do -- the upper planks of one side are gone
					local cf = hull
						* CFrame.new(side * (8.6 + strake * 1.1), 3.5 + strake * 4.6, 0)
						* CFrame.Angles(0, 0, -side * 0.22)
					Kit.part(model, "Strake", Vector3.new(0.9, 4, 38 - strake * 7), cf, "Wood", true)
				end
			end
		end
		local mast = base * CFrame.new(-2, 24, 18) * CFrame.Angles(0.2, 0, 0.25)
		Kit.part(model, "Mast", Vector3.new(2, 46, 2), mast, "HTimber", true)
		Kit.part(model, "Yard", Vector3.new(26, 1.2, 1.2), mast * CFrame.new(0, 14, 0), "HTimber", false)
		Kit.part(model, "Sail", Vector3.new(13, 20, 0.3), mast * CFrame.new(-5, 4, 0.8), "HPaper", false)
		Kit.part(
			model,
			"Sail",
			Vector3.new(7, 11, 0.3),
			mast * CFrame.new(7, 8, 0.8) * CFrame.Angles(0, 0, 0.15),
			"HPaper",
			false
		)
		lamp(model, (mast * CFrame.new(0, 21, 2)).Position, 2.2, WARM, 60)
		lamp(model, (base * CFrame.new(0, 6, -26)).Position, 2.2, WARM, 45)
	end

	-- A ring of columns, `broken` picking the snapped ones; whole neighbours carry a lintel.
	local function ring(model: Model, c: Vector2, r: number, n: number, h: number, width: number, rng: Random)
		local tops: { [number]: Vector3 } = {}
		for i = 0, n - 1 do
			local a = i / n * 2 * math.pi
			local x, z = c.X + r * math.cos(a), c.Y + r * math.sin(a)
			local y = lowest(x, z, width / 2) - 1
			local whole = i % 3 ~= 0
			local tall = if whole then h else h * rng:NextNumber(0.3, 0.6)
			Kit.column(model, "Base", Vector3.new(x, y, z), 3, width * 1.5, "DarkAshlar", true)
			Kit.column(model, "Column", Vector3.new(x, y + 3, z), tall, width, "Marble", true)
			if whole then
				tops[i] = Vector3.new(x, y + 3 + tall, z)
			end
		end
		for i, top in tops do
			local nextTop = tops[(i + 1) % n]
			if nextTop then
				local span = (nextTop - top).Magnitude + width
				local cf = CFrame.lookAt((top + nextTop) / 2 + Vector3.new(0, 1.5, 0), nextTop + Vector3.new(0, 1.5, 0))
				Kit.part(model, "Lintel", Vector3.new(width * 1.2, 3, span), cf, "DarkAshlar", true)
			end
		end
	end

	function build.Columns(model, c, rng)
		ring(model, c, 34, 8, 26, 5, rng)
		local y = ground(c.X + 8, c.Y - 6)
		local drum = CFrame.new(c.X + 8, y + 2, c.Y - 6) * CFrame.Angles(0, 0.7, 0)
		local fallen = Kit.part(model, "FallenColumn", Vector3.new(18, 5, 5), drum, "Marble", true)
		fallen.Shape = Enum.PartType.Cylinder
		for _, dx in { -14, 14 } do
			local at = Vector3.new(c.X + dx, ground(c.X + dx, c.Y + 8), c.Y + 8)
			Kit.column(model, "LampPost", at - Vector3.new(0, 1, 0), 7, 1, "HIron", false)
			lamp(model, at + Vector3.new(0, 7, 0), 2.2, WARM, 55)
		end
	end

	-- The Drowned Scriptorium: a stone book lying open on a dais, in a hall whose roof is gone. The chest stands 28
	-- studs north of the middle (SeaLayout.CHESTS), so the dais ends at 20.
	function build.Scriptorium(model, c, rng)
		ring(model, c, 60, 12, 40, 7, rng)
		local y = lowest(c.X, c.Y, 18)
		Kit.part(model, "Dais", Vector3.new(58, 5, 40), CFrame.new(c.X, y + 1.5, c.Y), "DarkAshlar", true)
		local top = CFrame.new(c.X, y + 4, c.Y) * CFrame.Angles(math.rad(-6), 0, 0)
		for _, s in { 1, -1 } do
			local leaf = top * CFrame.Angles(0, 0, s * math.rad(9)) * CFrame.new(s * 12.5, 3, 0)
			Kit.part(model, "Cover", Vector3.new(26, 1.4, 37), leaf * CFrame.new(0, -1.6, 0), "HCloth", true)
			Kit.part(model, "Page", Vector3.new(24, 2.4, 34), leaf, "HPaper", true)
			for line = 0, 5 do -- the writing, thin dark inlays
				local width = if line == 5 then 10 else 19
				local cf = leaf * CFrame.new((width - 19) / 2, 1.25, -11 + line * 4.4)
				Kit.part(model, "Line", Vector3.new(width, 0.2, 0.9), cf, "HObs", false)
			end
		end
		for i = 0, 3 do
			local a = math.pi / 4 + i * math.pi / 2
			local x, z = c.X + 42 * math.cos(a), c.Y + 42 * math.sin(a)
			local foot = Vector3.new(x, ground(x, z) - 1, z)
			Kit.column(model, "LampPost", foot, 11, 1.4, "HIron", false)
			local glow = lamp(model, foot + Vector3.new(0, 12, 0), 3.4, if i % 2 == 0 then WARM else INK, 60)
			Kit.tag(glow, "Pulse", { PulseLow = 0, PulseHigh = 0.35, PulsePeriod = 5 })
		end
	end

	local out = {}
	for i, poi in S.POIS do
		local model = Kit.model(root, poi.id)
		build[poi.kind](model, poi.c, Random.new(1000 + i))
		table.insert(out, `{poi.id} {#model:GetDescendants()}`)
	end
	return `WorldDeep: {table.concat(out, ", ")}`
end
