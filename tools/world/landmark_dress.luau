--!strict
-- Landmark Phase 2 (2026-12-18): dresses the three giant landmark greyboxes (the Book Tower at spawn, the Citadel,
-- the World Tree) with their kit meshes (art/lm_tower, art/lm_citadel, art/lm_tree, assembled into ServerStorage.AevKit
-- by aev_assemble as `shell` kits: the meshes draw, nothing of them collides).
-- Each greybox Model stays where it is, Persistent, and becomes the landmark: the meshes go in a child Model "Kit"; every
-- greybox part moves, hidden, into a child Folder "Impostor". The collidable ones stay collidable (they are the walkways
-- and walls players touch), and Ambience/Skyline.luau draws the whole Impostor folder as the far copy at low quality.
-- The lift in each greybox becomes a WellElevator (Systems/WellElevator), the old tower shaft and the old far landmarks
-- move to ServerStorage.MapArchive, the World Tree's crowns carry FarGlow, each top deck gets a PhotoSpot, and wind
-- streaks blow off each glide lip, with pink motes drifting under the tree's crowns.
-- Run through Studio MCP execute_luau in Edit:
--   return require(game.ServerStorage.WorldTools.landmark_dress:Clone())
-- After the section "Meshes" run the MapBuilder's "TowerRead" again: it paints the Book Tower's kit and its far copy.
-- Each section sets an attribute on Workspace.Map.SpawnHub.LandmarkGreybox and is skipped once set.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local RUN = {
	"Archive",
	"Meshes",
	"Lifts",
	"Crowns",
	"Photos",
	"Air",
	"Copy",
	"KitFloor",
	"RimFloor",
	"FarRead",
	"ShaftGuard",
	"MistRead",
}

local map: any = (workspace :: any).Map
assert(map.SpawnHub:GetAttribute("Owner") == "jackon-jn", "SpawnHub is not ours to change")
assert(map.OpenWorld:GetAttribute("Owner") == "jackon-jn", "OpenWorld is not ours to change")
local root: Instance = map.SpawnHub.LandmarkGreybox
local LOOKS = require(SS:WaitForChild("WorldTools"):WaitForChild("aev_materials"):Clone() :: ModuleScript) :: any
local ELEVATOR = (require :: any)((game:GetService("ReplicatedStorage") :: any).Shared.Bosses:Clone()).ELEVATOR

type Landmark = {
	greybox: Model,
	kit: string, -- the aev_assemble kit whose models dress it
	centre: Vector2, -- kit origin (x, z) at height 0
	lift: string,
	lip: Vector3, -- glide lip air box centre
	photo: Vector2, -- (x, z) on the top deck
	label: string,
	pit: Vector3?, -- centre of a 28x8x28 recess the kit mesh leaves round the lift column, filled here
}

local LANDMARKS: { Landmark } = {
	{
		greybox = map.SpawnHub.LandmarkGreybox.TowerGreybox,
		kit = "LmTowerKit",
		centre = Vector2.new(0, -260),
		lift = "SkyLift",
		lip = Vector3.new(80.9, 1410, -64.8),
		photo = Vector2.new(52.5, -132.5), -- on the deck, 10 studs in from the glide lip's root
		label = "the Book Tower gallery",
	},
	{
		greybox = map.OpenWorld.LandmarkGreybox.CitadelGreybox,
		kit = "LmCitadelKit",
		centre = Vector2.new(2150, -2150),
		lift = "SpireLift",
		lip = Vector3.new(2072.1, 1088, -1961.7),
		photo = Vector2.new(2100.1, -2030.0),
		label = "the Citadel balcony",
		pit = Vector3.new(2080, 456, -2121), -- Terrace 3 is dished round the SpireLift column (art/lm_citadel pit_top)
	},
	{
		greybox = map.OpenWorld.LandmarkGreybox.WorldTreeGreybox,
		kit = "LmTreeKit",
		centre = Vector2.new(2352, 2034),
		lift = "SeedLift",
		lip = Vector3.new(2130.3, 988, 1840.9),
		photo = Vector2.new(2185.8, 1890.0),
		label = "the World Tree's heart",
	},
}
-- greybox effects that stay visible as they are
local EFFECTS = { Beacon = true, BeaconBeam = true, CloudBelt1600 = true, FogSea = true }
-- tree greybox parts that were massing but are walked on (greybox.json col = true since Gate 1)
local TREE_SOLID = { Trunk = true, TrunkKnot = true, TrunkLeader = true }

local function anchorPart(name: string, cf: CFrame, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function exclude(extra: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = extra
	return params
end

local sections: { [string]: () -> string } = {}

-- The old Book Tower shaft and its upgrade shell stand inside the new tower; the old far Castle and World Tree stand
-- where the new Citadel and World Tree are; one spawn-grove oak grows inside the west satellite's base.
function sections.Archive(): string
	local archive: Instance = SS:FindFirstChild("MapArchive") or Instance.new("Folder")
	archive.Name = "MapArchive"
	archive.Parent = SS
	local moved = {}
	local function stash(inst: Instance?)
		if inst then
			inst:SetAttribute("From", inst:GetFullName())
			inst.Parent = archive
			table.insert(moved, inst.Name)
		end
	end
	local bte = map.SpawnHub.BookTowerEntrance
	stash(bte:FindFirstChild("TowerShaft"))
	stash(bte:FindFirstChild("TowerUpgrade"))
	stash(map.OpenWorld.Landmarks:FindFirstChild("Castle"))
	stash(map.OpenWorld.Landmarks:FindFirstChild("WorldTree"))
	for _, tree in map.SpawnHub.SpawnGrove.Trees:GetChildren() do
		local bark = tree:FindFirstChild("Bark")
		if bark and bark:IsA("BasePart") and (bark.Position - Vector3.new(-247, 80, -406)).Magnitude < 3 then
			stash(tree)
		end
	end
	return "archive: " .. table.concat(moved, ", ")
end

function sections.Meshes(): string
	local kits = SS:WaitForChild("AevKit")
	local report = {}
	for _, lm in LANDMARKS do
		local g = lm.greybox
		local kit = Instance.new("Model")
		kit.Name = "Kit"
		local meshes = 0
		for _, m in kits:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Kit") == lm.kit then
				local c = m:Clone()
				c:PivotTo(CFrame.new(lm.centre.X, 0, lm.centre.Y))
				c.Parent = kit
				meshes += #c:GetChildren()
			end
		end
		assert(meshes > 0, lm.kit .. " has no assembled models in ServerStorage.AevKit")
		local impostor = Instance.new("Folder")
		impostor.Name = "Impostor"
		local hidden, solid = 0, 0
		for _, child in g:GetChildren() do
			if child.Name == lm.lift or EFFECTS[child.Name] then
				continue
			end
			for _, p in child:GetDescendants() do
				if p:IsA("BasePart") then
					hidden += 1
					if TREE_SOLID[p.Name] then
						p.CanCollide = true
					end
					p:SetAttribute("Transparency", p.Transparency)
					p.Transparency = 1
					p.CastShadow = false
					p.CanTouch = false
					p.CanQuery = p.CanCollide
					solid += if p.CanCollide then 1 else 0
				end
			end
			if child:IsA("BasePart") then
				hidden += 1
				if TREE_SOLID[child.Name] then
					child.CanCollide = true
				end
				child:SetAttribute("Transparency", child.Transparency)
				child.Transparency = 1
				child.CastShadow = false
				child.CanTouch = false
				child.CanQuery = child.CanCollide
				solid += if child.CanCollide then 1 else 0
			end
			child.Parent = impostor
		end
		impostor.Parent = g
		kit.Parent = g
		g.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		CS:AddTag(g, "Skyline")
		table.insert(report, `{g.Name}: {meshes} meshes, {hidden} greybox parts hidden ({solid} still collide)`)
	end
	return table.concat(report, "\n")
end

-- Each greybox lift (an anchored Rail column, Platform and two station pads) becomes a WellElevator: the platform
-- slides on a servo PrismaticConstraint, flush with the floor at the bottom and with the deck at the top, railings on
-- the two sides nobody walks through, and a gate on the top deck edge that closes while the platform is away.
function sections.Lifts(): string
	local report = {}
	for _, lm in LANDMARKS do
		local m = lm.greybox:FindFirstChild(lm.lift) :: Model
		local plat = m:FindFirstChild("Platform") :: BasePart
		local rail = m:FindFirstChild("Rail") :: BasePart
		local sb = m:FindFirstChild("StationBottom") :: BasePart
		local st = m:FindFirstChild("StationTop") :: BasePart
		-- the kit meshes keep CanQuery (shell kit), so heights are read off the greybox and terrain only
		local params = exclude({ m, (lm.greybox :: any).Kit })
		local half = 10
		-- the highest floor under the platform's footprint at the bottom, and the deck beside the column at the top
		local floor, low, onTerrain = -math.huge, math.huge, false
		for _, o in
			{
				Vector3.zero,
				Vector3.new(half, 0, half),
				Vector3.new(-half, 0, half),
				Vector3.new(half, 0, -half),
				Vector3.new(-half, 0, -half),
			}
		do
			local at = plat.CFrame:PointToWorldSpace(o)
			local hit = workspace:Raycast(Vector3.new(at.X, plat.Position.Y + 30, at.Z), Vector3.new(0, -80, 0), params)
			assert(hit, m.Name .. " has no floor under its platform")
			floor = math.max(floor, hit.Position.Y)
			low = math.min(low, hit.Position.Y)
			onTerrain = onTerrain or hit.Instance:IsA("Terrain")
		end
		if onTerrain then
			-- uneven ground: a flat stone plinth, its top at the highest ground point, carries the platform
			local plinth = Instance.new("Part")
			plinth.Name = "LiftPlinth"
			plinth.Size = Vector3.new(24, floor - low + 4, 24)
			plinth.CFrame = CFrame.new(plat.Position.X, floor - plinth.Size.Y / 2, plat.Position.Z)
				* plat.CFrame.Rotation
			plinth.Anchored = true
			plinth.Material, plinth.MaterialVariant, plinth.Color =
				LOOKS.Paving.material, LOOKS.Paving.variant or "", LOOKS.Paving.color
			plinth.Parent = m
		end
		if lm.pit then
			-- the walkable floor is the hidden greybox terrace; this shows it where the mesh leaves a hole
			local fill = Instance.new("Part")
			fill.Name = "LiftPitFill"
			fill.Size = Vector3.new(27.9, 8, 27.9)
			fill.CFrame = CFrame.new(lm.pit)
			fill.Anchored, fill.CanCollide, fill.CanQuery, fill.CanTouch = true, false, false, false
			fill.Material, fill.MaterialVariant, fill.Color =
				LOOKS.Stone.material, LOOKS.Stone.variant or "", LOOKS.Stone.color
			fill.Parent = m
		end
		local deckHit = workspace:Raycast(st.Position + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), params)
		assert(deckHit and deckHit.Instance:IsDescendantOf(lm.greybox), m.Name .. " has no deck under its top station")
		local deck = deckHit.Position.Y
		local bottomY = floor + 0.55 -- a 1-stud platform floating just over the floor
		local topY = deck - 0.5 -- its top flush with the deck
		local rot = plat.CFrame.Rotation
		local x, z = plat.Position.X, plat.Position.Z

		-- the visible rail column and pads take the kit's iron and stone
		rail.Material, rail.MaterialVariant, rail.Color =
			LOOKS.Iron.material, LOOKS.Iron.variant or "", LOOKS.Iron.color
		for _, pad in { sb, st } do
			pad.Material, pad.MaterialVariant, pad.Color =
				LOOKS.Paving.material, LOOKS.Paving.variant or "", LOOKS.Paving.color
		end
		local railAtt = Instance.new("Attachment")
		railAtt.Name = "RailAttachment"
		railAtt.Parent = rail
		railAtt.WorldCFrame = CFrame.new(x, bottomY, z) * rot * CFrame.Angles(0, 0, math.rad(90)) -- slide axis up

		plat.Anchored = false
		plat.Size = Vector3.new(20, 1, 20)
		plat.CFrame = CFrame.new(x, bottomY, z) * rot
		plat.Material, plat.MaterialVariant, plat.Color =
			LOOKS.Wood.material, LOOKS.Wood.variant or "", LOOKS.Wood.color
		plat.CustomPhysicalProperties = PhysicalProperties.new(10, 0.8, 0, 1, 1)
		local platAtt = Instance.new("Attachment")
		platAtt.Name = "PlatformAttachment"
		platAtt.CFrame = CFrame.Angles(0, 0, math.rad(90))
		platAtt.Parent = plat
		local slide = Instance.new("PrismaticConstraint")
		slide.Attachment0 = railAtt
		slide.Attachment1 = platAtt
		slide.LimitsEnabled = true
		slide.LowerLimit = 0
		slide.UpperLimit = topY - bottomY
		slide.ActuatorType = Enum.ActuatorType.Servo
		slide.Speed = ELEVATOR.speed
		slide.ServoMaxForce = 1e8
		slide.TargetPosition = 0
		slide.Parent = plat

		-- the sides facing a station stay open; the others get a welded iron railing
		local toBottom = (Vector3.new(sb.Position.X, 0, sb.Position.Z) - Vector3.new(x, 0, z)).Unit
		local toTop = (Vector3.new(st.Position.X, 0, st.Position.Z) - Vector3.new(x, 0, z)).Unit
		local rails, topSide = 0, nil :: Vector3?
		for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			local out = rot * side
			if out:Dot(toTop) > 0.7 then
				topSide = side
			end
			if out:Dot(toBottom) > 0.7 or out:Dot(toTop) > 0.7 then
				continue
			end
			local along = side.X ~= 0
			local r = Instance.new("Part")
			r.Name = "Railing"
			r.Size = Vector3.new(if along then 0.6 else 19.6, 4, if along then 19.6 else 0.6)
			r.CFrame = plat.CFrame * CFrame.new(side * (half - 0.5) + Vector3.new(0, 2.5, 0))
			r.Material, r.MaterialVariant, r.Color = LOOKS.Iron.material, LOOKS.Iron.variant or "", LOOKS.Iron.color
			r.Parent = m
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = plat, r
			weld.Parent = r
			rails += 1
		end
		assert(topSide, m.Name .. ": no platform side faces the top station")
		local edge = CFrame.new(x, deck + 3, z) * rot * CFrame.new(topSide * (half + 0.5))
		local gate = Instance.new("Part")
		gate.Name = "GateTop"
		gate.Size = if topSide.X ~= 0 then Vector3.new(1, 6, 20) else Vector3.new(20, 6, 1)
		gate.CFrame = edge
		gate.Anchored = true
		gate.Material, gate.MaterialVariant, gate.Color =
			LOOKS.Iron.material, LOOKS.Iron.variant or "", LOOKS.Iron.color
		gate.Parent = m
		CS:AddTag(gate, "WellElevatorGate")
		gate:SetAttribute("Station", "Top")

		m:SetAttribute("BottomY", bottomY)
		m:SetAttribute("TopY", topY)
		m:SetAttribute("HomeStation", "Bottom")
		-- prompt text (WellElevator defaults to the forest well's): lift name, foot, top
		local names = ({
			SkyLift = { "Sky Lift", "Spawn", "Gallery" },
			SpireLift = { "Spire Lift", "Upper Terrace", "Balcony" },
			SeedLift = { "Seed Lift", "Roots", "Heart" },
		})[lm.lift]
		m:SetAttribute("LiftName", names[1])
		m:SetAttribute("BottomLabel", names[2])
		m:SetAttribute("TopLabel", names[3])
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		CS:AddTag(m, "WellElevator")
		table.insert(
			report,
			string.format(
				"%s: floor %.2f deck %.2f, travel %.1f, %d railings",
				m.Name,
				floor,
				deck,
				topY - bottomY,
				rails
			)
		)
	end
	return table.concat(report, "\n")
end

-- The tree's crowns glow through the mist from afar (Ambience FarGlow), each in its own blossom tone.
function sections.Crowns(): string
	local tones = (require :: any)((game:GetService("ReplicatedStorage") :: any).Shared.GlowConfig:Clone()).CROWN_TONES
	local order = { tones.WtCrownA, tones.WtCrownB, tones.WtCrownC, tones.WtCrownD, tones.WtCrownE }
	local n = 0
	for _, asset in (LANDMARKS[3].greybox :: any).Kit:GetChildren() do
		local letter = string.match(asset.Name, "^LmTreeCrown(%u)$")
		local gold = asset:FindFirstChild("LeafGold")
		if letter and gold then
			local tone = order[(string.byte(letter) - 65) % #order + 1]
			if letter == "F" then
				tone = tones.WtCrownB:Lerp(tones.WtCrownD, 0.5) -- high up: between the two pinks
			end
			gold:SetAttribute("GlowColor", tone)
			CS:AddTag(gold, "FarGlow")
			n += 1
		end
	end
	return `crowns: {n} tagged FarGlow`
end

-- A photo spot on each top deck, where the view opens over the glide lip.
function sections.Photos(): string
	local report = {}
	for _, lm in LANDMARKS do
		local hit = workspace:Raycast(
			Vector3.new(lm.photo.X, lm.lip.Y + 60, lm.photo.Y),
			Vector3.new(0, -120, 0),
			exclude({ (lm.greybox :: any).Kit })
		)
		assert(hit and hit.Instance:IsDescendantOf(lm.greybox), lm.greybox.Name .. ": no deck under the photo spot")
		local pad = Instance.new("Part")
		pad.Name = "PhotoSpot"
		pad.Size = Vector3.new(6, 0.2, 6)
		pad.CFrame = CFrame.new(hit.Position + Vector3.new(0, 0.1, 0))
		pad.Anchored = true
		pad.CanCollide = false
		pad.CanTouch = false
		pad.Material = Enum.Material.Granite
		pad.Color = Color3.fromRGB(118, 114, 108)
		pad:SetAttribute("Label", lm.label)
		CS:AddTag(pad, "PhotoSpot")
		pad.Parent = lm.greybox
		table.insert(
			report,
			string.format("%s photo at y %.1f on %s", lm.greybox.Name, hit.Position.Y, hit.Instance.Name)
		)
	end
	return table.concat(report, "\n")
end

-- Pale wind streaks pour off each glide lip, outward and down; pink motes drift under the World Tree's crowns.
function sections.Air(): string
	for _, lm in LANDMARKS do
		local out = Vector3.new(lm.lip.X - lm.centre.X, 0, lm.lip.Z - lm.centre.Y).Unit
		local a = anchorPart("WindLip", CFrame.lookAt(lm.lip, lm.lip + out), Vector3.new(24, 6, 4), lm.greybox)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.EmissionDirection = Enum.NormalId.Front
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Rate = 3
		e.Lifetime = NumberRange.new(4, 6)
		e.Speed = NumberRange.new(14, 22)
		e.SpreadAngle = Vector2.new(8, 4)
		e.Acceleration = Vector3.new(0, -2, 0)
		e.Drag = 0.3
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 16) })
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.86),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Color = ColorSequence.new(Color3.fromRGB(236, 232, 224))
		e.Rotation = NumberRange.new(0, 360)
		e.LightInfluence = 1
		e.Parent = a
		a:AddTag("StandingFx") -- client Rays runs only the nearest few on a phone
	end
	local n = 0
	for _, lobe in (LANDMARKS[3].greybox :: any).Impostor:GetChildren() do
		if lobe:IsA("Model") and string.match(lobe.Name, "^Lobe%d$") then
			local cf, size = lobe:GetBoundingBox()
			local under = cf.Position - Vector3.new(0, size.Y * 0.35, 0)
			local a = anchorPart(
				"Motes",
				CFrame.new(under),
				Vector3.new(size.X * 0.7, size.Y * 0.4, size.Z * 0.7),
				LANDMARKS[3].greybox
			)
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Shape = Enum.ParticleEmitterShape.Box
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			e.Rate = 8
			e.Lifetime = NumberRange.new(8, 12)
			e.Speed = NumberRange.new(0.5, 2)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Acceleration = Vector3.new(0, -0.6, 0)
			e.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.2, 1.2),
				NumberSequenceKeypoint.new(1, 0),
			})
			e.Color = ColorSequence.new(Color3.fromRGB(255, 176, 218)) -- GlowConfig.CROWN_TONES.WtCrownD
			e.LightEmission = 0.6
			e.Parent = a
			n += 1
		end
	end
	return `air: 3 wind lips, {n} mote clouds`
end

-- Skyline draws the Impostor parts as the far copy, so they take the kit's colours instead of the greybox colour code
-- (the citadel read as a blue block from spawn). The hard-edged cloud belt and fog sea discs go: particle clouds do not
-- draw at landmark distance on low quality, so there is nothing to replace them with. The citadel beam turns gold.
function sections.Copy(): string
	local KIT_COLOUR: { [string]: Color3 } = {
		["58,74,130"] = LOOKS.Roof.color, -- spires
		["74,78,96"] = LOOKS.DarkStone.color, -- walls, terraces, nave
		["165,165,178"] = LOOKS.DarkStone.color, -- tower girdle
		["120,110,95"] = LOOKS.Cobble.color, -- ramps, plaza, causeways
		["196,170,120"] = LOOKS.Stone.color, -- decks
		["120,200,120"] = LOOKS.Stone.color, -- glide lip
		["70,140,255"] = LOOKS.WhiteStone.color, -- tower satellite bridges
	}
	local n = 0
	for _, lm in LANDMARKS do
		for _, p in (lm.greybox :: any).Impostor:GetDescendants() do
			if p:IsA("BasePart") and p.Material ~= Enum.Material.Neon then
				local c = p.Color
				local to = KIT_COLOUR[`{math.round(c.R * 255)},{math.round(c.G * 255)},{math.round(c.B * 255)}`]
				if to then
					p.Color = to
					n += 1
				end
			end
		end
	end
	local archive: Instance = SS:WaitForChild("MapArchive")
	local gone = {}
	for _, lm in LANDMARKS do
		for _, inst in lm.greybox:GetChildren() do
			if inst.Name == "CloudBelt1600" or inst.Name == "FogSea" then
				table.insert(gone, inst)
			end
		end
	end
	for _, inst in gone do
		inst:SetAttribute("From", inst:GetFullName())
		inst.Parent = archive
	end
	local beam = LANDMARKS[2].greybox:FindFirstChild("BeaconBeam")
	if beam and beam:IsA("BasePart") then
		beam.Color = Color3.fromRGB(255, 196, 70)
	end
	return `copy: {n} impostor parts recoloured, {#gone} discs archived, beam gold = {beam ~= nil}`
end

-- Round the Sky Lift's top the tower kit has a ramp and plinth over a notch in the greybox gallery deck: a player walked
-- onto the drawn stone and fell 1,400 studs. Invisible 4x4 step blocks follow the mesh top there and make it solid.
function sections.KitFloor(): string
	local tower: any = LANDMARKS[1].greybox
	local meshOnly = RaycastParams.new()
	meshOnly.FilterType = Enum.RaycastFilterType.Include
	meshOnly.FilterDescendantsInstances = { tower.Kit }
	local solid = exclude({ tower.Kit })
	solid.RespectCanCollide = true
	local folder = Instance.new("Folder")
	folder.Name = "KitFloor"
	local n = 0
	for x = -24, 64, 4 do
		for z = -88, -124, -4 do
			local inShaft = math.abs(x) < 12 and z > -102 -- the platform rides up here
			local top = not inShaft and workspace:Raycast(Vector3.new(x, 1440, z), Vector3.new(0, -24, 0), meshOnly)
			if top and top.Normal.Y > 0.6 then
				-- skip where the greybox deck already lies within 1.5 studs under the drawn stone
				if not workspace:Raycast(top.Position + Vector3.new(0, 0.5, 0), Vector3.new(0, -2, 0), solid) then
					local p = anchorPart("Step", CFrame.new(x, top.Position.Y - 0.5, z), Vector3.new(4, 1, 4), folder)
					p.CanCollide, p.CanQuery = true, true
					n += 1
				end
			end
		end
	end
	folder.Parent = tower
	return `kit floor: {n} step blocks under the tower lift landing`
end

-- Gate 2: round the Citadel balcony and the World Tree's heart the drawn floor and parapets reach past the greybox
-- deck (166 and 47 scan points with nothing under them; 229 where feet sank 2-30 studs into the drawn floor). The same
-- invisible steps as KitFloor follow the drawn top; where nothing lies under it the step is a 12-stud column, so a
-- drawn parapet stops a player like a wall. The lift shaft and the glide lip stay open.
function sections.RimFloor(): string
	local report = {}
	for i = 2, 3 do
		local lm = LANDMARKS[i]
		local greybox: any = lm.greybox
		local meshOnly = RaycastParams.new()
		meshOnly.FilterType = Enum.RaycastFilterType.Include
		meshOnly.FilterDescendantsInstances = { greybox.Kit }
		local solid = exclude({ greybox.Kit })
		solid.RespectCanCollide = true
		local shaft, shaftSize = greybox:FindFirstChild(lm.lift, true):GetBoundingBox()
		local folder = Instance.new("Folder")
		folder.Name = "RimFloor"
		local n = 0
		for x = lm.photo.X - 120, lm.photo.X + 120, 4 do
			for z = lm.photo.Y - 120, lm.photo.Y + 120, 4 do
				local inShaft = math.abs(x - shaft.X) < shaftSize.X / 2 + 4
					and math.abs(z - shaft.Z) < shaftSize.Z / 2 + 4
				local onLip = Vector2.new(x - lm.lip.X, z - lm.lip.Z).Magnitude < 16
				local top = not inShaft
					and not onLip
					and workspace:Raycast(Vector3.new(x, lm.lip.Y + 60, z), Vector3.new(0, -140, 0), meshOnly)
				if top and top.Normal.Y > 0.6 then
					local below =
						workspace:Raycast(top.Position + Vector3.new(0, 0.5, 0), Vector3.new(0, -300, 0), solid)
					local gap = if below then top.Position.Y - below.Position.Y else math.huge
					if gap > 2 then
						local height = if below then 1 else 12
						local p = anchorPart(
							"Step",
							CFrame.new(x, top.Position.Y - height / 2, z),
							Vector3.new(4, height, 4),
							folder
						)
						p.CanCollide, p.CanQuery = true, true
						n += 1
					end
				end
			end
		end
		folder.Parent = greybox
		table.insert(report, `{lm.label}: {n} steps`)
	end
	return "rim floor: " .. table.concat(report, ", ")
end

-- Gate 2: the Citadel balcony kit draws stone over the Spire Lift shaft, and the platform rests wherever it was last
-- used, so a player could walk onto that stone and drop to the terrace while it is down. Iron rails like the gate close
-- the platform's three other sides at balcony level, and invisible steps fill the drawn slivers round them. Every lift's
-- top gate gets an invisible cap too, since a jump cleared the 6-stud gates while the platform was away.
function sections.ShaftGuard(): string
	local lm = LANDMARKS[2]
	local greybox: any = lm.greybox
	local lift = greybox:FindFirstChild(lm.lift, true)
	local gate: BasePart = lift.GateTop
	local plat: BasePart = lift.Platform
	local half = plat.Size.X / 2
	-- the platform's frame at balcony level; the gate stands on its side facing the top station
	local frame = CFrame.new(plat.Position.X, gate.Position.Y, plat.Position.Z) * plat.CFrame.Rotation
	local gateSide = frame:PointToObjectSpace(gate.Position)
	local folder = Instance.new("Folder")
	folder.Name = "ShaftGuard"
	local rails = 0
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		if (side * (half + 0.5) - Vector3.new(gateSide.X, 0, gateSide.Z)).Magnitude < 1 then
			continue
		end
		local along = side.X ~= 0
		local r = Instance.new("Part")
		r.Name = "ShaftRail"
		-- the rails across the x sides run 2 studs longer to close the corners
		r.Size = if along then Vector3.new(1, gate.Size.Y, 2 * half) else Vector3.new(2 * half + 2, gate.Size.Y, 1)
		r.CFrame = frame * CFrame.new(side * (half + 0.5))
		r.Anchored = true
		r.Material, r.MaterialVariant, r.Color = gate.Material, gate.MaterialVariant, gate.Color
		r.Parent = folder
		rails += 1
	end
	assert(rails == 3, "expected three open shaft sides, found " .. rails)
	-- one jump clears a 6-stud gate or rail (a double jump lifts the feet about 13.3 studs), so invisible caps carry these
	-- rails and every lift's top gate up to 16 studs above the deck; the gap left under a gate's cap is shorter than any avatar
	local caps = 0
	local function cap(over: BasePart, from: number, parent: Instance)
		local deck = over.Position.Y - over.Size.Y / 2
		local p = anchorPart(
			"JumpCap",
			over.CFrame.Rotation + Vector3.new(over.Position.X, deck + (from + 16) / 2, over.Position.Z),
			Vector3.new(over.Size.X, 16 - from, over.Size.Z),
			parent
		)
		p.CanCollide = true
		caps += 1
	end
	for _, r in folder:GetChildren() do
		cap(r :: BasePart, gate.Size.Y, folder)
	end
	for _, other in LANDMARKS do
		local otherGate: BasePart = (other.greybox :: any):FindFirstChild(other.lift, true).GateTop
		local parent: Instance = folder
		if other ~= lm then
			parent = Instance.new("Folder")
			parent.Name = "ShaftGuard"
			parent.Parent = other.greybox
		end
		cap(otherGate, otherGate.Size.Y + 3, parent)
	end
	local meshOnly = RaycastParams.new()
	meshOnly.FilterType = Enum.RaycastFilterType.Include
	meshOnly.FilterDescendantsInstances = { greybox.Kit }
	local solid = exclude({ greybox.Kit })
	solid.RespectCanCollide = true
	local steps = 0
	folder.Parent = greybox -- parented first, so each step counts as floor for the cells after it
	for lx = -30, 30 do
		for lz = -30, 30 do
			if math.max(math.abs(lx), math.abs(lz)) < half + 1.5 then
				continue -- the platform and the rail line
			end
			local at = frame * Vector3.new(lx, 0, lz)
			local top = workspace:Raycast(at + Vector3.new(0, 48, 0), Vector3.new(0, -60, 0), meshOnly)
			if top and top.Normal.Y > 0.6 then
				-- a body-sized cast, so seams between steps and kit hulls are not counted as holes
				local below = workspace:Blockcast(
					frame.Rotation + (top.Position + Vector3.new(0, 1, 0)),
					Vector3.new(1, 0.2, 1),
					Vector3.new(0, -300, 0),
					solid
				)
				if not below or top.Position.Y - below.Position.Y > 2 then
					local p = anchorPart(
						"Step",
						frame.Rotation + Vector3.new(at.X, top.Position.Y - 0.5, at.Z),
						Vector3.new(2, 1, 2),
						folder
					)
					p.CanCollide, p.CanQuery = true, true
					steps += 1
				end
			end
		end
	end
	return `shaft guard: {rails} rails and {steps} steps round the Spire Lift at {lm.label}, {caps} jump caps`
end

-- Gate 2: the World Tree's far copy kept its crown dark and lost it in the haze. The crowns glow until a player is
-- within 400 studs (Ambience FarGlowAt): seen from below, their leaf material reads dark brown and the default 1,500
-- split the canopy at the waystone. The copy's crown lobes are Neon (Skyline draws Neon at its own colour) and the copy
-- is drawn three times as bright. The Astral Rift crystals by the spawn vista are drawn as peaks, not as flat cards.
function sections.FarRead(): string
	local tree: any = LANDMARKS[3].greybox
	local crowns, lobes, peaks = 0, 0, 0
	for _, asset in tree.Kit:GetChildren() do
		local gold = asset:FindFirstChild("LeafGold")
		if gold and CS:HasTag(gold, "FarGlow") then
			gold:SetAttribute("FarGlowAt", 400)
			crowns += 1
		end
	end
	for _, part in tree.Impostor:GetDescendants() do
		if part:IsA("BasePart") and (part.Name == "LobeClump" or part.Name == "LobeGlow") then
			part.Material = Enum.Material.Neon
			lobes += 1
		end
	end
	tree:SetAttribute("SkylineBrightness", 3) -- MistRead raises it to 4 under the denser mist; re-run both together
	for _, rift in map.OpenWorld.VistaHook:GetChildren() do
		if string.match(rift.Name, "^RiftSilhouette") then
			for _, part in rift:GetChildren() do
				if part.Name == "Crystal" or part.Name == "CrystalGlow" then
					part:SetAttribute("Peak", 1)
					peaks += 1
				end
			end
		end
	end
	return `far read: {crowns} crowns FarGlowAt 400, {lobes} copy lobes Neon, {peaks} rift crystals drawn as peaks`
end

-- 2026-12-20 mist pass: in the denser teal-grey haze the far copies read as a bright yellow blob (tree at 3x) and two
-- huge violet pyramids (780-stud crystals at Skyline's mountain spread 1.4). The crystals draw as thin spikes like the
-- full-quality models. Under the denser mist the tree copy at 3x faded to grey-tan and at 1.5x to plain grey, so it
-- goes up to 4x: a warm crown through the haze at noon and in the golden hour (Play A/B 2026-12-20).
function sections.MistRead(): string
	local tree: any = LANDMARKS[3].greybox
	tree:SetAttribute("SkylineBrightness", 4)
	local spikes = 0
	for _, rift in map.OpenWorld.VistaHook:GetChildren() do
		if string.match(rift.Name, "^RiftSilhouette") then
			for _, part in rift:GetChildren() do
				if part:GetAttribute("Peak") then
					part:SetAttribute("PeakSpread", 0.15)
					spikes += 1
				end
			end
		end
	end
	return `mist read: tree copy SkylineBrightness 4, {spikes} rift crystals PeakSpread 0.15`
end

local report = {}
for _, name in RUN do
	if root:GetAttribute("Dress" .. name) then
		table.insert(report, name .. ": already done")
		continue
	end
	table.insert(report, sections[name]())
	root:SetAttribute("Dress" .. name, true)
	task.wait()
end
game:GetService("ChangeHistoryService"):SetWaypoint("Dress landmarks")
return table.concat(report, "\n")
