--!strict
-- Life in the Southern Sea, seen by this player only: dark-blue fish schools and a few giant whale-like shapes swimming
-- under the bright water, and planks, leaves and bits bobbing on the surface. A fixed pool of anchored, non-colliding
-- Parts is built once, placed in a ring round the camera while it is over the sea, moved with one BulkMoveTo a frame,
-- and parked (Parent = nil, no per-frame work) when the camera leaves. Nothing is sent to the server or saved.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local SeaLife = {}

local SEA_Y = SeaLayout.SEA_Y
local CHECK_STEP = 0.25 -- seconds between camera / tier / respawn checks
local BODY_COLOUR = Color3.fromRGB(20, 45, 80)
-- Terrain water hides any part wholly under it (seen in Studio), so every body is a thin disc lying across the
-- surface: the waves pass over it and it reads as a shape under the water. Paler reads deeper.
local BODY_THICK = 0.3
local GIANT_THICK = 0.6 -- twice the 0.15 wave height: thinner, wave crests cut a long body into blobs (seen in Studio)
local FISH_TRANSPARENCY = 0.5
local GIANT_TRANSPARENCY = 0.58
local SCHOOL_RING = { 30, 220 } -- studs from the camera
local DEBRIS_RING = { 25, 200 }
local RING_MARGIN = 20 -- past the outer ring by this much, a thing respawns
-- Pool size at motes 1 (Ultra); at lower tiers the count is full * motes, never under the floor.
local SCHOOLS, SCHOOLS_MIN = 8, 3
local GIANTS, GIANTS_MIN = 2, 1
local DEBRIS, DEBRIS_MIN = 30, 10
local FISH_MIN, FISH_MAX = 5, 8
local FISH_FLOOR_GAP, GIANT_FLOOR_GAP = 3, 8
local PLACE_TRIES = 12

type Ent = {
	kind: string, -- "school" | "giant" | "debris"
	parts: { BasePart },
	offsets: { Vector3 }, -- school: each fish's place in the school
	phases: { number },
	size: Vector3, -- school: one fish body; giant: the body; debris: unused
	placed: boolean,
	shown: boolean,
	base: number, -- index of its first part in the move arrays
	pos: Vector3,
	heading: number,
	speed: number,
	y: number,
	phase: number,
}

local random = Random.new()
local localPlayer = Players.LocalPlayer
local camera = workspace.CurrentCamera
local folder: Folder
local ents: { Ent } = {}
local schools: { Ent }, giants: { Ent }, debris: { Ent } = {}, {}, {}
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local active: { Ent } = {}
local connection: RBXScriptConnection? = nil

local function newPart(size: Vector3, material: Enum.Material, colour: Color3): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = colour
	part.Size = size
	part.Name = "SeaLife"
	return part
end

-- An ellipsoid: a Part whose Sphere mesh fills its size. Length runs along local Z (forward is -Z).
local function newBody(size: Vector3, transparency: number): BasePart
	local part = newPart(size, Enum.Material.SmoothPlastic, BODY_COLOUR)
	part.Transparency = transparency
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.one
	mesh.Parent = part
	return part
end

local function newEnt(kind: string, parts: { BasePart }, size: Vector3): Ent
	local ent: Ent = {
		kind = kind,
		parts = parts,
		offsets = {},
		phases = {},
		size = size,
		placed = false,
		shown = false,
		base = 0,
		pos = Vector3.zero,
		heading = 0,
		speed = 0,
		y = SEA_Y,
		phase = random:NextNumber(0, 100),
	}
	table.insert(ents, ent)
	return ent
end

local function buildPool()
	for _ = 1, SCHOOLS do
		local fish = random:NextInteger(FISH_MIN, FISH_MAX)
		local size = Vector3.new(1.1, BODY_THICK, 3.6)
		local parts: { BasePart } = {}
		local ent = newEnt("school", parts, size)
		for _ = 1, fish do
			table.insert(parts, newBody(size, FISH_TRANSPARENCY))
			table.insert(parts, newBody(Vector3.new(0.9, BODY_THICK, 1), FISH_TRANSPARENCY)) -- tail
			table.insert(ent.offsets, Vector3.new(random:NextNumber(-5, 5), 0, random:NextNumber(-5, 5)))
			table.insert(ent.phases, random:NextNumber(0, 6.28))
		end
		ent.speed = random:NextNumber(3, 5)
		table.insert(schools, ent)
	end
	for _ = 1, GIANTS do
		local length = random:NextNumber(30, 50)
		local size = Vector3.new(length * 0.22, GIANT_THICK, length)
		local fin = Vector3.new(length * 0.3, GIANT_THICK, length * 0.15)
		local parts: { BasePart } = {
			newBody(size, GIANT_TRANSPARENCY),
			newBody(Vector3.new(length * 0.3, GIANT_THICK, length * 0.12), GIANT_TRANSPARENCY), -- tail flukes
			newBody(fin, GIANT_TRANSPARENCY), -- side fins
			newBody(fin, GIANT_TRANSPARENCY),
		}
		local ent = newEnt("giant", parts, size)
		ent.speed = random:NextNumber(1.5, 2.5)
		table.insert(giants, ent)
	end
	for _ = 1, DEBRIS do
		local roll = random:NextNumber()
		local part: BasePart
		if roll < 0.4 then
			part = newPart(
				Vector3.new(random:NextNumber(0.6, 1), 0.15, random:NextNumber(3, 5)),
				Enum.Material.WoodPlanks,
				Color3.fromRGB(110, 76, 44)
			)
		elseif roll < 0.8 then
			part = newPart(
				Vector3.new(random:NextNumber(0.5, 0.8), 0.05, random:NextNumber(0.7, 1.1)),
				Enum.Material.Grass,
				Color3.fromRGB(70, 130, 60)
			)
		else
			part = newPart(
				Vector3.new(random:NextNumber(0.3, 0.6), 0.2, random:NextNumber(0.3, 0.6)),
				Enum.Material.Wood,
				Color3.fromRGB(90, 66, 44)
			)
		end
		local ent = newEnt("debris", { part }, part.Size)
		ent.speed = random:NextNumber(0.3, 0.8)
		table.insert(debris, ent)
	end
end

local function hide(ent: Ent)
	ent.shown = false
	for _, part in ent.parts do
		part.Parent = nil
	end
end

local function parkAll()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	for _, ent in ents do
		ent.placed = false
		hide(ent)
	end
	table.clear(active)
	table.clear(moveParts)
	table.clear(moveFrames)
end

-- Is the spot at (x, z) fine for this thing: in the sea, and with enough water under it?
local function spotOk(ent: Ent, x: number, z: number): boolean
	if not SeaLayout.inSea(x, z) then
		return false
	end
	local floor = SeaLayout.groundAt(x, z)
	if ent.kind == "debris" then
		return floor < SEA_Y - 1
	end
	return floor <= ent.y - (if ent.kind == "giant" then GIANT_FLOOR_GAP else FISH_FLOOR_GAP)
end

local function outerRadius(ent: Ent): number
	return (if ent.kind == "debris" then DEBRIS_RING[2] else SCHOOL_RING[2]) + RING_MARGIN
end

local function place(ent: Ent, cam: Vector3)
	local ring = if ent.kind == "debris" then DEBRIS_RING else SCHOOL_RING
	for _ = 1, PLACE_TRIES do
		local angle = random:NextNumber(0, math.pi * 2)
		local r = math.sqrt(random:NextNumber(ring[1] ^ 2, ring[2] ^ 2)) -- even over the ring's area
		local x, z = cam.X + math.cos(angle) * r, cam.Z + math.sin(angle) * r
		ent.y = SEA_Y
		if spotOk(ent, x, z) then
			ent.pos = Vector3.new(x, ent.y, z)
			ent.heading = random:NextNumber(0, math.pi * 2)
			ent.placed = true
			return
		end
	end
	ent.placed = false
end

-- Advance one thing by dt and write its parts' CFrames into moveFrames from ent.base.
local function pose(ent: Ent, dt: number, t: number)
	local i = ent.base
	if ent.kind == "debris" then
		local drift = Vector3.new(math.cos(ent.heading), 0, math.sin(ent.heading)) * ent.speed
		ent.pos += drift * dt
		local p = ent.phase
		local bob = math.sin(t * 1.1 + p) * 0.2
		moveFrames[i + 1] = CFrame.new(ent.pos.X, SEA_Y + 0.05 + bob, ent.pos.Z)
			* CFrame.Angles(0, p, 0)
			* CFrame.Angles(math.sin(t * 0.9 + p) * 0.07, 0, math.cos(t * 0.7 + p) * 0.07)
		return
	end
	local giant = ent.kind == "giant"
	-- slow turns: the heading swings both ways over a minute or two
	ent.heading += math.sin(t * (if giant then 0.05 else 0.15) + ent.phase) * (if giant then 0.08 else 0.2) * dt
	local look = Vector3.new(-math.sin(ent.heading), 0, -math.cos(ent.heading))
	ent.pos += look * ent.speed * dt
	local base = CFrame.new(ent.pos.X, ent.y, ent.pos.Z) * CFrame.Angles(0, ent.heading, 0)
	local len = ent.size.Z
	if giant then
		local wig = math.sin(t * 0.8 + ent.phase)
		local body = base * CFrame.Angles(0, wig * 0.06, 0)
		moveFrames[i + 1] = body
		-- tail pivots at the body's rear
		moveFrames[i + 2] = body
			* CFrame.new(0, 0, len / 2)
			* CFrame.Angles(0, wig * 0.2, 0)
			* CFrame.new(0, 0, len * 0.05)
		local flap = wig * 0.15
		local reach = ent.size.X / 2 + len * 0.1
		moveFrames[i + 3] = body * CFrame.new(-reach, 0, -len * 0.1) * CFrame.Angles(0, flap, 0)
		moveFrames[i + 4] = body * CFrame.new(reach, 0, -len * 0.1) * CFrame.Angles(0, -flap, 0)
		return
	end
	for k, off in ent.offsets do
		local wig = math.sin(t * 5 + ent.phases[k]) * 0.25
		local fish = base * CFrame.new(off) * CFrame.Angles(0, wig, 0)
		moveFrames[i + 1] = fish
		moveFrames[i + 2] = fish * CFrame.new(0, 0, len / 2) * CFrame.Angles(0, wig * 1.5, 0) * CFrame.new(0, 0, 0.5)
		i += 2
	end
end

local function onHeartbeat(dt: number)
	local t = os.clock()
	for _, ent in active do
		pose(ent, dt, t)
	end
	workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Fix the move arrays to what is shown now; a thing that just appeared is posed before it is parented.
local function rebuild()
	table.clear(active)
	table.clear(moveParts)
	table.clear(moveFrames)
	for _, ent in ents do
		if ent.placed then
			table.insert(active, ent)
			ent.base = #moveParts
			for _, part in ent.parts do
				table.insert(moveParts, part)
				table.insert(moveFrames, CFrame.identity)
			end
		end
	end
	local t = os.clock()
	for _, ent in active do
		if not ent.shown then
			pose(ent, 0, t)
			for k, part in ent.parts do
				part.CFrame = moveFrames[ent.base + k]
				part.Parent = folder
			end
			ent.shown = true
		end
	end
end

local function tierScale(): number
	local tier = VisualDirection.TIERS[localPlayer:GetAttribute("QualityTier") :: string] or VisualDirection.TIERS.Ultra
	return tier.motes
end

local function wanted(full: number, floor: number, scale: number): number
	return math.max(floor, math.floor(full * scale + 0.5))
end

-- Settle one kind: the first `count` things are in play (placed, kept valid); the rest are parked.
local function settle(list: { Ent }, count: number, cam: Vector3)
	for k, ent in list do
		if k > count then
			ent.placed = false
		elseif ent.placed then
			local p = ent.pos
			if
				(p - cam).Magnitude > outerRadius(ent)
				or not spotOk(ent, p.X, p.Z) -- ponytail: centre only; a giant's tips may overhang shallows
			then
				ent.placed = false
			end
		end
		if k <= count and not ent.placed then
			place(ent, cam)
		end
		if not ent.placed and ent.shown then
			hide(ent)
		end
	end
end

local function check()
	local cam = camera.CFrame.Position
	if not SeaLayout.inSea(cam.X, cam.Z) then
		if connection then
			parkAll()
		end
		return
	end
	local scale = tierScale()
	settle(schools, wanted(SCHOOLS, SCHOOLS_MIN, scale), cam)
	settle(giants, wanted(GIANTS, GIANTS_MIN, scale), cam)
	settle(debris, wanted(DEBRIS, DEBRIS_MIN, scale), cam)
	rebuild()
	if not connection then
		connection = RunService.Heartbeat:Connect(onHeartbeat)
	end
end

function SeaLife.start()
	folder = Instance.new("Folder")
	folder.Name = "SeaLife"
	buildPool()
	folder.Parent = workspace
	task.spawn(function()
		while true do
			camera = workspace.CurrentCamera or camera
			check()
			task.wait(CHECK_STEP)
		end
	end)
end

return SeaLife
