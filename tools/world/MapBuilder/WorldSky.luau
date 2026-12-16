--!strict
-- Sky archipelago works: the `SkyGate` part in front of the portal arch on the central island A (PlayerIsland puts the
-- "Return to Aevrathos" prompt on it and lands archipelago arrivals 18 studs out along its LookVector), and a stone
-- book-bridge from A up to the north island D (the only island with no bridge): two closed stone books as ramps
-- (15.3 degrees) meeting on a round book-stack landing, a cap over D's stone rim and a wedge down to its grass.
-- Heights measured in place: A grass 980, A rim 982.2 (from 2.5 inside the rim point to 1.5 out); D grass 1020,
-- D rim 1022.2 (2.5 either side of its rim point).
-- Run after WorldLandmarks: require(...MapBuilder:Clone())("WorldSky"). Safe to re-run (rebuilds SkyIslands.SkyWorks).
local PIVOT = Vector3.new(3800, 980, -801) -- SkyIslands pivot when these points were measured
local RIM_A = Vector3.new(3700, 980, -779) -- A's rim, north-west side (clear of the gate's wings)
local LANDING = Vector3.new(3612, 0, -757)
local RIM_D = Vector3.new(3646.2, 1020, -684) -- D's rim, facing the landing
local GATE = CFrame.lookAt(Vector3.new(3785, 986, -818), Vector3.new(3785, 986, -900)) -- in front of the crystal, facing the plaza
local LOW, HIGH = 980, 1022.4 -- ramp foot on A's grass, top over D's rim
local LAND_R = 14.5
local WIDTH = 16

local STONE = Color3.fromRGB(96, 92, 104)
local PAGES = Color3.fromRGB(236, 226, 200)
local GOLD = Color3.fromRGB(212, 175, 55)
local RIBBON = Color3.fromRGB(150, 32, 44)

return function(Kit: any): string
	local landmarks = Kit.area("OpenWorld", "jackon-jn"):FindFirstChild("Landmarks")
	local model = landmarks and landmarks:FindFirstChild("SkyIslands")
	assert(model and model:IsA("Model"), "WorldSky: run WorldLandmarks first (no Landmarks.SkyIslands)")
	assert((model:GetPivot().Position - PIVOT).Magnitude < 1, "WorldSky: SkyIslands moved; re-measure the points")
	local old = model:FindFirstChild("SkyWorks")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "SkyWorks"
	local count = 0
	local VARIANT = { [Enum.Material.Limestone] = "Aev_IvoryStone", [Enum.Material.Metal] = "Aev_TarnishedGold" }

	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.MaterialVariant = VARIANT[material] or "" -- photo maps on pages and gilt (QA gate 2026-12-16: no default plastic)
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = folder
		count += 1
		return p
	end

	-- A closed stone book lying from a to b, its top cover's upper face through both points (the walking surface).
	local function book(name: string, a: Vector3, b: Vector3, rails: boolean)
		local length = (b - a).Magnitude
		local cf = CFrame.lookAt((a + b) / 2, b)
		local up, right = cf.UpVector, cf.RightVector
		part(name .. "Cover", Vector3.new(WIDTH, 1, length), cf - up * 0.5, STONE, Enum.Material.Slate)
		local pages = part(
			name .. "Pages",
			Vector3.new(WIDTH - 1, 2.6, length - 1),
			cf - up * 2.3,
			PAGES,
			Enum.Material.Limestone
		)
		pages.CastShadow = false
		part(name .. "Back", Vector3.new(WIDTH, 1, length), cf - up * 4.1, STONE, Enum.Material.Slate)
		part(
			name .. "Spine",
			Vector3.new(1.2, 4.6, length),
			cf - up * 2.3 + right * (WIDTH / 2 + 0.6),
			GOLD,
			Enum.Material.Metal
		)
		local ribbon =
			part(name .. "Ribbon", Vector3.new(1.4, 0.1, length), cf + up * 0.07, RIBBON, Enum.Material.Fabric)
		ribbon.CanCollide, ribbon.CanQuery, ribbon.CanTouch, ribbon.CastShadow = false, false, false, false
		if rails then
			for _, side in { -1, 1 } do
				part(
					name .. "Rail",
					Vector3.new(0.8, 2.2, length),
					cf + up * 1.1 + right * side * (WIDTH / 2 - 0.4),
					GOLD,
					Enum.Material.Metal
				)
			end
		end
	end

	-- Path: A's grass up to the landing, then up to D's rim. One slope for both ramps.
	local d1 = Vector3.new(LANDING.X - RIM_A.X, 0, LANDING.Z - RIM_A.Z).Unit
	local d2 = Vector3.new(RIM_D.X - LANDING.X, 0, RIM_D.Z - LANDING.Z).Unit
	local start = RIM_A - d1 * 11 -- far enough in that the ramp clears A's rim (982.2 from 2.5 inside)
	local foot1 = Vector3.new(LANDING.X, 0, LANDING.Z) - d1 * 12
	local foot2 = Vector3.new(LANDING.X, 0, LANDING.Z) + d2 * 12
	local top2 = RIM_D - d2 * 3 -- just before D's rim
	local run1 = Vector3.new(foot1.X - start.X, 0, foot1.Z - start.Z).Magnitude
	local run2 = Vector3.new(top2.X - foot2.X, 0, top2.Z - foot2.Z).Magnitude
	local slope = (HIGH - LOW) / (run1 + run2)
	local landY = LOW + slope * run1
	book("RampA", Vector3.new(start.X, LOW, start.Z), Vector3.new(foot1.X, landY, foot1.Z), true)
	book("RampD", Vector3.new(foot2.X, landY, foot2.Z), Vector3.new(top2.X, HIGH, top2.Z), true)

	-- Landing: three stacked round books, the top one's face at landY, with a gold page edge.
	local centre = Vector3.new(LANDING.X, landY, LANDING.Z)
	local upright = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis (X) points up
	part(
		"LandingTop",
		Vector3.new(1.6, LAND_R * 2, LAND_R * 2),
		CFrame.new(centre - Vector3.new(0, 0.8, 0)) * upright,
		STONE,
		Enum.Material.Slate
	)
	part(
		"LandingPages",
		Vector3.new(2.4, LAND_R * 2 - 1, LAND_R * 2 - 1),
		CFrame.new(centre - Vector3.new(0, 2.8, 0)) * upright,
		PAGES,
		Enum.Material.Limestone
	)
	part(
		"LandingBook2",
		Vector3.new(3, LAND_R * 2 - 3, LAND_R * 2 - 3),
		CFrame.new(centre - Vector3.new(0, 5.5, 0)) * CFrame.Angles(0, 0.6, 0) * upright,
		STONE,
		Enum.Material.Slate
	)
	part(
		"LandingBook3",
		Vector3.new(3, LAND_R * 2 - 7, LAND_R * 2 - 7),
		CFrame.new(centre - Vector3.new(0, 8.5, 0)) * CFrame.Angles(0, 1.3, 0) * upright,
		PAGES,
		Enum.Material.Limestone
	)
	part(
		"LandingEdge",
		Vector3.new(0.6, LAND_R * 2 + 0.6, LAND_R * 2 + 0.6),
		CFrame.new(centre - Vector3.new(0, 1.9, 0)) * upright,
		GOLD,
		Enum.Material.Metal
	)

	-- Two lanterns on the free side of the landing (away from both ramps), walk-through.
	local away = (d1 - d2).Unit -- the ramps leave toward -d1 and +d2
	for i, turn in { -0.7, 0.7 } do
		local dir = CFrame.Angles(0, turn, 0):VectorToWorldSpace(away)
		local at = centre + dir * (LAND_R - 2)
		local post = part(
			"LanternPost" .. i,
			Vector3.new(0.8, 7, 0.8),
			CFrame.new(at + Vector3.new(0, 3.5, 0)),
			GOLD,
			Enum.Material.Metal
		)
		post.CanCollide = false
		local glass = part(
			"Lantern" .. i,
			Vector3.new(1.6, 1.6, 1.6),
			CFrame.new(at + Vector3.new(0, 7.6, 0)),
			Color3.fromRGB(255, 214, 140),
			Enum.Material.Neon
		)
		glass.CanCollide, glass.CanQuery, glass.CastShadow = false, false, false
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 200, 130)
		light.Range = 22
		light.Brightness = 1.2
		light.Parent = glass
	end

	-- D side: a flat cap over the stone rim, then a wedge down to the grass.
	local capFrom, capTo = RIM_D - d2 * 3, RIM_D + d2 * 3
	book("CapD", Vector3.new(capFrom.X, HIGH, capFrom.Z), Vector3.new(capTo.X, HIGH, capTo.Z), false)
	local wedgeEnd = RIM_D + d2 * 12
	local wedgeFrom = Vector3.new(capTo.X, HIGH, capTo.Z)
	local wedgeTo = Vector3.new(wedgeEnd.X, 1020, wedgeEnd.Z)
	local wcf = CFrame.lookAt((wedgeFrom + wedgeTo) / 2, wedgeTo)
	part(
		"StepDownD",
		Vector3.new(WIDTH, 1, (wedgeTo - wedgeFrom).Magnitude),
		wcf - wcf.UpVector * 0.5,
		STONE,
		Enum.Material.Slate
	)

	-- The return gate's prompt holder: invisible, no collision, query or touch.
	local gate = part("SkyGate", Vector3.new(14, 12, 2), GATE, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	gate.Transparency = 1
	gate.CanCollide, gate.CanQuery, gate.CanTouch, gate.CastShadow = false, false, false, false
	Kit.tag(gate, "SkyGate")

	folder.Parent = model
	return string.format(
		"Sky works: %d parts, ramps %.1f deg, landing y %.1f",
		count,
		math.deg(math.atan(slope)),
		landY
	)
end
