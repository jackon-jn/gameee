--!strict
-- Replaces greybox street props in Map.SpawnHub and Map.Wilds with kit meshes from ServerStorage.GameeeKit:
-- lamp posts (models and loose post+lantern parts) -> LampPost_A, Arrival statues -> Statue_A, Wilds braziers ->
-- Brazier_A, Arrival floating rune rocks -> FloatIsle_B. Lamps keep their lights, NightGlow and banners; the kit
-- mesh does not collide, an invisible pole does.
-- The Vista BellFrame is left alone: Playground reads its BigBell tag. Greybox goes to
-- ServerStorage.GreyboxBackup.Props. Run once through Studio MCP execute_luau in Edit.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local LAMP_DAY = Color3.fromRGB(235, 200, 140)
local LAMP_NIGHT = Color3.fromRGB(255, 168, 82)
local FIRE = Color3.fromRGB(255, 140, 50)

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("Props") or Instance.new("Folder")
old.Name = "Props"
old.Parent = backup

local hub = (workspace :: any).Map.SpawnHub
local counts = { lamps = 0, statues = 0, braziers = 0, isles = 0 }

local function retire(inst: Instance)
	inst:SetAttribute("From", inst:GetFullName())
	inst.Parent = old
end

local function kit(name: string, label: string, scale: number): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m.Name = label
	m:SetAttribute("KitAsset", name)
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	return m
end

-- Kit lamp: pole at the pivot, arm and lantern along local +X. armDir is the world XZ direction the arm points.
local function placeLamp(
	parent: Instance,
	base: Vector3,
	armDir: Vector3,
	scale: number,
	lights: { Light },
	glow: Color3
)
	local lamp = kit("LampPost_A", "LampPost", scale)
	local yaw = if armDir.Magnitude > 0.01 then math.atan2(-armDir.Z, armDir.X) else 0
	lamp:PivotTo(CFrame.new(base) * CFrame.Angles(0, yaw, 0))
	for _, p in lamp:GetChildren() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			if p.Name == "Glow" then
				p.Material = Enum.Material.Glass
				p.Color = LAMP_DAY
				p:SetAttribute("GlowColor", glow)
				CS:AddTag(p, "NightGlow")
				for _, l in lights do
					l.Parent = p
				end
			end
		end
	end
	local pole = Instance.new("Part")
	pole.Name = "PoleCollider"
	pole.Anchored = true
	pole.Transparency = 1
	pole.CastShadow = false
	pole.CanTouch = false
	pole.Size = Vector3.new(0.9, 12 * scale, 0.9)
	pole.CFrame = CFrame.new(base + Vector3.new(0, 6 * scale, 0))
	pole.Parent = lamp
	lamp.Parent = parent
	counts.lamps += 1
	return lamp
end

local function lightsIn(inst: Instance): { Light }
	local list = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("Light") then
			table.insert(list, d)
		end
	end
	if inst:IsA("Light") then
		table.insert(list, inst)
	end
	return list
end

local function glowOf(inst: Instance): Color3
	for _, d in { inst, unpack(inst:GetDescendants()) } do
		local c = d:GetAttribute("GlowColor")
		if typeof(c) == "Color3" then
			return c
		end
	end
	return LAMP_NIGHT
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- 1. Lamp models: LampPost (pole + lantern + banner) and DockLamp (post + lantern).
for _, m in hub:GetDescendants() do
	if m:IsA("Model") and (m.Name == "LampPost" or m.Name == "DockLamp") and not m:GetAttribute("KitAsset") then
		local pole = (m:FindFirstChild("Pole") or m:FindFirstChild("Post")) :: BasePart?
		if pole then
			local cf, size = m:GetBoundingBox()
			local base = Vector3.new(pole.Position.X, cf.Y - size.Y / 2, pole.Position.Z)
			local banner = m:FindFirstChild("Banner") :: BasePart?
			local z = m:GetPivot().ZVector
			local arm = if banner then -flat(banner.Position - pole.Position) else Vector3.new(z.Z, 0, -z.X)
			local lamp = placeLamp(m.Parent :: Instance, base, arm, 1, lightsIn(m), glowOf(m))
			for _, name in { "Banner", "BannerStripe", "BannerArm" } do
				local part = m:FindFirstChild(name)
				if part then
					part.Parent = lamp
				end
			end
			retire(m)
		end
	end
end

-- 2. Loose lamp parts: a vertical post with the nearest lantern (and cap). The arm points to the group's middle.
local function swapLoose(folder: Instance, postName: string, extras: { string }, scale: number, target: Vector3?)
	local posts: { BasePart } = {}
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") and p.Name == postName then
			table.insert(posts, p)
		end
	end
	if #posts == 0 then
		return
	end
	local middle = Vector3.zero
	for _, p in posts do
		middle += p.Position
	end
	middle = target or middle / #posts
	for _, post in posts do
		local tall = math.max(post.Size.X, post.Size.Y, post.Size.Z)
		local base = post.Position - Vector3.new(0, tall / 2, 0)
		local lights: { Light } = {}
		local glow = LAMP_NIGHT
		for _, name in extras do
			local best: BasePart?, bestD = nil, 4
			for _, p in folder:GetChildren() do
				if p:IsA("BasePart") and p.Name == name then
					local d = flat(p.Position - post.Position).Magnitude
					if d < bestD then
						best, bestD = p, d
					end
				end
			end
			if best then
				for _, l in lightsIn(best) do
					table.insert(lights, l)
				end
				if name == "Lantern" then
					glow = glowOf(best)
				end
				retire(best)
			end
		end
		placeLamp(folder, base, flat(middle - post.Position), scale, lights, glow)
		retire(post)
	end
end

local arrival = hub.Greybox_Expansion.Arrival
local statues: { Model } = {}
for _, m in arrival:GetChildren() do
	if m:IsA("Model") and m.Name == "Statue" then
		table.insert(statues, m)
	end
end
local arrivalMid = Vector3.zero
for _, s in statues do
	arrivalMid += s:GetPivot().Position
end
arrivalMid /= math.max(#statues, 1)

local arrivalLamps = arrival:FindFirstChild("LampPosts")
if arrivalLamps then
	swapLoose(arrivalLamps, "Post", { "Lantern" }, 1, if #statues > 0 then arrivalMid else nil)
end
swapLoose(hub.Greybox_Expansion.Stairs.S0_GrandStair_ArrivalToPlaza, "LampPost", { "Lantern" }, 0.8, nil)
swapLoose(hub.Vista.DescentPath, "LampPost", { "LampCap", "Lantern" }, 0.65, nil)

-- 3. Arrival statues face the middle of the arrival square.
for _, s in statues do
	local plinth = (s:FindFirstChild("Plinth") or s.PrimaryPart) :: BasePart?
	local cf, size = s:GetBoundingBox()
	local at = if plinth then plinth.Position else cf.Position
	local d = flat(arrivalMid - at)
	local statue = kit("Statue_A", "Statue", 0.9)
	statue:PivotTo(CFrame.new(at.X, cf.Y - size.Y / 2 - 0.2, at.Z) * CFrame.Angles(0, math.atan2(d.X, d.Z), 0))
	statue.Parent = s.Parent
	retire(s)
	counts.statues += 1
end

-- 4. Wilds braziers: always burning.
for _, p in (workspace :: any).Map.Wilds:GetDescendants() do
	if p:IsA("BasePart") and string.match(p.Name, "^Brazier%d*$") then
		local brazier = kit("Brazier_A", p.Name, p.Size.Y / 5.9)
		brazier:PivotTo(CFrame.new(p.Position - Vector3.new(0, p.Size.Y / 2, 0)))
		local glow = brazier:FindFirstChild("Glow") :: BasePart?
		if glow then
			glow.Material = Enum.Material.Neon
			glow.Color = FIRE
			local light = Instance.new("PointLight")
			light.Color = FIRE
			light.Range = 16
			light.Brightness = 1.5
			light.Shadows = true
			light.Parent = glow
		end
		brazier.Parent = p.Parent
		retire(p)
		counts.braziers += 1
	end
end

-- 5. Floating rune rocks above the arrival square: each Rock + Rune pair becomes a small FloatIsle_B, runes lit.
local floating = hub.Greybox_Expansion.Arrival:FindFirstChild("FloatingRuneRocks")
if floating then
	for _, rock in floating:GetChildren() do
		if rock:IsA("BasePart") and rock.Name == "Rock" then
			local isle = kit("FloatIsle_B", "RuneIsle", rock.Size.X * 1.2 / 31.3)
			local _, ry = rock.CFrame:ToEulerAnglesYXZ()
			local _, size = isle:GetBoundingBox()
			isle:PivotTo(CFrame.new(rock.Position - Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, ry, 0))
			local rune = isle:FindFirstChild("Rune") :: BasePart?
			local oldRune: BasePart? = nil
			for _, p in floating:GetChildren() do
				if p:IsA("BasePart") and p.Name == "Rune" and (p.Position - rock.Position).Magnitude < 5 then
					oldRune = p
				end
			end
			if rune and oldRune then
				rune.Material = Enum.Material.Neon
				rune.Color = oldRune.Color
				retire(oldRune)
			end
			isle.Parent = floating
			retire(rock)
			counts.isles += 1
		end
	end
end

game:GetService("ChangeHistoryService"):SetWaypoint("Swap props to kit")
return string.format(
	"lamps %d, statues %d, braziers %d, isles %d, NightGlow now %d",
	counts.lamps,
	counts.statues,
	counts.braziers,
	counts.isles,
	#CS:GetTagged("NightGlow")
)
