--!strict
-- Replaces the part-built props of the Wilds zones (Bandit Camp, Ruin Skirmish, Danger Line, Hunters' Camp, Wolf Den,
-- Bridgehead Meadow, pinwheels, secret chests) with WildsPropsKit / FieldKit / FrontierKit meshes from
-- ServerStorage.GameeeKit, then sets each on the ground by raycast. No code reads these parts (grep of src and
-- MVP-SPEC, 2026-12-15); a part with a tag, light, emitter or attachment stays in place, invisible, as in swap_hub.
-- Greybox goes to ServerStorage.GreyboxBackup.Wilds. Run once through Studio MCP execute_luau in Edit.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local map = (workspace :: any).Map
local zones = map.Wilds.Blockout.Zones
local elements = map.Wilds.Blockout.Pillars.Elements
local secrets = map.Wilds.Blockout.Pillars.Secrets

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("Wilds") or Instance.new("Folder")
old.Name = "Wilds"
old.Parent = backup

local counts: { [string]: number } = {}
local placed: { Instance } = {}
local hidden, retired = 0, 0
local report: { string } = {}

local function keeps(part: BasePart): boolean
	if #CS:GetTags(part) > 0 then
		return true
	end
	for _, c in part:GetChildren() do
		if c:IsA("Light") or c:IsA("ParticleEmitter") or c:IsA("Fire") or c:IsA("Smoke") or c:IsA("Attachment") then
			return true
		end
	end
	return false
end

local function retire(part: BasePart)
	if keeps(part) then
		part.Transparency = 1
		part.CastShadow = false
		part.CanCollide = false
		hidden += 1
		return
	end
	part:SetAttribute("From", part:GetFullName())
	part.Parent = old
	retired += 1
end

local function retireAll(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			retire(d)
		end
	end
end

local function yawOf(cf: CFrame): CFrame
	local _, y = cf:ToOrientation()
	return CFrame.Angles(0, y, 0)
end

local function bottom(part: BasePart): CFrame
	return CFrame.new(part.Position - Vector3.new(0, part.Size.Y / 2, 0)) * yawOf(part.CFrame)
end

local function place(name: string, cf: CFrame, parent: Instance, scale: number?): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m:SetAttribute("KitAsset", name)
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	m.Parent = parent
	counts[name] = (counts[name] or 0) + 1
	table.insert(placed, m)
	return m
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

-- Puts the model's bottom at the lowest colliding ground under its core, minus embed. Runs after the greybox is
-- gone, so the rays meet terrain or built ground, never the old box.
local function settle(m: Model, embed: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = placed
	params.RespectCanCollide = true
	local cf, size = m:GetBoundingBox()
	local top = cf.Position.Y + size.Y / 2 + 2
	local r = 0.35 * math.min(size.X, size.Z)
	local low: number? = nil
	for _, o in { Vector3.zero, cf.RightVector * r, -cf.RightVector * r, cf.LookVector * r, -cf.LookVector * r } do
		local p = cf.Position + o
		local hit = workspace:Raycast(Vector3.new(p.X, top, p.Z), Vector3.new(0, -(size.Y + 40), 0), params)
		if hit then
			low = math.min(low or math.huge, hit.Position.Y)
		end
	end
	if not low then
		table.insert(report, "no ground under " .. m:GetFullName())
		return
	end
	local base = cf.Position.Y - size.Y / 2
	m:PivotTo(m:GetPivot() + Vector3.new(0, low - embed - base, 0))
end

local function ok(root: any, what: string): boolean
	if root then
		return true
	end
	table.insert(report, "skip " .. what .. " (already swapped or missing)")
	return false
end

local settleList: { { m: Model, embed: number } } = {}
local function put(name: string, cf: CFrame, parent: Instance, embed: number, scale: number?)
	table.insert(settleList, { m = place(name, cf, parent, scale), embed = embed })
end

-- Bandit Camp: barricades on the cover anchors, barrel and crates, campfire, war banner
local camp = zones.BanditCamp
if ok(camp:FindFirstChild("Art") and camp.Art:FindFirstChild("Barricade1"), "Bandit Camp") then
	for i = 1, 4 do
		put("Barricade_A", bottom(camp["Cover" .. i]), camp, 0.15)
		retireAll(camp.Art["Barricade" .. i])
		camp.Art["Barricade" .. i]:Destroy()
	end
	-- prop spots from the 2026-12-15 survey: barrel, crate, crate (centre, yaw in degrees, scale)
	local spots: { { kit: string, at: Vector3, yaw: number, scale: number } } = {
		{ kit = "Barrels_A", at = Vector3.new(-74.3, 0, -634.3), yaw = -158, scale = 0.6 },
		{ kit = "Crates_A", at = Vector3.new(-91.3, 0, -651.3), yaw = -52, scale = 0.45 },
		{ kit = "Crates_A", at = Vector3.new(-74.3, 0, -645.7), yaw = 41, scale = 0.45 },
	}
	for _, s in spots do
		put(s.kit, CFrame.new(s.at.X, 10, s.at.Z) * CFrame.Angles(0, math.rad(s.yaw), 0), camp, 0.1, s.scale)
	end
	retireAll(camp.Art.Props)
	local pit = camp.Art.Firepit
	local core = pit.FireCore :: BasePart
	local pole = pit.StandardPole :: BasePart
	put("Campfire_A", CFrame.new(core.Position.X, core.Position.Y, core.Position.Z), camp, 0.1)
	put("Banner_A", bottom(pole), camp, 0.3)
	for _, c in pit:GetChildren() do
		if c:IsA("BasePart") and c ~= core then
			retire(c)
		end
	end
	retire(core) -- keeps its Fire and light, invisible
end

-- Ruin Skirmish: brick cover on each cover block; rubble stacked on top of the old blocks goes, ground rubble stays
local ruin = zones.RuinSkirmish
if ok(ruin:FindFirstChild("Cover1"), "Ruin Skirmish") then
	local covers = {}
	for i = 1, 4 do
		local c = ruin["Cover" .. i] :: BasePart
		table.insert(covers, c)
		put("RuinCover_A", bottom(c), ruin, 0.15)
	end
	for _, d in ruin.Art:GetDescendants() do
		if d:IsA("BasePart") and not string.find(d.Name, "Column") then
			for _, c in covers do
				local partBottom = d.Position.Y - d.Size.Y / 2
				if flatDist(d.Position, c.Position) < 6 and partBottom > c.Position.Y + c.Size.Y / 2 - 1 then
					retire(d)
					break
				end
			end
		end
	end
	for _, c in covers do
		retire(c)
	end
end

-- Danger Line: warning posts
local danger = zones.DangerLine
if ok(danger:FindFirstChild("Post"), "Danger Line") then
	for _, c in danger:GetChildren() do
		if c:IsA("BasePart") and c.Name == "Post" then
			put("WarningPost_A", bottom(c), danger, 0.3)
			retire(c)
		end
	end
	retireAll(danger.Art)
	danger.Art:Destroy()
end

-- Hunters' Camp quest giver; party boards here and at Bridgehead Meadow become notice boards (front +Z on both)
local hunters = zones.HuntersCamp
local giver = hunters:FindFirstChild("QuestGiver") :: BasePart?
if ok(giver, "quest giver") then
	local g = giver :: BasePart
	put("QuestGiver_A", bottom(g), hunters, 0.05)
	retire(g)
end
for _, zone in { hunters, zones.BridgeheadMeadow } do
	local board = zone:FindFirstChild("PartyBoard") :: BasePart?
	local art = zone:FindFirstChild("Art") and zone.Art:FindFirstChild("PartyBoard")
	if ok(board and art, zone.Name .. " party board") then
		local b = board :: BasePart
		put("NoticeBoard_A", bottom(b), zone, 0.2)
		retire(b)
		retireAll(art)
		art:Destroy()
	end
end

-- Wolf Den: bone piles where the two skull cubes were
local den = zones.WolfDen
if ok(den:FindFirstChild("Art") and #den.Art:GetChildren() > 0, "Wolf Den") then
	local rng = Random.new(1215)
	for _, d in den.Art:GetChildren() do
		if
			d:IsA("BasePart")
			and math.max(d.Size.X, d.Size.Y, d.Size.Z) - math.min(d.Size.X, d.Size.Y, d.Size.Z) < 0.3
		then
			put("Bones_A", CFrame.new(d.Position) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0), den, 0.05)
		end
	end
	retireAll(den.Art)
end

-- Pinwheels: post plus the hub and blades beside it
local posts = {}
for i = 1, 3 do
	local p = elements:FindFirstChild("Pinwheel" .. i) :: BasePart?
	if p then
		table.insert(posts, p)
	end
end
if ok(#posts > 0 and posts[1], "pinwheels") then
	for _, p in posts do
		put("Pinwheel_A", CFrame.new(p.Position - Vector3.new(0, p.Size.Y / 2, 0)), elements, 0.3)
	end
	for _, d in elements.Art:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "Hub" or d.Name == "Blade") then
			for _, p in posts do
				if flatDist(d.Position, p.Position) < 8 then
					retire(d)
					break
				end
			end
		end
	end
	for _, p in posts do
		retire(p)
	end
end

-- Secret chests
for _, c in secrets:GetChildren() do
	if c:IsA("BasePart") and string.match(c.Name, "Chest$") then
		put("Chest_A", bottom(c), secrets, 0.1)
		retire(c)
	end
end

for _, s in settleList do
	settle(s.m, s.embed)
end

local names = {}
for name, n in counts do
	table.insert(names, name .. " " .. n)
end
table.sort(names)
table.insert(report, 1, string.format("placed %s; retired %d, hidden %d", table.concat(names, ", "), retired, hidden))
return table.concat(report, "\n")
