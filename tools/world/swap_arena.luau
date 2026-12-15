--!strict
-- Dresses the Giants' Rest arena greybox with ArenaKit meshes from ServerStorage.GameeeKit: the sleeping giant
-- (body, head, right arm), the 34 ring walls, 4 pillars, the boss gate and the 2 archer perches.
-- The kit was built in the greybox's own frames (art/arena_kit/build.py), so every mesh goes on the part it replaces.
-- Colliders players rely on (walls, pillars, gate posts, perches) stay where they are, invisible, and the mesh adds
-- its own collision on top. The head and arm meshes go INSIDE the GiantHead / GiantHand Models, because the client
-- Giant system moves those Models; their old blocks stay there hidden, and the GiantEye parts are untouched.
-- Art parts a mesh replaces go to ServerStorage.GreyboxBackup.Arena. Run once through Studio MCP execute_luau in Edit;
-- a piece that already has its mesh is skipped.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local map = (workspace :: any).Map
local arena = map.Wilds.Blockout.Zones.GiantsRestArena
local combat = map.Wilds.Blockout.Pillars.Combat
local giant = map.SpawnHub.Wilds.SleepingGiant

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("Arena") or Instance.new("Folder")
old.Name = "Arena"
old.Parent = backup

local counts: { [string]: number } = {}
local retired, hidden = 0, 0
local report: { string } = {}

local function retire(part: BasePart)
	part:SetAttribute("From", part:GetFullName())
	part.Parent = old
	retired += 1
end

-- stays in its Model (a moving tagged Model, or a collider), but is no longer seen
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

local function near(folder: Instance, at: Vector3, radius: number): { BasePart }
	local found = {}
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") and Vector2.new(c.Position.X - at.X, c.Position.Z - at.Z).Magnitude <= radius then
			table.insert(found, c)
		end
	end
	return found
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

-- highest float of a footprint: the most any of `points` (local x, z in `cf`) sits above the terrain below it
local function float(cf: CFrame, points: { Vector2 }): number
	local worst = -math.huge
	for _, p in points do
		local at = cf:PointToWorldSpace(Vector3.new(p.X, 0, p.Y))
		local hit = workspace:Raycast(at + Vector3.yAxis * 8, Vector3.yAxis * -60, params)
		if hit then
			worst = math.max(worst, at.Y - hit.Position.Y)
		end
	end
	return worst
end

-- giant: the body mesh replaces the static blocks; head and arm go inside the Models the client moves
if not giant:FindFirstChild("SleepingGiant_A") then
	kit("SleepingGiant_A", CFrame.new(70, -1.06, -430), giant, "SleepingGiant_A")
	for _, c in giant:GetChildren() do
		if c:IsA("BasePart") and c.Name ~= "ChestCrack" then
			retire(c)
		end
	end
end
local GIANT_PARTS: { { tag: string, kit: string, at: Vector3 } } = {
	{ tag = "GiantHead", kit = "SleepingGiantHead_A", at = Vector3.new(40, 10, -430) },
	{ tag = "GiantHand", kit = "SleepingGiantArm_A", at = Vector3.new(86, 10, -410) },
}
for _, g in GIANT_PARTS do
	local model = CS:GetTagged(g.tag)[1]
	assert(model and model:IsA("Model"), "no " .. g.tag .. " Model")
	if not model:FindFirstChild("Kit") then
		local before = model:GetPivot()
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and not CS:HasTag(p, "GiantEye") then
				hide(p, false)
			end
		end
		kit(g.kit, CFrame.new(g.at), model, "Kit")
		assert(model:GetPivot() == before, g.tag .. " pivot moved")
	end
end

-- ring walls: the greybox Wall (4 x 14 x 14.2, local +X toward the arena centre) keeps colliding, unseen.
-- Variant C (fallen blocks at the inner foot) goes where the greybox already had a fallen stone.
if not arena:FindFirstChild("WallKits") then
	local folder = Instance.new("Folder")
	folder.Name = "WallKits"
	folder.Parent = arena
	local n, plain = 0, 0
	for _, wall in arena:GetChildren() do
		if wall:IsA("BasePart") and wall.Name == "Wall" then
			n += 1
			local stones = {}
			for _, s in near(arena.Art, wall.Position, 9) do
				if s.Name == "FallenStone" then
					table.insert(stones, s)
				end
			end
			local variant = "C"
			if #stones == 0 then
				plain += 1
				variant = if plain % 2 == 0 then "B" else "A"
			end
			-- on a slope one end of the greybox floated: sink wall and collider together until every corner touches
			local f = float(
				wall.CFrame * CFrame.new(0, -wall.Size.Y / 2, 0),
				{ Vector2.new(2.4, 7), Vector2.new(2.4, -7), Vector2.new(-4.1, 7), Vector2.new(-4.1, -7) }
			)
			if f > 0.3 then
				wall.CFrame -= Vector3.yAxis * (f + 0.1)
				table.insert(
					report,
					string.format(
						"Wall%d (%s) at (%.0f,%.0f) sunk %.2f",
						n,
						variant,
						wall.Position.X,
						wall.Position.Z,
						f + 0.1
					)
				)
			end
			kit("ArenaWall_" .. variant, wall.CFrame * CFrame.new(0, -wall.Size.Y / 2, 0), folder, "Wall" .. n)
			for _, s in stones do
				retire(s)
			end
			hide(wall, true)
		end
	end
	for _, c in arena.Art:GetChildren() do
		if
			c:IsA("BasePart")
			and (c.Name == "WallBand" or c.Name == "WallLedge" or c.Name == "WallSkirt" or c.Name == "RuinTooth")
		then
			retire(c)
		end
	end
end

-- pillars: plinth bottom 0.6 below the 8 x 20 x 8 collider, which stays
for i = 1, 4 do
	local p = combat:FindFirstChild("ArenaPillar" .. i) :: BasePart?
	if p and not combat:FindFirstChild("ArenaPillar_A_" .. i) then
		local cf = CFrame.new(p.Position.X, p.Position.Y - p.Size.Y / 2 - 0.6, p.Position.Z)
		-- the plinth is wider than the collider: sink it until every corner touches (the collider top then matches the cap)
		local f = float(
			cf,
			{ Vector2.new(5.4, 5.4), Vector2.new(-5.4, 5.4), Vector2.new(5.4, -5.4), Vector2.new(-5.4, -5.4) }
		)
		if f > 0.3 then
			cf -= Vector3.yAxis * (f + 0.1)
			table.insert(report, string.format("ArenaPillar%d sunk %.2f", i, f + 0.1))
		end
		kit("ArenaPillar_A", cf, combat, "ArenaPillar_A_" .. i)
		for _, a in near(combat.Art.ArenaPillars, p.Position, 8) do
			retire(a)
		end
		hide(p, true)
	end
end

-- boss gate: the kit's frame is BossGateTop's, lowered to the L post bottom (world y 3.45)
local top = combat:FindFirstChild("BossGateTop") :: BasePart?
if top and not combat:FindFirstChild("BossGate_A") then
	local cf = CFrame.new(top.Position.X, 3.45, top.Position.Z) * top.CFrame.Rotation
	kit("BossGate_A", cf, combat, "BossGate_A")
	for _, name in { "BossGateL", "BossGateR", "BossGateTop" } do
		hide(combat[name], true)
	end
	local _, yaw = top.CFrame:ToOrientation()
	table.insert(report, string.format("BossGate yaw %.1f", math.deg(yaw)))
end

-- archer perches: kit y 0 = collider bottom, deck at local 19.0 = the greybox ArcherTop surface
for i = 1, 2 do
	local body = combat:FindFirstChild("ArcherPerch" .. i) :: BasePart?
	local deck = combat:FindFirstChild("ArcherTop" .. i) :: BasePart?
	if body and deck and not combat:FindFirstChild("ArcherPerch_A_" .. i) then
		local cf = CFrame.new(body.Position.X, body.Position.Y - body.Size.Y / 2, body.Position.Z)
		kit("ArcherPerch_A", cf, combat, "ArcherPerch_A_" .. i)
		for _, a in near(combat.Art.PerchesAndRock, body.Position, 9) do
			retire(a)
		end
		hide(body, true)
		hide(deck, true)
		table.insert(
			report,
			string.format(
				"ArcherPerch%d deck greybox top %.2f, kit deck %.2f",
				i,
				deck.Position.Y + deck.Size.Y / 2,
				cf.Y + 19.0
			)
		)
	end
end

local placed = {}
for name, n in counts do
	table.insert(placed, name .. " " .. n)
end
table.sort(placed)
return "placed "
	.. table.concat(placed, ", ")
	.. string.format("; retired %d, hidden %d\n", retired, hidden)
	.. table.concat(report, "\n")
