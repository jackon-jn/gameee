--!strict
-- Builds ServerStorage.AevKit from the raw Aevrathos kit imports in ServerStorage.AevKitRaw: one Model per asset,
-- its pivot at the asset's base centre (Blender origin, front = Blender +Y = local -Z), material, MaterialVariant
-- and tint from aev_materials, exact collision so arches, porches and stairs stay open. aev_greybox places the
-- models. Run in Edit through execute_luau:
--   return require(game.ServerStorage.WorldTools.aev_assemble:Clone())
-- Each kit's reference mesh centre and asset origins come from the table its art/<kit>/build.py prints.
local SS = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")
local LOOKS = require(SS:WaitForChild("WorldTools"):WaitForChild("aev_materials"):Clone() :: ModuleScript) :: any

-- far: skyline landmarks out of reach; no collision, and full detail since they are only ever seen from far away
-- shell: walkable landmarks whose hidden greybox parts collide (landmark_dress); the meshes only draw
type Kit = { ref: string, centre: Vector3, origins: { [string]: { number } }, far: boolean?, shell: boolean? }

local KITS: { [string]: Kit } = {
	AevBookTowerKit = { -- the tower is split by tier to keep each mesh under 8k triangles; all share one origin
		ref = "BookTower_Stone",
		centre = Vector3.new(0.0, 10.621, 6.125),
		origins = {
			BookTower = { 0, 0 },
			BookTowerTier1 = { 0, 0 },
			BookTowerTier2 = { 0, 0 },
			BookTowerTier3 = { 0, 0 },
			BookTowerSpire = { 0, 0 },
		},
	},
	AevHouseKit = { -- town buildings; floor level is local y = 1, front (door) faces local -Z
		ref = "GuildHall_Stone",
		centre = Vector3.new(140.025, 23.8, -1.75),
		origins = {
			PotionShop = { 0, 0 },
			Tavern = { 70, 0 },
			GuildHall = { 140, 0 },
			Forge = { 210, 0 },
			Farmhouse1 = { 280, 0 },
			Farmhouse2 = { 350, 0 },
			Barn = { 420, 0 },
			Mill = { 490, 0 },
		},
	},
	AevPropsKit = { -- street furniture; each prop's origin is the centre of its footprint, front faces local -Z
		ref = "StreetLamp_Iron",
		centre = Vector3.new(0.0, 5.05, 0.0),
		origins = {
			StreetLamp = { 0, 0 },
			Brazier = { 30, 0 },
			MarketCart = { 60, 0 },
			MapKiosk = { 90, 0 },
			SignPost = { 120, 0 },
			Hedge = { 150, 0 },
			Barrel = { 180, 0 },
			Crate = { 210, 0 },
			FencePanel = { 240, 0 },
			Tent = { 270, 0 },
			Campfire = { 300, 0 },
			Bench = { 330, 0 },
		},
	},
	AevNatureKit = { -- trees, bushes, rocks; origin at the base, trunks sink about 1 stud
		ref = "OakA_Bark",
		centre = Vector3.new(0.177, 5.53, 0.501),
		origins = {
			OakA = { 0, 0 },
			OakB = { 40, 0 },
			OakC = { 80, 0 },
			BirchA = { 120, 0 },
			PineA = { 160, 0 },
			BushA = { 200, 0 },
			BushB = { 240, 0 },
			RockA = { 280, 0 },
			RockB = { 320, 0 },
			RockC = { 360, 0 },
			GrassTuft = { 400, 0 },
		},
	},
	AevGazeboKit = { -- the four gazebo pieces share the plaza-centre origin when placed
		ref = "GazeboDais_Marble",
		centre = Vector3.new(0.0, 1.2, 0.0),
		origins = {
			GazeboDais = { 0, 0 },
			GazeboColumns = { 60, 0 },
			GazeboCrown = { 120, 0 },
			GrimoirePedestal = { 180, 0 },
			NorthEastGate = { 240, 0 },
		},
	},
	AevLandmarksKit = { -- far skyline landmarks; origin at the base centre, the Castle gate faces local -Z
		ref = "Volcano_Rock",
		centre = Vector3.new(-7.047, 59.455, -16.665),
		origins = {
			Volcano = { 0, 0 },
			Castle = { 1300, 0 },
			WorldTree = { 2300, 0 },
		},
		far = true,
	},
	AevCrystalKit = { -- crystal grove: hex-prism clusters on rock bases; origin at the base centre
		ref = "CrystalSpire_Rock",
		centre = Vector3.new(0.272, 0.487, -0.201),
		origins = {
			CrystalSpire = { 0, 0 },
			CrystalShard = { 40, 0 },
			OreNode = { 70, 0 },
		},
	},
	LmTowerKit = { -- the Book Tower landmark (art/lm_tower); in place: origin = tower centre (0, -260) at height 0
		ref = "LmTowerShaft1_Stone",
		centre = Vector3.new(0.0, 315.5, -0.0),
		origins = {
			LmTowerBridgeBack = { 0, 0 },
			LmTowerBridgeEast = { 0, 0 },
			LmTowerBridgeWest = { 0, 0 },
			LmTowerCrown = { 0, 0 },
			LmTowerDrum = { 0, 0 },
			LmTowerFlyer110 = { 0, 0 },
			LmTowerFlyer150 = { 0, 0 },
			LmTowerFlyer210 = { 0, 0 },
			LmTowerFlyer250 = { 0, 0 },
			LmTowerGallery = { 0, 0 },
			LmTowerMidRing = { 0, 0 },
			LmTowerPages = { 0, 0 },
			LmTowerSatBack = { 0, 0 },
			LmTowerSatEast = { 0, 0 },
			LmTowerSatWest = { 0, 0 },
			LmTowerShaft1 = { 0, 0 },
			LmTowerShaft2 = { 0, 0 },
			LmTowerShaft3 = { 0, 0 },
		},
		shell = true,
	},
	LmTreeKit = { -- the World Tree landmark (art/lm_tree); in place: origin = trunk centre (2352, 2034) at height 0
		ref = "LmTreeDeck_Wood",
		centre = Vector3.new(0.0, 999.925, -0.0),
		origins = {
			LmTreeCrownA = { 0, 0 },
			LmTreeCrownB = { 0, 0 },
			LmTreeCrownC = { 0, 0 },
			LmTreeCrownD = { 0, 0 },
			LmTreeCrownE = { 0, 0 },
			LmTreeCrownF = { 0, 0 },
			LmTreeDeck = { 0, 0 },
			LmTreeLeader = { 0, 0 },
			LmTreeLimbA = { 0, 0 },
			LmTreeLimbB = { 0, 0 },
			LmTreeLimbC = { 0, 0 },
			LmTreeLimbD = { 0, 0 },
			LmTreeLimbE = { 0, 0 },
			LmTreeLimbF = { 0, 0 },
			LmTreeRootA = { 0, 0 },
			LmTreeRootB = { 0, 0 },
			LmTreeRootC = { 0, 0 },
			LmTreeRootD = { 0, 0 },
			LmTreeRootE = { 0, 0 },
			LmTreeRootF = { 0, 0 },
			LmTreeRootG = { 0, 0 },
			LmTreeRootH = { 0, 0 },
			LmTreeSeeds = { 0, 0 },
			LmTreeTrunkHigh = { 0, 0 },
			LmTreeTrunkLow = { 0, 0 },
			LmTreeTrunkMid = { 0, 0 },
		},
		shell = true,
	},
	LmCitadelKit = { -- the Citadel landmark (art/lm_citadel); in place: origin = keep centre (2150, -2150) at height 0
		ref = "LmCitadelArches_Stone",
		centre = Vector3.new(0.0, 1075.0, -0.0),
		origins = {
			LmCitadelArches = { 0, 0 },
			LmCitadelBalcony = { 0, 0 },
			LmCitadelCausewayA = { 0, 0 },
			LmCitadelCausewayB = { 0, 0 },
			LmCitadelDrum = { 0, 0 },
			LmCitadelGate11 = { 0, 0 },
			LmCitadelGate12 = { 0, 0 },
			LmCitadelGate21 = { 0, 0 },
			LmCitadelGate22 = { 0, 0 },
			LmCitadelGate31 = { 0, 0 },
			LmCitadelGateRamp = { 0, 0 },
			LmCitadelNave = { 0, 0 },
			LmCitadelNeedle1 = { 0, 0 },
			LmCitadelNeedle2 = { 0, 0 },
			LmCitadelNeedle3 = { 0, 0 },
			LmCitadelNeedle4 = { 0, 0 },
			LmCitadelPlaza = { 0, 0 },
			LmCitadelRamp1 = { 0, 0 },
			LmCitadelRamp2 = { 0, 0 },
			LmCitadelSpire = { 0, 0 },
			LmCitadelTerrace1 = { 0, 0 },
			LmCitadelTerrace2 = { 0, 0 },
			LmCitadelTerrace3 = { 0, 0 },
			LmCitadelTower11 = { 0, 0 },
			LmCitadelTower12 = { 0, 0 },
			LmCitadelTower13 = { 0, 0 },
			LmCitadelTower14 = { 0, 0 },
			LmCitadelTower15 = { 0, 0 },
			LmCitadelTower16 = { 0, 0 },
			LmCitadelTower17 = { 0, 0 },
			LmCitadelTower18 = { 0, 0 },
			LmCitadelTower21 = { 0, 0 },
			LmCitadelTower22 = { 0, 0 },
			LmCitadelTower23 = { 0, 0 },
			LmCitadelTower24 = { 0, 0 },
			LmCitadelTower25 = { 0, 0 },
			LmCitadelTower26 = { 0, 0 },
			LmCitadelTower27 = { 0, 0 },
			LmCitadelTower28 = { 0, 0 },
			LmCitadelWall1 = { 0, 0 },
			LmCitadelWall2 = { 0, 0 },
			LmCitadelWall3 = { 0, 0 },
		},
		shell = true,
	},
}

-- surfaces a player passes through
local SOFT = { ClothBlue = true, Cloth = true, Canvas = true, Glow = true, Rune = true, Leaf = true, Water = true }
-- lit surfaces cast no shadow
local GLOWS = { Glow = true, Rune = true, Glass = true, Lava = true, Water = true }

local out: Instance = SS:FindFirstChild("AevKit") or Instance.new("Folder")
out.Name = "AevKit"
out.Parent = SS
local raw = SS:WaitForChild("AevKitRaw")
local report = {}
-- optional: SS:SetAttribute("AssembleOnly", "KitA,KitB") rebuilds just those kits
local only = SS:GetAttribute("AssembleOnly")

for kitName, kit in KITS do
	if type(only) == "string" and not table.find(string.split(only, ","), kitName) then
		continue
	end
	local src = raw:FindFirstChild(kitName)
	if not src then
		table.insert(report, kitName .. ": no raw import, skipped")
		continue
	end
	local refPart = src:FindFirstChild(kit.ref, true) :: MeshPart
	assert(refPart and refPart:IsA("MeshPart"), "missing reference mesh " .. kit.ref)
	local rot = refPart.CFrame.Rotation
	-- the importer bakes a 180 deg Y turn into the mesh data, so GLB space is the part frame turned back
	local glbRot = rot * CFrame.Angles(0, math.pi, 0)
	local frame = CFrame.new(refPart.Position - glbRot * kit.centre) * glbRot -- GLB space -> place space
	local built, maxAngle, missing = 0, 0, {}
	local models: { [string]: Model } = {}
	for _, p in src:GetDescendants() do
		if not p:IsA("MeshPart") then
			continue
		end
		local asset, suffix = string.match(p.Name, "^(.+)_([^_]+)$")
		local origin = asset and kit.origins[asset]
		local look = suffix and LOOKS[suffix]
		if not (asset and suffix and origin and look) then
			table.insert(missing, p.Name)
			continue
		end
		local _, angle = (rot:Inverse() * p.CFrame.Rotation):ToAxisAngle()
		maxAngle = math.max(maxAngle, math.deg(angle))
		local model = models[asset]
		if not model then
			local old = out:FindFirstChild(asset)
			if old then
				old:Destroy()
			end
			local fresh = Instance.new("Model")
			fresh.Name = asset
			fresh:SetAttribute("Kit", kitName)
			models[asset] = fresh
			model = fresh
		end
		local c = p:Clone()
		c.Name = suffix
		local offset = frame:PointToObjectSpace(p.Position) - Vector3.new(origin[1], 0, origin[2])
		c.CFrame = CFrame.new(offset) * (glbRot:Inverse() * p.CFrame.Rotation)
		c.Anchored = true
		c.Material = look.material
		c.MaterialVariant = look.variant or ""
		c.Color = look.color
		if suffix == "Water" then
			c.Transparency = 0.35
		end
		local soft = SOFT[suffix] == true or kit.far == true or kit.shell == true
		if not soft then
			-- Studio ignores a script writing CollisionFidelity; ApplyMesh copies it from a fresh MeshPart.
			-- Every kit asset has openings (doors, arches, porches, stairs) that a hull would fill.
			c:ApplyMesh(AssetService:CreateMeshPartAsync(Content.fromUri(c.MeshId), {
				CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
			}))
		end
		c.RenderFidelity = if kit.far then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic
		c.CanQuery = not kit.far
		c.CanCollide = not soft
		c.CanTouch = false
		c.CastShadow = not (GLOWS[suffix] or c.Size.Magnitude < 6)
		c.Parent = model
		built += 1
	end
	local names = {}
	for name, model in models do
		model.WorldPivot = CFrame.identity
		model.Parent = out
		table.insert(names, name)
	end
	table.sort(names)
	table.insert(
		report,
		string.format(
			"%s: %d meshes in %s; max rotation off %.2f deg; unmatched: %s",
			kitName,
			built,
			table.concat(names, ","),
			maxAngle,
			table.concat(missing, ",")
		)
	)
	task.wait()
end

game:GetService("ChangeHistoryService"):SetWaypoint("Assemble AevKit")
return table.concat(report, "\n")
