--!strict
-- Sanctuary Village kit (Edit mode only). ("assemble") splits the four village kit imports in ServerStorage.VillageKitRaw
-- (tools/blender_village_kit.py, uploaded as Models) into ServerStorage.HubHeroKit models and adds each asset's
-- invisible collision boxes from VillageCollision.json. ("swap", the default, run after VillageLift) rebuilds the five
-- hub shops as kit buildings (shell + interior), at each shop's scale and turned to its lot's door, moves every
-- gameplay-tagged part onto the kit's matching hearth, trough, rack, cauldron or board, and archives the old shell.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local HK = require(script.Parent.HubHeroKit)
local COLLISION: any = require(script.Parent.VillageCollision)

local V3 = Vector3.new

local KITS: { [string]: HK.KitSpec } = {
	buildings = {
		ref = "Blacksmith_DarkStone",
		centre = V3(-0.540, 24.438, -0.317),
		origins = {
			Blacksmith = 0,
			BlacksmithInt = 0,
			Alchemy = 160,
			AlchemyInt = 160,
			Inn = 320,
			InnInt = 320,
			GuildHall = 480,
			GuildHallInt = 480,
			Stable = 640,
			StableInt = 640,
		},
	},
	houses = {
		ref = "HouseA_DarkStone",
		centre = V3(2.168, 18.758, -0.042),
		origins = { HouseA = 0, HouseB = 60, HouseC = 120, HouseD = 180 },
	},
	terrace = {
		ref = "WallStraight8_DarkStone",
		centre = V3(0.002, 3.505, 0.482),
		origins = {
			WallStraight8 = 0,
			WallStraight16 = 90,
			WallOuter8 = 180,
			WallOuter16 = 270,
			WallInner8 = 360,
			WallInner16 = 450,
			StairWall8 = 540,
			StairWall16 = 630,
			TowerA = 720,
			TowerB = 810,
			Fence12 = 900,
			Gate = 990,
			Footbridge = 1080,
		},
	},
	props = {
		ref = "Dummy_Wood",
		centre = V3(0, 4.050, 0),
		origins = {
			Dummy = 0,
			Target = 25,
			WindShrine = 50,
			Barrel = 75,
			Crate = 100,
			Cart = 125,
			Bench = 150,
			LanternPost = 175,
			Signpost = 200,
		},
	},
}

-- Hub shop -> kit asset, and where its tagged parts go in kit space (studs, Roblox axes, -Z = the kit's front).
-- `lava` snaps the anchor onto the nearest Lava (coal bed) mesh of the kit; `roof` drops a lightning rod onto the
-- roof collision at that x/z. Points come from the feature calls in tools/blender_village_kit.py (x, z, -y).
-- `scale` is set by hand: the kit is modelled 1 unit = 1 stud, and a kit footprint may overrun its lot by a few studs
-- where nothing stands (overlap scan, 2026-12-16). MIN_SCALE keeps the upper flight's headroom under the
-- first-floor slab (about 7.6 kit studs) above the 6.5-stud walk clearance.
local MIN_SCALE = 0.9
local SHOPS: { [string]: any } = {
	Blacksmith = {
		kit = "Blacksmith",
		scale = 0.95, -- at 0.97 the forge yard reaches the street lamps
		anchors = {
			HearthFire = { at = V3(-30, 3.5, 22), lava = true },
			TroughWater = { at = V3(-40, 2.6, 18) },
			RackRail = { at = V3(-40.8, 4.5, 6) },
			RodTip = { at = V3(28, 0, 10), roof = true },
		},
	},
	PotionShop = { kit = "Alchemy", scale = 1, anchors = { Cauldron = { at = V3(-6, 3.5, -5) } } },
	MountStable = { kit = "Stable", scale = 0.9, anchors = {} }, -- at 1 the yard reaches the rune stones
	Tavern = { kit = "Inn", scale = 1, anchors = { HearthFire = { at = V3(26, 3.5, 12), lava = true } } },
	GuildHall = {
		kit = "GuildHall",
		scale = 1,
		anchors = { CounterTop = { at = V3(0, 4.6, 15) }, QuestBoard = { at = V3(-22, 6, -31) } },
	},
}

local function kitFolder(): Folder
	return SS:WaitForChild("HubHeroKit") :: Folder
end

local function assemble(Kit: any): string
	local raw = SS:FindFirstChild("VillageKitRaw")
	assert(raw, "HubVillage: insert the village kit Models into ServerStorage.VillageKitRaw first")
	local out = {}
	for group, spec in KITS do
		local src = raw:FindFirstChild(group)
		assert(src, `HubVillage: no {group} import`)
		table.insert(out, `{group}: {HK.assemble(Kit, src, spec)}`)
		Kit.flush()
	end
	local boxes = 0
	for asset, list in COLLISION do
		local model = kitFolder():FindFirstChild(asset)
		assert(model, `HubVillage: collision for missing asset {asset}`)
		for _, b in list do
			local p = Instance.new("Part")
			p.Name = b.name
			p.Size = V3(b.sx, b.sy, b.sz)
			p.CFrame = CFrame.new(b.cx, b.cy, b.cz)
				* CFrame.Angles(0, math.rad(b.yawDeg), 0)
				* CFrame.Angles(math.rad(b.pitchDeg), 0, 0)
			p.Anchored = true
			p.Transparency = 1
			p.CastShadow = false
			p.CanTouch = false
			p:SetAttribute("Collision", true)
			p.Parent = model
			boxes += 1
		end
	end
	table.insert(out, `{boxes} collision boxes`)
	return table.concat(out, "; ")
end

-- Clones the kit shell and its interior into one model, scaled by s about the kit origin, placed at cf.
local function building(kit: string, parent: Instance, cf: CFrame, s: number, name: string): Model
	local m = HK.place(kit, parent, cf, Vector3.one * s, name)
	local inside = HK.place(kit .. "Int", parent, cf, Vector3.one * s)
	for _, p in inside:GetChildren() do
		p.Parent = m
	end
	inside:Destroy()
	m:SetAttribute("VillageKit", kit)
	return m
end

local function swap(Kit: any): string
	local HL = require(RS.Shared.HubLayout) :: any
	local archive = SS:WaitForChild("MapArchive"):WaitForChild("QA")
	local hub = workspace:WaitForChild("Map"):WaitForChild("SpawnHub")
	local out = {}
	for name, shop in SHOPS do
		local old = hub:FindFirstChild(name, true)
		assert(old and old:IsA("Model"), `HubVillage: no hub building {name}`)
		if old:GetAttribute("VillageKit") then
			table.insert(out, `{name} already kit`)
			continue
		end
		local lot = HL.BUILDINGS[name]
		assert(lot.door == "N" or lot.door == "S", `HubVillage: {name} door {lot.door} is not N or S`)
		local foundation = old:FindFirstChild("Foundation") :: BasePart
		assert(foundation, `HubVillage: {name} has no Foundation`)
		local groundY = foundation.Position.Y + foundation.Size.Y / 2 - 0.5
		local s = shop.scale
		assert(s >= MIN_SCALE, `HubVillage: {name} at x{s} loses stair headroom`)
		local pole = old:FindFirstChild("RodPole") :: BasePart
		for partName, anchor in shop.anchors do
			assert(old:FindFirstChild(partName), `HubVillage: {name} has no {partName}`)
			assert(pole or not anchor.roof, `HubVillage: {name} has no RodPole`)
		end

		-- centre the whole kit footprint (yard included) on the lot, kit front to the lot's door
		local probe = Instance.new("Model")
		for _, asset in { shop.kit, shop.kit .. "Int" } do
			for _, p in (kitFolder():FindFirstChild(asset) :: Model):GetChildren() do
				if p:IsA("BasePart") and not p:GetAttribute("Collision") then
					p:Clone().Parent = probe
				end
			end
		end
		local box = probe:GetBoundingBox()
		probe:Destroy()
		local turn = if lot.door == "S" then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		local centre = turn * V3(box.X * s, 0, box.Z * s)
		local cf = CFrame.new(lot.c.X - centre.X, groundY, lot.c.Y - centre.Z) * turn
		local m = building(shop.kit, old.Parent :: Instance, cf, s, name)

		-- gameplay parts keep their tags and attributes; they become invisible anchors on the kit's own features. Every
		-- spot is found before anything moves, so a failed lookup leaves the old shop whole and removes the new one.
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { m }
		local found, spots = pcall(function(): { [string]: Vector3 }
			local result = {}
			for partName, anchor in shop.anchors do
				local at = cf * (anchor.at * s)
				if anchor.lava then
					local best: BasePart? = nil
					for _, d in m:GetChildren() do
						if d:IsA("MeshPart") and d.Name == "Lava" then
							if not best or (d.Position - at).Magnitude < (best.Position - at).Magnitude then
								best = d
							end
						end
					end
					assert(best, `HubVillage: {name} kit has no Lava for {partName}`)
					at = best.Position + V3(0, best.Size.Y / 2, 0)
				elseif anchor.roof then
					local hit = workspace:Raycast(V3(at.X, groundY + 200, at.Z), V3(0, -220, 0), params)
					assert(hit, `HubVillage: no roof under the {name} rod`)
					at = hit.Position
				end
				result[partName] = at
			end
			return result
		end)
		if not found then
			m:Destroy()
			error(spots, 0)
		end
		for partName, anchor in shop.anchors do
			local p = old:FindFirstChild(partName) :: BasePart
			local at = spots[partName]
			if anchor.roof then
				pole.CFrame = CFrame.new(at + V3(0, pole.Size.Y / 2 - 0.5, 0)) * pole.CFrame.Rotation
				pole.Parent = m
				p.CFrame = CFrame.new(at + V3(0, pole.Size.Y - 0.5 + p.Size.Y / 2 - 0.4, 0))
			else
				if anchor.lava then
					at += V3(0, p.Size.Y / 2, 0)
				end
				p.CFrame = CFrame.new(at) * turn
				p.Transparency = 1
				p.CanCollide = false
				p.CastShadow = false
			end
			p.Parent = m
		end

		old.Name = `{name}_replaced`
		old:SetAttribute("QaFrom", `{old.Parent and old.Parent:GetFullName()} (shell replaced by the village kit)`)
		old.Parent = archive
		table.insert(out, string.format("%s <- %s x%.3f", name, shop.kit, s))
		Kit.flush()
	end
	return table.concat(out, "; ")
end

return function(Kit: any, mode: string?): string
	if mode == "assemble" then
		return assemble(Kit)
	end
	return swap(Kit)
end
