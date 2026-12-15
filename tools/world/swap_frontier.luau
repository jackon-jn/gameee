--!strict
-- Dresses the Castle Gate frontier, the Vantage watchtower and the camp fires with FrontierKit meshes from
-- ServerStorage.GameeeKit: CurtainWall_A segments along CurtainSW and CurtainNE, CurtainWall_B along CurtainNE2, the
-- Gatehouse_A on the gate pillars, Watchtower_A on the Vantage shaft, Campfire_A at the meadow, hunters' and arrival
-- fires, and LogSeat_A on the arrival ring's seats.
-- The kit was built in the greybox frames (art/frontier_kit/build.py), so each mesh goes on the part it replaces.
-- Colliders (curtains, pillars, lintel, tower shaft and deck) stay where they are, invisible; the SealedDoor
-- (FrontierSeal) stays as it is with its straps, and the stair ramps up the tower stay. A piece that sits above the
-- terrain gets terrain filled under its footprint, up into the mesh. Replaced Art goes to
-- ServerStorage.GreyboxBackup.Frontier. Run once through Studio MCP execute_luau in Edit; done pieces are skipped.

local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local map = (workspace :: any).Map
local zones = map.Wilds.Blockout.Zones
local gate = zones.CastleGate
local vantage = map.Wilds.Blockout.Pillars.Vantage

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("Frontier") or Instance.new("Folder")
old.Name = "Frontier"
old.Parent = backup

local counts: { [string]: number } = {}
local retired, hidden = 0, 0
local report: { string } = {}

local function retire(inst: Instance)
	inst:SetAttribute("From", inst:GetFullName())
	inst.Parent = old
	retired += 1
end

local function hide(part: BasePart, solid: boolean)
	part.Transparency = 1
	part.CastShadow = false
	if not solid then
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
	hidden += 1
end

local function kit(name: string, cf: CFrame, parent: Instance, as: string): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m.Name = as
	m:SetAttribute("KitAsset", name)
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

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }

local function ground(at: Vector3): RaycastResult?
	return workspace:Raycast(at + Vector3.yAxis * 8, Vector3.yAxis * -80, params)
end

-- a mesh whose bottom (the y = 0 plane of `cf`) floats more than 0.3 over the terrain anywhere in the local box
-- x0..x1, z0..z1 gets terrain filled under that box, 1 stud in from its sides, up to 0.5 inside the mesh
local function fillUnder(cf: CFrame, x0: number, x1: number, z0: number, z1: number, label: string)
	local low, worst = math.huge, -math.huge
	local material = Enum.Material.Grass
	local steps = math.max(1, math.ceil((z1 - z0) / 6))
	for i = 0, steps do
		for _, x in { x0 + 0.5, (x0 + x1) / 2, x1 - 0.5 } do
			local hit = ground(cf:PointToWorldSpace(Vector3.new(x, 0, z0 + 0.5 + (z1 - z0 - 1) * i / steps)))
			if hit then
				local y = hit.Position.Y - cf.Y
				low = math.min(low, y)
				worst = math.max(worst, -y)
				material = hit.Material
			end
		end
	end
	if worst <= 0.3 then
		return
	end
	local y0, y1 = low - 2, 0.5
	workspace.Terrain:FillBlock(
		cf * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(x1 - x0 - 2, y1 - y0, z1 - z0 - 2),
		material
	)
	table.insert(report, string.format("%s floated %.2f: terrain filled", label, worst))
end

-- curtains and gatehouse
if not gate:FindFirstChild("FrontierKits") then
	local folder = Instance.new("Folder")
	folder.Name = "FrontierKits"
	folder.Parent = gate
	-- segments along each wall's long axis (local Z); butts and skirts are on local +X, the side the old Art sat on
	local walls: { { part: string, kit: string, length: number, count: number } } = {
		{ part = "CurtainSW", kit = "CurtainWall_A", length = 27.5, count = 1 },
		{ part = "CurtainNE", kit = "CurtainWall_A", length = 27.5, count = 10 },
		{ part = "CurtainNE2", kit = "CurtainWall_B", length = 20.3, count = 3 },
	}
	for _, w in walls do
		local wall = gate[w.part] :: BasePart
		for i = 1, w.count do
			local z = (i - (w.count + 1) / 2) * w.length
			local cf = wall.CFrame * CFrame.new(0, -wall.Size.Y / 2, z)
			kit(w.kit, cf, folder, w.part .. "_" .. i)
			fillUnder(cf, -4.1, 7.8, -w.length / 2, w.length / 2, w.part .. "_" .. i)
		end
		hide(wall, true)
	end
	local lintel = gate.Lintel :: BasePart
	local pillar = gate.Pillar :: BasePart
	local cf = CFrame.new(lintel.Position.X, pillar.Position.Y - pillar.Size.Y / 2, lintel.Position.Z)
		* lintel.CFrame.Rotation
	kit("Gatehouse_A", cf, folder, "Gatehouse")
	for _, s in { 1, -1 } do
		fillUnder(cf, s > 0 and 10 or -18.9, s > 0 and 18.9 or -10, -5, 5, "Gatehouse tower " .. s)
	end
	for _, c in gate:GetChildren() do
		if c:IsA("BasePart") and (c.Name == "Pillar" or c.Name == "Lintel") then
			hide(c, true)
		end
	end
	-- the door keeps its straps and boss; the banners move off the kit's deeper lintel moulding (face at 4.8)
	for _, a in gate.Art:GetChildren() do
		if a.Name == "GateBanner" and a:IsA("BasePart") then
			local l = lintel.CFrame:PointToObjectSpace(a.Position)
			a.CFrame = lintel.CFrame * CFrame.new(l.X, l.Y, math.sign(l.Z) * (5.0 + a.Size.Z / 2)) * a.CFrame.Rotation
		elseif a.Name ~= "DoorStrap" and a.Name ~= "DoorBoss" then
			retire(a)
		end
	end
end

-- watchtower: the tower body, deck, parapet and roof; the switchback stair and its trim stay
if not vantage:FindFirstChild("Watchtower_A") then
	local shaft = vantage.WatchtowerShaft :: BasePart
	local cf = CFrame.new(shaft.Position.X, shaft.Position.Y - shaft.Size.Y / 2, shaft.Position.Z)
	kit("Watchtower_A", cf, vantage, "Watchtower_A")
	fillUnder(cf, -7.75, 7.75, -7.75, 7.75, "Watchtower")
	hide(shaft, true)
	hide(vantage.WatchtowerTop, true)
	local stairTrim = { Stringer = true, RampCross = true, LandingFascia = true, LandingPost = true }
	local art = vantage:FindFirstChild("Watchtower", true)
	assert(art, "no watchtower Art")
	for _, c in art:GetChildren() do
		if not stairTrim[c.Name] then
			retire(c)
		end
	end
end

-- a campfire on the lowest ground under its rim, so no rock floats
local function campfire(at: Vector3, parent: Instance)
	local low = math.huge
	for k = 0, 5 do
		local a = k * math.pi / 3
		local hit = ground(Vector3.new(at.X + 2.6 * math.cos(a), at.Y, at.Z + 2.6 * math.sin(a)))
		if hit then
			low = math.min(low, hit.Position.Y)
		end
	end
	assert(low < math.huge, "no ground under the campfire at " .. tostring(at))
	kit("Campfire_A", CFrame.new(at.X, low - 0.05, at.Z), parent, "Campfire_A")
end

-- meadow and hunters' camps: the invisible Campfire part keeps its fire, light and smoke; the log stack goes
for _, name in { "BridgeheadMeadow", "HuntersCamp" } do
	local zone = zones[name]
	if not zone:FindFirstChild("Campfire_A") then
		campfire(zone.Campfire.Position, zone)
		retire(zone.Art.Campfire)
	end
end

-- arrival ring (on the plaza floor, not terrain): the fire pit and log seats
local ring = map.SpawnHub.Greybox_Expansion.Arrival.CampfireRing
if not ring:FindFirstChild("Campfire_A") then
	local pit = ring.FirePit :: BasePart
	kit("Campfire_A", CFrame.new(pit.Position.X, pit.Position.Y - pit.Size.X / 2, pit.Position.Z), ring, "Campfire_A")
	retire(pit)
	hide(ring.Fire, false) -- keeps its Fire and light
	for _, seat in ring:GetChildren() do
		if seat.Name == "LogSeat" and seat:IsA("BasePart") then
			kit("LogSeat_A", seat.CFrame * CFrame.new(0, -seat.Size.Y / 2, 0), ring, "LogSeat_A")
			retire(seat)
		end
	end
end

local placed = {}
for name, n in counts do
	table.insert(placed, name .. " " .. n)
end
table.sort(placed)
table.insert(report, 1, "placed " .. table.concat(placed, ", "))
table.insert(report, 2, string.format("retired %d, hidden %d", retired, hidden))
return table.concat(report, "\n")
