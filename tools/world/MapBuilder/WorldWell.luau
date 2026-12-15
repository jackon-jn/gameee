--!strict
-- The forest well: a stone well-house on the surface at POI.wellHouse and a 16 x 16 shaft down to the Starlight
-- Abyss plaza, with the elevator platform (a PrismaticConstraint servo the WellElevator system drives), station
-- gates and prompt anchors. Tag WellElevator on the model; TopY / BottomY are the platform's centre heights.
-- Run after WorldTerrain and WorldUnderground. It also carves the shaft through the terrain shell.
local INNER = 8 -- half width of the shaft
local WALL = 4 -- one voxel, so the grid-aligned carve leaves no gap outside the walls

return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local pois = Kit.folder(area, "POIs")
	local old = pois:FindFirstChild("ForestWell")
	if old then
		old:Destroy()
	end
	local model = Kit.model(pois, "ForestWell")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local wx, wz = W.POI.wellHouse.X, W.POI.wellHouse.Y
	local ground = (H.sample(wx, wz))
	local floorY = W.UNDER.starlightAbyss.floorY
	-- platform centres (2 thick): its top at ground + 0.5; at the bottom it rests on the abyss landing slab
	-- (DeckAbyPath, 0.6 above the floor), so a lower stop never counts as arrived
	local topY, bottomY = ground - 0.5, floorY + 1.6
	local base = floorY + 2 -- shaft walls start in the plaza
	local wallTop = ground + 16

	-- Carve on the 4-stud voxel grid out to the walls' outer faces (the walls fill that ring): a terrain surface bulges a
	-- little past its voxel, and one touching the shaft jammed the platform.
	workspace.Terrain:FillRegion(
		Region3.new(
			Vector3.new(wx - INNER - WALL, ground - 40, wz - INNER - WALL),
			Vector3.new(wx + INNER + WALL, ground + 10, wz + INNER + WALL)
		):ExpandToGrid(4),
		4,
		Enum.Material.Air
	)

	local function wall(name: string, centre: Vector3, size: Vector3)
		local p = Kit.part(model, name, size, CFrame.new(centre), "Stone")
		p.Color = Color3.fromRGB(150, 146, 140)
		return p
	end
	local wide = INNER * 2 + WALL * 2
	local fullH = wallTop - base
	local mid = (wallTop + base) / 2
	wall("WallNorth", Vector3.new(wx, mid, wz - INNER - WALL / 2), Vector3.new(wide, fullH, WALL))
	wall("WallEast", Vector3.new(wx + INNER + WALL / 2, mid, wz), Vector3.new(WALL, fullH, wide))
	wall("WallWest", Vector3.new(wx - INNER - WALL / 2, mid, wz), Vector3.new(WALL, fullH, wide))
	-- South wall: solid from 14 above the plaza to the ground (the bottom door below it, the top door above it).
	local doorH = 14
	local southBottom = base + doorH
	wall(
		"WallSouth",
		Vector3.new(wx, (southBottom + ground) / 2, wz + INNER + WALL / 2),
		Vector3.new(wide, ground - southBottom, WALL)
	)
	wall("WallSouthTopCap", Vector3.new(wx, ground + doorH + 1, wz + INNER + WALL / 2), Vector3.new(wide, 2, WALL))
	local roof = wall("Roof", Vector3.new(wx, wallTop + 1.5, wz), Vector3.new(wide + 6, 3, wide + 6))
	roof.Color = Color3.fromRGB(110, 70, 60)
	local lamp = Kit.ball(model, "WellLamp", Vector3.new(wx, ground + 12, wz), 3, "Glow", false)
	Kit.light(lamp, Color3.fromRGB(255, 220, 160), 40, 2)
	-- A low stone ring and sign post around the door so the well reads as a building from far away.
	for i = 1, 4 do
		local a = i * math.pi / 2 + math.pi / 4
		local c = Kit.column(
			model,
			"Pillar",
			Vector3.new(wx + math.cos(a) * 20, ground, wz + math.sin(a) * 20),
			wallTop - ground + 3,
			3,
			"Marble"
		)
		c.Color = Color3.fromRGB(215, 210, 200)
	end

	-- Gates close the two doors while the platform is elsewhere (the system toggles CanCollide and Transparency).
	local function gate(name: string, y: number)
		local g = Kit.part(
			model,
			name,
			Vector3.new(INNER * 2, doorH, 1),
			CFrame.new(wx, y + doorH / 2, wz + INNER + WALL / 2),
			"Gold"
		)
		Kit.tag(g, "WellElevatorGate", { Station = if name == "GateTop" then "Top" else "Bottom" })
		return g
	end
	gate("GateTop", ground)
	gate("GateBottom", base)

	-- Rail (anchored), platform and railings (one unanchored assembly).
	local travel = topY - bottomY
	local rail = Kit.part(model, "Rail", Vector3.new(1, 1, 1), CFrame.new(wx, bottomY, wz), "Iron", false)
	rail.Transparency = 1
	local railAtt = Instance.new("Attachment")
	railAtt.Name = "RailAttachment"
	railAtt.CFrame = CFrame.Angles(0, 0, math.rad(90)) -- the slide axis points up
	railAtt.Parent = rail
	local platform = Kit.part(
		model,
		"Platform",
		Vector3.new(INNER * 2 - 0.4, 2, INNER * 2 - 0.4),
		CFrame.new(wx, bottomY, wz),
		"Gold"
	)
	platform.Anchored = false
	platform.CustomPhysicalProperties = PhysicalProperties.new(10, 0.8, 0, 1, 1)
	local platAtt = Instance.new("Attachment")
	platAtt.Name = "PlatformAttachment"
	platAtt.CFrame = CFrame.Angles(0, 0, math.rad(90))
	platAtt.Parent = platform
	local slide = Instance.new("PrismaticConstraint")
	slide.Attachment0 = railAtt
	slide.Attachment1 = platAtt
	slide.LimitsEnabled = true
	slide.LowerLimit = 0
	slide.UpperLimit = travel
	slide.ActuatorType = Enum.ActuatorType.Servo
	slide.Speed = Kit.shared("Bosses").ELEVATOR.speed
	slide.ServoMaxForce = 1e8
	slide.TargetPosition = 0
	slide.Parent = platform
	for _, side in { { 0, -1 }, { 1, 0 }, { -1, 0 } } do
		local along = side[1] ~= 0
		local r = Kit.part(
			model,
			"Railing",
			Vector3.new(if along then 0.6 else INNER * 2 - 0.4, 4, if along then INNER * 2 - 0.4 else 0.6),
			CFrame.new(wx + side[1] * (INNER - 0.5), bottomY + 3, wz + side[2] * (INNER - 0.5)),
			"Iron"
		)
		r.Anchored = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = platform, r
		weld.Parent = r
	end

	-- Invisible anchors for the station prompts, standing in front of each door.
	local function station(name: string, y: number)
		local p = Kit.part(model, name, Vector3.new(4, 4, 4), CFrame.new(wx, y + 3, wz + INNER + 5), "Glow", false)
		p.Transparency = 1
		return p
	end
	station("StationTop", ground)
	station("StationBottom", base)

	Kit.tag(model, "WellElevator", { TopY = topY, BottomY = bottomY })
	model:SetAttribute("Center", Vector3.new(wx, 0, wz))
	return `well at ({wx}, {wz}), ground {math.round(ground * 10) / 10}, travel {math.round(travel)} studs`
end
