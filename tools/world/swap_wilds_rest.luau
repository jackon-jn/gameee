--!strict
-- Swaps the last greybox boxes in the Wilds for GameeeKit meshes (Fable Gate 2 run 2, B1):
-- - the seven pass camps: Tent_A with its canvas in the kingdom's colour, Crates_A and Campfire_A, each on a levelled
--   terrain pad (the banner pole goes: Banner_A hangs on a wall and has no pole of its own);
-- - Pillars.Combat: Banner_A on the four arena corner pillars for the rim banners, RuinCover_A pairs for the cover
--   slabs, boulders for the rock stack;
-- - the great tree trunk becomes an Oak_A, the secret arch an Arch_Ruin_A, the storm rods LightningRod_A, the
--   RuinSkirmish fallen columns Column_Fallen_A;
-- - the P2 standing stones RuneStone_A menhirs round a flat boulder.
-- Footings (ground_hub) take their pylon's or waystone's stone, and terrain is banked up their low side to under
-- 1 stud of their top. Replaced parts go to ServerStorage.GreyboxBackup.WildsRest; camp fires keep their Fire and
-- light on the hidden log. Run once through Studio MCP execute_luau in Edit; done pieces are skipped. Terrain
-- raycasts in the same call do not see its FillBlock changes, so run qa_scan on workspace.Map in a later call and fix
-- what it lists (on 2026-12-15 it moved one RuinSkirmish column off the road).

local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local map = (workspace :: any).Map
local wilds = map.Wilds
local pillars = wilds.Blockout.Pillars
local terrain = workspace.Terrain
local M = Enum.Material

local WALK = { [M.Cobblestone] = true, [M.Pavement] = true } -- road terrain: never padded or banked
local CANVAS = Color3.new(0.486, 0.392, 0.282) -- Tent_A's own canvas, mixed into the kingdom colour
local PLINTH = { Waystone_A = "Cobble", FrontierPylon_A = "DarkStone" }

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("WildsRest") or Instance.new("Folder")
old.Name = "WildsRest"
old.Parent = backup

local counts: { [string]: number } = {}
local retired = 0
local report: { string } = {}

local function retire(inst: Instance)
	inst:SetAttribute("From", inst:GetFullName())
	inst.Parent = old
	retired += 1
end

local function kit(name: string, cf: CFrame, parent: Instance, scale: number?): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m:SetAttribute("KitAsset", name)
	if scale then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	m.Parent = parent
	counts[name] = (counts[name] or 0) + 1
	return m
end

local function part(m: Model, name: string): BasePart
	local p = m:FindFirstChild(name, true)
	assert(p and p:IsA("BasePart"), m.Name .. " has no part " .. name)
	return p
end

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { terrain }
rp.IgnoreWater = true

local function ground(x: number, z: number): RaycastResult
	local hit = workspace:Raycast(Vector3.new(x, 700, z), Vector3.new(0, -1400, 0), rp)
	assert(hit, string.format("no terrain at %.0f, %.0f", x, z))
	return hit
end

local function yawOf(cf: CFrame): number
	local _, y = cf:ToOrientation()
	return y
end

-- Ground heights under a 3x3 grid of a w x d footprint around (x, z), turned by yaw.
local function samples(x: number, z: number, yaw: number, w: number, d: number): ({ number }, { Enum.Material })
	local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0)
	local ys, mats = {}, {}
	for _, a in { -0.5, 0, 0.5 } do
		for _, b in { -0.5, 0, 0.5 } do
			local p = cf * Vector3.new(a * w, 0, b * d)
			local hit = ground(p.X, p.Z)
			table.insert(ys, hit.Position.Y)
			table.insert(mats, hit.Material)
		end
	end
	return ys, mats
end

-- A kit piece on a level pad: the terrain under its footprint (plus 1 stud) is filled up to the median ground and
-- cleared above it, and the piece stands on that median, minus embed. Road terrain is never padded.
local function settle(name: string, x: number, z: number, yaw: number, parent: Instance, embed: number): Model
	local _, size = (KIT:FindFirstChild(name) :: Model):GetBoundingBox()
	local ys, mats = samples(x, z, yaw, size.X, size.Z)
	local onRoad = false
	for _, m in mats do
		onRoad = onRoad or WALK[m] == true
	end
	table.sort(ys)
	local y, low = ys[5], ys[1]
	if not onRoad then
		local rot = CFrame.Angles(0, yaw, 0)
		local w, d = size.X + 2, size.Z + 2
		terrain:FillBlock(rot + Vector3.new(x, (low - 1 + y) / 2, z), Vector3.new(w, y - low + 1, d), mats[5])
		terrain:FillBlock(rot + Vector3.new(x, y + 7, z), Vector3.new(w, 14, d), M.Air)
	else
		table.insert(report, name .. " at " .. math.floor(x) .. ", " .. math.floor(z) .. " is on road terrain: no pad")
	end
	return kit(name, CFrame.new(x, y - embed, z) * CFrame.Angles(0, yaw, 0), parent)
end

-- the first collidable visible surface under (x, z) from y, ignoring `skip`
local function surface(x: number, z: number, y: number, skip: { Instance }): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local ignore = table.clone(skip)
	for _ = 1, 20 do
		params.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -200, 0), params)
		if not hit or hit.Instance == terrain then
			return hit
		end
		local p = hit.Instance :: BasePart
		if p.CanCollide and p.Transparency < 1 then
			return hit
		end
		table.insert(ignore, p)
	end
	return nil
end

-- a campfire on the lowest ground under its rim, so no rock floats (as in swap_frontier)
local function campfire(at: Vector3, parent: Instance): Model
	local low = math.huge
	for k = 0, 5 do
		local a = k * math.pi / 3
		low = math.min(low, ground(at.X + 2.6 * math.cos(a), at.Z + 2.6 * math.sin(a)).Position.Y)
	end
	return kit("Campfire_A", CFrame.new(at.X, low - 0.05, at.Z), parent)
end

-- 1. pass camps
for _, pass in wilds.Frontier:GetChildren() do
	for _, camp in pass:GetChildren() do
		if camp.Name:sub(1, 5) ~= "Camp_" or camp:FindFirstChild("Tent_A") then
			continue
		end
		local tl, tr, log = camp.TentL :: BasePart, camp.TentR :: BasePart, camp.FireLog :: BasePart
		local yaw = yawOf(tl.CFrame)
		local tentAt = (tl.Position + tr.Position) / 2
		local tent = settle("Tent_A", tentAt.X, tentAt.Z, yaw, camp, 0.1)
		part(tent, "Canvas").Color = (camp.Banner :: BasePart).Color:Lerp(CANVAS, 0.45)
		local crateAt, n = Vector3.zero, 0
		for _, c in camp:GetChildren() do
			if c.Name == "Crate" and c:IsA("BasePart") then
				crateAt += c.Position
				n += 1
			end
		end
		crateAt /= n
		settle("Crates_A", crateAt.X, crateAt.Z, yaw, camp, 0.1)
		local fire = campfire(log.Position, camp)
		log.CFrame = fire:GetPivot() * CFrame.new(0, 1, 0) * log.CFrame.Rotation
		log.Transparency = 1
		log.CastShadow = false
		log.CanCollide = false
		log.CanQuery = false
		log.CanTouch = false
		for _, c in camp:GetChildren() do
			if c:IsA("BasePart") and c ~= log then
				retire(c)
			end
		end
	end
end

-- 2. arena: rim banners hang on the corner pillars, on the face toward where their pole stood
local combat = pillars.Combat
for i = 1, 4 do
	local pole, flag = combat:FindFirstChild("RimBannerPole" .. i), combat:FindFirstChild("RimBanner" .. i)
	if not (pole and flag) then
		continue
	end
	local best: Model?, dist = nil, math.huge
	for _, m in combat:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("KitAsset") == "ArenaPillar_A" then
			local d = (m:GetPivot().Position - (pole :: BasePart).Position) * Vector3.new(1, 0, 1)
			if d.Magnitude < dist then
				best, dist = m, d.Magnitude
			end
		end
	end
	assert(best, "no ArenaPillar_A near " .. pole.Name)
	local cf, size = best:GetBoundingBox()
	local away = ((pole :: BasePart).Position - cf.Position) * Vector3.new(1, 0, 1)
	local normal = if math.abs(away.X) > math.abs(away.Z)
		then Vector3.new(math.sign(away.X), 0, 0)
		else Vector3.new(0, 0, math.sign(away.Z))
	local half = math.abs(normal.X) * size.X / 2 + math.abs(normal.Z) * size.Z / 2
	local at = cf.Position + normal * (half + 0.2) + Vector3.yAxis * (size.Y / 2 - 13)
	local banner = kit("Banner_A", CFrame.lookAt(at, at - normal), combat)
	part(banner, "Cloth").Color = (flag :: BasePart).Color
	retire(pole)
	retire(flag)
end

-- cover slabs: two RuinCover_A (1.2x: 7.2 wide, 6 tall) end to end along each slab's long side
for i = 1, 4 do
	local slab = combat:FindFirstChild("CoverSlab" .. i) :: BasePart?
	if not slab then
		continue
	end
	local yaw = yawOf(slab.CFrame) + math.pi / 2 -- slab long side is its local Z; the cover's is its local X
	for _, s in { -2.4, 2.4 } do
		local p = slab.CFrame * Vector3.new(0, 0, s)
		local hit = ground(p.X, p.Z)
		kit("RuinCover_A", CFrame.new(p.X, hit.Position.Y - 0.15, p.Z) * CFrame.Angles(0, yaw, 0), combat, 1.2)
	end
	retire(slab)
end

-- rock stack: one boulder for the layered rock, and two small ones at its foot (where the loose stones stood they sat
-- on the hidden FlankRock); the boulder's mesh collides, so FlankRock goes too
local perch = combat.Art:FindFirstChild("PerchesAndRock")
if perch and perch:FindFirstChild("RockLayer") then
	local layer = perch.RockLayer :: BasePart
	local hit = ground(layer.Position.X, layer.Position.Z)
	local cf = CFrame.new(layer.Position.X, hit.Position.Y - 0.15, layer.Position.Z)
		* CFrame.Angles(0, yawOf(layer.CFrame), 0)
	kit("Boulder_D", cf, perch, 1.15)
	for _, at in { Vector2.new(383.3, -763.7), Vector2.new(398.6, -773.9) } do
		kit("Boulder_A", CFrame.new(at.X, ground(at.X, at.Y).Position.Y - 0.15, at.Y), perch, 1.2)
	end
	for _, c in perch:GetChildren() do
		if c:IsA("BasePart") and (c.Name == "RockLayer" or c.Name == "RockBoulder") then
			retire(c)
		end
	end
	local flank = combat:FindFirstChild("FlankRock")
	if flank then
		retire(flank)
	end
end

-- 3. secrets and elements
local secrets = pillars.Secrets
local trunk = secrets:FindFirstChild("GreatTreeTrunk") :: BasePart?
if trunk then
	local hit = ground(trunk.Position.X, trunk.Position.Z)
	kit("Oak_A", CFrame.new(trunk.Position.X, hit.Position.Y - 0.6, trunk.Position.Z), secrets, 1.25)
	retire(trunk)
end

local lintel = secrets:FindFirstChild("ArchLintel") :: BasePart?
if lintel then
	local left, right = secrets.ArchPillarL :: BasePart, secrets.ArchPillarR :: BasePart
	local bottom = math.huge
	for _, pillar in { left, right } do
		local hit = surface(pillar.Position.X, pillar.Position.Z, pillar.Position.Y, { left, right, lintel })
		bottom = math.min(bottom, if hit then hit.Position.Y else pillar.Position.Y - pillar.Size.Y / 2)
	end
	kit("Arch_Ruin_A", CFrame.new(lintel.Position.X, bottom - 0.3, lintel.Position.Z) * lintel.CFrame.Rotation, secrets)
	retire(left)
	retire(right)
	retire(lintel)
end

for _, rod in pillars.Elements:GetDescendants() do
	if rod:IsA("BasePart") and rod.Name:match("^StormRod%d$") then
		local hit = surface(rod.Position.X, rod.Position.Z, rod.Position.Y, { rod })
		local y = if hit then hit.Position.Y else rod.Position.Y - rod.Size.Y / 2
		kit("LightningRod_A", CFrame.new(rod.Position.X, y - 0.2, rod.Position.Z), rod.Parent :: Instance)
		retire(rod)
	end
end

for _, c in wilds.Blockout.Zones.RuinSkirmish.Art:GetDescendants() do
	if c.Name == "FallenColumn" and c:IsA("BasePart") then
		local hit = ground(c.Position.X, c.Position.Z)
		local cf = CFrame.new(c.Position.X, hit.Position.Y - 0.15, c.Position.Z) * CFrame.Angles(0, yawOf(c.CFrame), 0)
		kit("Column_Fallen_A", cf, c.Parent :: Instance, 0.45)
		retire(c)
	end
end

-- 4. footings: the stone of the kit they carry, and terrain banked up their low side
-- (rim points just outside the footing, and how far its top stands over the lowest of them)
local function exposure(f: BasePart): (number, { Vector3 })
	local top, lo, low = f.Position.Y + f.Size.Y / 2, math.huge, {}
	local hx, hz = f.Size.X / 2 + 0.6, f.Size.Z / 2 + 0.6
	for _, s in { -1, 1 } do
		for k = -2, 2 do
			for _, o in { Vector3.new(s * hx, 0, k * hz / 2), Vector3.new(k * hx / 2, 0, s * hz) } do
				local p = f.CFrame * o
				local hit = ground(p.X, p.Z)
				lo = math.min(lo, hit.Position.Y)
				if hit.Position.Y < top - 1 then
					table.insert(low, hit.Position)
				end
			end
		end
	end
	return top - lo, low
end

for _, f in map:GetDescendants() do
	if not (f:IsA("BasePart") and f:GetAttribute("Footing")) then
		continue
	end
	local look: BasePart?, best = nil, math.huge
	for _, m in (f.Parent :: Instance):GetChildren() do
		local k = m:GetAttribute("KitAsset")
		if m:IsA("Model") and typeof(k) == "string" and PLINTH[k] then
			local d = ((m:GetPivot().Position - f.Position) * Vector3.new(1, 0, 1)).Magnitude
			if d < best then
				look, best = part(m, PLINTH[k]), d
			end
		end
	end
	if look and best < 3 then
		f.Material, f.MaterialVariant, f.Color = look.Material, look.MaterialVariant, look.Color
	else
		table.insert(report, "footing at " .. tostring(f.Position) .. " has no kit over it")
	end
	local before, low = exposure(f)
	if before <= 1 then
		continue
	end
	local top = f.Position.Y + f.Size.Y / 2
	local hx, hz = f.Size.X / 2, f.Size.Z / 2
	local reach = math.ceil((before / 0.75 + math.max(hx, hz) + 4) / 2) * 2
	for gx = -reach, reach, 2 do
		for gz = -reach, reach, 2 do
			local x, z = math.round(f.Position.X / 2) * 2 + gx, math.round(f.Position.Z / 2) * 2 + gz
			local l = f.CFrame:PointToObjectSpace(Vector3.new(x, f.Position.Y, z))
			local d = Vector2.new(math.max(math.abs(l.X) - hx, 0), math.max(math.abs(l.Z) - hz, 0)).Magnitude
			local target = top - 0.4 - 0.75 * d -- a 37° bank down from just under the top
			local hit = ground(x, z)
			local y = hit.Position.Y
			if y < target - 0.2 and not WALK[hit.Material] and hit.Material ~= M.Water then
				terrain:FillBlock(
					CFrame.new(x, (y - 2 + target) / 2, z),
					Vector3.new(2, target - y + 2, 2),
					hit.Material
				)
			end
		end
	end
	-- the 2-stud grid can miss a rim point between voxels: fill a 3 x 3 column there too
	for _, p in low do
		local hit = ground(p.X, p.Z)
		if not WALK[hit.Material] and hit.Material ~= M.Water then
			terrain:FillBlock(
				CFrame.new(p.X, (p.Y - 2 + top - 0.5) / 2, p.Z),
				Vector3.new(3, top - 0.5 - p.Y + 2, 3),
				hit.Material
			)
		end
	end
	-- re-measure in a later call: raycasts here do not see the fill yet
	table.insert(report, string.format("footing at %s showed %.2f: banked", tostring(f.Position), before))
end

-- 5. the hunters' camp Tent4 corner hung 0.51 over the ground
local tent4 = wilds.Blockout.Zones.HuntersCamp.Art:FindFirstChild("Tent4")
local t4 = tent4 and tent4:FindFirstChild("Tent_A") :: Model?
if t4 and not t4:GetAttribute("Lowered") then
	t4:PivotTo(t4:GetPivot() - Vector3.yAxis * 0.4)
	t4:SetAttribute("Lowered", 0.4)
end

-- 6. the P2 standing stones: RuneStone_A menhirs with their runes cut dark (no glow, so none reads as a secret rune),
-- 1x to 1.3x by the old stone's height, and a flat boulder for the altar; the stone that lay buried under the slope goes
local function seat(m: Model, embed: number)
	local cf, size = m:GetBoundingBox()
	local low = math.huge
	for _, a in { -0.4, 0.4 } do
		for _, b in { -0.4, 0.4 } do
			local p = cf * Vector3.new(a * size.X, 0, b * size.Z)
			low = math.min(low, ground(p.X, p.Z).Position.Y)
		end
	end
	m:PivotTo(m:GetPivot() + Vector3.yAxis * (low - embed - (cf.Y - size.Y / 2)))
end

local circle = wilds.Foliage.Pockets.P2:FindFirstChild("StandingStones")
if circle and circle:FindFirstChild("Stone") then
	for _, c in circle:GetChildren() do
		if not c:IsA("BasePart") then
			continue
		end
		if c.Name == "Stone" and c.CFrame.UpVector.Y > 0.7 then
			local m = kit("RuneStone_A", c.CFrame, circle, 1 + math.clamp(c.Size.Y - 12.8, 0, 6) * 0.05)
			local rune = part(m, "Rune")
			rune.Material = M.Slate
			rune.Color = part(m, "Rock").Color:Lerp(Color3.new(), 0.45)
			seat(m, 0.8)
		elseif c.Name == "Altar" then
			seat(kit("Boulder_D", CFrame.new(c.Position) * CFrame.Angles(0, yawOf(c.CFrame), 0), circle, 0.5), 0.6)
		end
		retire(c)
	end
end

local placed = {}
for name, n in counts do
	table.insert(placed, name .. " " .. n)
end
table.sort(placed)
table.insert(report, 1, "placed " .. table.concat(placed, ", "))
table.insert(report, 2, string.format("retired %d", retired))
return table.concat(report, "\n")
