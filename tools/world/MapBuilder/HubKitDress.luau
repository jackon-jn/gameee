--!strict
-- Village kit dressing for the hub (Edit mode only), run last in HubAll. ("props") swaps the part-built benches,
-- barrels, crates, yard lamp posts, training dummies, archery targets and the wind shrine tablet for the village
-- kit's meshes: parts that carry gameplay (tags, prompts, the dummy's Humanoid) stay as invisible anchors, plain
-- visuals go to ServerStorage.MapArchive.QA. ("houses") fills free, flat lots along the streets and up the north
-- terraces with the kit cottages HouseA-D, doors to the nearest street, in Workspace.Map.SpawnHub.Houses (cleared and
-- rebuilt each run). With no mode it runs both.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("HubKitDress", "houses")
local SS = game:GetService("ServerStorage")
local HK = require(script.Parent.HubHeroKit)
local P = require(script.Parent.HubParts)

local V2, V3 = Vector2.new, Vector3.new

local HOUSES = { "HouseA", "HouseB", "HouseC", "HouseD" }
local MAX_HOUSES = 60
local MARGIN = 5 -- clear ground kept around each house, so neighbours stand at least this far apart
local FRONT_YARD = 4 -- between a house front and the kerb
local FAR = 150 -- houses stand at most this far from a street
local FLAT = 2.5 -- most the ground may vary under a house

-- height of the bottom of a part's world box, and the part's longest horizontal axis
local function bottomOf(p: BasePart): number
	local cf, s = p.CFrame, p.Size
	local half = (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z)
	return p.Position.Y - half / 2
end
local function heightOf(p: BasePart): number
	return (p.Position.Y - bottomOf(p)) * 2
end
local function flatAxis(p: BasePart): Vector3
	local best, bestLen = Vector3.xAxis, -1
	local cf = p.CFrame
	for i, axis in { cf.RightVector, cf.UpVector, cf.LookVector } do
		local v = V3(axis.X, 0, axis.Z)
		local len = if i == 1 then p.Size.X elseif i == 2 then p.Size.Y else p.Size.Z
		if v.Magnitude > 0.7 and len > bestLen then
			best, bestLen = v.Unit, len
		end
	end
	return best
end

local function props(Kit: any): string
	local hub = Kit.area("SpawnHub", "jackon-jn")
	local archive = Kit.folder(Kit.folder(SS, "MapArchive"), "QA")
	local function retire(inst: Instance, why: string)
		inst:SetAttribute("QaFrom", `{inst.Parent and inst.Parent:GetFullName()} ({why})`)
		inst.Parent = archive
	end
	-- the part stays where it is for its tags, prompt or collisions, but is no longer seen
	local function hide(p: BasePart)
		p.Transparency = 1
		p.CastShadow = false
	end
	local function noColliders(m: Model): Model
		for _, c in m:GetChildren() do
			if c:GetAttribute("Collision") then
				c:Destroy()
			end
		end
		return m
	end
	-- loose parts of the same parent named `name` within `reach` studs (sideways) of `at`
	local function near(parent: Instance, name: string, at: Vector3, reach: number): { BasePart }
		local list = {}
		for _, c in parent:GetChildren() do
			if c.Name == name and c:IsA("BasePart") then
				local d = c.Position - at
				if V2(d.X, d.Z).Magnitude <= reach then
					table.insert(list, c)
				end
			end
		end
		return list
	end

	local count: { [string]: number } = {}
	local function done(kind: string)
		count[kind] = (count[kind] or 0) + 1
		Kit.flush(20)
	end
	local found: { BasePart } = {}
	local models: { Model } = {}
	for _, d in hub:GetDescendants() do
		local body = d.Parent
			and d.Parent:IsA("Model")
			and (d.Parent.Name == "Dummy" or d.Parent.Name == "ArcheryTarget")
		if d:IsA("BasePart") and d.Parent and not body and d.Transparency < 1 then -- a hidden part was swapped before
			local swap = d.Name == "Bench" or d.Name == "Barrel" or d.Name == "Crate" or d.Name == "WindShrine"
			if swap or (d.Name == "LampPost" and d.Parent.Name ~= "Lamps") then -- street lamps are HubLamps' kit posts
				table.insert(found, d)
			end
		elseif
			d:IsA("Model")
			and (d.Name == "Dummy" or d.Name == "ArcheryTarget")
			and not d:FindFirstChild("KitLook")
		then
			table.insert(models, d)
		end
	end

	for _, p in found do
		local parent = p.Parent :: Instance
		local base = V3(p.Position.X, bottomOf(p), p.Position.Z)
		if p.Name == "Bench" then
			local s = math.max(p.Size.X, p.Size.Y, p.Size.Z) / 8
			HK.place("Bench", parent, CFrame.fromMatrix(base, flatAxis(p), Vector3.yAxis), Vector3.one * s)
			retire(p, "bench swapped for the village kit bench")
		elseif p.Name == "Barrel" or p.Name == "Crate" then
			local s = heightOf(p) / (if p.Name == "Barrel" then 4.2 else 3.2)
			HK.place(p.Name, parent, CFrame.fromMatrix(base, flatAxis(p), Vector3.yAxis), Vector3.one * s)
			for _, band in near(parent, p.Name .. "Band", p.Position, 3) do
				retire(band, `{p.Name:lower()} swapped for the village kit {p.Name:lower()}`)
			end
			retire(p, `{p.Name:lower()} swapped for the village kit {p.Name:lower()}`)
		elseif p.Name == "LampPost" then
			local lantern = near(parent, "Lantern", p.Position, 4)[1]
			local top = if lantern then lantern.Position.Y else bottomOf(p) + heightOf(p)
			local s = (top - base.Y) / 7 -- the kit lantern hangs 7 up its 9.6-stud post
			-- the arm reaches into the yard or room the post stands in
			local inward = parent:IsA("Folder")
					and #parent:GetChildren() > 0
					and (function()
						local sum, n = Vector3.zero, 0
						for _, c in parent:GetChildren() do
							if c:IsA("BasePart") then
								sum += c.Position
								n += 1
							end
						end
						return sum / math.max(n, 1)
					end)()
				or base
			local arm = V3(inward.X - base.X, 0, inward.Z - base.Z)
			arm = if arm.Magnitude > 0.5 then arm.Unit else Vector3.xAxis
			local post = HK.place("LanternPost", parent, CFrame.fromMatrix(base, arm, Vector3.yAxis), Vector3.one * s)
			local glow = post:FindFirstChild("Glow") :: BasePart
			P.night(glow, if lantern then lantern:GetAttribute("GlowColor") :: Color3? else nil)
			if lantern then
				for _, c in lantern:GetChildren() do
					if c:IsA("Light") then
						c.Parent = glow
					end
				end
				retire(lantern, "yard lamp swapped for the village kit lantern post")
			end
			retire(p, "yard lamp swapped for the village kit lantern post")
		elseif p.Name == "WindShrine" then
			-- the tablet keeps its tags and its prompt; the kit shrine stands where it stood
			HK.place(
				"WindShrine",
				parent,
				CFrame.fromMatrix(base, flatAxis(p), Vector3.yAxis),
				Vector3.one * math.max(p.Size.X, p.Size.Y, p.Size.Z) / 11 -- the tablet lies flat
			)
			hide(p)
			p.CanCollide = false
		end
		done(p.Name)
	end

	for _, m in models do
		local parts: { BasePart } = {}
		local low, high = math.huge, -math.huge
		for _, c in m:GetChildren() do
			if c:IsA("BasePart") then
				table.insert(parts, c)
				if c.Transparency < 1 then
					low = math.min(low, bottomOf(c))
					high = math.max(high, bottomOf(c) + heightOf(c))
				end
			end
		end
		if low < high then
			local pivot = m:GetPivot()
			local base = V3(pivot.X, low, pivot.Z)
			local look: Model
			if m.Name == "Dummy" then
				look = HK.place(
					"Dummy",
					m,
					CFrame.lookAt(base, base + flatAxis(m.PrimaryPart or parts[1]):Cross(Vector3.yAxis)),
					Vector3.one * (high - low) / 8.8
				)
			else
				local face = m:FindFirstChild("TargetOuter") :: BasePart
				local normal = V3(face.CFrame.RightVector.X, 0, face.CFrame.RightVector.Z).Unit
				look = HK.place("Target", m, CFrame.lookAt(base, base + normal), Vector3.one * (high - low) / 7)
			end
			look.Name = "KitLook"
			noColliders(look)
			for _, c in look:GetChildren() do
				if c:IsA("BasePart") then
					c.CanCollide = false
					c.CanTouch = false
				end
			end
			-- every old part stays: the dummy's Humanoid needs its body, the target keeps its tagged face
			for _, c in parts do
				hide(c)
			end
			done(m.Name)
		end
	end

	local out = {}
	for kind, n in count do
		table.insert(out, `{kind} x{n}`)
	end
	table.sort(out)
	return "props swapped: " .. table.concat(out, ", ")
end

local function houses(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local hub = Kit.area("SpawnHub", "jackon-jn")
	local parent = Kit.folder(hub, "Houses")
	Kit.clear(parent)

	-- each cottage's box in its own frame (front is -Z), from the kit source
	local boxes: { [string]: { min: Vector3, max: Vector3 } } = {}
	for _, name in HOUSES do
		local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
		for _, p in ((SS:FindFirstChild("HubHeroKit") :: Instance):FindFirstChild(name) :: Model):GetChildren() do
			if p:IsA("BasePart") then
				local cf, s = p.CFrame, p.Size
				local ext = V3(
					math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z,
					math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z,
					math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
				) / 2
				lo, hi = lo:Min(cf.Position - ext), hi:Max(cf.Position + ext)
			end
		end
		boxes[name] = { min = lo, max = hi }
	end

	-- places kept clear: open squares, yards, doors, stairs, water and everything players gather at
	local keep: { { c: Vector2, r: number } } = {
		{ c = Vector2.zero, r = HL.PLAZA_R + 30 },
		{ c = HL.BOOK_TOWER.c, r = HL.BOOK_TOWER.baseR + 30 },
		{ c = HL.POND.c, r = HL.POND.r + 16 },
		{ c = HL.BLOODLINE_SHRINE.c, r = HL.BLOODLINE_SHRINE.r + 22 },
		{ c = HL.ISLAND_PORTAL.c, r = 44 },
		{ c = HL.SOUTH_GATE, r = 46 },
		{ c = HL.BELL_TOWER, r = 34 },
		{ c = HL.HITCHING_POST, r = 18 },
		{ c = HL.BULLETIN.at, r = 18 },
		{ c = HL.KIOSK.at, r = 18 },
	}
	for _, at in HL.HALL_OF_FAME do
		table.insert(keep, { c = at, r = 18 })
	end
	local DOORS = { N = V2(0, -1), S = V2(0, 1), E = V2(1, 0), W = V2(-1, 0) }
	for _, b in HL.BUILDINGS do
		table.insert(keep, { c = b.c + DOORS[b.door] * (b.size.Y / 2 + 22), r = 30 }) -- the apron before each shop door
	end
	for _, s in HL.STAIRS do
		local rad = math.rad(s.yaw)
		local upway = V2(math.sin(rad), -math.cos(rad))
		table.insert(keep, { c = s.at + upway * 8, r = s.width / 2 + 14 }) -- landing at the top
		table.insert(keep, { c = s.at - upway * (6 + 2 * (s.toY - s.fromY)), r = s.width / 2 + 14 }) -- and the foot
	end
	for i = 1, #HL.STREAM.points - 1 do
		local a, b = HL.STREAM.points[i], HL.STREAM.points[i + 1]
		for t = 0, 1, 8 / math.max((b - a).Magnitude, 8) do
			table.insert(keep, { c = a:Lerp(b, t), r = 16 })
		end
	end
	local rects = { HL.LAWN, HL.PLAYGROUND, HL.FORECOURT, HL.FORGE_YARD }
	local yard = HL.TRAINING_YARD
	table.insert(rects, {
		x0 = yard.c.X - yard.size.X / 2,
		z0 = yard.c.Y - yard.size.Y / 2,
		x1 = yard.c.X + yard.size.X / 2,
		z1 = yard.c.Y + yard.size.Y / 2,
	})
	for _, b in Kit.shared("CapitalLayout").BLOCKS do
		local half = b.size / 2
		table.insert(rects, { x0 = b.c.X - half.X, z0 = b.c.Y - half.Y, x1 = b.c.X + half.X, z1 = b.c.Y + half.Y })
	end
	local function kept(p: Vector2, pad: number): boolean
		for _, k in keep do
			if (p - k.c).Magnitude < k.r + pad then
				return true
			end
		end
		for _, r in rects do
			if p.X > r.x0 - 10 - pad and p.X < r.x1 + 10 + pad and p.Y > r.z0 - 10 - pad and p.Y < r.z1 + 10 + pad then
				return true
			end
		end
		return false
	end

	-- the nearest kerb: the avenues, then the plaza rim
	local function street(p: Vector2): (Vector2, number)
		local best, bestD = Vector2.zero, p.Magnitude - HL.PLAZA_R
		for _, av in HL.AVENUES do
			local d = av.to - av.from
			local q = av.from + d * math.clamp((p - av.from):Dot(d) / d:Dot(d), 0, 1)
			local dist = (p - q).Magnitude - av.width / 2
			if dist < bestD then
				best, bestD = q, dist
			end
		end
		return best, bestD
	end

	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
	local others = OverlapParams.new()
	others.FilterType = Enum.RaycastFilterType.Exclude
	others.FilterDescendantsInstances = { workspace.Terrain, (workspace :: any).Map:FindFirstChild("ZoneRegions") }

	local lots = {}
	for x = -520, 520, 8 do
		for z = -520, 520, 8 do
			local p = V2(x, z)
			local q, d = street(p)
			if d <= FAR and not kept(p, 12) then
				table.insert(lots, { p = p, door = (q - p).Unit, d = d })
			end
		end
	end
	table.sort(lots, function(a, b)
		return a.d < b.d
	end)

	local placed = 0
	for _, lot in lots do
		if placed >= MAX_HOUSES then
			break
		end
		for k = 0, #HOUSES - 1 do
			local name = HOUSES[(placed + k) % #HOUSES + 1]
			local box = boxes[name]
			local scale = 0.9 + 0.1 * (placed % 3)
			local depth = (box.max.Z - box.min.Z) * scale
			-- the front stands FRONT_YARD from the kerb
			if lot.d >= depth / 2 + FRONT_YARD and lot.d <= depth / 2 + FRONT_YARD + 8 or lot.d > 60 then
				local at2 = lot.p
				local turn = CFrame.lookAt(Vector3.zero, V3(lot.door.X, 0, lot.door.Y))
				local mid = (box.min + box.max) / 2 * scale
				local size = (box.max - box.min) * scale
				-- ground under the footprint: flat enough, dry, inside the hub
				local lowY, highY, ok = math.huge, -math.huge, true
				for _, f in
					{
						V2(-0.5, -0.5),
						V2(0.5, -0.5),
						V2(-0.5, 0.5),
						V2(0.5, 0.5),
						V2(0, 0),
						V2(0, -0.5),
						V2(0, 0.5),
						V2(-0.5, 0),
						V2(0.5, 0),
					}
				do
					local w = turn * V3(mid.X + f.X * size.X, 0, mid.Z + f.Y * size.Z)
					local wx, wz = at2.X + w.X, at2.Y + w.Z
					local hit = workspace:Raycast(V3(wx, 1000, wz), V3(0, -2000, 0), terrainOnly)
					if not hit or hit.Material == Enum.Material.Water or math.abs(wx) > 530 or math.abs(wz) > 530 then
						ok = false
						break
					end
					lowY, highY = math.min(lowY, hit.Position.Y), math.max(highY, hit.Position.Y)
				end
				if ok and highY - lowY <= FLAT then
					local cf = CFrame.new(at2.X, lowY - 0.4, at2.Y) * turn
					local probe = cf * CFrame.new(mid.X, size.Y / 2, mid.Z)
					for _, hit in workspace:GetPartBoundsInBox(probe, size + V3(MARGIN * 2, 0, MARGIN * 2), others) do
						if hit.CanCollide or hit.Transparency < 1 then
							ok = false
							break
						end
					end
					if ok then
						local house = HK.place(name, parent, cf, Vector3.one * scale, `{name}_{placed + 1}`)
						house:SetAttribute("Lot", lot.p)
						placed += 1
						Kit.flush(1)
						break
					end
				end
			end
		end
	end
	return `{placed} houses, {P.countParts(parent)} parts`
end

return function(Kit: any, mode: string?): string
	if mode == "props" then
		return props(Kit)
	elseif mode == "houses" then
		return houses(Kit)
	end
	return `{props(Kit)}; {houses(Kit)}`
end
