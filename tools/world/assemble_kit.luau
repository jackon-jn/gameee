--!strict
-- Builds ServerStorage.GameeeKit from the raw kit imports in ServerStorage.GameeeKitRaw: one Model per
-- asset, meshes upright with the pivot at the asset's base centre, Roblox material, colour and
-- collision set from the mesh suffix (art/README.md). Run through Studio MCP execute_luau in Edit.
-- Origins (x, z) and one reference mesh centre per kit are read from the GLBs in art/export.

local SS = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")

type Kit = { ref: string, centre: Vector3, origins: { [string]: { number } } }

local KITS: { [string]: Kit } = {
	VistasBuiltKit = {
		ref = "Vista_SolarianCitadel_WhiteStone",
		centre = Vector3.new(0, 537.5, 0),
		origins = {
			Vista_SolarianCitadel = { 0, 0 },
			Vista_CyberSpire = { 1500, 0 },
			Vista_NoctisCastle = { 3000, 0 },
			Vista_HarbourLighthouse = { 4500, 0 },
		},
	},
	VistasWildKit = {
		ref = "Vista_AstralRift_Void",
		centre = Vector3.new(2998.4, 7.4, 0.5),
		origins = {
			Vista_WorldTree = { 0, 0 },
			Vista_DraconicVolcano = { 1500, 0 },
			Vista_AstralRift = { 3000, 0 },
		},
	},
	PlazaCentreKit = {
		ref = "NarratorAltar_DarkStone",
		centre = Vector3.new(0, 0.5, 0),
		origins = {
			NarratorAltar = { 0, 0 },
			BloodlinePedestal = { 60, 0 },
		},
	},
	HubKit = {
		ref = "ForgePavilion_A_Timber",
		centre = Vector3.new(0, 6.8, 0),
		origins = {
			ForgePavilion_A = { 0, 0 },
			Hearth_A = { 40, 0 },
			Anvil_A = { 80, 0 },
			QuenchBarrel_A = { 120, 0 },
			ToolRack_A = { 160, 0 },
			MarketStall_A = { 200, 0 },
		},
	},
	FieldKit = {
		ref = "Waystone_A_Cobble",
		centre = Vector3.new(160, 0.55, 0),
		origins = {
			HayBale_A = { 0, 0 },
			WeaponRack_A = { 40, 0 },
			Trough_A = { 80, 0 },
			LightningRod_A = { 120, 0 },
			Waystone_A = { 160, 0 },
			FrontierPylon_A = { 200, 0 },
			Tent_A = { 240, 0 },
		},
	},
	HubLandmarksKit = {
		ref = "Plinth_A_Marble",
		centre = Vector3.new(800, 3.25, 0),
		origins = {
			BookTower_A = { 0, 0 },
			GiantBook_A = { 400, 0 },
			LibrarySpire_A = { 700, 0 },
			Plinth_A = { 800, 0 },
			TrainingDummy_A = { 850, 0 },
		},
	},
	ArenaKit = {
		ref = "ArenaWall_A_Stone",
		centre = Vector3.new(329.22, 8.62, 0),
		origins = {
			SleepingGiant_A = { 0, 0 },
			SleepingGiantHead_A = { 210, 0 },
			SleepingGiantArm_A = { 270, 0 },
			ArenaWall_A = { 330, 0 },
			ArenaWall_B = { 370, 0 },
			ArenaWall_C = { 410, 0 },
			ArenaPillar_A = { 450, 0 },
			BossGate_A = { 500, 0 },
			ArcherPerch_A = { 560, 0 },
		},
	},
	FrontierKit = {
		ref = "CurtainWall_A_Stone",
		centre = Vector3.new(0.875, 23.675, 0),
		origins = {
			CurtainWall_A = { 0, 0 },
			CurtainWall_B = { 40, 0 },
			Gatehouse_A = { 100, 0 },
			Watchtower_A = { 190, 0 },
			Campfire_A = { 250, 0 },
			LogSeat_A = { 280, 0 },
		},
	},
	WildsPropsKit = {
		ref = "Barricade_A_Timber",
		centre = Vector3.new(0, 2.386, -0.162),
		origins = {
			Barricade_A = { 0, 0 },
			RuinCover_A = { 14, 0 },
			Bones_A = { 28, 0 },
			WarningPost_A = { 42, 0 },
			QuestGiver_A = { 56, 0 },
			Chest_A = { 70, 0 },
			Pinwheel_A = { 84, 0 },
		},
	},
	WildsFeaturesKit = {
		ref = "EventBeacon_A_Basalt",
		centre = Vector3.new(0.01, 34.36, -0.01),
		origins = {
			EventBeacon_A = { 0, 0 },
			EmberVent_A = { 40, 0 },
			OreNode_A = { 80, 0 },
			OreNode_B = { 120, 0 },
			GlyphStone_A = { 160, 0 },
			TreeShrine_A = { 200, 0 },
			RockSpire_A = { 240, 0 },
			Vault_A = { 280, 0 },
			VaultDoor_A = { 320, 0 }, -- pivot at the door's box centre, not its base
			BrambleWall_A = { 360, 0 },
		},
	},
	TownKit = {
		ref = "Balustrade_A_Stone",
		centre = Vector3.new(320, 1.81, -80),
		origins = {
			Balustrade_A = { 320, -80 },
			Bridge_A = { 0, -200 },
			Gate_A = { 80, -80 },
			House_A = { 0, 0 },
			House_B = { 80, 0 },
			House_C = { 160, 0 },
			House_D = { 240, 0 },
			House_E = { 320, 0 },
			Stair_A = { 160, -80 },
			Tower_A = { 0, -80 },
			Wall_A = { 240, -80 },
		},
	},
	NatureKit = {
		ref = "Autumn_A_Bark",
		centre = Vector3.new(209.983, 13.562, -0.044),
		origins = {
			Autumn_A = { 210, 0 },
			Boulder_A = { 210, 70 },
			Boulder_B = { 280, 70 },
			Boulder_C = { 350, 70 },
			Boulder_D = { 420, 70 },
			Bush_A = { 0, 70 },
			Bush_B = { 70, 70 },
			Bush_C = { 140, 70 },
			DeadTree_A = { 420, 0 },
			FallenLog_A = { 490, 140 },
			Flowers_A = { 280, 140 },
			Flowers_Glow = { 350, 140 },
			GrassTuft_A = { 140, 140 },
			GrassTuft_B = { 210, 140 },
			LilyPads_A = { 140, 210 },
			Mushrooms_A = { 420, 140 },
			Oak_A = { 0, 0 },
			Oak_B = { 70, 0 },
			Oak_C = { 140, 0 },
			Pine_A = { 280, 0 },
			Pine_B = { 350, 0 },
			Reeds_A = { 70, 210 },
			RockCluster_A = { 0, 140 },
			RockCluster_B = { 70, 140 },
			Stump_A = { 0, 210 },
		},
	},
	PropsKit = {
		ref = "Arch_Ruin_A_Moss",
		centre = Vector3.new(79.793, 9.388, -118.806),
		origins = {
			Arch_Ruin_A = { 80, -120 },
			Awning_A = { 160, 0 },
			Banner_A = { 80, 0 },
			Banner_B = { 120, 0 },
			Barrels_A = { 120, -40 },
			BellFrame_A = { 0, -40 },
			Bench_A = { 200, -40 },
			Brazier_A = { 120, -80 },
			Cart_A = { 80, -40 },
			Column_Fallen_A = { 40, -120 },
			Crates_A = { 160, -40 },
			Fence_A = { 80, -80 },
			Fountain_A = { 200, 0 },
			LampPost_A = { 0, 0 },
			Lantern_Hang_A = { 40, 0 },
			NoticeBoard_A = { 200, -80 },
			Pillar_Broken_A = { 0, -120 },
			Rubble_A = { 160, -120 },
			RuneStone_A = { 200, -120 },
			Signpost_A = { 40, -80 },
			Statue_A = { 40, -40 },
			Telescope_A = { 160, -80 },
			Wall_Ruin_A = { 120, -120 },
			Well_A = { 0, -80 },
		},
	},
	BackdropNearKit = {
		ref = "Cliff_A_Grass",
		centre = Vector3.new(-2.336, 58.259, 2998.888),
		origins = {
			Cliff_A = { 0, 3000 },
			Cliff_B = { 150, 3000 },
			Cliff_C = { 300, 3000 },
			CliffCorner_A = { 450, 3000 },
			FloatIsle_A = { 600, 3000 },
			FloatIsle_B = { 750, 3000 },
			LipRock_A = { 900, 3000 },
		},
	},
	BackdropFarKit = {
		ref = "Mesa_A_Grass",
		centre = Vector3.new(14701.299, 200.162, -3.794),
		origins = {
			Mesa_A = { 14700, 0 },
			Mountain_A = { 0, 0 },
			Mountain_B = { 2100, 0 },
			Mountain_C = { 4200, 0 },
			Mountain_D = { 6300, 0 },
			Mountain_E = { 8400, 0 },
			Ridge_A = { 10500, 0 },
			Ridge_B = { 12600, 0 },
		},
	},
	GazeboKit = {
		ref = "GazeboColumn_A_Marble",
		centre = Vector3.new(60, 9.2, 0),
		origins = {
			GazeboDais_A = { 0, 0 },
			GazeboColumn_A = { 60, 0 },
			GazeboArch_A = { 120, 0 },
			BannerRoyal_A = { 180, 0 },
			OctPedestal_A = { 220, 0 },
			Grimoire_A = { 260, 0 },
			SpawnPad_A = { 300, 0 },
			RuneRing_A = { 360, 0 },
		},
	},
	DistrictPropsKit = {
		ref = "PotionShelf_A_Timber",
		centre = Vector3.new(80, 2.1, 0),
		origins = {
			EnchantPedestal_A = { 0, 0 },
			HangingSign_A = { 40, 0 },
			PotionShelf_A = { 80, 0 },
			Cauldron_A = { 120, 0 },
			GuildCrest_A = { 160, 0 },
			ArcheryTarget_A = { 200, 0 },
			MapKiosk_A = { 240, 0 },
		},
	},
}

local M = Enum.Material
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- suffix -> material, colour (art/README.md)
local LOOK: { [string]: { any } } = {
	Stone = { M.Limestone, rgb(196, 178, 148) },
	DarkStone = { M.Slate, rgb(112, 104, 96) },
	Cobble = { M.Cobblestone, rgb(150, 136, 118) },
	Plaster = { M.Plaster, rgb(232, 220, 196) },
	Timber = { M.WoodPlanks, rgb(86, 58, 40) },
	Wood = { M.Wood, rgb(140, 100, 64) },
	Roof = { M.ClayRoofTiles, rgb(62, 92, 108) },
	RoofRed = { M.ClayRoofTiles, rgb(150, 70, 52) },
	Gold = { M.Metal, rgb(214, 170, 72) },
	Iron = { M.Metal, rgb(52, 50, 54) },
	Glow = { M.Neon, rgb(255, 196, 110) },
	Rune = { M.Slate, rgb(86, 116, 112) }, -- matte carved inlay (PBRMaterialRegistry.LOOKS.InlayTeal), never Neon
	Cloth = { M.Fabric, rgb(150, 40, 46) },
	ClothBlue = { M.Fabric, rgb(40, 70, 130) },
	Bark = { M.Wood, rgb(92, 66, 46) },
	Leaf = { M.SmoothPlastic, rgb(96, 150, 64) },
	LeafDark = { M.SmoothPlastic, rgb(58, 104, 52) },
	LeafAutumn = { M.SmoothPlastic, rgb(204, 128, 52) },
	Pine = { M.SmoothPlastic, rgb(46, 88, 60) },
	Rock = { M.Rock, rgb(128, 124, 116) },
	Moss = { M.SmoothPlastic, rgb(92, 120, 60) },
	Snow = { M.Snow, rgb(236, 240, 248) },
	Grass = { M.SmoothPlastic, rgb(110, 160, 70) },
	Petal = { M.SmoothPlastic, rgb(230, 120, 160) },
	PetalGlow = { M.Neon, rgb(150, 230, 255) },
	Water = { M.Glass, rgb(70, 150, 170) },
	WhiteStone = { M.Limestone, rgb(236, 230, 214) },
	Marble = { M.Marble, rgb(230, 226, 214) },
	MarbleRed = { M.Marble, rgb(150, 60, 70) },
	NightStone = { M.Slate, rgb(34, 28, 44) },
	NightTrim = { M.Slate, rgb(56, 30, 66) },
	Basalt = { M.Basalt, rgb(74, 58, 52) },
	Ash = { M.SmoothPlastic, rgb(80, 66, 62) },
	Lava = { M.Neon, rgb(255, 100, 30) },
	DarkMetal = { M.Metal, rgb(26, 28, 40) },
	NeonCyan = { M.Neon, rgb(40, 230, 255) },
	NeonViolet = { M.Neon, rgb(170, 70, 255) },
	NeonMagenta = { M.Neon, rgb(210, 50, 150) },
	NeonRed = { M.Neon, rgb(230, 60, 80) },
	NeonMint = { M.Neon, rgb(140, 255, 210) },
	Crystal = { M.Ice, rgb(205, 195, 255) },
	CrystalGlow = { M.Neon, rgb(160, 130, 255) },
	Void = { M.Slate, rgb(20, 10, 35) },
	PlasterRed = { M.Plaster, rgb(190, 50, 45) },
	Paper = { M.SmoothPlastic, rgb(245, 236, 212) },
	Hay = { M.Fabric, rgb(214, 178, 96) },
	ClothGreen = { M.Fabric, rgb(60, 120, 70) },
	Canvas = { M.Fabric, rgb(124, 100, 72) },
}

-- surfaces a player passes through
local SOFT_SUFFIX = {
	Leaf = true,
	LeafDark = true,
	LeafAutumn = true,
	Pine = true,
	Glow = true,
	Rune = true,
	Cloth = true,
	ClothBlue = true,
	ClothGreen = true,
	Water = true,
	PetalGlow = true,
	Paper = true,
	Lava = true,
	NeonCyan = true,
	NeonViolet = true,
	NeonMagenta = true,
	NeonRed = true,
	NeonMint = true,
	CrystalGlow = true,
}
-- whole assets a player walks through, small enough to cast no shadow
local DECOR = {
	GrassTuft_A = true,
	GrassTuft_B = true,
	Flowers_A = true,
	Flowers_Glow = true,
	LilyPads_A = true,
	Reeds_A = true,
	Mushrooms_A = true,
	Bush_A = true,
	Bush_B = true,
	Bush_C = true,
	Bones_A = true,
}
local GLOWS = {
	Glow = true,
	Rune = true,
	PetalGlow = true,
	Water = true,
	Lava = true,
	NeonCyan = true,
	NeonViolet = true,
	NeonMagenta = true,
	NeonRed = true,
	NeonMint = true,
	CrystalGlow = true,
}
-- kits seen only from far away: no collision and no queries
local FAR_KITS = { BackdropFarKit = true, VistasBuiltKit = true, VistasWildKit = true }
-- walkable shapes that need exact collision
local PRECISE = {
	Bridge_A = true,
	Stair_A = true,
	Gate_A = true,
	Balustrade_A = true,
	Arch_Ruin_A = true,
	BellFrame_A = true,
	Awning_A = true,
	ForgePavilion_A = true, -- open sides: a hull would wall in the anvil
	Hearth_A = true,
	MarketStall_A = true,
	Waystone_A = true,
	Tent_A = true,
	NarratorAltar = true, -- one mesh per material: a hull of the basin ring and plinth would be one solid cone
	BloodlinePedestal = true,
	GiantBook_A = true, -- players stand on the page stacks
	LibrarySpire_A = true,
	SleepingGiant_A = true, -- players climb the body
	BossGate_A = true, -- arches: a hull would close the opening
	Gatehouse_A = true,
	ArcherPerch_A = true, -- deck and rails
	Watchtower_A = true,
	GazeboDais_A = true, -- players climb the steps
	GazeboArch_A = true, -- open arches overhead
	HangingSign_A = true, -- post and arm: a hull would be a wall
	EnchantPedestal_A = true, -- open cage
	MapKiosk_A = true, -- tilted table on a plinth
	ArcheryTarget_A = true, -- easel legs
}

local out: Instance = SS:FindFirstChild("GameeeKit") or Instance.new("Folder")
out.Name = "GameeeKit"
out.Parent = SS
local raw = SS:WaitForChild("GameeeKitRaw")
local report = {}
-- ServerStorage attribute AssembleOnly = "KitA,KitB" rebuilds just those kits; unset rebuilds all
local only = SS:GetAttribute("AssembleOnly")

for kitName, kit in KITS do
	if typeof(only) == "string" and not string.find("," .. only .. ",", "," .. kitName .. ",", 1, true) then
		continue
	end
	local src = raw:FindFirstChild(kitName)
	assert(src, "missing raw kit " .. kitName)
	local refPart = src:FindFirstChild(kit.ref, true) :: MeshPart
	assert(refPart and refPart:IsA("MeshPart"), "missing reference mesh " .. kit.ref)
	local rot = refPart.CFrame.Rotation
	-- the importer bakes a 180 deg Y turn into the mesh data, so GLB space is the part frame turned back
	-- (checked on Stair_A: GLB rises to -Z, the imported mesh rises to +Z in part space)
	local glbRot = rot * CFrame.Angles(0, math.pi, 0)
	local frame = CFrame.new(refPart.Position - glbRot * kit.centre) * glbRot -- GLB space -> place space
	local built, assets, maxAngle, missing = 0, 0, 0, {}
	local models: { [string]: Model } = {}
	for _, p in src:GetDescendants() do
		if p:IsA("MeshPart") then
			local asset, suffix = string.match(p.Name, "^(.+)_([^_]+)$")
			local origin = asset and kit.origins[asset]
			if not (asset and suffix and origin) then
				table.insert(missing, p.Name)
				continue
			end
			local _, angle = (rot:Inverse() * p.CFrame.Rotation):ToAxisAngle()
			maxAngle = math.max(maxAngle, math.deg(angle))
			local offset = frame:PointToObjectSpace(p.Position) - Vector3.new(origin[1], 0, origin[2])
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
				assets += 1
			end
			local c = p:Clone()
			c.Name = suffix
			c.CFrame = CFrame.new(offset) * (glbRot:Inverse() * p.CFrame.Rotation)
			c.Anchored = true
			local look = LOOK[suffix]
			if look then
				c.Material = look[1]
				c.Color = look[2]
			else
				table.insert(missing, p.Name .. " (no look)")
			end
			if suffix == "Water" then
				c.Transparency = 0.35
			end
			-- Studio ignores a script writing CollisionFidelity; ApplyMesh copies it from a fresh MeshPart. Only the
			-- walkable shapes need it: every other mesh keeps the importer's Default decomposition.
			if PRECISE[asset] then
				c:ApplyMesh(AssetService:CreateMeshPartAsync(Content.fromUri(c.MeshId), {
					CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				}))
			end
			c.RenderFidelity = Enum.RenderFidelity.Automatic
			local far = FAR_KITS[kitName] == true
			local soft = far or DECOR[asset] or SOFT_SUFFIX[suffix]
			c.CanCollide = not soft
			c.CanTouch = false
			c.CanQuery = not far
			c.CastShadow = not (DECOR[asset] or GLOWS[suffix] or c.Size.Magnitude < 10) -- small props cast no shadow
			c.Parent = model
			built += 1
		end
	end
	for _, model in models do
		model.WorldPivot = CFrame.identity
		model.Parent = out
	end
	table.insert(
		report,
		string.format(
			"%s: %d meshes, %d assets, max rotation off %.2f deg, unmatched %s",
			kitName,
			built,
			assets,
			maxAngle,
			table.concat(missing, ",")
		)
	)
	task.wait()
end

game:GetService("ChangeHistoryService"):SetWaypoint("Assemble GameeeKit")
return table.concat(report, "\n")
