--!strict
-- Anime pass on the special surface places: adds the shapes the greybox lacks (silhouettes, frames, close-up finds)
-- and moves nothing that is there. Each place gets one folder `SpecialArt` inside its own folder (Noctis in OpenWorld.POIs,
-- as its landmark is always loaded), drawn new and then swapped with the old one, so a step can run again and a draw
-- that fails changes nothing. Run after the place's own builder and after the road steps (its ground is raycast), before
-- 19-zones, 20-grass and 22-hearth:
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("SurfaceArt", "Noctis")   one place
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("SurfaceArt", "check")    PASS or FAIL for each place
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("SurfaceArt", "undo")     the greybox as it was
-- Everything is a flat painted colour in three values (dark foot, body, light cap): no photo textures. The shapes come
-- from a sine roll, not from Random, so a second run and a run outside Studio draw the same picture.
type Colours = { [string]: Color3 }
-- a gate or lane: from, to (from a wild site's own frame, else in the world), today's least width between what is solid on its
-- two sides, and the height of its floor where that is not the ground
type Way = { from: Vector3, to: Vector3, least: number, floor: number? }
-- `own`: a place no other builder makes; `art`: where its art stands when a model above the place itself is Persistent
type Place = { path: { string }, seed: number, draw: () -> (), own: boolean?, art: { string }?, ways: { Way }? }

local SMOOTH = Enum.Material.SmoothPlastic
local rgb = Color3.fromRGB
local v3 = Vector3.new
local REPLACED = "SurfaceArtReplaced" -- in ServerStorage: the greybox pieces the art stands in for
local ROADS = { "Map", "OpenWorld", "KitDress", "Roads" } -- TrapWest tones the lanterns there

-- every tag the place's own pieces carry, counted: the art adds none and takes none away
local function tagsIn(at: Instance): string
	local count: { [string]: number }, list = {}, {}
	for _, d in at:GetDescendants() do
		if not d:FindFirstAncestor("SpecialArt") then
			for _, tag in d:GetTags() do
				count[tag] = (count[tag] or 0) + (if tag == "StandingFx" then 0 else 1)
			end
		end
	end
	for tag, n in count do
		if n > 0 then
			table.insert(list, `{tag} {n}`)
		end
	end
	table.sort(list)
	return table.concat(list, ", ")
end

-- An older piece keeps its look as attributes before the art changes it, so that "undo" can put it back: a property under
-- its name (a material by its name), an attribute under `a_`, a tag the art adds under `t_`.
local KEPT = "SurfaceArt_"
local function alter(d: Instance, new: { [string]: any })
	for name, value in new do
		local old = (d :: any)[name]
		if d:GetAttribute(KEPT .. name) == nil then
			d:SetAttribute(KEPT .. name, if typeof(old) == "EnumItem" then old.Name else old)
		end
		(d :: any)[name] = value
	end
end
local function remark(d: Instance, name: string, value: any)
	local old = d:GetAttribute(name)
	if old ~= nil and d:GetAttribute(`{KEPT}a_{name}`) == nil then
		d:SetAttribute(`{KEPT}a_{name}`, old)
	end
	d:SetAttribute(name, value)
end
local function stand(d: Instance) -- an emitter's host, so that the client's StandingFx finds it
	if not d:HasTag("StandingFx") then
		d:SetAttribute(`{KEPT}t_StandingFx`, true)
		d:AddTag("StandingFx")
	end
end
local function smooth(d: BasePart, color: Color3?)
	alter(d, { Material = SMOOTH, MaterialVariant = "", Color = color or d.Color })
	remark(d, "PbrLook", nil) -- or the next matte_stone run would paint the old look over it
	remark(d, "PbrOrig", nil)
end
local function restore(root: Instance)
	for _, d in root:GetDescendants() do
		for key, old in d:GetAttributes() do
			local kind, name = string.match(key, "^SurfaceArt_([at]?)_?(%w+)$")
			if not name then
				continue
			elseif kind == "a" then
				d:SetAttribute(name, old)
			elseif kind == "t" then
				d:RemoveTag(name)
			else
				(d :: any)[name] = if name == "Material" then (Enum.Material :: any)[old] else old
			end
			d:SetAttribute(key, nil)
		end
	end
end

-- a colour in another value: 0.75 is the dark foot, 1.12 the light cap
local function tone(color: Color3, k: number): Color3
	return Color3.new(math.min(color.R * k, 0.95), math.min(color.G * k, 0.95), math.min(color.B * k, 0.95))
end

-- The self-check ("check"): what can be measured without a player. It reads boxes, so a kit mesh counts as 4/5 of its
-- box, and it reads only what the art added: the greybox under it is as its own builder left it.
local ROUTE = 8 -- half of the 16 studs a road keeps free
local HIGH = 12 -- what hangs higher than this over a road is an arch
local PLATE = 0.7 -- a flatter thing on a road is paving
local GAP = 0.5 -- wider daylight than this floats
local CLEAR = { -- studs a solid piece keeps from what a player uses
	Waystone = 14,
	AltarAnchor = 5,
	InteriorAnchor = 5,
	LandmarkPortal = 5,
	SeaChest = 5,
	TrapChest = 5,
	UnwrittenError = 5,
	WellElevator = 5,
	Readable = 4,
	PocketExit = 5,
}
local ORE = 14 -- studs a solid piece of the place keeps from an ore vein, so a miner can walk round it
local BODY = 3 -- a player's chest above the ground
local BIG, THICK = 8, 2.5 -- a piece this long and this thick looks like something that stops you
local SOFT = { "Pine", "Leaf", "Grass", "Water", "Foam", "Drift", "Mist", "Canvas", "Cloth" } -- nobody expects these to
local PERCH_ROOT, STANDOFF = 2.5, 4.5 -- as in WorldSites
local HEADROOM = 14 -- a gate is measured up to this height
-- triangles of the kit meshes the art uses; a Part's follow from its shape
local MESH = {
	WarningPost_A_Rock = 80,
	Foam = 80,
	Moss = 80,
	Finger = 80,
	Boulder_C_Rock = 200,
	Pine_A_Pine = 720,
	Pine_A_Bark = 312,
	DeadTree_A_Bark = 999,
	Tent_A_Canvas = 524,
	Tent_A_Wood = 292,
	WindsweptPine_Leaf = 1050,
	WindsweptPine_Bark = 896,
	Campfire_A_Ash = 44,
	Campfire_A_Rock = 264,
	Campfire_A_Bark = 192,
	GoldenTallGrass_Grass = 66,
}
local GRAIN = { [Enum.Material.Sandstone] = true, [Enum.Material.Mud] = true, [Enum.Material.Marble] = true }

-- Past the streaming radius only Persistent and SLIM models are drawn. The plain pieces of one site go into a model
-- `Slim`, the name and the rule of tools/world/slim_buildings.luau (24 studs or taller; a tagged, lit or see-through
-- piece stays out), which leaves such a model alone. Not where a model above already does it.
local function farCopies(folder: Instance)
	local up = folder.Parent
	while up do
		if
			up:IsA("Model")
			and (
				up.LevelOfDetail == Enum.ModelLevelOfDetail.SLIM
				or up.ModelStreamingMode == Enum.ModelStreamingMode.Persistent
			)
		then
			return
		end
		up = up.Parent
	end
	local sites: { { BasePart } } = {}
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and #p:GetTags() == 0 and #p:GetChildren() == 0 then
			local near: { BasePart }? = nil
			for _, group in sites do
				if (group[1].CFrame.Position - p.CFrame.Position).Magnitude < 300 then
					near = group
					break
				end
			end
			if near then
				table.insert(near, p)
			else
				table.insert(sites, { p })
			end
		end
	end
	for _, group in sites do
		local low, high = math.huge, -math.huge
		for _, p in group do
			low, high = math.min(low, p.CFrame.Y), math.max(high, p.CFrame.Y)
		end
		if high - low >= 24 then
			local model = Instance.new("Model")
			model.Name = "Slim"
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			model.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
			for _, p in group do
				p.Parent = model
			end
			model.Parent = folder
		end
	end
end

type Box = { part: BasePart, cf: CFrame, half: Vector3, r: number, points: { Vector3 }, ok: boolean }

local function boxOf(p: BasePart): Box
	local half = p.Size / 2 * (if p:IsA("MeshPart") then 0.8 else 1)
	local points, cf = {}, p.CFrame
	local nx, ny, nz =
		math.min(math.ceil(half.X / 3), 8), math.min(math.ceil(half.Y / 3), 8), math.min(math.ceil(half.Z / 3), 8)
	for i = -nx, nx do
		for j = -ny, ny do
			for k = -nz, nz do
				if math.abs(i) == nx or math.abs(j) == ny or math.abs(k) == nz then
					table.insert(points, cf * v3(half.X * i / nx, half.Y * j / ny, half.Z * k / nz))
				end
			end
		end
	end
	if p:IsA("MeshPart") then -- its foot and its top do reach the box
		table.insert(points, cf * v3(0, -p.Size.Y / 2, 0))
		table.insert(points, cf * v3(0, p.Size.Y / 2, 0))
	end
	return { part = p, cf = cf, half = half, r = half.Magnitude, points = points, ok = false }
end

-- do two turned boxes come within GAP of each other? (separating axes)
local function touch(a: Box, b: Box): boolean
	local between = b.cf.Position - a.cf.Position
	if between.Magnitude > a.r + b.r + GAP then
		return false
	end
	local A = { a.cf.RightVector, a.cf.UpVector, a.cf.LookVector }
	local B = { b.cf.RightVector, b.cf.UpVector, b.cf.LookVector }
	local axes = { A[1], A[2], A[3], B[1], B[2], B[3] }
	for _, u in A do
		for _, w in B do
			local cross = u:Cross(w)
			if cross.Magnitude > 0.01 then
				table.insert(axes, cross.Unit)
			end
		end
	end
	for _, axis in axes do
		local reach = math.abs(axis:Dot(A[1])) * a.half.X
			+ math.abs(axis:Dot(A[2])) * a.half.Y
			+ math.abs(axis:Dot(A[3])) * a.half.Z
			+ math.abs(axis:Dot(B[1])) * b.half.X
			+ math.abs(axis:Dot(B[2])) * b.half.Y
			+ math.abs(axis:Dot(B[3])) * b.half.Z
		if math.abs(axis:Dot(between)) > reach + GAP then
			return false
		end
	end
	return true
end

-- is a point in the turned box, or within `grow` of it?
local function inside(b: Box, p: Vector3, grow: number): boolean
	local q = b.cf:PointToObjectSpace(p)
	return math.abs(q.X) <= b.half.X + grow and math.abs(q.Y) <= b.half.Y + grow and math.abs(q.Z) <= b.half.Z + grow
end

-- the heights at which a plumb line at (x, z) enters and leaves the turned box; low > high: it passes beside it
local function span(b: Box, x: number, z: number): (number, number)
	local o = b.cf:PointToObjectSpace(v3(x, 0, z))
	local low, high = -math.huge, math.huge
	for _, axis in
		{
			{ o.X, b.cf.RightVector.Y, b.half.X },
			{ o.Y, b.cf.UpVector.Y, b.half.Y },
			{ o.Z, -b.cf.LookVector.Y, b.half.Z },
		}
	do
		local at, slope, half = axis[1], axis[2], axis[3]
		if math.abs(slope) < 1e-4 then
			high = if math.abs(at) > half then -math.huge else high
		else
			local one, two = (-half - at) / slope, (half - at) / slope
			low, high = math.max(low, math.min(one, two)), math.min(high, math.max(one, two))
		end
	end
	return low, high
end

-- the tops a player can get onto from `at`, on a grid of 2 studs: a jump of 6.5 up at most, any way down, 5 of head room.
-- A kit rock is no wall: its real sides slope, so whoever reaches its foot can reach its top.
local function climbed(
	solid: { Box },
	ground: (number, number) -> number,
	at: Vector3,
	reach: number
): { [Box]: boolean }
	type Stand = { low: number, top: number, b: Box? }
	local cells: { [number]: { Stand } } = {}
	local function cell(i: number, j: number): { Stand }
		local key = i * 1000 + j
		if not cells[key] then
			local x, z = at.X + i * 2, at.Z + j * 2
			local soil = ground(x, z)
			local spans: { Stand }, list: { Stand } = {}, {}
			for _, w in solid do
				if math.abs(w.cf.Position.X - x) < w.r and math.abs(w.cf.Position.Z - z) < w.r then
					local low, top = span(w, x, z)
					if low < top and top > soil then
						table.insert(spans, { low = low, top = top, b = w })
					end
				end
			end
			table.sort(spans, function(a, b)
				return a.low < b.low
			end)
			local floor: Stand = { low = soil, top = soil }
			for _, s in spans do
				if s.low - floor.top >= 5 then
					table.insert(list, floor)
				end
				if s.top > floor.top then
					floor = s
				end
			end
			table.insert(list, floor)
			cells[key] = list
		end
		return cells[key]
	end
	local first = cell(0, 0)[1]
	local queue, done, tops = { { i = 0, j = 0, s = first } }, { [first] = true }, {}
	local next = 1
	while queue[next] do
		local from = queue[next]
		next += 1
		if from.s.b then
			tops[from.s.b] = true
		end
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local i, j = from.i + d[1], from.j + d[2]
			local near: { Stand } = if math.max(math.abs(i), math.abs(j)) * 2 <= reach then cell(i, j) else {}
			for _, s in near do
				local up = if s.b and s.b.part:IsA("MeshPart") then s.low else s.top
				if not done[s] and up - from.s.top <= 6.5 then
					done[s] = true
					table.insert(queue, { i = i, j = j, s = s })
				end
			end
		end
	end
	return tops
end

-- how far a point is from the middle of the nearest road
local function offRoad(Kit: any, at: Vector2): number
	local near = math.huge
	for _, road in Kit.shared("WorldLayout").ROADS do
		for i = 2, #road.points do
			local from, along = road.points[i - 1], road.points[i] - road.points[i - 1]
			local u = math.clamp((at - from):Dot(along) / along:Dot(along), 0, 1)
			near = math.min(near, (from + along * u - at).Magnitude)
		end
	end
	return near
end

local function weigh(art: Instance): string
	local parts, n = 0, 0
	for _, p in art:GetDescendants() do
		parts += if p:IsA("BasePart") then 1 else 0
		if p:IsA("MeshPart") then
			n += assert(MESH[p.Name], `SurfaceArt: {p.Name} is not in MESH`)
		elseif p:IsA("WedgePart") then
			n += 8
		elseif p:IsA("BasePart") then
			n += if not p:IsA("Part") then 6 elseif p.Shape == Enum.PartType.Cylinder then 96 else 12
		end
	end
	return `{parts} parts, {n} triangles`
end

-- `place`: the place's folder; `frame`: a wild site's centre at its arena's height, looking along its way in
local function check(
	Kit: any,
	map: any,
	place: Instance,
	art: Instance,
	ground: (number, number) -> number,
	frame: CFrame?,
	ways: { Way }?
): ({ string }, string)
	local faults: { string }, widths = {}, ""
	local function fault(what: string, p: Instance)
		local at = if p:IsA("BasePart") then p.CFrame.Position else (p.Parent :: any).CFrame.Position
		table.insert(faults, string.format("%s %s (%d, %d, %d)", p.Name, what, at.X, at.Y, at.Z))
	end
	local boxes: { Box }, lights: { any }, emitters = {}, {}, 0
	local low, high = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, d in art:GetDescendants() do
		if d:IsA("BasePart") then
			local b = boxOf(d)
			table.insert(boxes, b)
			local at = Vector2.new(b.cf.Position.X, b.cf.Position.Z)
			low, high = low:Min(at - Vector2.one * b.r), high:Max(at + Vector2.one * b.r)
			if
				d.Material == Enum.Material.Neon
				and d.Name ~= "CrackEmber"
				and d.Name ~= "BeaconTongue"
				and not d:FindFirstChild("Hearth")
			then
				fault("is neon", d)
			elseif
				not (d.Material == Enum.Material.Limestone and d.MaterialVariant ~= "") -- Kit.masonry
				and (d.Material ~= SMOOTH and d.Material ~= Enum.Material.Neon or d.MaterialVariant ~= "")
			then
				fault("has photo grain", d)
			end
		elseif d:IsA("Light") and d.Name ~= "FillLight" then -- step 22 adds that one: the soft spill of the light next to it
			table.insert(lights, d)
			if (d :: any).Range > 28 or d.Shadows then
				fault("shines too far or casts shadows", d)
			end
		elseif d:IsA("ParticleEmitter") then
			emitters += 1
			local host = d:FindFirstAncestorWhichIsA("BasePart") -- client Rays reads the tag on the part, not on the emitter
			if not (host and host:HasTag("StandingFx")) then
				fault("is an emitter without StandingFx", d)
			end
		end
	end
	if #boxes > 400 then
		table.insert(faults, `{#boxes} parts`)
	end
	for i, a in lights do
		for j = i + 1, #lights do
			if (a.Parent.CFrame.Position - lights[j].Parent.CFrame.Position).Magnitude < 60 then
				fault("has another light within 60 studs", a)
			end
		end
	end
	for _, d in if #lights > 0 then map:GetDescendants() else {} do
		if d:IsA("Light") and d.Name ~= "FillLight" and d.Parent:IsA("BasePart") and not d:IsDescendantOf(art) then
			for _, a in lights do
				local far = (a.Parent.CFrame.Position - d.Parent.CFrame.Position).Magnitude
				if far < 60 then
					fault(`is {math.round(far)} studs from the older light of {d.Parent.Name}`, a)
				end
			end
		end
	end

	-- the things a player uses
	local used, near = {}, {}
	local solid: { Box } = {}
	for _, d in map:GetDescendants() do
		if d:IsDescendantOf(art) then
			continue
		end
		for tag, clear in CLEAR do
			if d:HasTag(tag) then
				local at = if d:IsA("Model") then (d:GetBoundingBox()).Position else (d :: any).CFrame.Position
				table.insert(used, { tag = tag, at = at, clear = clear })
			end
		end
		if d:IsA("BasePart") and d.Transparency < 1 then
			local at, r = d.CFrame.Position, d.Size.Magnitude / 2
			if at.X + r > low.X and at.X - r < high.X and at.Z + r > low.Y and at.Z - r < high.Y then
				table.insert(near, d)
				if d.CanCollide then
					table.insert(solid, boxOf(d))
				end
			end
		end
	end
	for _, b in boxes do
		if b.part.CanCollide then
			table.insert(solid, b)
		end
	end
	-- a rock or a wall a player walks into: room for a body inside it, standing on the terrain or on any solid top
	-- under the point, and nothing solid there
	local sea = Kit.shared("WorldLayout").SEA_Y - 3
	for _, b in boxes do
		local s, soft = b.part.Size, b.part.CanCollide or b.part.Transparency > 0.5
		for _, word in SOFT do
			soft = soft or string.find(b.part.Name, word) ~= nil
		end
		if soft or math.max(s.X, s.Y, s.Z) < BIG or math.min(s.X, s.Y, s.Z) < THICK then
			continue
		end
		local room, c, r = 0, b.cf.Position, math.min(b.r, 60)
		local by = {}
		for _, w in solid do
			if (w.cf.Position - c).Magnitude < w.r + r + BODY then
				table.insert(by, w)
			end
		end
		for x = c.X - r, c.X + r, 2 do
			for z = c.Z - r, c.Z + r, 2 do
				local under, over = span(b, x, z)
				if under > over then
					continue
				end
				local soil = ground(x, z)
				local floors: { number } = if math.abs(ground(x + 3, z) - ground(x - 3, z)) < 10 then { soil } else {}
				for _, w in by do
					local from, top = span(w, x, z)
					if from < top and top > soil then
						table.insert(floors, top)
					end
				end
				for _, y in floors do
					local p, held = v3(x, y + BODY, z), y < sea or y + BODY < under or y + BODY > over
					for _, w in by do
						held = held or inside(w, p, 2)
					end
					if not held then
						room += 1
						break
					end
				end
			end
		end
		if room >= 3 then
			fault(`looks solid and has no collision ({room * 4} square studs)`, b.part)
		end
	end
	-- an ore vein is worked from all round: no solid piece of the place, the art's or an older one, close beside it
	local rows = {}
	for _, spot in Kit.shared("MiningConfig").SPOTS do
		if spot.at.X > low.X and spot.at.X < high.X and spot.at.Y > low.Y and spot.at.Y < high.Y then
			table.insert(rows, spot.at)
		end
	end
	local asked: { Box } = if #rows > 0 then solid else {}
	for _, w in asked do
		if not w.part:IsDescendantOf(place) and not w.part:IsDescendantOf(art) then
			continue
		end
		for _, vein in rows do
			local at, close = v3(vein.X, ground(vein.X, vein.Y), vein.Y), math.huge
			if (w.cf.Position - at).Magnitude < w.r + ORE + 11 then
				for turn = 0, 23 do -- beside it at a player's height; what lies under the ground there is no obstacle
					for away = 0, math.min(close, ORE) - 0.5, 0.5 do
						local p = CFrame.new(at) * CFrame.Angles(0, turn * math.pi / 12, 0) * CFrame.new(away, 0, 0)
						for up = 2, 11, 3 do
							close = if inside(w, p.Position + v3(0, up, 0), 0) then math.min(close, away) else close
						end
					end
				end
			end
			if close < ORE then
				fault(string.format("is %.1f studs from the ore at %d, %d", close, vein.X, vein.Y), w.part)
			end
		end
	end
	-- the ways in: the narrowest place between what is solid on their two sides, up to HEADROOM
	for _, way in ways or {} :: { Way } do
		local a, z = (frame or CFrame.identity) * way.from, (frame or CFrame.identity) * way.to
		local from, along = Vector2.new(a.X, a.Z), Vector2.new(z.X - a.X, z.Z - a.Z)
		local long = along.Magnitude
		along /= long
		local side = Vector2.new(-along.Y, along.X)
		local beside = {}
		for _, w in solid do
			local flat = Vector2.new(w.cf.Position.X, w.cf.Position.Z) - from
			local deck = string.match(w.part.Name, "^Deck") -- a landmark's floor of one mesh: its box says nothing
			if
				not deck
				and math.abs(flat:Dot(side)) < 40 + w.r
				and flat:Dot(along) > -w.r
				and flat:Dot(along) < long + w.r
			then
				table.insert(beside, w)
			end
		end
		local free, who = { 40, 40 }, nil
		local floor = way.floor or ground(from.X, from.Y)
		for step = 0, long do
			if not way.floor then -- the floor under the line: a step up of 3 at most, else down to the next top
				local at = from + along * step
				local under, soil, held = floor + 3, ground(at.X, at.Y), false
				while under > soil and not held do
					under -= 0.25
					for _, w in beside do
						held = held or inside(w, v3(at.X, under, at.Y), 0)
					end
				end
				floor = under
			end
			for up = 2, HEADROOM, 3 do
				for hand, sign in { -1, 1 } do
					for x = 0, free[hand] - 0.5, 0.5 do
						local at = from + along * step + side * (x * sign)
						local p = v3(at.X, floor + up, at.Y)
						for _, w in beside do
							if (w.cf.Position - p).Magnitude < w.r and inside(w, p, 0) and x < free[hand] then
								free[hand], who = x, w.part
							end
						end
						if free[hand] <= x then
							break
						end
					end
				end
			end
		end
		local left, right = free[1], free[2]
		if left + right < way.least and who then
			fault(string.format("leaves a way only %.1f studs wide", left + right), who)
		end
		widths ..= string.format(", way %.1f", left + right)
	end
	-- WorldSites' rule for its own pieces: no top a beacon's boss cannot step onto, low enough that it still targets the
	-- player there and wider than its swipe, unless nobody can climb it
	local C = Kit.shared("WorldEventConfig")
	local tops: { [Box]: boolean }?
	for _, id in frame and C.BOSSES[place.Name] or {} do
		local spec = Kit.shared("Bosses").MINI[id]
		for _, b in boxes do
			local cf, half = b.cf, b.part.Size / 2
			local ext = (cf.RightVector * half.X):Abs() + (cf.UpVector * half.Y):Abs() + (cf.LookVector * half.Z):Abs()
			local off = cf.Position - (frame :: CFrame).Position
			local top = off.Y + ext.Y
			if
				b.part.CanCollide
				and Vector2.new(off.X, off.Z).Magnitude - math.max(ext.X, ext.Z) <= C.ARENA_RADIUS + C.LEASH
				and top > C.STEP_UP
				and top + PERCH_ROOT <= spec.height + C.STEP_UP
				and math.min(ext.X, ext.Z) + STANDOFF > spec.swipeRadius
			then
				local up = tops or climbed(solid, ground, (frame :: CFrame).Position, C.ARENA_RADIUS + C.LEASH)
				tops = up
				if not up[b] then
					continue
				end
				fault(`is a safe perch from {id}, {math.round(top)} high`, b.part)
			end
		end
	end
	local loose = 0 -- small stones wholly inside a bank: one or two cost nothing, a set of them means a wrong height
	for _, b in boxes do
		local top, bottom = -math.huge, math.huge
		for _, p in b.points do
			local over = p.Y - ground(p.X, p.Z)
			top, bottom = math.max(top, over), math.min(bottom, over)
		end
		b.ok = bottom <= GAP
		if top < -GAP then
			local small = b.part.Name == "Foam" or b.part.Name == "WarningPost_A_Rock"
			loose += if small then 1 else 0
			if not small or loose > 2 then
				fault("is buried", b.part)
			end
		end
		local blocked = nil
		for _, p in b.points do
			local over = p.Y - ground(p.X, p.Z)
			if over > PLATE and over < HIGH and offRoad(Kit, Vector2.new(p.X, p.Z)) < ROUTE then
				blocked = "stands on a road"
			end
			for _, u in used do
				if b.part.CanCollide and (p - u.at).Magnitude < u.clear then
					blocked = `is too close to a {u.tag}`
				end
			end
		end
		if blocked then
			fault(blocked, b.part)
		end
	end

	-- what stands on the ground holds what touches it, and so on; then what the place's own pieces hold
	local function spread(from: { Box })
		while #from > 0 do
			local held = table.remove(from) :: Box
			for _, b in boxes do
				if not b.ok and touch(held, b) then
					b.ok = true
					table.insert(from, b)
				end
			end
		end
	end
	local from = {}
	for _, b in boxes do
		if b.ok then
			table.insert(from, b)
		end
	end
	spread(from)
	for _, b in boxes do
		if not b.ok then
			for _, d in near do
				if touch(b, boxOf(d)) then
					b.ok = true
					spread({ b })
					break
				end
			end
		end
	end
	for _, b in boxes do
		if not b.ok then
			fault("floats", b.part)
		end
	end
	return faults, widths
end

return function(Kit: any, only: string?): string
	local CapitalParts = (require :: any)(script.Parent.CapitalParts)
	local Hearth = (require :: any)(script.Parent.Hearth)
	local GlowConfig = Kit.shared("GlowConfig")
	local GLOW: Color3 = GlowConfig.NIGHT_LAMP
	local SHADOW_MIN: number = Kit.shared("VisualDirection").SHADOW_MIN_SIZE
	local kits = { "GameeeKit", "FoliageKit", "HubHeroKit" }
	local ServerStorage = game:GetService("ServerStorage")

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(v3(x, 900, z), v3(0, -1400, 0), params)
		assert(hit, `SurfaceArt: no terrain at {x}, {z}`)
		return hit.Position.Y
	end
	-- the lowest ground under a round foot, less a little: what stands on it never shows daylight under an edge
	local function foot(x: number, z: number, radius: number): number
		local low = ground(x, z)
		for i = 0, 7 do
			local a = i * math.pi / 4
			low = math.min(low, ground(x + radius * math.cos(a), z + radius * math.sin(a)))
		end
		return low - 0.6
	end

	-- the pen: every shape goes into `home`
	local home: Instance = workspace
	local site: any = workspace -- the folder of the place being drawn
	local seed, rolls = 0, 0
	local function roll(low: number, high: number): number
		rolls += 1
		return low + (math.sin(rolls * 12.9898 + seed) * 43758.5453) % 1 * (high - low)
	end
	local function paint(p: BasePart, name: string, cf: CFrame, color: Color3, hit: boolean?): any
		local s = p.Size
		p.Name, p.CFrame, p.Color, p.Anchored = name, cf, color, true
		p.Material, p.MaterialVariant = SMOOTH, ""
		p.CanCollide, p.CanTouch, p.CanQuery = hit == true, false, hit == true
		-- thin things (planks, cloth, flags, carved lines) and falling water cast none
		p.CastShadow = math.max(s.X, s.Y, s.Z) >= SHADOW_MIN and math.min(s.X, s.Y, s.Z) > 1.5 and name ~= "Water"
		p.Parent = home
		return p
	end
	local function block(name: string, size: Vector3, cf: CFrame, color: Color3, hit: boolean?): Part
		local p = Instance.new("Part")
		p.Size = size
		return paint(p, name, cf, color, hit)
	end
	-- high at its +Z end
	local function slope(name: string, size: Vector3, cf: CFrame, color: Color3, hit: boolean?): BasePart
		local p = Instance.new("WedgePart")
		p.Size = size
		return paint(p, name, cf, color, hit)
	end
	-- a round of `width` along the Y of `cf`
	local function drum(name: string, height: number, width: number, cf: CFrame, color: Color3, hit: boolean?): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = v3(height, width, width)
		return paint(p, name, cf * CFrame.Angles(0, 0, math.pi / 2), color, hit)
	end
	-- a pointed roof on the frame `eaves`, solid like the tower under it unless `hit` is false
	local function peak(name: string, eaves: CFrame, across: number, high: number, color: Color3, hit: boolean?)
		for _, p in CapitalParts.spire(home, name, eaves, across, high) do
			paint(p, name, p.CFrame, color, hit ~= false)
		end
	end
	-- a kit model on the frame `at` (its foot), painted by the names of its parts; an unnamed part is left out
	local function piece(model: string, at: CFrame, scale: number, colours: Colours, hit: boolean?): { BasePart }
		local source: any
		for _, kit in kits do
			local found = ServerStorage:FindFirstChild(kit)
			source = source or (found and found:FindFirstChild(model))
		end
		assert(source, `SurfaceArt: no kit model {model}`)
		local box, size = source:GetBoundingBox()
		local base = CFrame.new(box.Position - v3(0, size.Y / 2, 0))
		local out = {}
		for _, d in source:GetDescendants() do
			local color = colours[d.Name]
			if d:IsA("BasePart") and color then
				local p = d:Clone()
				local rel = base:Inverse() * d.CFrame
				p.Size = d.Size * scale
				paint(p, `{model}_{d.Name}`, at * CFrame.new(rel.Position * scale) * rel.Rotation, color, hit)
				table.insert(out, p)
			end
		end
		return out
	end
	-- a hewn rock of any size: one kit boulder pulled to it, so no two and no face is square
	local stone: BasePart = (ServerStorage :: any).GameeeKit.Boulder_C:FindFirstChildWhichIsA("MeshPart", true)
	-- the small and the flat ones come from the 80-triangle stone at a signpost's foot
	local pebble: BasePart = (ServerStorage :: any).GameeeKit.WarningPost_A:FindFirstChild("Rock", true)
	local function rock(size: Vector3, cf: CFrame, color: Color3, hit: boolean?): BasePart
		local small = math.max(size.X, size.Y, size.Z) < 19 or size.Y < 6
		local p = (if small then pebble else stone):Clone()
		p:ClearAllChildren()
		p.Size = size
		return paint(p, if small then "WarningPost_A_Rock" else "Boulder_C_Rock", cf, color, hit)
	end
	-- a rock standing in the ground, a quarter of it below
	local function boulder(x: number, z: number, size: Vector3, color: Color3, lean: number?, hit: boolean?): BasePart
		local y = foot(x, z, math.min(size.X, size.Z) * 0.4) + size.Y * 0.3
		return rock(size, CFrame.new(x, y, z) * CFrame.Angles(lean or 0, roll(0, 6.28), (lean or 0) * 0.6), color, hit)
	end
	-- a small lamp body: cloth-dim by day, lit at night (tag NightGlow); `range` adds its light
	local function glow(name: string, size: Vector3, cf: CFrame, range: number?): Part
		local p = block(name, size, cf, rgb(224, 172, 104))
		Kit.tag(p, "NightGlow", { GlowColor = GLOW })
		if range then
			Kit.light(p, GLOW, range, 1.2)
		end
		return p
	end
	-- names for what is seen past the streaming radius: a Persistent model with the skyline's flat copy
	local function far(name: string, draw: () -> ())
		local back, model = home, Instance.new("Model")
		model.Name = name
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		model:AddTag("Skyline")
		model.Parent = home
		home = model
		draw()
		home = back
	end

	-- Noctis Dominion -----------------------------------------------------------------------------------------------
	local NIGHT, SLATE, MIST = rgb(58, 56, 66), rgb(92, 84, 112), rgb(118, 114, 144)
	local IRON, DEADWOOD = rgb(40, 38, 46), rgb(66, 58, 70)
	-- a needle tower, 6 to 8 times as high as wide: foot, two shafts, courses, steep roof; `near` adds the corner piers
	-- and the lancet windows, `broken` leaves the upper shaft open and jagged
	local function needle(at: CFrame, w: number, h: number, body: Color3, roof: Color3, near: boolean, broken: boolean?)
		block("TowerFoot", v3(w * 1.36, h * 0.07, w * 1.36), at * CFrame.new(0, h * 0.035, 0), tone(body, 0.75), true)
		block("TowerShaft", v3(w, h * 0.44, w), at * CFrame.new(0, h * 0.22, 0), body, true)
		block("TowerCourse", v3(w * 1.16, h * 0.014, w * 1.16), at * CFrame.new(0, h * 0.44, 0), tone(body, 1.4))
		if broken then
			for i, cut in { { 0.2, 0.5 }, { 0.11, 0.3 }, { 0.24, 0.2 } } do
				local side = at * CFrame.new(0, h * (0.44 + cut[1] / 2), 0) * CFrame.Angles(0, i * math.pi / 2, 0)
				slope("TowerBreak", v3(w * 0.22, h * cut[1], w * 0.84), side * CFrame.new(w * 0.36, 0, 0), body)
			end
		else
			block(
				"TowerShaft",
				v3(w * 0.78, h * 0.18, w * 0.78),
				at * CFrame.new(0, h * 0.53, 0),
				tone(body, 1.1),
				true
			)
			block("TowerCourse", v3(w * 0.96, h * 0.014, w * 0.96), at * CFrame.new(0, h * 0.62, 0), tone(body, 1.4))
			peak("TowerRoof", at * CFrame.new(0, h * 0.627, 0), w * 0.94, h * 0.373, roof)
		end
		if not near then
			return
		end
		for i = 0, 3 do
			local tall = h * (0.36 + 0.07 * (i % 2))
			local corner = at * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(w * 0.52, 0, w * 0.52)
			block(
				"TowerPier",
				v3(w * 0.24, tall, w * 0.24),
				corner * CFrame.new(0, tall / 2, 0),
				tone(body, 0.86),
				true
			)
			local point = corner * CFrame.new(0, tall + h * 0.05, 0) * CFrame.Angles(0, math.pi, 0)
			slope("PierPoint", v3(w * 0.24, h * 0.1, w * 0.24), point, tone(roof, 0.86), true)
		end
		for i = 0, 1 do
			local face = at * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, h * 0.34, w * 0.5)
			glow("TowerWindow", v3(w * 0.2, h * 0.09, 0.4), face)
			block("WindowHood", v3(w * 0.32, h * 0.012, 1), face * CFrame.new(0, h * 0.052, 0), tone(body, 1.4))
		end
	end
	local function noctis()
		-- the entrance: two needles beside the ramp's foot and a pointed arch that frames the cathedral; its tip is gone
		for i, side in { -1, 1 } do
			local x, z = -2584, 424 + side * 29
			needle(CFrame.new(x, foot(x, z, 8), z), 11, if i == 1 then 92 else 80, NIGHT, SLATE, true)
		end
		local gate = CFrame.new(-2584, ground(-2584, 424) + 30, 424) * CFrame.Angles(0, math.pi / 2, 0)
		for _, side in { -1, 1 } do
			for i = 0, if side == 1 then 2 else 3 do
				local a = math.rad(7.5 + 15 * i)
				local at = gate * CFrame.new(side * (46 * math.cos(a) - 23), 46 * math.sin(a), 0)
				local arc = at * CFrame.Angles(0, 0, side * a)
				block("ArchRib", v3(3.4, 12.6, 3.6), arc, tone(NIGHT, 1.1))
				if i % 2 == 1 then
					local hook = arc * CFrame.new(side * 2.6, 0, 0) * CFrame.Angles(0, side * math.pi / 2, 0)
					slope("ArchHook", v3(1.4, 3.4, 2.2), hook, IRON)
				end
			end
		end

		-- the find beside the way: the last wall of an older church with most of its rose window
		local wall = CFrame.new(-2668, ground(-2668, 520), 520) * CFrame.Angles(0, math.pi / 2 + 0.25, 0)
		block("ChurchWall", v3(34, 11, 5), wall * CFrame.new(0, 4.5, 0), tone(NIGHT, 0.95), true)
		block("ChurchSill", v3(36.6, 1.2, 6.8), wall * CFrame.new(0, 10, 0), tone(NIGHT, 1.5))
		slope(
			"ChurchWall",
			v3(5, 24, 10),
			wall * CFrame.new(-14, 22, 0) * CFrame.Angles(0, -math.pi / 2, 0),
			NIGHT,
			true
		)
		slope("ChurchWall", v3(5, 9, 8), wall * CFrame.new(14, 14.5, 0) * CFrame.Angles(0, math.pi / 2, 0), NIGHT, true)
		local rose = wall * CFrame.new(0, 23, 0)
		for i = 0, 9 do
			local arc = rose * CFrame.Angles(0, 0, i * math.pi / 5)
			if i ~= 1 and i ~= 2 then
				block("RoseRing", v3(2.6, 7.6, 3.4), arc * CFrame.new(11, 0, 0), tone(NIGHT, 1.25))
			end
			if i % 2 == 0 and i ~= 2 then
				block("RoseSpoke", v3(9, 0.9, 1.2), arc * CFrame.new(5.6, 0, 0), IRON)
			end
		end
		drum("RoseHeart", 1.8, 4, rose * CFrame.Angles(math.pi / 2, 0, 0), SLATE)
		for _, shard in { { -2648, 540, 0.4 }, { -2650, 502, 1.7 } } do
			local at = CFrame.new(shard[1], ground(shard[1], shard[2]) + 1, shard[2]) * CFrame.Angles(0, shard[3], 0.12)
			block("RoseRing", v3(2.6, 3.4, 7.6), at, tone(NIGHT, 1.25))
		end

		-- three depths of needles: dark and detailed beside the ramp, then mist-coloured ones behind it all
		for i, t in
			{ { -2700, 326, 17, 132 }, { -2648, 254, 12, 84 }, { -2716, 566, 19, 148 }, { -2768, 668, 15, 112 } }
		do
			local at = CFrame.new(t[1], foot(t[1], t[2], t[3] * 0.7), t[2]) * CFrame.Angles(0, roll(-0.3, 0.3), 0)
			needle(at, t[3], t[4], tone(NIGHT, roll(0.95, 1.2)), SLATE, i < 4, i == 2)
		end
		far("NoctisNeedles", function()
			for _, t in
				{
					{ -3236, 96, 22, 158 },
					{ -3262, 176, 32, 244 },
					{ -3290, 246, 24, 180 },
					{ -3304, 620, 26, 198 },
					{ -3262, 694, 35, 268 },
					{ -3226, 774, 21, 150 },
				}
			do
				local at = CFrame.new(t[1], foot(t[1], t[2], t[3] * 0.7), t[2]) * CFrame.Angles(0, roll(-0.5, 0.5), 0)
				needle(at, t[3], t[4], MIST, tone(MIST, 0.86), false)
			end
		end)

		-- the rock the precinct stands on: organ-pipe columns of unlike height in groups, and piers 24 to 40 studs apart
		local cliff = rgb(86, 94, 112)
		local function pipes(x: number, z: number, along: Vector3, n: number)
			for i = 1, n do
				local p = v3(x, 0, z) + along * ((i - (n + 1) / 2) * 7.5) + v3(roll(-2, 2), 0, roll(-2, 2))
				local tall = roll(34, 60) * (if i % 2 == 0 then 1.25 else 1)
				local lean = CFrame.Angles(roll(-0.05, 0.05), roll(0, 6.28), roll(-0.05, 0.05))
				local size = v3(roll(10, 14), tall, roll(9, 12))
				local at = CFrame.new(p.X, foot(p.X, p.Z, 5) + tall * 0.36, p.Z) * lean
				rock(size, at, tone(cliff, roll(0.72, 1.08)), true)
			end
		end
		local X, Z = Vector3.xAxis, Vector3.zAxis
		for _, g in { { 316, 4 }, { 372, 3 }, { 476, 3 }, { 532, 5 }, { 592, 3 } } do
			pipes(-2846, g[1], Z, g[2])
		end
		for _, g in { { -2884, 4 }, { -2952, 3 }, { -3020, 5 }, { -3104, 4 }, { -3172, 3 } } do
			pipes(g[1], 616, X, g[2])
		end
		for _, g in { { -2876, 3 }, { -2934, 4 }, { -3108, 5 }, { -3180, 3 } } do
			pipes(g[1], 288, X, g[2])
		end
		for _, p in { { -2846, 344 }, { -2844, 396 }, { -2844, 452 }, { -2846, 502 }, { -2846, 564 } } do
			local base = foot(p[1], p[2], 6)
			local at = CFrame.new(p[1], base, p[2]) * CFrame.Angles(0, -math.pi / 2, 0)
			block("PlinthPier", v3(8, 30, 14), at * CFrame.new(0, 15, 0), tone(NIGHT, 0.9), true)
			slope("PlinthPier", v3(8, 12, 14), at * CFrame.new(0, 36, 0), tone(NIGHT, 1.15), true)
			block("PierCourse", v3(9, 1.2, 15), at * CFrame.new(0, 29.6, 0), tone(NIGHT, 1.5))
		end

		-- the way in: lamps on alternate sides, 24 to 40 studs apart; one throws light, 60 clear of the
		-- waystone's and the road lantern's
		for i, l in
			{
				{ -2562, 402 },
				{ -2536, 436 },
				{ -2508, 392 },
				{ -2476, 440 },
				{ -2446, 390 },
				{ -2410, 438 },
			}
		do
			local x, z = l[1], l[2]
			local at = CFrame.new(x, foot(x, z, 1.5), z)
				* CFrame.Angles(0, if z > 415 then math.pi / 2 else -math.pi / 2, 0)
			block("LampFoot", v3(2.6, 2.4, 2.6), at * CFrame.new(0, 1.2, 0), tone(NIGHT, 0.8), true)
			block("LampPost", v3(0.8, 13, 0.8), at * CFrame.new(0, 7.5, 0), IRON, true)
			block("LampArm", v3(3.4, 0.6, 0.6), at * CFrame.new(1.4, 13.2, 0), IRON)
			glow("LampGlass", v3(1.5, 2.2, 1.5), at * CFrame.new(2.6, 11.6, 0), if i == 5 then 26 else nil)
			block("LampCap", v3(2.2, 0.7, 2.2), at * CFrame.new(2.6, 13, 0), IRON)
		end
		-- the ramp's foot: broken slabs over its straight edge, and rocks at its sides
		for i = 0, 5 do
			local x, z = -2575 + roll(-2.5, 1.5), 424 + (i - 2.5) * 5.4
			local flag = CFrame.new(x, ground(x, z) + 0.1, z) * CFrame.Angles(0, roll(-0.4, 0.4), 0)
			block("RampSlab", v3(roll(5, 8), 0.6, roll(4, 5.2)), flag, tone(rgb(104, 100, 116), roll(0.8, 1.2)))
		end
		for i, r in { { -2578, 7 }, { -2600, 9 }, { -2622, 6 }, { -2576, 5 }, { -2596, 7 }, { -2614, 9 } } do
			local z = 424 + (if i < 4 then -1 else 1) * (13 + r[2] * 0.5)
			boulder(r[1], z, v3(r[2] * 1.15, r[2] * 1.3, r[2]), tone(rgb(86, 94, 112), roll(0.72, 1.08)), 0.1, true)
		end
		-- the field of leaning markers, its broken iron fence and the bare trees
		for _, m in
			{
				{ -2622, 500 },
				{ -2590, 508 },
				{ -2574, 492 },
				{ -2608, 358 },
				{ -2588, 376 },
				-- the first ones stand by the road, well before the ramp
				{ -2470, 402 },
				{ -2482, 392 },
				{ -2492, 403 },
				{ -2470, 450 },
			}
		do
			local tall, wide = roll(6, 10), roll(3, 4.4)
			local lean = CFrame.Angles(roll(-0.18, 0.18), roll(-0.5, 0.5) + math.pi / 2, roll(-0.16, 0.16))
			local at = CFrame.new(m[1], ground(m[1], m[2]) - 1.2, m[2]) * lean
			local color = tone(rgb(104, 100, 116), roll(1.15, 1.5)) -- lighter than the ground
			block("Marker", v3(wide, tall, 1.3), at * CFrame.new(0, tall / 2, 0), color)
			for _, side in { -1, 1 } do
				local half = at * CFrame.new(side * wide / 4, tall + wide * 0.3, 0)
				local turn = CFrame.Angles(0, side * -math.pi / 2, 0)
				slope("MarkerHead", v3(1.3, wide * 0.6, wide / 2), half * turn, tone(color, 1.12))
			end
		end
		for _, f in
			{ { -2608, 464, 0.12 }, { -2622, 390, 0 }, { -2566, 528, 1.4 }, { -2466, 380, 0.06 }, { -2483, 379, -0.1 } }
		do
			local at = CFrame.new(f[1], ground(f[1], f[2]), f[2]) * CFrame.Angles(0, f[3], roll(-0.06, 0.06))
			for _, y in { 1.6, 4.8 } do
				block("FenceRail", v3(15, 0.4, 0.4), at * CFrame.new(0, y, 0), IRON)
			end
			for i = 0, 3 do
				local bar = at * CFrame.new(i * 4.4 - 6.6, 2.8, 0) * CFrame.Angles(0, 0, roll(-0.06, 0.06))
				block("FenceBar", v3(0.5, 7.4 + roll(-0.8, 0.8), 0.5), bar, IRON)
			end
		end
		for _, t in
			{
				{ -2528, 372, 1.5 },
				{ -2494, 466, 1.15 },
				{ -2690, 486, 1.35 },
				{ -2700, 372, 1.1 },
				{ -2596, 560, 0.9 },
			}
		do
			local at = CFrame.new(t[1], foot(t[1], t[2], 3), t[2]) * CFrame.Angles(roll(-0.06, 0.06), roll(0, 6.28), 0)
			piece("DeadTree_A", at, t[3], { Bark = DEADWOOD }, true)
		end
	end

	-- Sunscar Plateau -----------------------------------------------------------------------------------------------
	local GOLD, OCHRE, RED = rgb(224, 184, 112), rgb(188, 116, 70), rgb(166, 86, 56)
	local CARVED, CLAY, SALT, ROPE = rgb(122, 70, 46), rgb(178, 98, 62), rgb(226, 210, 194), rgb(150, 122, 84)
	-- a round thing from two turned blocks: a drum costs four times as much
	local function eightSided(name: string, size: Vector3, cf: CFrame, color: Color3)
		block(name, size, cf, color)
		block(name, size - v3(0, 0.3, 0), cf * CFrame.Angles(0, math.pi / 4, 0), tone(color, 1.06))
	end
	local function jar(x: number, z: number, s: number, color: Color3)
		local at = CFrame.new(x, ground(x, z) - 0.2, z) * CFrame.Angles(roll(-0.05, 0.05), 0, roll(-0.05, 0.05))
		eightSided("Jar", v3(1.9 * s, 2.6 * s, 1.9 * s), at * CFrame.new(0, 1.3 * s, 0), color)
		block("Jar", v3(1.2 * s, 0.6 * s, 1.2 * s), at * CFrame.new(0, 2.8 * s, 0), tone(color, 0.8))
		block("Jar", v3(1.6 * s, 0.4 * s, 1.6 * s), at * CFrame.new(0, 3.3 * s, 0), tone(color, 1.15))
	end
	local function basket(x: number, z: number, s: number)
		local at = CFrame.new(x, ground(x, z) - 0.1, z)
		eightSided("Basket", v3(2 * s, 1.6 * s, 2 * s), at * CFrame.new(0, 0.8 * s, 0), ROPE)
		block("Dates", v3(1.4 * s, 0.4 * s, 1.4 * s), at * CFrame.new(0, 1.7 * s, 0), rgb(98, 52, 40))
	end
	local function saltStack(at: CFrame)
		for i, s in { { 0, 0, 0 }, { 3.1, 0, 0.3 }, { 1.4, 1.9, 0 }, { 0.6, 0, 2.6 } } do
			local turn = CFrame.new(s[1], s[2] + 0.95, s[3]) * CFrame.Angles(0, roll(-0.2, 0.2), 0)
			block("SaltBlock", v3(2.9, 1.9, 2.2), at * turn, tone(SALT, if i == 3 then 1.06 else 0.94))
		end
	end
	local function awning(at: CFrame, w: number, d: number, high: number, cloth: Color3)
		for i = 0, 3 do
			local sag = CFrame.new((i - 1.5) * w / 4, high - (if i == 0 or i == 3 then 0 else 0.7), 0)
			local tilt = CFrame.Angles(0.14, 0, if i == 0 then -0.18 elseif i == 3 then 0.18 else 0)
			block("AwningCloth", v3(w / 4 + 0.15, 0.25, d), at * sag * tilt, if i % 2 == 0 then cloth else SALT)
		end
		for _, side in { -1, 1 } do
			for _, back in { -1, 1 } do
				local post = CFrame.new(side * w * 0.48, high / 2, back * d * 0.44) * CFrame.Angles(0, 0, side * 0.05)
				block("AwningPost", v3(0.6, high + 0.8, 0.6), at * post, tone(CARVED, 0.8), true)
			end
		end
	end
	local function plateau()
		-- the oasis: what the stalls sell and store, close enough to look at
		for _, j in
			{
				{ 2981, 8, 1.3 },
				{ 2983.5, 10.5, 0.9 },
				{ 2979.5, 11, 0.7 },
				{ 2969, 45, 1.2 },
				{ 2966, 47, 0.8 },
				{ 2879, 85, 1.1 },
			}
		do
			jar(j[1], j[2], j[3], if j[3] > 1 then CLAY else OCHRE)
		end
		for _, b in { { 2977, 18, 1.2 }, { 2974, 20, 1 }, { 2958, 46, 1.1 }, { 2888, 86, 1.2 }, { 2891, 84.5, 0.9 } } do
			basket(b[1], b[2], b[3])
		end
		-- the seal's line: low carved stones, a stride apart, from the seal stone towards the needle
		for i = 1, 6 do
			local x, z = 2966 - i * 21, -12 - i * 26.5
			local high = 6.4 - i * 0.5
			local y = foot(x, z, 1.5)
			local at = CFrame.new(x, y + high / 2, z)
				* CFrame.Angles(roll(-0.09, 0.09), 2.47 + roll(-0.1, 0.1), roll(-0.1, 0.1))
			block("LineStone", v3(3, high, 1.8), at, tone(OCHRE, 0.9), true)
			slope(
				"LineStoneCap",
				v3(1.8, 1.4, 3),
				at * CFrame.new(0, high / 2 + 0.7, 0) * CFrame.Angles(0, math.pi / 2, 0),
				GOLD
			)
			block("LineMark", v3(1.5, 0.4, 2), at * CFrame.new(0, high * 0.22, 0), CARVED)
			block("LineMark", v3(0.4, high * 0.4, 2), at * CFrame.new(0, 0, 0), CARVED)
		end
		-- the east end: a wind-cut window of banded rock that frames the sea stacks on the way to the lookout
		local x, z = 3236, 96
		local at = CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, math.rad(74), 0)
		-- rock layers, dark foot to light top: the n-th stone of either leg stands at about the same height
		local bands = { tone(RED, 0.82), RED, OCHRE, rgb(212, 154, 88), GOLD }
		for _, leg in
			{
				{ -27, { { 21, 9 }, { 17, 8 }, { 12, 10 }, { 14, 7 }, { 11, 8 } } :: any },
				{ 26, { { 15, 7 }, { 12, 10 }, { 9, 9 }, { 11, 7 }, { 10, 7 } } :: any },
			}
		do
			local side = leg[1] :: number
			local low = foot(
				at.Position.X + math.cos(math.rad(74)) * side,
				at.Position.Z - math.sin(math.rad(74)) * side,
				9
			) - at.Position.Y
			for i, c in leg[2] :: any do
				local lean = side * -0.012 * i * i
				local cf = at
					* CFrame.new(side + lean, low + c[2] / 2, roll(-0.8, 0.8))
					* CFrame.Angles(0, roll(-0.3, 0.3), 0)
				local turn = CFrame.Angles(roll(-0.06, 0.06), 0, roll(-0.06, 0.06))
				rock(v3(c[1] * 1.1, c[2] * 1.75, c[1] * 0.88), cf * turn, bands[i], true)
				low += c[2]
			end
		end
		for i, s in
			{
				{ -21, 40, 20, 8, 0.34 },
				{ -7, 45, 20, 8, 0.12 },
				{ 8, 45.5, 19, 7, -0.1 },
				{ 20, 41, 17, 8, -0.36 },
				{ -5, 50, 23, 6, 0.05 },
			}
		do
			local cf = at
				* CFrame.new(s[1], s[2], roll(-0.6, 0.6))
				* CFrame.Angles(roll(-0.05, 0.05), roll(-0.08, 0.08), s[5])
			local color = tone(GOLD, if i == 5 then 1.08 else 1) -- the arch is the top layer
			rock(v3(s[3] * 1.25, s[4] * 1.5, 15 - i * 0.5), cf, color, true)
			block(
				"WindGateRock",
				v3(s[3], s[4] * 0.5, 11 - i * 0.5),
				cf * CFrame.new(0, -s[4] * 0.3, 0),
				tone(color, 0.86)
			)
		end
		for _, r in
			{
				{ 3222, 66, 9 },
				{ 3245, 130, 7 },
				{ 3228, 134, 4 },
				{ 3231, 60, 5 },
				{ 3196, 40, 11 },
				{ 3281, 214, 9 },
				{ 3188, 170, 6 },
				{ 3168, 84, 5 },
				{ 3176, 58, 3 },
				{ 3190, 108, 8 },
			}
		do
			boulder(
				r[1],
				r[2],
				v3(r[3] * 1.3, r[3], r[3] * 1.1),
				if r[3] > 6 then rgb(178, 106, 70) else GOLD,
				0.15,
				r[3] > 6
			)
		end
		-- wind ripples in the sand on the way to it
		for _, p in { { 3128, 62 }, { 3146, 92 }, { 3160, 50 }, { 3184, 72 }, { 3205, 110 } } do
			local lie = CFrame.new(p[1], ground(p[1], p[2]) + 0.1, p[2]) * CFrame.Angles(0, 0.5 + roll(-0.15, 0.15), 0)
			rock(v3(16, 0.6, 5), lie, rgb(184, 151, 92))
		end
		-- the salt watch by the lookout: an awning, its load, and the rope pulley that brings it up the cliff
		awning(CFrame.new(3296, ground(3296, 188), 188) * CFrame.Angles(0, -0.5, 0), 15, 11, 9.4, RED)
		saltStack(CFrame.new(3294, ground(3294, 189) - 0.2, 189) * CFrame.Angles(0, 0.4, 0))
		saltStack(CFrame.new(3281, ground(3281, 182) - 0.2, 182) * CFrame.Angles(0, 1.1, 0))
		for _, j in { { 3301, 183, 1.3 }, { 3303.5, 185, 0.9 }, { 3290, 196, 1.1 } } do
			jar(j[1], j[2], j[3], CLAY)
		end
		basket(3300, 193, 1.2)
		local crane = CFrame.new(3344, ground(3344, 120) - 0.4, 120) * CFrame.Angles(0, math.pi / 2, 0)
		local wood = tone(CARVED, 0.85)
		for _, side in { -1, 1 } do
			block(
				"PulleyLeg",
				v3(1.1, 17, 1.1),
				crane * CFrame.new(side * 2.6, 8, 0) * CFrame.Angles(0, 0, side * 0.3),
				wood,
				true
			)
		end
		block("PulleyBeam", v3(1.2, 1.2, 24), crane * CFrame.new(0, 16, 3) * CFrame.Angles(0.12, 0, 0), wood)
		block("PulleyStay", v3(0.25, 0.25, 19), crane * CFrame.new(0, 8.4, -9.6) * CFrame.Angles(-1.05, 0, 0), ROPE)
		drum("PulleyWheel", 0.7, 3.4, crane * CFrame.new(0, 16.4, 13) * CFrame.Angles(0, 0, math.pi / 2), OCHRE)
		block("PulleyRope", v3(0.25, 9, 0.25), crane * CFrame.new(0, 11.6, 14.6), ROPE)
		block("PulleyLoad", v3(4, 0.4, 4), crane * CFrame.new(0, 7, 14.6), wood)
		saltStack(crane * CFrame.new(-1.4, 7.1, 14))
		-- the salt sled at the pan's road side
		local sx, sz = 2530, -590
		local sled = CFrame.new(sx, foot(sx, sz, 5) + 0.7, sz) * CFrame.Angles(0, 0.7, 0)
		for _, side in { -1, 1 } do
			block("SledRunner", v3(0.6, 0.8, 11), sled * CFrame.new(side * 2.4, 0.4, 0), wood)
			block(
				"SledRunner",
				v3(0.6, 0.8, 3),
				sled * CFrame.new(side * 2.4, 1.1, 6.4) * CFrame.Angles(-0.6, 0, 0),
				wood
			)
		end
		block("SledBed", v3(6, 0.5, 10), sled * CFrame.new(0, 1.1, 0), OCHRE)
		saltStack(sled * CFrame.new(-1.4, 1.3, -2.4))
		saltStack(sled * CFrame.new(-1.4, 1.3, 1.6))
	end

	-- Northern snowfield --------------------------------------------------------------------------------------------
	local SNOW, ROCK = rgb(232, 238, 246), rgb(104, 108, 120)
	local TIMBER, PINE = rgb(96, 74, 66), rgb(84, 98, 98)
	local FLAGS = { rgb(176, 78, 64), rgb(214, 178, 96), rgb(92, 126, 152), rgb(226, 218, 200), rgb(104, 138, 112) }
	-- a rope of small flags from a to b, hanging `sag` in the middle
	local function flags(a: Vector3, b: Vector3, sag: number, count: number)
		local SPANS = 4
		local function along(t: number): Vector3
			return a:Lerp(b, t) - v3(0, sag * 4 * t * (1 - t), 0)
		end
		for i = 1, SPANS do
			local p, q = along((i - 1) / SPANS), along(i / SPANS)
			block("FlagRope", v3(0.18, 0.18, (q - p).Magnitude + 0.1), CFrame.lookAt((p + q) / 2, q), TIMBER)
		end
		for i = 1, count do
			local t = (i - 0.5) / count
			local p = along(t)
			local face = CFrame.lookAt(p, v3(b.X, p.Y, b.Z)) * CFrame.Angles(0, math.pi / 2, roll(-0.12, 0.12))
			block("Flag", v3(1.7, 2.1, 0.12), face * CFrame.new(0, -1.15, 0), FLAGS[i % #FLAGS + 1])
		end
	end
	-- a pine with snow on its skirts: on each a low white pyramid whose four corners stand out over the green. `near`:
	-- beside the camp or the road, so three skirts carry snow; the others show only their upper two. Only the big near
	-- ones have the kit's trunk with roots, the rest a plain one (the place stays under 34,000 triangles)
	local function snowPine(x: number, z: number, s: number, near: boolean?)
		local at = CFrame.new(x, foot(x, z, 1.5), z) * CFrame.Angles(0, roll(0, 6.28), roll(-0.04, 0.04))
		local roots = near and s > 0.7
		piece("Pine_A", at, s, { Bark = if roots then TIMBER else nil, Pine = PINE }, true)
		if not roots then
			block("PineTrunk", v3(3, 9, 3) * s, at * CFrame.new(0, 4 * s, 0), TIMBER, true)
			block("PineTrunk", v3(4.4, 3, 4.4) * s, at * CFrame.Angles(0, 0.7, 0), tone(TIMBER, 0.8), true)
		end
		for k, skirt in { { 28.6, 6.2, 4.2 }, { 20.6, 6.6, 8.2 }, { 12.8, 6.8, 11.6 } } do
			if k < 3 or near then
				for i = 0, 3 do
					local snow = Instance.new("CornerWedgePart")
					snow.Size = v3(skirt[3] / 2, skirt[2], skirt[3] / 2) * s
					local turn = CFrame.Angles(0, k * 0.8 + i * math.pi / 2, 0)
					local side = CFrame.new(-skirt[3] / 4 * s, (skirt[1] + skirt[2] / 2) * s, skirt[3] / 4 * s)
					paint(snow, "PineSnow", at * turn * side, tone(SNOW, 0.9 + 0.05 * k))
				end
			end
		end
	end
	local function cairn(x: number, z: number, s: number, n: number): Vector3
		local y = foot(x, z, 3 * s)
		for i = 1, n do
			local k = 1 - (i - 1) / (n + 0.6)
			local size = v3(9 * k * s, (5.4 * k + 1) * s, 8 * k * s)
			rock(
				size,
				CFrame.new(x + roll(-0.3, 0.3), y + size.Y * 0.44, z) * CFrame.Angles(0, i * 1.9, 0),
				tone(ROCK, 0.8 + i * 0.09),
				true
			)
			y += size.Y * 0.74
			if s > 2 and i < 5 then -- snow on the ledges of the great one: bare, it looked like chimney smoke
				rock(v3(size.X * 0.9, size.Y * 0.4, size.Z * 0.9), CFrame.new(x, y + size.Y * 0.06, z), SNOW)
			end
		end
		rock(v3(4, 1.5, 3.8) * s * (2 / n + 0.3), CFrame.new(x, y + 0.5 * s, z), SNOW)
		return v3(x, y, z)
	end
	-- a snow hut: stone plinth, low timber walls, a steep roof with snow on it, a dark door and small warm windows
	local function hut(x: number, z: number, yaw: number, w: number, d: number, pitch: number): CFrame
		local WALL, OVER, PITCH = 7.6, 3, math.rad(pitch)
		local low, high = foot(x, z, math.max(w, d) * 0.6), ground(x, z)
		for i = 0, 7 do
			local a = i * math.pi / 4
			high = math.max(high, ground(x + w * 0.5 * math.cos(a), z + d * 0.5 * math.sin(a)))
		end
		local floor = CFrame.new(x, high, z) * CFrame.Angles(0, yaw, 0)
		local tall = high - low + 0.8
		block("HutPlinth", v3(w + 2.4, tall, d + 2.4), floor * CFrame.new(0, 0.8 - tall / 2, 0), tone(ROCK, 0.85), true)
		block("HutWall", v3(w, WALL, d), floor * CFrame.new(0, WALL / 2 + 0.6, 0), TIMBER, true)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				block(
					"HutPost",
					v3(1.2, WALL + 0.6, 1.2),
					floor * CFrame.new(sx * w / 2, WALL / 2 + 0.7, sz * d / 2),
					tone(TIMBER, 0.72)
				)
			end
			block(
				"HutBeam",
				v3(0.5, 0.8, d + 1),
				floor * CFrame.new(sx * (w / 2 + 0.1), WALL * 0.52, 0),
				tone(TIMBER, 1.25)
			)
		end
		local eaves = WALL + 0.6
		local rise = w / 2 * math.tan(PITCH)
		for _, sz in { -1, 1 } do
			for _, sx in { -1, 1 } do
				local gable = floor
					* CFrame.new(sx * w / 4, eaves + rise / 2, sz * (d / 2 - 0.4))
					* CFrame.Angles(0, -sx * math.pi / 2, 0)
				slope("HutGable", v3(0.8, rise, w / 2), gable, tone(TIMBER, 1.12))
			end
			-- the crossed barge boards
			for _, sx in { -1, 1 } do
				local long = (w / 2 + OVER + 1.6) / math.cos(PITCH)
				local mid = CFrame.new(
					sx * (w / 2 + OVER - 1.6) / 2,
					eaves + rise - (w / 2 + OVER - 1.6) / 2 * math.tan(PITCH),
					sz * (d / 2 + 2.6)
				)
				block("HutBarge", v3(long, 1, 0.5), floor * mid * CFrame.Angles(0, 0, -sx * PITCH), rgb(128, 112, 98))
			end
		end
		for _, sx in { -1, 1 } do
			local reach = w / 2 + OVER
			local long = reach / math.cos(PITCH)
			local mid = CFrame.new(sx * reach / 2, eaves + rise - reach / 2 * math.tan(PITCH), 0)
				* CFrame.Angles(0, 0, -sx * PITCH)
			block("HutRoof", v3(long, 0.7, d + 5), floor * mid * CFrame.new(0, 0.4, 0), tone(TIMBER, 0.7), true)
			-- the snow lies in three lengths of unlike reach, so its lower edge is uneven
			for i = -1, 1 do
				local cover = long * roll(0.74, 0.96)
				local lie = CFrame.new(-sx * ((long - cover) / 2 - 0.1), 1.3, i * (d + 4.4) / 3)
				block(
					"HutSnow",
					v3(cover, roll(1, 1.5), (d + 4.4) / 3 + 0.1),
					floor * mid * lie,
					if i == 0 then SNOW else tone(SNOW, 0.97)
				)
			end
		end
		block(
			"HutRidge",
			v3(1.9, 1.1, d + 5.2),
			floor * CFrame.new(0, eaves + rise + 1.6, 0) * CFrame.Angles(0, 0, 0),
			SNOW
		)
		local front = floor * CFrame.new(0, 0, d / 2)
		block("HutDoorFrame", v3(4.8, 6.6, 0.5), front * CFrame.new(-w * 0.18, 3.8, 0.15), tone(TIMBER, 1.35))
		block("HutDoor", v3(3.6, 5.8, 0.5), front * CFrame.new(-w * 0.18, 3.5, 0.3), tone(TIMBER, 0.55))
		block("HutStep", v3(6, 0.7, 2.6), front * CFrame.new(-w * 0.18, 0.2, 2), ROCK, true)
		glow("HutWindow", v3(1.8, 2, 0.4), front * CFrame.new(w * 0.27, 4.6, 0.1))
		glow("HutWindow", v3(1.5, 1.9, 0.4), front * CFrame.new(0, eaves + rise * 0.34, -0.1))
		glow("HutWindow", v3(0.4, 1.8, 1.8), floor * CFrame.new(w / 2, 4.6, 0))
		local stack = floor * CFrame.new(-w * 0.24, eaves + rise * 0.72 + 1.2, -d * 0.2)
		block("HutChimney", v3(2.4, rise * 0.9, 2.4), stack, ROCK)
		block("HutChimneySnow", v3(2.9, 0.8, 2.9), stack * CFrame.new(0, rise * 0.45 + 0.2, 0), SNOW)
		return floor
	end
	-- the hollow lies under the snow line, so its bare rock gets a patch of snow with a ragged edge: material only, box
	-- (-1032, 276, -3388) to (-792, 428, -3148). The ground as it was is kept once in ServerStorage; mode "undo" puts it back
	local PATCH_MIN, PATCH_MAX = v3(-1032, 276, -3388), v3(-792, 428, -3148)
	local PATCH_KEPT = "SurfaceArtSnowGround"
	local function snowCells(mats: { any }): number
		local n = 0
		for _, plane in mats do
			for _, row in plane do
				for _, m in row do
					n += if m == Enum.Material.Snow then 1 else 0
				end
			end
		end
		return n
	end
	local function readPatch(): (any, any)
		local region = Region3.new(PATCH_MIN, PATCH_MAX)
		local channels = workspace.Terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy" })
		return channels.SolidMaterial, channels.SolidOccupancy
	end
	-- the kept ground, unless the terrain was built again since: then the patch counts nearer to the snow cells it had
	-- before than to those the art left, and the copy is older than what lies there
	local function keptGround(): Instance?
		local kept = ServerStorage:FindFirstChild(PATCH_KEPT)
		local before, after = kept and kept:GetAttribute("Before"), kept and kept:GetAttribute("After")
		if kept and before and after and snowCells((readPatch())) < (before + after) / 2 then
			kept:Destroy()
			return nil
		end
		return kept
	end
	local function snowBack(): string
		local was = ServerStorage:FindFirstChild(PATCH_KEPT) ~= nil
		local kept = keptGround()
		if kept then
			local low = PATCH_MIN / 4
			workspace.Terrain:PasteRegion(kept, Vector3int16.new(low.X, low.Y, low.Z), true)
			kept:Destroy()
			return "is as it was"
		end
		return if was then "was built again since and stays" else "was never changed"
	end
	local function snowGround()
		local terrain = workspace.Terrain
		local region = Region3.new(PATCH_MIN, PATCH_MAX)
		local mats, occ = readPatch()
		local kept: any = keptGround()
		if not kept then
			local low, high = PATCH_MIN / 4, PATCH_MAX / 4 - v3(1, 1, 1)
			kept = terrain:CopyRegion(
				Region3int16.new(Vector3int16.new(low.X, low.Y, low.Z), Vector3int16.new(high.X, high.Y, high.Z))
			)
			kept.Name, kept.Parent = PATCH_KEPT, ServerStorage
			kept:SetAttribute("Before", snowCells(mats))
		end
		for i = 1, #mats do
			for k = 1, #mats[1][1] do
				local x, z = PATCH_MIN.X + (i - 0.5) * 4, PATCH_MIN.Z + (k - 0.5) * 4
				local far2 = (x + 912) ^ 2 + (z + 3268) ^ 2
				local reach = 84 + 34 * math.noise(x / 26, z / 26, 4.7)
				local y = if far2 < reach ^ 2 then ground(x, z) else 0
				local steep = math.max(math.abs(ground(x + 4, z) - y), math.abs(ground(x, z + 4) - y)) / 4
				if y > 0 and steep < 1.5 then
					for j = 1, #mats[1] do
						if occ[i][j][k] > 0 and PATCH_MIN.Y + j * 4 > y - 6 then
							mats[i][j][k] = Enum.Material.Snow
						end
					end
				end
			end
		end
		terrain:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occ })
		kept:SetAttribute("After", snowCells(mats))
	end
	local function snowfield()
		snowGround()
		-- the camp in the hollow under the ridge: three huts round a fire bowl
		local main = hut(-908, -3291, 0.35, 15, 13, 57)
		local store = hut(-938, -3264, 1.45, 11, 11, 46)
		local small = hut(-893, -3259, -0.75, 10, 10, 62)
		-- the store's lean-to, its roof tucked under the eaves, with split logs in it
		for _, z in { -3.6, 3.6 } do
			block("HutPost", v3(0.9, 8, 0.9), store * CFrame.new(-12, -0.6, z), tone(TIMBER, 0.72), true)
		end
		local lean = store * CFrame.new(-10, 4.7, 0) * CFrame.Angles(0, 0, 0.44)
		block("HutRoof", v3(6.4, 0.6, 9.4), lean, tone(TIMBER, 0.7), true)
		block("HutSnow", v3(5.6, 1, 9), lean * CFrame.new(-0.5, 0.7, 0), tone(SNOW, 0.97))
		for i = 0, 2 do
			local log = store * CFrame.new(-7.4 - i % 2 * 1.5, 0.4 + math.floor(i / 2) * 1.4, 0)
			block("LogPile", v3(1.4, 1.4, 6.4), log, tone(TIMBER, 1.1 + 0.15 * i))
		end
		-- the small hut's plinth stands out of the slope: rock at its downhill corners
		for _, c in { { -892.7, -3250, 8.8 }, { -902, -3258.7, 8.2 }, { -893.3, -3268, 6 } } do
			boulder(c[1], c[2], v3(c[3], c[3] * 1.05, c[3] * 0.86), tone(ROCK, 0.9), 0.1, true)
		end
		-- the great cairn and its mast on the crest: the mark seen from the plains
		local top = Vector3.zero
		far("SnowMast", function()
			top = cairn(-867, -3279, 2.3, 6)
			block("Mast", v3(1.3, 34, 1.3), CFrame.new(top + v3(0, 13, 0)), TIMBER)
			for i, high in { 28, 21 } do
				block(
					"MastArm",
					v3(9 - i * 2, 0.8, 0.8),
					CFrame.new(top + v3(0, high, 0)) * CFrame.Angles(0, i, 0),
					TIMBER
				)
			end
			for i = 0, 3 do
				local color = FLAGS[i % #FLAGS + 1]
				block(
					"MastBanner",
					v3(0.25, 6 - i * 0.6, 4.6 - i * 0.7),
					CFrame.new(top + v3(i % 2 * 0.15, 26 - i * 5.4, 2.8 - i * 0.35))
						* CFrame.Angles(roll(-0.1, 0.1), 0, 0),
					color
				)
			end
		end)
		local mast = top + v3(0, 27, 0)
		flags(mast, (main * CFrame.new(0, 21.5, 7)).Position, 6, 9)
		flags(mast, (small * CFrame.new(0, 19.4, 0)).Position, 5, 8)
		flags((main * CFrame.new(0, 21.5, -6)).Position, (store * CFrame.new(0, 15.8, 4)).Position, 5, 9)
		-- the way up from the south, marked by poles with a red band above the snow
		for i, m in
			{ { -884, -3196 }, { -902, -3203 }, { -889, -3220 }, { -911, -3224 }, { -901, -3240 }, { -923, -3240 } }
		do
			local pole = CFrame.new(m[1], foot(m[1], m[2], 0.6), m[2])
				* CFrame.Angles(roll(-0.08, 0.08), 0, roll(-0.08, 0.08))
			block("MarkerPole", v3(0.7, 11, 0.7), pole * CFrame.new(0, 5.4, 0), TIMBER, true)
			block("MarkerBand", v3(0.95, 0.8, 0.95), pole * CFrame.new(0, 9, 0), rgb(150, 84, 72))
			rock(v3(2.6, 1, 2.6), pole * CFrame.new(0, 0.7, 0), SNOW)
			if i % 2 == 0 then
				block(
					"MarkerCloth",
					v3(2.4, 1.4, 0.12),
					pole * CFrame.new(1.4, 10, 0) * CFrame.Angles(0, 0, -0.15),
					FLAGS[2]
				)
			end
		end
		cairn(-877, -3207, 0.75, 4)
		cairn(-929, -3231, 0.9, 5)
		cairn(-958, -3290, 1.1, 5)
		-- the fire bowl, the sled and the wood pile: the things to look at up close
		local fx, fz = -914, -3269
		local bowl = CFrame.new(fx, foot(fx, fz, 2.5) + 0.4, fz)
		local hearth = piece(
			"Campfire_A",
			bowl,
			1.2,
			{ Ash = rgb(70, 64, 66), Rock = tone(ROCK, 0.9), Bark = tone(TIMBER, 0.8) }
		)[1]
		Hearth.flame(hearth, 1.6)
		for _, e in hearth:GetDescendants() do -- two emitters are enough for one fire; far ones may be switched off
			if e.Name == "Core" then
				e:Destroy()
			end
		end
		hearth:AddTag("StandingFx")
		Kit.tag(Kit.light(hearth, GlowConfig.FLAME, 26, 1.1), "TorchFlicker")
		for i = 0, 3 do
			local a = i * 1.5 + 0.4
			local x, z = fx + 6.5 * math.cos(a), fz + 6.5 * math.sin(a)
			rock(
				v3(3.4, 2, 2.4),
				CFrame.new(x, foot(x, z, 1) + 1.1, z) * CFrame.Angles(0, -a, 0),
				if i % 2 == 0 then ROCK else tone(ROCK, 1.2),
				true
			)
		end
		local sx, sz = -924, -3256
		local sled = CFrame.new(sx, foot(sx, sz, 4) + 1, sz) * CFrame.Angles(0, 2.3, 0)
		for _, side in { -1, 1 } do
			block("SledRunner", v3(0.4, 0.6, 9), sled * CFrame.new(side * 1.7, 0.3, 0), tone(TIMBER, 1.4))
			block(
				"SledRunner",
				v3(0.4, 0.6, 2.6),
				sled * CFrame.new(side * 1.7, 1, 5.3) * CFrame.Angles(-0.7, 0, 0),
				tone(TIMBER, 1.4)
			)
			block("SledRail", v3(0.35, 0.35, 7), sled * CFrame.new(side * 1.8, 2.6, -0.6), TIMBER)
		end
		block("SledBed", v3(4.2, 0.4, 7.6), sled * CFrame.new(0, 1, -0.2), tone(TIMBER, 1.2))
		rock(v3(3.6, 2.6, 3.4), sled * CFrame.new(0, 2.3, -1.6), rgb(150, 126, 96))
		rock(v3(3, 2, 2.8), sled * CFrame.new(0.2, 2, 1.4), FLAGS[3])
		for i = 0, 5 do
			local log = main
				* CFrame.new(-9.6, 1 + math.floor(i / 3) * 1.25, -3.4 + (i % 3) * 1.4 + math.floor(i / 3) * 0.6)
			drum(
				"LogPile",
				6,
				1.3,
				log * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, 0, 0),
				if i % 2 == 0 then tone(TIMBER, 1.3) else TIMBER
			)
		end
		-- the wood that closes the hollow, tallest at the back
		for _, t in
			{
				{ -951, -3246, 0.8, true :: any },
				{ -962, -3262, 1.05, true :: any },
				{ -946, -3297, 0.95, true :: any },
				{ -930, -3310, 1.15 },
				{ -902, -3318, 1 },
				{ -884, -3303, 0.85 },
				{ -873, -3252, 0.75, true :: any },
				{ -934, -3218, 0.6, true :: any },
				{ -866, -3215, 0.65, true :: any },
			}
		do
			snowPine(t[1], t[2], t[3], t[4] :: any)
		end
		-- drifts against the plinths and boulders with snow on them: no wall ends in a straight line
		for _, s in
			{
				{ -897, -3300, 9 },
				{ -919, -3299, 8 },
				{ -944, -3272, 8 },
				{ -930, -3256, 6 },
				{ -886, -3265, 7 },
				{ -899, -3251, 6 },
				{ -926, -3245, 7 },
				{ -880, -3292, 11 },
				{ -953, -3280, 10 },
			}
		do
			local x, z, w = s[1], s[2], s[3]
			rock(
				v3(w * 1.5, w * 0.42, w),
				CFrame.new(x, foot(x, z, w * 0.4) + w * 0.12, z) * CFrame.Angles(0, roll(0, 3), 0),
				if w % 2 == 0 then SNOW else tone(SNOW, 0.94)
			)
		end
		for _, r in { { -876, -3240, 7 }, { -944, -3236, 6 }, { -889, -3281, 5 }, { -872, -3226, 5 } } do
			local stoneAt = boulder(r[1], r[2], v3(r[3] * 1.2, r[3], r[3]), tone(ROCK, 0.85), 0.1, true)
			rock(v3(r[3], r[3] * 0.4, r[3] * 0.85), stoneAt.CFrame + v3(0, r[3] * 0.38, 0), SNOW)
		end
	end

	-- The wild sites and ruins --------------------------------------------------------------------------------------
	local OLD, MOSS, IVY, CLOTH = rgb(168, 158, 138), rgb(118, 124, 102), rgb(98, 130, 62), rgb(142, 62, 58)
	-- the place's own greybox pieces of these names, also those slim_buildings moved into its "Slim" model
	local function pieces(names: string): { any }
		local found = {}
		for _, d in site:GetDescendants() do
			if d:IsA("BasePart") and string.match(d.Name, names) and not d:FindFirstAncestor("SpecialArt") then
				table.insert(found, d)
			end
		end
		return found
	end
	-- a greybox piece the art stands in for goes to ServerStorage; mode "undo" brings it back
	local function replace(names: string)
		local kept = Kit.folder(Kit.folder(ServerStorage, REPLACED), site.Name)
		local found = pieces(names)
		for _, d in found do
			assert(#d:GetTags() == 0, `SurfaceArt: {d.Name} carries a tag, it stays`)
		end
		if #found > 0 then
			for _, d in kept:GetChildren() do
				if string.match(d.Name, names) then
					d:Destroy() -- an older copy, from before the place's builder ran again
				end
			end
		end
		for _, d in found do
			if d.Parent ~= site then -- its far copy's model, for "undo"
				d:SetAttribute("SurfaceArtFrom", d.Parent.Name)
			end
			d.Parent = kept
		end
	end
	-- a greybox piece that stays, in a painted colour
	local function repaint(names: string, color: Color3): { any }
		local found = pieces(names)
		for _, d in found do
			smooth(d, color)
		end
		assert(#found > 0, `SurfaceArt: no {names} in {site.Name}`)
		return found
	end
	-- WorldSites' own frame of a wild site: its centre at the arena's height, -Z toward the hub
	local function wild(): CFrame
		for _, s in Kit.shared("WorldLayout").WILD_SITES do
			if s.id == site.Name then
				local pad = site.Parent:GetAttribute(`{s.id}PadY`)
				local at = v3(s.at.X, pad or ground(s.at.X, s.at.Y), s.at.Y)
				return CFrame.lookAt(at, v3(0, at.Y, 0))
			end
		end
		error(`SurfaceArt: {site.Name} is no wild site`)
	end
	-- `at` moved straight down (or up) onto the lowest ground under a foot of `radius`
	local function seat(at: CFrame, radius: number): CFrame
		return at + v3(0, foot(at.X, at.Z, radius) - at.Y, 0)
	end

	-- a column on its base; a broken one ends in two splinters
	local function pillar(at: CFrame, h: number, w: number, color: Color3, whole: boolean?)
		drum("PillarBase", 2, w * 1.5, at * CFrame.new(0, 0.7, 0), tone(color, 0.7), true)
		drum("PillarShaft", h * 0.6, w, at * CFrame.new(0, h * 0.3, 0), tone(color, 0.9), true)
		drum("PillarShaft", h * 0.42, w * 0.9, at * CFrame.new(0, h * 0.79, 0), color, true)
		drum("PillarRing", 0.9, w * 1.14, at * CFrame.new(0, h * 0.6, 0), tone(color, 1.14))
		if whole then
			block("PillarCap", v3(w * 1.5, 1.8, w * 1.5), at * CFrame.new(0, h + 0.9, 0), tone(color, 1.12), true)
			return
		end
		local spin = roll(0, 6)
		for side = 0, 1 do
			local cut = at * CFrame.new(0, h + w * (0.44 - side * 0.2), 0) * CFrame.Angles(0, spin + side * 2.6, 0)
			slope("PillarBreak", v3(w * 0.6, w * (0.9 - side * 0.4), w * 0.62), cut * CFrame.new(0, 0, 0.3), color)
		end
	end
	-- a wall along X whose top falls in broken courses from `high` at -X to `low`, ivy on its front (-Z)
	local function ruinWall(at: CFrame, length: number, high: number, low: number, thick: number, color: Color3)
		local n = math.max(2, math.round(length / 6.5))
		local w = length / n
		for i = 1, n do
			local share = (i - 1) / (n - 1)
			local h = high + (low - high) * share ^ 0.8 + roll(-0.8, 0.8)
			local x = -length / 2 + (i - 0.5) * w
			block(
				"WallCourse",
				v3(w, h + 1, thick),
				at * CFrame.new(x, h / 2 - 0.5, 0),
				tone(color, roll(0.88, 1.02)),
				true
			)
			local rise = math.min((high - low) / n, 5) * roll(0.6, 1)
			local top = at * CFrame.new(x, h + rise / 2, 0) * CFrame.Angles(0, -math.pi / 2, 0)
			slope("WallBreak", v3(thick * 0.94, rise, w), top, tone(color, 1.1))
		end
		block("WallFoot", v3(length + 1.4, 2.6, thick + 1.8), at * CFrame.new(0, 0.6, 0), tone(color, 0.68), true)
		block(
			"WallString",
			v3(length * 0.62, 0.8, thick + 0.9),
			at * CFrame.new(-length * 0.18, low + 1, 0),
			tone(color, 1.16)
		)
		for i = 1, 2 do
			local x, y = roll(-0.42, 0.1) * length, roll(0.3, 0.7) * high
			rock(
				v3(roll(4, 7), high * 0.6, 1.5),
				at * CFrame.new(x, y, -thick / 2),
				tone(IVY, if i == 1 then 0.8 else 1.05)
			)
		end
	end
	-- uneven slabs round a round floor, so its edge never reads as one clean cut
	local function brokenRim(cx: number, cz: number, radius: number, top: number, n: number, color: Color3)
		for i = 1, n do
			local a = (i + roll(-0.3, 0.3)) / n * 2 * math.pi
			local r = radius + roll(-2, 3)
			local at = CFrame.new(cx + r * math.cos(a), top - 0.35 + roll(-0.1, 0.15), cz + r * math.sin(a))
			local tilt = CFrame.Angles(roll(-0.05, 0.05), -a + roll(-0.4, 0.4), roll(-0.05, 0.05))
			local size, shade = v3(roll(5, 11), 1.3, roll(5, 10)), tone(color, roll(0.78, 1.1))
			if offRoad(Kit, Vector2.new(at.X, at.Z)) > ROUTE + 7 then
				rock(size, at * tilt, shade)
			end
		end
	end
	-- a banner of torn cloth hanging down from `top`
	local function tornBanner(top: CFrame, w: number, h: number, color: Color3)
		block("Cloth", v3(w, h, 0.25), top * CFrame.new(0, -h / 2, 0), color)
		block("Cloth", v3(w * 0.5, h * 0.96, 0.45), top * CFrame.new(-w * 0.12, -h * 0.5, 0), tone(color, 1.16))
		for i, side in { -1, 1 } do
			local tail = top
				* CFrame.new(side * w / 4, -h - w * (0.2 + i * 0.12), 0)
				* CFrame.Angles(math.pi, side * math.pi / 2, 0)
			slope("Cloth", v3(0.25, w * (0.4 + i * 0.24), w / 2), tail, tone(color, 0.82))
		end
		block("ClothRod", v3(w + 1.6, 0.4, 0.5), top, tone(OLD, 0.45))
	end
	-- a matte crystal: a square prism under a point, on the frame of its foot
	local function shard(at: CFrame, w: number, h: number, color: Color3)
		block("Shard", v3(w, h * 0.72, w), at * CFrame.new(0, h * 0.36, 0), color, w >= THICK)
		peak("Shard", at * CFrame.new(0, h * 0.72, 0), w, h * 0.28, tone(color, 1.24), w >= THICK)
	end
	-- a root or horn in `n` pieces that bends by `bend` a piece and thins to `thin` of its first width
	local function limb(
		at: CFrame,
		n: number,
		long: number,
		wide: number,
		thin: number,
		bend: CFrame,
		color: Color3,
		hit: boolean?
	)
		for i = 1, n do
			local w = wide * (1 + (thin - 1) * (i - 1) / math.max(1, n - 1))
			block(
				"Limb",
				v3(w * 0.92, long * 1.1, w * 0.92),
				at * CFrame.new(0, long / 2, 0),
				tone(color, 0.8 + 0.3 * i / n),
				hit
			)
			at = at * CFrame.new(0, long, 0) * bend
		end
	end
	-- one bending length through `points` of the frame `at`, thinning from `wide` to `thin`: a root, a rope, a horn
	local function cord(at: CFrame, points: { Vector3 }, wide: number, thin: number, color: Color3, hit: boolean?)
		for i = 1, #points - 1 do
			local a, b = at * points[i], at * points[i + 1]
			local w = wide + (thin - wide) * (i - 1) / math.max(1, #points - 2)
			local along = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.pi / 2, 0, 0)
			drum("Cord", (b - a).Magnitude + w * 0.5, w, along, tone(color, 0.86 + 0.2 * (i % 2)), hit)
		end
	end
	-- the trap chests look like the good ones do: a barrel lid, iron bands
	local function trapChests()
		for _, chest in site:GetChildren() do
			if chest.Name == "TrapChest" then
				for _, d in chest:GetChildren() do
					if d:IsA("BasePart") then
						smooth(d, if d.Name == "Lid" then rgb(124, 86, 56) else rgb(98, 68, 48))
					end
				end
				local lid = (chest :: any).Lid.CFrame
				drum(
					"ChestLid",
					5.2,
					3.5,
					lid * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
					rgb(124, 86, 56)
				)
				for _, x in { -1.7, 1.7 } do
					drum(
						"ChestBand",
						0.5,
						3.8,
						lid * CFrame.new(x, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
						rgb(58, 54, 58)
					)
					block("ChestBand", v3(0.5, 3, 3.7), lid * CFrame.new(x, -2.1, 0), rgb(58, 54, 58))
				end
				block("ChestLock", v3(1.1, 1.3, 0.4), lid * CFrame.new(0, -0.9, -1.9), rgb(156, 126, 74))
			end
		end
	end

	-- West trap ruin: a round court. Its columns fall in height round the ring like a stair, to half of a great arch.
	local function trapWest()
		local cx, cz = -790, -340
		local top = ground(cx, cz) + 0.4
		replace("^BrokenWall$")
		replace("^BrokenColumn$")
		replace("^Obelisk")
		repaint("^Floor$", rgb(126, 120, 108))
		trapChests()
		brokenRim(cx, cz, 59, top, 22, rgb(140, 132, 116))
		for i, ring in { { 92, 1.12 }, { 62, 0.94 }, { 30, 1.2 } } do
			drum("Paving", 0.16, ring[1], CFrame.new(cx, top + 0.08 * i - 0.04, cz), tone(rgb(138, 130, 114), ring[2]))
		end
		-- the way in is on the hub's side (east); the ring starts tall behind the chests and winds down past it
		for i = 0, 9 do
			local a = math.rad(200 + i * 31)
			local x, z = cx + 43 * math.cos(a), cz + 43 * math.sin(a)
			local h = 27 - i * 2.4
			if offRoad(Kit, Vector2.new(x, z)) > ROUTE + 5 then -- the Cinderhold road cuts through the ring
				local w = 4 + i * 2 % 5 * 0.4
				pillar(CFrame.new(x, foot(x, z, 3) + 0.4, z), h, w, tone(OLD, 1 - 0.02 * i), i == 0 or i == 2)
			end
		end
		-- the arch behind it all: one leg whole, the crown broken off
		local arch = CFrame.new(cx - 51, foot(cx - 51, cz - 2, 8), cz - 2) * CFrame.Angles(0, math.pi / 2 + 0.2, 0)
		for _, side in { -1, 1 } do
			local tall = if side == -1 then 30 else 17
			block("ArchFoot", v3(11, 3, 11), arch * CFrame.new(side * 20, 1, 0), tone(OLD, 0.68), true)
			block("ArchLeg", v3(8, tall, 8), arch * CFrame.new(side * 20, tall / 2, 0), tone(OLD, 0.92), true)
		end
		slope("PillarBreak", v3(7.6, 7, 7.6), arch * CFrame.new(20, 20.4, 0) * CFrame.Angles(0, 0.6, 0), OLD)
		for i = 0, 5 do
			local a = math.rad(7 + 17 * i)
			local at = arch * CFrame.new(-21 * math.cos(a) + 1, 30 + 21 * math.sin(a), 0) * CFrame.Angles(0, 0, -a)
			block("ArchStone", v3(6.4, 7, 7 + i % 2 * 0.3), at, tone(OLD, 0.94 + 0.05 * i))
		end
		rock(v3(5, 20, 8.6), arch * CFrame.new(-21.5, 31, -2), tone(IVY, 0.85), true)
		rock(v3(11, 5, 8), arch * CFrame.new(-8, 51.5, 0), IVY)
		local fallen = arch * CFrame.new(6, 1.4, -11) * CFrame.Angles(0.2, 0.7, 0.1)
		block("ArchStone", v3(5, 5, 6.4), fallen, tone(OLD, 0.84), true)
		block(
			"ArchStone",
			v3(4.6, 4, 5),
			fallen * CFrame.new(-8, 0, 4) * CFrame.Angles(0.5, 0.6, 0),
			tone(OLD, 0.98),
			true
		)
		-- up close: violet stone that has grown through the floor behind the chests
		for _, s in
			{
				{ 0, -14, 3, 13, 0.1 },
				{ -4, -12, 2.2, 8, -0.4 },
				{ 4.4, -13, 2.4, 9.5, 0.42 },
				{ 1.4, -10.6, 1.4, 4.6, 0.5 },
				{ -2, -17, 2, 7, -0.2 },
			}
		do
			local at = CFrame.new(cx + s[1], top - 0.8, cz + s[2]) * CFrame.Angles(-s[5] * 0.5, s[1], -s[5])
			shard(at, s[3], s[4], tone(rgb(118, 96, 152), roll(0.8, 1.1)))
		end
		local heart =
			block("ShardGlow", v3(1.2, 1.2, 1.2), CFrame.new(cx + 0.6, top + 0.8, cz - 11.4), rgb(176, 140, 214))
		Kit.light(heart, rgb(178, 132, 226), 22, 1.4)
		for _, r in { { 26, 30, 5 }, { -30, 26, 6 }, { 2, -46, 4 }, { -24, -40, 5 } } do
			rock(
				v3(r[3] * 2.2, 0.9, r[3] * 1.8),
				CFrame.new(cx + r[1], top + 0.1, cz + r[2]),
				tone(MOSS, roll(0.9, 1.1))
			)
		end
		-- the road lanterns beside the ruin (WorldKitDress) are white: their stone takes the ruin's, the light stays
		local roads: any = workspace
		for _, step in ROADS do
			roads = roads and roads:FindFirstChild(step)
		end
		if roads then
			for _, d in roads:GetDescendants() do -- in OpenWorld, so the owner is the place's own
				if d.Name == "DarkStone" and d.Parent.Name == "BiomeStoneLantern" then
					local at = d.CFrame.Position
					if (v3(at.X, 0, at.Z) - v3(cx, 0, cz)).Magnitude < 100 then
						smooth(d, tone(OLD, 0.9))
					end
				end
			end
		end
	end

	-- East trap ruin: a square keep. Two walls and a split corner tower; a row of piers has toppled into the next.
	local function trapEast()
		local cx, cz = 1000, 333
		local top = ground(cx, cz) + 0.4
		replace("^BrokenWall$")
		replace("^BrokenColumn$")
		replace("^Obelisk")
		repaint("^Floor$", rgb(118, 108, 100))
		trapChests()
		local STONE, TOWER = rgb(158, 142, 124), rgb(205, 185, 161)
		brokenRim(cx, cz, 59, top, 22, tone(STONE, 0.88))
		-- the frame of the keep: -Z looks back to the hub, the walls stand behind the chests
		local keep = CFrame.new(cx, top, cz) * CFrame.Angles(0, math.pi / 2 + 0.2, 0)
		for ix = -2, 2 do
			for iz = -2, 2 do
				if (ix + iz) % 2 == 0 and math.abs(ix) + math.abs(iz) < 4 then
					local at = keep * CFrame.new(ix * 16 + roll(-2, 2), -0.2, iz * 16) * CFrame.Angles(0, roll(0, 6), 0)
					rock(v3(roll(12, 18), 1, roll(11, 15)), at, tone(STONE, roll(0.78, 1.16)))
				end
			end
		end
		ruinWall(keep * CFrame.new(-4, 0, 42), 52, 22, 5, 4.6, STONE)
		ruinWall(keep * CFrame.new(-40, 0, 16) * CFrame.Angles(0, -math.pi / 2, 0), 34, 16, 4, 4.2, tone(STONE, 0.94))
		-- the tower in their corner: battered sides, a split top
		local tower = keep * CFrame.new(-38, -1, 40)
		block("TowerFoot", v3(20, 5, 20), tower * CFrame.new(0, 1.6, 0), tone(TOWER, 0.66), true)
		block("TowerBody", v3(16, 32, 16), tower * CFrame.new(0, 18, 0), tone(TOWER, 0.88), true)
		block("TowerBody", v3(14, 13, 14), tower * CFrame.new(0, 40, 0), TOWER, true)
		block("TowerCourse", v3(17.4, 1.4, 17.4), tower * CFrame.new(0, 34, 0), tone(TOWER, 1.18))
		slope("TowerBreak", v3(13.6, 18, 8), tower * CFrame.new(0, 55, 2.7), tone(TOWER, 1.04), true)
		slope(
			"TowerBreak",
			v3(7, 8, 6),
			tower * CFrame.new(3.4, 50, -4) * CFrame.Angles(0, 2.6, 0),
			tone(TOWER, 0.9),
			true
		)
		for _, side in { -1, 1 } do
			slope("TowerPier", v3(3, 28, 4), tower * CFrame.new(side * 6, 15, -9.6), tone(TOWER, 0.78))
		end
		block("TowerSlit", v3(2.2, 9, 0.6), tower * CFrame.new(0, 21, -8), rgb(58, 48, 50))
		tornBanner(tower * CFrame.new(8.8, 42, -1) * CFrame.Angles(0, -math.pi / 2, 0), 5, 13, CLOTH)
		-- piers that fell one against the next, each worn further down than the one before it
		for i, lean in { 0, 0.3, 0.62, 0.98, 1.45 } do
			local h, base = ({ 17, 14, 12, 9, 7 })[i], keep * CFrame.new(40 - (i - 1) * 0.4, 0, 28 - (i - 1) * 13)
			local pier = base * CFrame.Angles(-lean, 0, 0) * CFrame.new(0, h / 2 - 1 + lean * 1.4, 0)
			local up = pier * CFrame.new(0, h * 0.24, 0) * CFrame.Angles(0, i * 1.3, 0)
			block("Pier", v3(5, h * 0.6, 5), pier * CFrame.new(0, h * -0.2, 0), tone(STONE, 0.78 + 0.05 * i), true)
			rock(v3(5.6, h * 0.62, 5.6), up, tone(STONE, 1.02 + 0.05 * i), true)
			if i < 3 then -- the first has lost its cap: it leans on the foot
				local cap = if i == 1
					then base * CFrame.new(-5.2, 1.6, 1) * CFrame.Angles(0, 0.3, 0.7)
					else pier * CFrame.new(0, h / 2, 0)
				block("PierCap", v3(6.6, 1.8, 6.6), cap, tone(STONE, 1.24), i == 1)
			end
			block("PierFoot", v3(7, 1.6, 7), base * CFrame.new(0, 0.5, 0), tone(STONE, 0.66), true)
		end
		-- up close: red roots have broken through the floor round the chests
		local ROOT = rgb(104, 48, 52)
		for i, r in
			{
				{ -11, 13, 0.4, 5, 3, 4.2, 0.5 },
				{ 12, 14, 2.9, 6, 2.4, 3.2, 0.3 },
				{ -2, 18, 1.6, 6, 3.8, 5.2, 0.46 },
				{ 15, 2, 3.6, 3, 1.8, 3, 0.8 },
			}
		do
			local at = keep * CFrame.new(r[1], -1.6, r[2]) * CFrame.Angles(0, r[3], 0) * CFrame.Angles(0, 0, 0.5)
			limb(at, r[4], r[6], r[5], 0.25, CFrame.Angles(if i % 2 == 1 then 0.3 else -0.25, 0, -r[7]), ROOT)
		end
		local heart = rock(v3(3, 2.4, 3), keep * CFrame.new(1, 0.6, 15), rgb(190, 84, 78))
		Kit.light(heart, rgb(232, 96, 84), 22, 1.4)
		for _, r in { { 24, -20, 5 }, { -22, -26, 6 }, { 8, 34, 5 } } do
			rock(v3(r[3] * 2.2, 0.9, r[3] * 1.8), keep * CFrame.new(r[1], 0.1, r[2]), tone(MOSS, roll(0.85, 1.05)))
		end
	end

	-- Cinder Scar: basalt columns in groups that lean out from the fight; cracks that run crooked and die out
	local function cinderScar()
		local BASALT, CRUST, ASH = rgb(58, 54, 56), rgb(82, 54, 46), rgb(120, 110, 108)
		local f = wild()
		replace("^Spike%d$")
		replace("^Shard%d$")
		repaint("^Arena$", rgb(72, 66, 66))
		repaint("^Altar$", rgb(64, 58, 60))
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2 + 0.2
			local tall = ({ 52, 30, 78, 40, 62, 26, 88, 44 })[i + 1]
			local out = f * CFrame.Angles(0, -a, 0) * CFrame.new(66, 0, 0) -- +X points away from the centre
			local cluster = { { 0, 0, 7, 1 }, { 2.5, 5.4, 5.6, 0.66 }, { 1, -5, 5, 0.46 }, { 6, 1.4, 6, 0.8 } }
			for k = 1, if i % 3 == 1 then 3 else 4 do
				local c = cluster[k]
				local side = if i % 2 == 0 then 1 else -1
				local w, h = c[3] * roll(0.9, 1.15), math.max(tall * c[4], 22)
				local at = seat(out * CFrame.new(c[1], 0, c[2] * side), 4)
					* CFrame.Angles(0, 0, -roll(0.03, 0.09) - 0.02 * i / 7)
					* CFrame.Angles(0, roll(0, 1.5), 0)
				local color = tone(BASALT, 0.84 + 0.12 * k)
				block("Column", v3(w, h, w), at * CFrame.new(0, h / 2, 0), color, true)
				block(
					"Column",
					v3(w * 0.98, h * 0.93, w * 0.98),
					at * CFrame.new(0, h * 0.465, 0) * CFrame.Angles(0, math.pi / 4, 0),
					tone(color, 1.16),
					true
				)
				slope(
					"ColumnBreak",
					v3(w * 0.9, w * roll(0.4, 0.9), w * 0.9),
					at * CFrame.new(0, h + w * 0.2, 0),
					tone(ASH, 0.8)
				)
			end
			local crust = seat(out * CFrame.new(-1, 0, 0), 5) * CFrame.new(0, 1.4, 0)
			block(
				"ColumnFoot",
				v3(12, 3, 10),
				crust * CFrame.Angles(roll(-0.12, 0.12), roll(0, 3), 0.1),
				tone(BASALT, 0.7)
			)
		end
		for i = 1, 5 do
			local a = i * 1.26
			local at = f * CFrame.new(math.cos(a) * 26, 2, math.sin(a) * 26) * CFrame.Angles(0, a, 0)
			-- the burning zone over it stays 3 x 44: the crack keeps to it, thick at its own end and thin at the other
			local flip = if i % 2 == 0 then 1 else -1
			for k = -2, 2 do
				local wide = 3.4 - 0.45 * (k * flip + 2) + roll(-0.2, 0.2)
				local seg = at * CFrame.new((k % 2 - 0.5) * 1.1, 0, k * 8.6) * CFrame.Angles(0, (k % 2 - 0.5) * 0.34, 0)
				block("CrackCrust", v3(wide + 2.2, 0.26, 9.4), seg, CRUST)
				block("CrackGlow", v3(wide, 0.38, 9.2), seg, rgb(168, 74, 30))
				local ember = block("CrackEmber", v3(wide * 0.36, 0.5, 9), seg, rgb(255, 140, 70))
				ember.Material = Enum.Material.Neon -- a rift: thin, and only where it burns
				if k % 2 == 0 then
					local lip = seg * CFrame.new((wide / 2 + 1.6) * (if k == 0 then -1 else 1), 0.1, roll(-3, 3))
					slope(
						"CrackLip",
						v3(2.4, 1.1, 5.4),
						lip * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, roll(-0.4, 0.4), 0),
						tone(BASALT, roll(0.8, 1.3))
					)
				end
			end
			for _, crack in repaint(`^Fissure{i}$`, rgb(168, 74, 30)) do
				alter(crack, { Size = v3(1.2, 0.38, 30), CFrame = at, Transparency = 0 }) -- its sparks still rise from here
				for _, e in crack:GetChildren() do
					if e:IsA("ParticleEmitter") then
						stand(crack)
					end
				end
			end
		end
		-- the floor's four straight sides disappear under crust and boulders
		for side = 0, 3 do
			local edge = f * CFrame.Angles(0, side * math.pi / 2, 0)
			for k = -2, 2 do
				if not (side == 0 and k == 0) then -- the way in stays open
					local at = edge * CFrame.new(k * 24 + roll(-4, 4), 0.4, -60 + roll(-1, 2))
					rock(
						v3(roll(17, 25), 3.6, roll(8, 13)),
						at * CFrame.Angles(0, roll(-0.2, 0.2), 0),
						tone(BASALT, roll(0.85, 1.25))
					)
				end
			end
		end
		-- old ash in pale sheets between the cracks: the floor's light value
		for _, p in
			{ { 46, 0, 40, 0 }, { 6, 47, 42, 1.57 }, { -46, 0, 44, 0 }, { -8, -45, 34, 1.57 }, { 42, -45, 30, 1.57 } }
		do
			local at = f * CFrame.new(p[1], 1.9, p[2]) * CFrame.Angles(0, p[4] + roll(-0.1, 0.1), 0)
			rock(v3(p[3] * 0.6, 0.7, p[3]), at, tone(rgb(132, 121, 119), roll(0.92, 1.08)))
		end
		-- the altar: horns at its corners, an ember line round its foot
		for i = 0, 3 do
			local horn = f * CFrame.Angles(0, math.pi / 4 + i * math.pi / 2, 0) * CFrame.new(0, 1.6, -10.4)
			limb(horn * CFrame.Angles(0.34, 0, 0), 4, 3.7, 2.8, 0.25, CFrame.Angles(-0.36, 0, 0), tone(BASALT, 1.2))
		end
		block("AltarStep", v3(18, 1.6, 18), f * CFrame.new(0, 2.6, 0), rgb(150, 138, 132), true)
		block("AltarTop", v3(15, 0.8, 15), f * CFrame.new(0, 6.7, 0), rgb(190, 176, 166))
		-- the beacon burnt as an orange cube: it keeps its fire (Hearth) and light, in a bowl with two tongues of flame
		for _, cube in pieces("^BeaconFlame$") do
			alter(cube, { Transparency = 1 })
			local fire = CFrame.new(cube.CFrame.Position)
			block("BeaconBowl", v3(4.2, 1, 4.2), fire * CFrame.new(0, -1, 0), tone(BASALT, 0.8))
			block(
				"BeaconBowl",
				v3(3.2, 1, 3.2),
				fire * CFrame.new(0, -1.7, 0) * CFrame.Angles(0, 0.78, 0),
				tone(BASALT, 1.1)
			)
			for k, size in { v3(1.2, 3, 1.5), v3(1, 2.1, 1.2) } do
				local lick = fire * CFrame.Angles(0, k * 2.4, 0) * CFrame.new(0, size.Y / 2 - 0.6, 0.35)
				local tongue =
					slope("BeaconTongue", size, lick, if k == 1 then rgb(255, 150, 64) else rgb(255, 196, 104))
				tongue.Material = Enum.Material.Neon -- a flame
			end
		end
	end

	-- Barrow Camp: a henge of leaning stones, two pairs still carrying their lintels; a grass barrow under one tall
	-- stone that splits into two horns
	local function barrow()
		local MENHIR, TURF = rgb(116, 118, 122), rgb(122, 146, 84)
		local f = wild()
		replace("^Stone%d+$")
		replace("^KingStone$")
		replace("^Tent%d$")
		repaint("^Mound$", TURF)
		repaint("^MoundDoor$", rgb(44, 42, 50))
		repaint("^DoorPost", tone(MENHIR, 0.86))
		repaint("^DoorLintel$", tone(MENHIR, 1.08))
		repaint("^RackPost", rgb(96, 72, 54))
		repaint("^RackBar", rgb(112, 84, 60))
		repaint("^Hide%d$", rgb(176, 140, 106))
		local capped = { [7] = true, [8] = true, [10] = true, [11] = true } -- the pairs left and right of the way in
		for i = 0, 11 do
			if i ~= 3 then
				local a = i / 12 * math.pi * 2
				local out = f * CFrame.Angles(0, -a, 0) * CFrame.new(44, 0, 0) -- +X points away from the fire
				local w, thick, h = 6 * roll(0.9, 1.15), 4 * roll(0.9, 1.2), if capped[i] then 25 else 17 + (i * 5) % 11
				local lean = if capped[i] then 0 else roll(-0.03, 0.03) * 17 / h -- one that leans more can be climbed
				local at = seat(out, 3) * CFrame.Angles(lean * 0.6, 0, lean)
				local color = tone(MENHIR, roll(0.82, 1.06) * (if capped[i] then 1.62 else 1)) -- the way in is lighter
				block("Menhir", v3(thick, h * 0.62, w), at * CFrame.new(0, h * 0.31, 0), tone(color, 0.9), true)
				block("Menhir", v3(thick * 0.88, h * 0.44, w * 0.86), at * CFrame.new(0.1, h * 0.78, 0.2), color, true)
				if not capped[i] then
					local cut = at
						* CFrame.new(0.1, h + w * 0.2, 0.2)
						* CFrame.Angles(0, if i % 2 == 0 then 0 else math.pi, 0)
					slope("MenhirTop", v3(thick * 0.84, w * 0.46, w * 0.82), cut, tone(color, 1.14))
				end
				if i % 2 == 0 then -- every second one is overgrown
					rock(v3(thick * 2.1, 3.2, w * 1.5), at * CFrame.new(0, 0.7, 0), tone(MOSS, roll(0.8, 1)))
					slope(
						"MenhirMoss",
						v3(w * 0.7, h * 0.34, 0.5),
						at * CFrame.new(-thick / 2 - 0.2, h * 0.22, 0) * CFrame.Angles(0, math.pi / 2, 0),
						tone(MOSS, 1.05)
					)
				end
			end
		end
		for _, i in { 7.5, 10.5 } do
			local out = f * CFrame.Angles(0, -i / 12 * math.pi * 2, 0) * CFrame.new(42.5, 0, 0)
			local at = seat(out, 12) * CFrame.new(0, 26.4, 0) * CFrame.Angles(0.02, 0, 0)
			block("HengeLintel", v3(5.4, 3.6, 29), at, tone(MENHIR, 1.62), true)
			block("HengeLintel", v3(5.8, 1, 27), at * CFrame.new(0, 2, 0), tone(MENHIR, 1.8))
			tornBanner(at * CFrame.new(-2.9, -0.6, roll(-3, 3)) * CFrame.Angles(0, math.pi / 2, 0), 3.4, 8, CLOTH)
		end
		-- the barrow: grass over it all, a kerb of stones, the passage walls running out from its door
		-- the mound's top is out of every boss's reach, so nobody may walk up: the kerb stones stand upright all round it,
		-- higher than a jump, and close to the old mound's own wall at the back; all the turf behind them is solid
		for _, t in
			{
				{ 0, 25, 64, 48, 24, 25, 0, 1 },
				{ 0, 30, 76, 54, 16, 40, 0, 1.12 },
				{ -22, 6, 71, 27, 54, 36, 0.3, 0.86 },
				{ 22, 5, 70.5, 28, 56, 36, -0.3, 0.92 },
				{ -15, 13, 58.5, 22, 26, 13, 0.25, 0.94 },
				{ 14, 10, 59, 24, 22, 12, -0.2, 1.04 },
				{ -30, 1, 72, 23, 28, 32, 0.4, 0.78 },
				{ 30, 1, 73, 23, 26, 33, -0.35, 0.84 },
			}
		do
			local at = f * CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0)
			rock(v3(t[4], t[5], t[6]), at, tone(TURF, t[8]), true)
		end
		-- grass runs down to the door
		slope("MoundBank", v3(37, 14, 9), f * CFrame.new(0, 23, 50.6), TURF, true)
		-- a face of laid stone round the door, stepping down to both sides
		for k = 0, 7 do
			local x = (k - 3.5) * 4.9
			for layer = 0, 2 do
				if layer * 6 < 19 - math.abs(k - 3.5) * 3.4 and (math.abs(x) > 6 or layer == 2) then
					local at = f * CFrame.new(x + layer * 0.8, layer * 6 + 2, 54.6 + roll(-0.3, 0.3))
					block("BarrowFace", v3(4.8, 6, 2.6), at, tone(MENHIR, roll(0.84, 1.16)))
				end
			end
		end
		for _, side in { -1, 1 } do
			for k = 0, 2 do
				local at = f * CFrame.new(side * (9.6 + k * 1.6), 0, 51 - k * 4.4) * CFrame.Angles(0, -side * 0.34, 0)
				block(
					"PassageStone",
					v3(2.6, 9 - k * 2.4, 4.6), -- no step up to the DoorCap
					at * CFrame.new(0, 3.4 - k * 1.2, 0),
					tone(MENHIR, 0.8 + 0.13 * k),
					true
				)
			end
			local kerb = { v3(13, 0, 52), v3(33, 0, 54), v3(43, 0, 65), v3(44, 0, 79), v3(36, 0, 89), v3(14, 0, 86) }
			for k = 2, #kerb do
				local from, to = kerb[k - 1], kerb[k]
				local n = math.ceil((to - from).Magnitude / 7.4)
				for i = 1, n do
					local p, along = from:Lerp(to, (i - 0.5) / n), to - from
					local high = roll(10, 13)
					block(
						"Kerb",
						v3(along.Magnitude / n + 0.7, high + 3, 2.6 + i % 2 + roll(-0.1, 0.1)), -- no two faces in one plane
						f
							* CFrame.new(side * p.X, high / 2 - 1.5, p.Z)
							* CFrame.Angles(0, -side * math.atan2(along.Z, along.X) + roll(-0.03, 0.03), 0),
						tone(MENHIR, roll(0.8, 1.1)),
						true
					)
				end
			end
		end
		block(
			"DoorCap",
			v3(18, 3.4, 6.4),
			f * CFrame.new(0, 14.4, 53.2) * CFrame.Angles(0, 0, 0.05),
			tone(MENHIR, 0.92),
			true
		)
		rock(v3(20, 6, 8), f * CFrame.new(0, 17.6, 55), tone(TURF, 1.1), true)
		-- the horned stone: one shaft, split from a third of the way up
		local king = f * CFrame.new(0, 24, 78)
		block(
			"KingStone",
			v3(17, 14, 13),
			king * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0.2, 0),
			tone(MENHIR, 0.62),
			true
		)
		block("KingStone", v3(14, 24, 10.6), king * CFrame.new(0, 17, 0), tone(MENHIR, 0.74), true)
		block("KingStone", v3(12.6, 18, 9.4), king * CFrame.new(0, 36, 0), tone(MENHIR, 0.86), true)
		for _, horn in { { -1, 12.4 }, { 1, 9 } } do -- one horn is shorter: its end broke off
			local side = horn[1]
			local at = king * CFrame.new(side * 3.4, 42, 0) * CFrame.Angles(0, 0, -side * 0.62)
			limb(at, 5, horn[2], 8.6, 0.3, CFrame.Angles(0, 0, side * 0.24), tone(MENHIR, 1), true)
		end
		block("KingBand", v3(13.4, 1.6, 10.2), king * CFrame.new(0, 34, 0), CLOTH)
		block("KingBand", v3(13.2, 1, 10), king * CFrame.new(0, 31.4, 0), tone(CLOTH, 0.8))
		for k = -1, 1 do
			tornBanner(king * CFrame.new(k * 4, 33, -5.3), 2.6, 9 + (k * k) * 4, tone(CLOTH, 1 + 0.1 * k))
		end
		for k = 0, 2 do -- the old cut signs on its face
			block(
				"KingSign",
				v3(4.6 - k, 0.9, 0.5),
				king * CFrame.new(0, 12 + k * 3.4, -4.8) * CFrame.Angles(0, 0, 0.5 - k * 0.5),
				rgb(58, 58, 66)
			)
		end
		-- the hunters: three tents that differ, seats and a ring of stones round the fire
		for i = 1, 3 do
			local a = 2.2 + i * 0.5
			local at = seat(f * CFrame.new(math.cos(a) * 26, 0, math.sin(a) * 26), 4)
				* CFrame.Angles(0, a + math.pi / 2 + roll(-0.2, 0.2), 0)
			local cloth = ({ rgb(188, 158, 116), rgb(150, 92, 72), rgb(172, 146, 112) })[i]
			for _, p in piece("Tent_A", at, 0.92 + 0.12 * (i % 2), { Canvas = cloth, Wood = rgb(98, 72, 54) }, true) do
				p.CanCollide = p.Name == "Tent_A_Canvas" -- its poles reach over what a boss steps onto: a perch
			end
		end
		local fire = f * CFrame.new(6, 0, 6)
		for k = 0, 8 do
			local at = fire * CFrame.Angles(0, k * 0.7, 0) * CFrame.new(3.6 + (k % 2) * 0.4, 0.5, 0)
			block(
				"FireStone",
				v3(1.8, 1.7, 2.2),
				at * CFrame.Angles(0, roll(-0.3, 0.3), 0),
				tone(MENHIR, 0.7 + 0.1 * (k % 4))
			)
		end
		for _, seatAt in { { 9, 0, 0.1 }, { -1, 9, 1.7 }, { -5, -8, 2.6 } } do
			local at = fire * CFrame.new(seatAt[1], 0.9, seatAt[2]) * CFrame.Angles(0, seatAt[3], 0)
			drum("LogSeat", 7, 1.9, at * CFrame.Angles(math.pi / 2, 0, 0), rgb(104, 76, 56))
		end
		for k = 0, 7 do -- trodden earth and moss, so the floor is not one green
			local at = f * CFrame.Angles(0, k * 2.4, 0) * CFrame.new(9 + k * 3.6, 0, 0)
			local w = roll(8, 15)
			rock(
				v3(w, 0.8, w * 0.7),
				seat(at, 3) * CFrame.new(0, 0.55, 0),
				tone(if k < 5 then rgb(140, 116, 84) else MOSS, roll(0.9, 1.1))
			)
		end
	end

	-- Ashen Ossuary: a horned dragon on its back, its ribs curving in over the way through it
	local function ossuary()
		local BONE, SHADE = rgb(196, 182, 154), rgb(152, 136, 118)
		local f = wild()
		replace("^Rib%d%-?%d$")
		replace("^Vertebra%d$")
		replace("^Spine%d$")
		replace("^Skull$")
		replace("^Tooth")
		for i = 0, 9 do
			local z = -54 + i * 12
			local size = 0.7 + 0.5 * math.sin((i + 0.6) / 10 * math.pi)
			local top = 4 + math.sin(i / 9 * math.pi) * 3
			local at = seat(f * CFrame.new(roll(-0.8, 0.8), 0, z), 5)
				* CFrame.Angles(roll(-0.05, 0.05), roll(-0.08, 0.08), roll(-0.06, 0.06))
			if i ~= 4 then -- the chest stands in this gap
				drum(
					"Vertebra",
					7,
					8 * size,
					at * CFrame.new(0, top - 3, 0) * CFrame.Angles(math.pi / 2, 0, 0),
					SHADE,
					true
				)
				drum(
					"Vertebra",
					4.4,
					9 * size,
					at * CFrame.new(0, top - 2.7, 0) * CFrame.Angles(math.pi / 2, 0, 0),
					BONE,
					true
				)
				slope("VertebraFin", v3(2, 8.5 * size, 6), at * CFrame.new(0, top + 3.4 * size, 0.6), tone(BONE, 1.08))
				for _, side in { -1, 1 } do
					local wing = at
						* CFrame.new(side * 5.6 * size, top - 3.4, 0)
						* CFrame.Angles(0, side * math.pi / 2, 0)
						* CFrame.Angles(math.pi, 0, 0)
					slope("VertebraWing", v3(3.6, 3, 5 * size), wing, tone(SHADE, 1.1))
				end
			end
			if i >= 2 and i <= 8 then
				for _, side in { -1, 1 } do
					local whole = not ((i == 4 and side == 1) or (i == 7 and side == -1))
					local h = (40 + math.sin(i / 9 * math.pi) * 24) * roll(0.92, 1.06)
					local foot2 = seat(f * CFrame.new(side * 21, 0, z + roll(-1, 1)), 3)
						* CFrame.Angles(roll(-0.12, 0.05), 0, -side * 0.34)
					limb(
						foot2 * CFrame.new(0, -1.5, 0),
						if whole then 6 else 3,
						h / 5.2,
						4.8,
						if whole then 0.3 else 0.72,
						CFrame.Angles(0, 0, side * 0.25),
						BONE,
						true
					)
					if (i + side) % 4 == 1 then
						rock(v3(10, 3.4, 9), foot2 * CFrame.new(0, 0.6, 0), rgb(134, 124, 118))
					end
				end
			end
		end
		-- the skull: brow, snout, open jaw, and the horns that show from the road
		local skull = seat(f * CFrame.new(0, 0, -68), 7) * CFrame.Angles(0, 0, 0.05)
		rock(v3(23, 17, 22), skull * CFrame.new(0, 9, 2), BONE, true)
		block(
			"SkullSnout",
			v3(12, 5, 20),
			skull * CFrame.new(0, 8, -14) * CFrame.Angles(-0.1, 0, 0),
			tone(BONE, 0.94),
			true
		)
		slope(
			"SkullSnout",
			v3(11, 5, 19),
			skull * CFrame.new(0, 12.6, -13) * CFrame.Angles(-0.1, 0, 0),
			tone(BONE, 1.1),
			true
		)
		slope( -- the snout runs out to a beak
			"SkullBeak",
			v3(9.6, 6.4, 8),
			skull * CFrame.new(0, 7.6, -27) * CFrame.Angles(-0.1, 0, 0),
			tone(BONE, 1.02),
			true
		)
		block(
			"SkullRidge",
			v3(2.4, 2, 22),
			skull * CFrame.new(0, 15.4, -9) * CFrame.Angles(-0.3, 0, 0),
			tone(BONE, 1.15)
		)
		block("SkullJaw", v3(11, 2.6, 24), skull * CFrame.new(0, 1.4, -11) * CFrame.Angles(0.05, 0, 0), SHADE, true)
		for _, side in { -1, 1 } do
			local eye = skull * CFrame.new(side * 9.2, 11, -5.4) * CFrame.Angles(0, side * 0.5, side * 0.2)
			rock(v3(3.4, 5.2, 6), eye, rgb(52, 46, 50))
			slope(
				"SkullBrow",
				v3(5, 3.4, 9),
				eye * CFrame.new(0, 3.6, 0.6) * CFrame.Angles(-0.2, 0, 0),
				tone(BONE, 1.08)
			)
			block("SkullNostril", v3(1, 1.6, 2.6), skull * CFrame.new(side * 5.7, 9.8, -21), rgb(62, 54, 56))
			local horn = skull * CFrame.new(side * 7.6, 14, 7) * CFrame.Angles(0.95, 0, side * -0.34)
			limb(horn, 7, 7.4, 6, 0.16, CFrame.Angles(-0.2, 0, side * -0.05), tone(SHADE, 0.92), true)
			limb(
				skull * CFrame.new(side * 10, 7, 6) * CFrame.Angles(0.9, 0, side * -0.8),
				4,
				4.4,
				3.4,
				0.24,
				CFrame.Angles(-0.25, 0, 0),
				SHADE
			)
			for k = 0, 4 do
				local long = if k == 0 then 6.4 else roll(3, 4.4)
				local tooth = skull
					* CFrame.new(side * 5.1, 6.4 - long / 2, -22.4 + k * 4.2)
					* CFrame.Angles(math.pi, 0, 0)
				slope("Tooth", v3(1.3, long, 1.9), tooth, tone(BONE, 1.12))
			end
		end
		-- ash blown up against it, loose bones
		for k = 0, 9 do
			local side = if k % 2 == 0 then 1 else -1
			local at = seat(f * CFrame.new(side * roll(17, 30), 0, -70 + k * 14.4), 5)
			rock(
				v3(roll(12, 22), roll(2, 4), roll(9, 15)),
				at * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, roll(0, 3), 0),
				tone(rgb(128, 118, 114), roll(0.84, 1.12))
			)
			if k % 3 == 0 then
				local bone = at * CFrame.new(-side * 5, 1.4, 3) * CFrame.Angles(math.pi / 2, 0, roll(0, 3))
				drum("LooseBone", 7, 1.2, bone, tone(BONE, 0.92))
				block("LooseBone", v3(2.1, 1.4, 1.7), bone * CFrame.new(0, 3.5, 0), tone(BONE, 1.05))
				block("LooseBone", v3(2.1, 1.4, 1.7), bone * CFrame.new(0, -3.5, 0), tone(BONE, 1.05))
			end
		end
	end

	-- Wyvern Roost: four crags of stacked hewn rock, the tallest flaring out under a ragged nest with its eggs
	local function roost()
		local CRAG = rgb(134, 116, 104)
		local f = wild()
		replace("^Spire")
		replace("^Twig%d$")
		repaint("^Nest$", rgb(92, 72, 56))
		repaint("^Bone%d$", rgb(210, 200, 178))
		-- the great spire: wide at the foot, stepping from side to side, leaning away from the updraft at (-26, -10)
		local spire = seat(f, 24)
		local rise = (f.Position.Y + 270 - spire.Position.Y) / 8
		for k = 1, 8 do
			local share = (k - 1) / 7
			local w = 60 * (1 - 0.58 * share) * roll(0.95, 1.05)
			local away, step = 15 * (1 - share), if k > 6 then 0 elseif k % 2 == 0 then 5 else -5
			local at = spire
				* CFrame.new(0.93 * away - 0.36 * step, rise * (k - 0.5), 0.36 * away + 0.93 * step)
				* CFrame.Angles(roll(-0.05, 0.05), 1 + k * 1.9, roll(-0.05, 0.05))
			local color = tone(CRAG, (0.74 + 0.36 * share) * (if k % 2 == 0 then 1.06 else 0.94))
			rock(v3(w, rise * (if k == 8 then 1 else 1.9), w * 0.94), at, color, true) -- no peak through the nest
		end
		-- ribs up its lower half: x, z, height, width
		for i, r in { { 37, -15, 118, 20 }, { 23, -27, 92, 18 }, { 46, 9, 104, 20 }, { 0, 34, 126, 20 } } do
			local at = spire * CFrame.new(r[1], r[3] * 0.4, r[2]) * CFrame.Angles(0, i * 1.3, 0)
			rock(v3(r[4], r[3], r[4] * 0.8), at, tone(CRAG, 0.78 + 0.1 * (i % 3)), true)
		end
		-- the lesser crags: foot x, z, width at the foot, height, rocks
		for i, s in { { 27, 15, 32, 164, 5 }, { -23, 20, 26, 112, 4 }, { 10, -28, 24, 84, 3 } } do
			local base = seat(f * CFrame.new(s[1], 0, s[2]), s[3] * 0.4)
			local tall = f.Position.Y + s[4] - base.Position.Y
			for k = 1, s[5] do
				local share = (k - 1) / (s[5] - 1)
				local w = s[3] * (1 - 0.42 * share)
				local long = tall / s[5]
				local at = base
					* CFrame.new(roll(-1.4, 1.4), long * (k - 0.5), roll(-1.4, 1.4))
					* CFrame.Angles(roll(-0.05, 0.05), i + k * 1.9, 0)
				rock(
					v3(w, long * 1.5, w * 0.94),
					at,
					tone(CRAG, (0.74 + 0.36 * share) * (if k % 2 == 0 then 1.06 else 0.94)),
					true
				)
				if k < s[5] and (i + k) % 3 ~= 0 then -- a lit ledge where the next rock steps back
					local ledge = base
						* CFrame.new(0, long * (k + 0.06), 0)
						* CFrame.Angles(0, i * 2 + k, 0)
						* CFrame.new(w * 0.32, 0, 0)
					rock(v3(w * 0.5, 4.6, w * 0.7), ledge, tone(rgb(158, 142, 120), roll(0.95, 1.12)))
				end
			end
		end
		local top = f * CFrame.new(0, 271, 0)
		rock(v3(36, 26, 36), top * CFrame.new(0, -13.4, 0), tone(CRAG, 1.02), true)
		for i = 0, 23 do -- two rings of branches, each thrown its own way
			local ring, a = i % 2, i / 24 * 2 * math.pi
			local at = top * CFrame.Angles(0, -a, 0) * CFrame.new(18.4 + ring * 2.4, 0.4 + ring * 1.9, 0)
			local lie = CFrame.Angles(math.pi / 2 + roll(-0.36, 0.36), 0, roll(-0.4, 0.4))
			local wide = roll(1.1, 1.9)
			block("NestBranch", v3(wide, roll(14, 21), wide), at * lie, tone(rgb(116, 90, 66), roll(0.72, 1.16)))
		end
		for i = 0, 7 do -- and the ones that stick out over the edge
			local at = top * CFrame.Angles(0, i * 0.8 + roll(-0.2, 0.2), 0) * CFrame.new(23, 1.6, 0)
			block(
				"NestBranch",
				v3(1, roll(9, 15), 1),
				at * CFrame.Angles(0, 0, -math.pi / 2 + roll(0.1, 0.5)),
				rgb(82, 64, 52)
			)
		end
		for k, e in { { -8, -7, 5.4, 0.16 }, { -12.4, -3, 4.8, -0.3 }, { -6.4, -12.4, 4.4, 0.4 } } do
			local egg = top * CFrame.new(e[1], e[3] * 0.6, e[2]) * CFrame.Angles(e[4], 0, e[4])
			local shell = Instance.new("Part")
			shell.Shape, shell.Size = Enum.PartType.Ball, v3(e[3], e[3], e[3])
			paint(shell, "Egg", egg, tone(rgb(166, 178, 196), 0.84 + 0.08 * k))
			drum("EggBand", 0.5, e[3] * 1.02, egg, rgb(116, 104, 140))
		end
		-- at the foot: a gate of two fallen crags on the hub's side, claw marks on the great spire
		for _, side in { -1, 1 } do
			local at = seat(f * CFrame.new(side * 21, 0, -62), 6) * CFrame.Angles(0, side * 0.3, side * 0.2)
			rock(v3(15, 46, 13), at * CFrame.new(0, 14, 0), tone(CRAG, if side == 1 then 0.8 else 0.92), true)
			rock(v3(24, 9, 20), at * CFrame.new(side * 3, 1, 0), tone(CRAG, 0.68), true)
		end
		local keystone = seat(f * CFrame.new(0, 0, -62), 6)
		rock(v3(32, 11, 12), keystone * CFrame.new(1, 35, 0) * CFrame.Angles(0, 0, 0.16), tone(CRAG, 1.06), true)
		for k = -1, 1 do
			local mark = f * CFrame.new(k * 3.4 - 4, 38 - math.abs(k) * 4, -17) * CFrame.Angles(0.06, 0, -0.3)
			block("ClawMark", v3(1.1, 22 - math.abs(k) * 5, 6), mark, rgb(66, 54, 54))
		end
	end

	-- Hollowroot Undercroft: a pointed doorway in three orders under a broken gable, held in the fist of a great root
	local function undercroft()
		local STONE, ROOT = rgb(142, 136, 124), rgb(98, 78, 62)
		local f = wild()
		replace("^ArchTip$")
		replace("^Pinnacle")
		replace("^Band$")
		repaint("^Facade$", tone(STONE, 0.78))
		repaint("^Buttress", tone(STONE, 0.9))
		repaint("^DoorDark$", rgb(40, 36, 46))
		repaint("^Threshold$", tone(STONE, 0.94))
		repaint("^Stair$", tone(STONE, 1.08))
		repaint("^Banner", CLOTH)
		-- the doorway: its spring at 18, its point at 34
		for order = 0, 2 do
			local x, out = 8.6 + order * 2.1, -4.6 - (2 - order) * 0.2 - order * 0.9
			local color = tone(STONE, 0.86 + 0.14 * order)
			for _, side in { -1, 1 } do
				drum("DoorShaft", 18, 1.9, f * CFrame.new(side * x, 9, out), color)
				block("DoorCapital", v3(2.6, 1.3, 2.4), f * CFrame.new(side * x, 18.4, out), tone(STONE, 1.2))
				local from = v3(side * x, 19, out)
				for k = 1, 4 do -- a two-centred arch: each side is an arc about the other side's foot
					local a = k / 4 * math.rad(60)
					local to = v3(side * (2 * x * math.cos(a) - x), 19 + 2 * x * math.sin(a), out)
					local mid = (from + to) / 2
					local at = f * CFrame.new(mid) * CFrame.Angles(0, 0, math.atan2(to.Y - from.Y, to.X - from.X))
					block("DoorArch", v3((to - from).Magnitude + 0.7, 2, 1.9), at, tone(color, 0.96 + 0.03 * k))
					from = to
				end
			end
		end
		slope(
			"DoorPoint",
			v3(1.2, 16, 8.8),
			f * CFrame.new(-4.4, 26.2, -4.7) * CFrame.Angles(0, math.pi / 2, 0),
			rgb(40, 36, 46)
		)
		slope(
			"DoorPoint",
			v3(1.2, 16, 8.8),
			f * CFrame.new(4.4, 26.2, -4.7) * CFrame.Angles(0, -math.pi / 2, 0),
			rgb(40, 36, 46)
		)
		-- the gable: one side whole, the other broken in steps
		slope(
			"Gable",
			v3(7, 26, 26),
			f * CFrame.new(-13, 53, 0) * CFrame.Angles(0, math.pi / 2, 0),
			tone(STONE, 0.86),
			true
		)
		for k = 0, 3 do
			local h = 21 - k * 5.6 + roll(-1, 1)
			block(
				"Gable",
				v3(6.4, h, 6.6),
				f * CFrame.new(3.2 + k * 6.3, 40 + h / 2, 0),
				tone(STONE, 0.8 + 0.06 * k),
				true
			)
		end
		block("GableCourse", v3(53, 1.8, 9.4), f * CFrame.new(0, 40.4, 0), tone(STONE, 1.14))
		drum("GableEye", 0.8, 9, f * CFrame.new(-5, 48, -3.4) * CFrame.Angles(math.pi / 2, 0, 0), tone(STONE, 1.16))
		drum("GableEye", 0.9, 6.6, f * CFrame.new(-5, 48, -3.6) * CFrame.Angles(math.pi / 2, 0, 0), rgb(48, 44, 56))
		for _, side in { -1, 1 } do
			local tower = f * CFrame.new(side * 30, 0, 0)
			for k, y in { 20, 38 } do
				block("ButtressCourse", v3(11.2, 1.4, 13.2), tower * CFrame.new(0, y, 0), tone(STONE, 1.16))
				slope("ButtressStep", v3(8 - k, 7, 4), tower * CFrame.new(0, y - 6, -7.8), tone(STONE, 1.02 + 0.04 * k))
			end
			if side == -1 then
				peak("Pinnacle", tower * CFrame.new(0, 54, 0), 11, 26, rgb(88, 86, 98))
			else
				slope("PinnacleBreak", v3(10, 9, 12), tower * CFrame.new(0, 58.4, 0), tone(STONE, 1.04))
			end
		end
		-- the root: it comes over the gable from the slope behind and closes five fingers on the front
		local wrist = f * CFrame.new(12, 60, 16)
		rock(v3(34, 24, 30), wrist * CFrame.new(0, -4, 6), tone(ROOT, 0.8), true)
		for i, r in
			{ { 29, 36, 30, 7.4 }, { 20, 24, 14.6, 6.2 }, { 11, 9, 17, 5.4 }, { 0, -8, -19, 5.6 }, { 34, 42, 41, 6.4 } }
		do
			local low = foot((f * v3(r[3], 0, -15)).X, (f * v3(r[3], 0, -15)).Z, 2) - f.Position.Y - 1
			cord(f, {
				v3(r[1] * 0.6 + 6, 58, 18),
				v3(r[1], 67 - 4 * (i % 2), 5),
				v3((r[1] + r[2]) / 2, 60 - 3 * i, -6),
				v3(r[2], 40 + 2 * i, -9),
				v3((r[2] + r[3]) / 2 + roll(-2, 2), 24, -10 - roll(0, 2)),
				v3(r[3], 9, -11),
				v3(r[3] + roll(-3, 3), low, -16),
			}, r[4], r[4] * 0.45, tone(ROOT, 0.9 + 0.07 * i), true)
		end
		for _, m in { { -20, 41, 16 }, { 9, 66, 14 }, { 30, 55, 12 }, { -30, 20.8, 9 } } do
			rock(v3(m[3], 4.4, 9), f * CFrame.new(m[1], m[2], 0), tone(IVY, roll(0.8, 1)), true)
		end
		for _, side in { -1, 1 } do
			for k = 0, 3 do
				local at = seat(f * CFrame.new(side * (17 + k * 9), 0, -14 - k * 4), 4)
					* CFrame.Angles(0, roll(0, 3), 0)
				rock(
					v3(roll(8, 13), roll(5, 8), roll(7, 11)),
					at * CFrame.new(0, 1.2, 0),
					tone(if k % 2 == 0 then MOSS else STONE, roll(0.75, 0.95)),
					true
				)
			end
		end
	end

	-- Falls: water in painted streaks that leaps from its lip and runs down the rock, in place of one glass pane ----
	local FOAM, PALE, DEEP, CLIFF = rgb(222, 234, 238), rgb(150, 200, 226), rgb(98, 156, 194), rgb(112, 116, 128)
	-- `lipAt` is the middle of the lip, -Z the way the water leaves; `height(x, s)` is the water's height `s` along it
	local function streaks(lipAt: CFrame, wide: number, long: number, steps: number, height: (number, number) -> number)
		-- how far out the water is after a share of its way: a tall fall drops nearly straight, so equal steps outward would
		-- leave its lower part in one long pane. There the steps follow the length of the fall itself.
		local tall = steps > 8
		local up = lipAt.LookVector + Vector3.yAxis -- keeps the wide face outward where the water drops straight down
		local way = { 0 }
		for i = 1, 60 do
			local drop = height(0, long * i / 60) - height(0, long * (i - 1) / 60)
			way[i + 1] = way[i] + math.sqrt((long / 60) ^ 2 + drop * drop)
		end
		local function along(share: number): number
			if not tall then
				return long * share ^ 0.8
			end
			local want, i = math.clamp(share, 0, 1) * way[61], 1
			while i < 60 and way[i + 1] < want do
				i += 1
			end
			return long / 60 * (i - 1 + (want - way[i]) / (way[i + 1] - way[i]))
		end
		-- the body: five strands of unlike width; the outer two wander, so the fall has no ruled edge, but never so far
		-- out that a gap opens beside them
		for c, strand in { { -0.4, 0.24 }, { -0.21, 0.2 }, { 0.02, 0.32 }, { 0.24, 0.18 }, { 0.41, 0.22 } } do
			local side = if c == 1 then -1 elseif c == 5 then 1 else 0
			local proud = c % 2 * 0.5
			local function at(share: number): Vector3
				local x, s =
					strand[1] * wide + side * roll(-2.5, 1) + (if tall then roll(-1.4, 1.4) else 0), along(share)
				return lipAt * v3(x * (0.86 + 0.26 * share), height(x, s) + proud, -s - proud)
			end
			local from = at(0)
			local grain: number? = nil -- one tone a strand, so it reads as one ribbon that darkens downward
			for k = 1, steps do
				local to = at(if k == steps then 1 else (k + roll(-0.3, 0.3)) / steps)
				local fat = (if tall then 1.2 else 0.3) + k % 2 * 0.1 -- one width; the odd tenth stops the overlaps flickering
				local size = v3(strand[2] * wide + fat, 1.2 + fat, (to - from).Magnitude + 1.4)
				local drawn = if tall then roll(-0.16, 0.12) else 0 -- drawn each pane: later pieces keep their rolls
				grain = grain or drawn
				local shade = 1.1 - 0.16 * k / steps + grain :: number
				local color = tone(if c % 2 == 0 then PALE else DEEP, shade)
				block("Water", size, CFrame.lookAt((from + to) / 2, to, up), color)
				from = to
			end
		end
		-- the foam: short runs that begin and end where they like
		for i = 0, if tall then 7 else 9 do
			local x = ((i * 3 % 10) / 9 - 0.5) * wide * 0.94
			local share = (if tall then 0.115 else 0.076) * i + roll(0, 0.05)
			local from: Vector3? = nil
			for k = 0, 2 do
				local s = along(share + k * (if tall then 0.055 else 0.11))
				local sway, out = if tall then 1.5 else 0.6, if tall then 1.8 else 1.1 -- in front of the thickest pane
				local to = lipAt * v3(x * (0.86 + 0.26 * share) + k * roll(-sway, sway), height(x, s) + out, -s - out)
				if from then
					local w = wide * roll(0.05, 0.09) * (if k == 2 then 0.55 else 1) + 0.1 -- its side out of every pane
					local run = CFrame.lookAt((from + to) / 2, to, up)
					local color = tone(FOAM, 1.02 - 0.07 * k - (if tall then 0.2 * share else 0))
					block("Water", v3(w, if tall then 1.3 - 0.4 * k else 1, (to - from).Magnitude + 0.8), run, color)
				end
				from = to
			end
		end
	end
	local function foamAt(at: CFrame, wide: number)
		for i = 1, 7 do
			local spot = at * CFrame.new((i - 4) * wide / 6, 0, roll(-3, 3)) * CFrame.Angles(0, roll(0, 3), 0)
			rock(v3(roll(9, 13), roll(3, 6), roll(7, 11)), spot, tone(FOAM, roll(0.9, 1))).Name = "Foam"
		end
	end
	local function waterfalls()
		local H = (require :: any)(script.Parent.WorldHeight)(Kit)
		local layout = Kit.shared("WorldLayout")
		for _, f in layout.FALLS do
			local fall = site:FindFirstChild(f.id)
			if not fall or f.id == "GreatWaterfall" then
				continue
			end
			alter(fall.Sheet, { Transparency = 1 }) -- the pane goes, its mist stays
			stand(fall.Sheet)
			local flow = CFrame.lookAt(v3(f.top.X, 0, f.top.Y), v3(f.bottom.X, 0, f.bottom.Y))
			local function under(x: number, s: number): number
				local p = flow * v3(x, 0, -s)
				return ground(p.X, p.Z)
			end
			local from, long = -8, 60 -- from a spring just above the pane to where the river under it is wet
			local function river(x: number): number
				local p = flow * v3(x, 0, -long - from)
				local bed, level = H.sample(p.X, p.Z)
				return math.max(bed, level)
			end
			local lip = under(0, from) + 1.2
			local second = f.id ~= "MistfallCascade"
			local STONE = if second then rgb(134, 128, 118) else CLIFF
			streaks(flow * CFrame.new(0, 0, -from), f.width, long, if second then 10 else 8, function(x, s)
				return math.max(
					under(x, s + from) + 1.4,
					lip + (under(x, from) - lip) * 0.6 - s * s / 16,
					river(x) + 0.2
				)
			end)
			for i = -2, 2 do
				local x = i * f.width / 3.6
				local spot = flow * CFrame.new(x, river(x) - 0.4, -long - from + 3) * CFrame.Angles(0, roll(0, 3), 0)
				rock(v3(roll(9, 13), roll(3, 5), roll(8, 12)), spot, tone(FOAM, roll(0.9, 1))).Name = "Foam"
			end
			local brow = flow * CFrame.new(0, under(0, from - 7) + 1.4, 7 - from)
			rock(v3(f.width * 1.1, 13, 15), brow, tone(CLIFF, 0.7), true)
			rock(v3(f.width * 0.9, 4, 13), brow * CFrame.new(1, 5.4, 1), tone(MOSS, 1.05), true)
			-- the shoulders: { how far down, how far out, how big }, no two alike
			for i, k in
				{
					{ 0.02, 3, 1.5 },
					{ 0.3, 9, 0.7 },
					{ 0.42, 2, 1.1 },
					{ 0.9, 6, 1.7 },
					{ 0.12, 7, 0.8 },
					{ 0.2, 1, 1.6 },
					{ 0.66, 4, 0.6 },
					{ 0.8, 10, 1.2 },
				}
			do
				local side = if (i < 5) == second then 1 else -1
				local s, x = from + long * k[1], side * (f.width / 2 + 4 + k[2])
				local size = v3(roll(14, 17), roll(17, 22), roll(14, 17)) * k[3]
				local at = flow
					* CFrame.new(x, under(x, s) - size.Y * 0.22, -s)
					* CFrame.Angles(0.3, roll(0, 3), side * 0.2)
				rock(size, at, tone(STONE, roll(0.72, 1)), true)
				if k[3] > 1 then
					rock(size * v3(0.8, 0.3, 0.8), at * CFrame.new(0, size.Y * 0.38, 0), tone(MOSS, 1.05), true)
				end
			end
		end

		-- The Great Waterfall's own cliff lies inside the citadel's first terrace since the citadel stands there. Its river
		-- comes out through the outer wall, so that is where the fall is now: a water gate in the wall's face.
		local great = site:FindFirstChild("GreatWaterfall")
		if not great then
			return
		end
		local WALL, LIGHT = rgb(150, 152, 168), rgb(206, 204, 212)
		local castle = layout.POI.castle
		local out = v3(-0.3827, 0, -0.9239) -- the wall's face toward the south-west road, 391 from the middle
		local river = v3(2048, 0, -2531)
		assert(math.abs((river - v3(castle.X, 0, castle.Y)):Dot(out) - 391) < 2, "SurfaceArt: the citadel has moved")
		local g = CFrame.lookAt(river, river + out)
		local _, level = H.sample((g * v3(8, 0, -34)).X, (g * v3(8, 0, -34)).Z)
		level = math.max(level, ground((g * v3(8, 0, -34)).X, (g * v3(8, 0, -34)).Z) + 0.4)
		local sill, spring = level + 66, level + 76
		block("GateDark", v3(44, 28, 1), g * CFrame.new(0, sill + 10, -0.6), rgb(38, 40, 54))
		block("GateDark", v3(28, 14, 1), g * CFrame.new(0, sill + 30, -0.6), rgb(38, 40, 54))
		for _, side in { -1, 1 } do
			local base = foot((g * v3(side * 29, 0, -7)).X, (g * v3(side * 29, 0, -7)).Z, 9)
			for k, step in { { 20, 18, 16, 1.1 }, { 15, 13, 62, 1.25 }, { 12, 10, spring - base + 8, 1.35 } } do
				local at = g * CFrame.new(side * 29, base + step[3] / 2, 0.2 * k - step[2] / 2)
				block("GatePier", v3(step[1], step[3], step[2]), at, tone(WALL, step[4]), true)
				block(
					"GateCourse",
					v3(step[1] + 1.4, 1.8, step[2] + 1),
					at * CFrame.new(0, step[3] / 2, 0),
					tone(LIGHT, 0.86 + 0.05 * k)
				)
			end
			peak("GatePoint", g * CFrame.new(side * 29, spring + 9, -5), 11, 34, rgb(84, 98, 134))
			block("GateSlit", v3(2.4, 14, 1), g * CFrame.new(side * 29, spring - 22, -10.2), rgb(38, 40, 54))
			-- a two-centred arch in two orders: each side is an arc about the other side's foot
			for order = 0, 1 do
				local x, z = 22 + order * 4.4, -9 + order * 2.6
				local from = v3(side * x, spring, z)
				for k = 1, 5 do
					local a = k / 5 * math.rad(60)
					local to = v3(side * (2 * x * math.cos(a) - x), spring + 2 * x * math.sin(a) * 0.86, z)
					local at = g
						* CFrame.new((from + to) / 2)
						* CFrame.Angles(0, 0, math.atan2(to.Y - from.Y, to.X - from.X))
					local color = if order == 0 then tone(WALL, 0.84 + 0.05 * k) else tone(LIGHT, 0.88 + 0.03 * k)
					block("GateArch", v3((to - from).Magnitude + 1.2, 5, 9 + k % 2 * 0.2), at, color, true)
					from = to
				end
			end
		end
		peak("GateKey", g * CFrame.new(0, spring + 36, -7), 7, 20, tone(LIGHT, 0.96))
		-- the wall beside the gate: buttresses to its top and blind windows between them, on a foot of dark rock
		for _, x in { -188, -146, -104, -62, 62, 104 } do
			local p = g * v3(x, 0, -7)
			local base = foot(p.X, p.Z, 7)
			block("Buttress", v3(14, 62, 12), g * CFrame.new(x, base + 31, -5.8), rgb(108, 109, 121), true)
			block("ButtressCourse", v3(15.4, 1.8, 13), g * CFrame.new(x, base + 62, -6), tone(LIGHT, 0.86))
			block("Buttress", v3(10, 40, 8), g * CFrame.new(x, base + 82, -3.8), rgb(129, 131, 144), true)
			slope("ButtressCap", v3(10, 14, 8), g * CFrame.new(x, base + 109, -3.8), LIGHT, true)
		end
		for _, x in { -167, -125, -83, 83 } do
			local p = g * v3(x, 0, -4)
			local high = foot(p.X, p.Z, 9) + 44
			for _, side in { -1, 1 } do
				local at = g * CFrame.new(x + side * 6, high, -0.4)
				block("BlindArch", v3(7, 34, 1), at, rgb(38, 40, 54))
				for _, half in { -1, 1 } do
					local head = at * CFrame.new(half * 1.75, 20.5, 0) * CFrame.Angles(0, half * -math.pi / 2, 0)
					slope("BlindArch", v3(1, 7, 3.5), head, rgb(38, 40, 54))
				end
			end
			block("BlindSill", v3(29, 2, 3), g * CFrame.new(x, high - 18, -1.4), tone(LIGHT, 0.9), true)
		end
		-- the older wall above it, 200 to 300 high, has thin piers 40 apart in its own colour. Four of them get a buttress
		-- with a head too steep to stand on; a string course steps round those, and two blind arches weep on the wall below.
		for _, b in { { 95, 13, 76 }, { 55, 10, 54 }, { -25, 14, 68 }, { -145, 13, 74 } } do
			local at = g * CFrame.new(b[1], 199 + b[3] / 2, -2.5)
			block("WallButtress", v3(b[2], b[3], 7), at, tone(WALL, 0.94), true)
			-- its top edge stays in front of the wall's own pier, which would cut a notch into it
			slope("WallButtress", v3(b[2], 12, 2.6), at * CFrame.new(0, b[3] / 2 + 6, -2.2), LIGHT, true)
			local under = at * CFrame.new(0, -b[3] / 2 - 6, -0.3) * CFrame.Angles(0, 0, math.pi)
			slope("WallButtress", v3(b[2], 12, 6.4), under, tone(WALL, 0.78), true)
			block("WallCourse", v3(b[2] + 2, 3, 7.6), g * CFrame.new(b[1], 245.6, -3.2), tone(LIGHT, 0.9))
		end
		slope("WallCourse", v3(292, 4.8, 4.5), g * CFrame.new(-38, 246.4, -2.2), tone(LIGHT, 0.84), true)
		for i, x in { 35, -85 } do
			local at = g * CFrame.new(x, 220 + i, -0.5)
			block("WallArch", v3(11, 25, 1.4), at, rgb(38, 40, 54))
			for _, half in { -1, 1 } do
				local head = at * CFrame.new(half * 2.75, 17.5, 0) * CFrame.Angles(0, half * -math.pi / 2, 0)
				slope("WallArch", v3(1.4, 10, 5.5), head, rgb(38, 40, 54))
			end
			block("WallStain", v3(6, 30, 0.8), at * CFrame.new(i * 2 - 3, -20, 0), rgb(98, 102, 110))
		end
		for i, r in
			{
				{ -206, 20 },
				{ -178, 13 },
				{ -133, 18 },
				{ -115, 12 },
				{ -76, 24 },
				{ 76, 16 },
				{ 92, 26 },
				{ 116, 21 },
			}
		do
			local p = g * v3(r[1], 0, -7 - i % 3 * 2)
			boulder(p.X, p.Z, v3(r[2] * 1.25, r[2], r[2]), tone(rgb(62, 68, 81), roll(0.9, 1.2)), 0.1, true)
		end
		-- solid: whoever drops from the terrace above lands on it
		block("GateSill", v3(46, 5, 13), g * CFrame.new(0, sill - 2.6, -5.5), tone(WALL, 0.8), true)
		block("GateSill", v3(48, 1.6, 14.4), g * CFrame.new(0, sill - 0.6, -6), tone(LIGHT, 0.95), true)
		streaks(g * CFrame.new(0, 0, -6), 38, 27, 7, function(_, s)
			return math.max(sill + 1.8 - s * s / 10.5, level - 0.4)
		end)
		foamAt(g * CFrame.new(0, level + 0.6, -35), 48)
		for i, r in
			{ { -30, -30, 13 }, { -24, -45, 8 }, { 34, -28, 14 }, { 27, -47, 7 }, { -44, -22, 10 }, { 47, -20, 11 } }
		do
			local p = g * v3(r[1], 0, r[2])
			local wet = boulder(p.X, p.Z, v3(r[3] * 1.3, r[3], r[3] * 1.1), tone(CLIFF, 0.72 + 0.05 * i), 0.12, true)
			rock(v3(r[3], r[3] * 0.34, r[3] * 0.9), wet.CFrame * CFrame.new(0, r[3] * 0.4, 0), tone(CLIFF, 1.35), true)
		end
		-- the buried mist moves to the foot of the new fall
		local old = great.Sheet:FindFirstChildWhichIsA("ParticleEmitter")
		local mist = old:Clone()
		alter(old, { Enabled = false })
		mist.Enabled = true
		mist.Rate = 24
		mist.Parent = block("FoamGlow", v3(30, 1, 8), g * CFrame.new(0, level, -34), FOAM)
		mist.Parent:AddTag("StandingFx")

		-- where to stand and look: two leaning pillars and a lintel on the bank, open toward the fall
		local beside = g * v3(-47, 0, -62)
		local spot = CFrame.lookAt(v3(beside.X, foot(beside.X, beside.Z, 9), beside.Z), v3(river.X, 0, river.Z))
		spot = CFrame.new(spot.Position) * CFrame.Angles(0, select(2, spot:ToEulerAnglesYXZ()), 0)
		for _, side in { -1, 1 } do
			local post = spot * CFrame.new(side * 9, 0, 0) * CFrame.Angles(0, 0, side * 0.05)
			block("SpotFoot", v3(6, 2.4, 6), post * CFrame.new(0, 1, 0), tone(OLD, 0.68), true)
			block("SpotPost", v3(4, 24, 4), post * CFrame.new(0, 12, 0), tone(OLD, 0.92 + side * 0.06), true)
			slope("SpotCap", v3(4.8, 2.6, 4.8), post * CFrame.new(0, 26.8, 0), tone(OLD, 1.12))
		end
		block("SpotLintel", v3(28, 3, 4.6), spot * CFrame.new(0.6, 24, 0) * CFrame.Angles(0, 0, -0.05), tone(OLD, 1.02))
		block("SpotLintel", v3(20, 1.4, 2.6), spot * CFrame.new(0, 19.6, 0), tone(OLD, 0.8))
		tornBanner(spot * CFrame.new(4.4, 18.8, -1.6), 4, 8, rgb(84, 98, 134))
		glow("SpotLamp", v3(1.6, 2.2, 1.6), spot * CFrame.new(-4.6, 15.4, 0), 24)
		block("SpotChain", v3(0.3, 2.4, 0.3), spot * CFrame.new(-4.6, 17.6, 0), rgb(58, 54, 58))
		block("SpotBench", v3(9, 1, 2.6), spot * CFrame.new(0, 2.2, 8), tone(OLD, 1.08), true)
		for _, x in { -3.4, 3.4 } do
			block("SpotBench", v3(1.6, 2.4, 2), spot * CFrame.new(x, 0.7, 8), tone(OLD, 0.74), true)
		end
		for i = 0, 4 do
			local p = spot * v3(roll(-1.6, 1.6), 0, 5 - i * 4.4)
			local flag = CFrame.new(p.X, ground(p.X, p.Z) + 0.05, p.Z) * CFrame.Angles(0, roll(0, 3), 0)
			block("SpotFlag", v3(roll(4, 6), 0.5, roll(3, 4.4)), flag, tone(OLD, roll(0.84, 1.06)))
		end
	end

	-- Sunder Gorge: the old bridge. A half arch hangs from each rim; its last pier stands alone in the river with a pine
	-- on its head. Downstream of the road's viaduct.
	local function sunder()
		local STONE = rgb(148, 142, 134)
		local mid = v3(1298, 0, -1213)
		local b = CFrame.lookAt(mid, mid + v3(1, 0, -1))
		local function under(z: number): number
			return ground((b * v3(0, 0, z)).X, (b * v3(0, 0, z)).Z)
		end
		for _, side in { -1, 1 } do
			local edge = 20
			while edge < 90 and under(side * edge) < 80 do
				edge += 2
			end
			local deck = under(side * (edge + 4)) + 0.2
			local long = if side == 1 then 33 else 22
			local at = b * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0) * CFrame.new(0, deck, edge)
			block("BridgeAbutment", v3(18, 34, 16), at * CFrame.new(0, -18, 3), tone(STONE, 0.7), true)
			block("BridgeAbutment", v3(20, 2, 18), at * CFrame.new(0, -1.4, 3), tone(STONE, 0.94), true)
			local n = 5
			for i = 1, n do
				local z = -5 - (i - 0.5) * long / n
				local tilt = CFrame.Angles(if i == n then -0.09 else 0, 0, if i == n then 0.05 else 0)
				local w = 14 - (if i == n then 4 else 0)
				local slab = at * CFrame.new(if i == n then -1.4 else 0, -1.5, z) * tilt
				block(
					"BridgeDeck",
					v3(w, 3 + i % 2 * 0.14, long / n + 0.3),
					slab,
					tone(STONE, 0.9 + 0.06 * (i % 3)),
					true
				)
				if i < n then
					for _, x in { -6.4, 6.4 } do
						local tall = if (i + (if x > 0 then 1 else 0)) % 3 == 0 then 1.4 else 3.4
						block(
							"BridgeParapet",
							v3(1.4, tall, long / n - 0.6),
							slab * CFrame.new(x, 1.5 + tall / 2, 0),
							tone(STONE, 1.08),
							true
						)
					end
				end
				-- the arch under it: a quarter round from the abutment's foot out to the break
				local a = (i - 0.5) / n * math.rad(84)
				local rib = at
					* CFrame.new(0, -30 + 27 * math.sin(a), -4 - long * 0.96 * (1 - math.cos(a)))
					* CFrame.Angles(-(math.pi / 2 - a) + math.pi / 2, 0, 0)
				block("BridgeArch", v3(12.6, 5, long * 0.36), rib, tone(STONE, 0.7 + 0.05 * i))
			end
			slope(
				"PillarBreak",
				v3(8, 5, 6),
				at * CFrame.new(1.6, -3.4, -6.4 - long) * CFrame.Angles(math.pi * 0.9, 0, 0),
				tone(STONE, 0.8)
			)
			for _, x in { -10.5, 10.5 } do
				local h = if x * side > 0 then 21 else 12
				local post = at * CFrame.new(x, 0, 5)
				block("BridgePost", v3(5.4, h, 5.4), post * CFrame.new(0, h / 2 - 3, 0), tone(STONE, 0.9), true)
				block("BridgePost", v3(6.6, 1.4, 6.6), post * CFrame.new(0, h - 4, 0), tone(STONE, 1.12))
				if h > 15 then
					peak("BridgeRoof", post * CFrame.new(0, h - 3, 0), 5.6, 7, rgb(88, 84, 96))
				else
					slope("PillarBreak", v3(5, 3.6, 5), post * CFrame.new(0, h - 1.8, 0), tone(STONE, 1.02))
				end
			end
			rock(v3(9, 13, 3), at * CFrame.new(-6, -9, -6), tone(IVY, 0.86))
			cord(at, { v3(5, -2, -4 - long), v3(5.4, -11, -5.6 - long), v3(4.8, -19, -5 - long) }, 0.7, 0.5, IRON)
		end
		-- the lone pier
		local low = foot(mid.X, mid.Z, 10)
		local top = 97
		local p = b * CFrame.new(0, low, 0)
		local h = top - low
		block("PierFoot", v3(21, 10, 19), p * CFrame.new(0, 4, 0), tone(STONE, 0.62), true)
		block("PierShaft", v3(16, h * 0.5, 14), p * CFrame.new(0, h * 0.25, 0), tone(STONE, 0.78), true)
		block("PierShaft", v3(13.4, h * 0.5, 11.6), p * CFrame.new(0, h * 0.75, 0), tone(STONE, 0.9), true)
		for k, y in { 0.28, 0.5, 0.79 } do
			local w = if k == 3 then 15 else 17.4
			block("PierCourse", v3(w, 1.8, w - 2), p * CFrame.new(0, h * y, 0), tone(STONE, 1.12))
		end
		for _, side in { -1, 1 } do
			block(
				"PierSpring",
				v3(11, 5, 12),
				p * CFrame.new(0, h - 14, side * 9) * CFrame.Angles(side * -0.75, 0, 0),
				tone(STONE, 0.84)
			)
			-- the cutwater: a prow of two leaning faces that parts the river, wider at its foot
			local prow = p * CFrame.Angles(0, side * math.pi / 2, 0)
			for _, c in { { 60, 7, 0.86 }, { 26, 9, 0.72 } } do
				for _, half in { -1, 1 } do
					slope(
						"PierCutwater",
						v3(c[1], c[2], c[2]),
						prow
							* CFrame.new(half * c[2] / 2, c[1] / 2, -8 - c[2] / 2)
							* CFrame.Angles(0, 0, half * -math.pi / 2),
						tone(STONE, c[3] + half * 0.07),
						true
					)
				end
			end
		end
		slope("PillarBreak", v3(12, 6, 5), p * CFrame.new(0, h + 3, 3), tone(STONE, 1.05), true)
		rock(v3(13, 5, 9), p * CFrame.new(-1, h + 0.6, -2), tone(MOSS, 1))
		rock(v3(6, 22, 2.6), p * CFrame.new(3, h - 12, -6.2), tone(IVY, 0.95))
		piece(
			"WindsweptPine",
			p * CFrame.new(-1, h + 1, -1.4) * CFrame.Angles(0, 0.9, 0),
			0.62,
			{ Bark = rgb(84, 68, 58), Leaf = rgb(84, 116, 74) }
		)
		-- the same dressed stone as the road's viaduct beside it
		for _, d in home:GetChildren() do
			if d:IsA("BasePart") and d.Material == SMOOTH and Kit.isBridgeStone(d.Name) then
				Kit.masonry(d, d.Color)
			end
		end
	end

	-- Hollowmere: the drowned chapel. Its bell tower leans out of the green water, the roof ridge breaks it beside it.
	local function hollowmere()
		local STONE, ROOF, LEVEL = rgb(200, 188, 160), rgb(58, 92, 98), -28
		local t = CFrame.new(-1703, -34, 312) * CFrame.Angles(0, 0.3, 0) * CFrame.Angles(-0.13, 0, 0.12)
		block("TowerShaft", v3(17, 42, 17), t * CFrame.new(0, 21, 0), tone(STONE, 0.74), true)
		block("TowerShaft", v3(14.6, 26, 14.6), t * CFrame.new(0, 54, 0), tone(STONE, 0.88), true)
		for k, y in { 12, 41.6, 66.6 } do
			local w = if k == 3 then 16.6 else 18.8
			block("TowerCourse", v3(w, 1.8, w), t * CFrame.new(0, y, 0), tone(STONE, 1.14))
		end
		-- the bell room: four corner posts, an arch on each side, half of the roof gone
		for i = 0, 3 do
			local side = t * CFrame.new(0, 67, 0) * CFrame.Angles(0, i * math.pi / 2, 0)
			block("TowerPost", v3(3.6, 15, 3.6), side * CFrame.new(5.6, 7.5, 5.6), tone(STONE, 0.94), true)
			for _, x in { -1, 1 } do
				slope(
					"TowerArch",
					v3(2.6, 5, 4),
					side
						* CFrame.new(x * 2, 12.6, 5.9)
						* CFrame.Angles(0, x * math.pi / 2, 0)
						* CFrame.Angles(math.pi, 0, 0),
					tone(STONE, 1.02)
				)
			end
			block(
				"TowerSlit",
				v3(2.2, 9, 0.6),
				t * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 54, 7.3),
				rgb(46, 52, 58)
			)
		end
		block("TowerCourse", v3(16.4, 1.6, 16.4), t * CFrame.new(0, 82.6, 0), tone(STONE, 1.16))
		for _, s in { { 0, 13 }, { math.pi, 17 } } do
			local roof = t * CFrame.new(0, 83.4 + s[2] / 2, 0) * CFrame.Angles(0, s[1], 0)
			slope(
				"TowerRoof",
				v3(if s[1] == 0 then 9 else 15, s[2], 7.6),
				roof * CFrame.new(0, 0, -3.8),
				tone(ROOF, 0.9 + s[1] * 0.05),
				true
			)
		end
		local bell = t * CFrame.new(0, 74.4, 0)
		drum("Bell", 3, 6.4, bell, rgb(112, 100, 74))
		drum("Bell", 2.6, 4.4, bell * CFrame.new(0, 2.6, 0), rgb(134, 118, 84))
		block("BellBeam", v3(12, 1.2, 1.2), bell * CFrame.new(0, 4.6, 0), rgb(76, 62, 52))
		rock(v3(8, 26, 3), t * CFrame.new(-4, 46, -7.6), tone(IVY, 0.82))
		rock(v3(3, 18, 8), t * CFrame.new(8.6, 34, 2), tone(IVY, 1))
		rock(v3(15, 4, 6), t * CFrame.new(1, 83, 5), tone(IVY, 0.92))
		drum("Weed", 0.5, 19, CFrame.new(t.X, LEVEL + 0.15, t.Z), rgb(120, 158, 120))
		-- the nave's roof, ridge up out of the water, tiles gone at the far end
		local n = CFrame.new(-1688, LEVEL, 284) * CFrame.Angles(0, 0.34, 0) * CFrame.Angles(0.07, 0, -0.06)
		for _, side in { -1, 1 } do
			for k = 0, 3 do
				local h = 13 - (if k == 3 then 5 else 0)
				local at = n * CFrame.new(side * 5, h / 2 - 5, 11 - k * 7.4) * CFrame.Angles(0, -side * math.pi / 2, 0)
				slope(
					"NaveRoof",
					v3(7.6, h, 10),
					at,
					tone(ROOF, 0.8 + 0.09 * (k % 2) + (if side == 1 then 0.12 else 0)),
					true
				)
			end
		end
		block("NaveRidge", v3(1.6, 1.4, 24), n * CFrame.new(0, 8.2, 3.4), tone(ROOF, 1.34))
		for k = 0, 2 do
			limb(
				n * CFrame.new(-7, 3, -17 - k * 4) * CFrame.Angles(0, 0, -0.62), -- the shore stands higher there
				2,
				9 - k,
				1.3,
				0.8,
				CFrame.Angles(0, 0, -0.5),
				rgb(92, 74, 60)
			)
		end
		block("NaveCross", v3(1, 7, 1), n * CFrame.new(0, 11, 14) * CFrame.Angles(0, 0, 0.14), tone(STONE, 1.1))
		block("NaveCross", v3(4, 1, 1), n * CFrame.new(-0.2, 12.4, 14) * CFrame.Angles(0, 0, 0.14), tone(STONE, 1.1))
		glow("BellLamp", v3(1, 1.4, 1), t * CFrame.new(5.6, 70, -7.9), 26)
	end

	-- Mistfall Hollow: the ledge camp gets a rock lip, hanging roots and a small moss idol; the climb vine stays free
	local function mistHollow()
		local STONE = rgb(112, 118, 116)
		local ledge = site.Ledge.CFrame * CFrame.new(0, 1.5, -0.5) -- as WorldVines sets it: -Z out over the ravine
		repaint("^Ledge$", tone(STONE, 0.9))
		repaint("^Overhang$", tone(STONE, 0.78))
		repaint("^Strut$", rgb(92, 72, 56))
		local bed = (pieces("^Bedroll$")[1] or ServerStorage[REPLACED][site.Name].Bedroll).CFrame
		replace("^Bedroll$")
		block("BedMat", v3(3.6, 0.3, 7), bed * CFrame.new(0, -0.15, 0), rgb(168, 142, 104))
		block(
			"BedCloth",
			v3(3.8, 0.5, 3.4),
			bed * CFrame.new(0.1, 0, 1.4) * CFrame.Angles(0, 0.06, 0),
			tone(CLOTH, 0.9)
		)
		drum("BedRoll", 3.4, 1.5, bed * CFrame.new(0, 0.6, -2.7) * CFrame.Angles(0, 0, math.pi / 2), tone(CLOTH, 1.2))
		for _, x in { -1, 1 } do
			drum(
				"BedStrap",
				0.3,
				1.7,
				bed * CFrame.new(x, 0.6, -2.7) * CFrame.Angles(0, 0, math.pi / 2),
				rgb(74, 58, 48)
			)
		end
		for _, r in
			{
				{ -9, -2, -4, 6, 5, 8 },
				{ 9.4, -2.2, -3, 6, 6, 9 },
				{ -9.6, -2, 4, 5, 6, 8 },
				{ 9.6, -1.8, 5, 5, 5, 8 },
				{ -11, 17, -5, 9, 6, 9 },
				{ 11, 18, -4, 9, 7, 10 },
				{ 0, 21, -3, 22, 5, 14, true :: any },
				{ -5, 19, -9, 10, 4, 5 },
			}
		do
			local at = ledge * CFrame.new(r[1], r[2], r[3]) * CFrame.Angles(0, roll(-0.4, 0.4), 0)
			rock(v3(r[4], r[5], r[6]), at, tone(STONE, roll(0.72, 1)), r[7] :: any)
		end
		-- over the ledge's own edges, so it no longer reads as a box; the climb vine's end (x -3..3) stays free
		for i, r in
			{
				{ -7.4, -0.8, -5.8, 6, 4.6, 5 },
				{ 6.8, -1, -6.2, 6.6, 4.4, 4.6 },
				{ 8.4, -0.6, 0.4, 3.6, 4, 6.4 },
				{ -5.4, -3, -7, 5, 4.4, 3 },
				{ 4.8, -3.4, -7, 3.6, 4.6, 3 },
			}
		do
			local at = ledge * CFrame.new(r[1], r[2], r[3]) * CFrame.Angles(0, i * 0.7, 0.1)
			rock(v3(r[4], r[5], r[6]), at, tone(STONE, 1.1 + 0.08 * (i % 3)), i <= 3)
		end
		rock(v3(20, 2.4, 13), ledge * CFrame.new(1, 23, -3), tone(MOSS, 0.95), true)
		rock(v3(7, 1.6, 6), ledge * CFrame.new(-6, 21.4, -8), IVY)
		for _, r in { { -9.6, -9.4, 8 }, { -7.4, -10.4, 5 }, { 6.8, -10, 6 }, { 9.4, -9.6, 4 }, { 11, -7, 6 } } do
			cord(ledge, {
				v3(r[1], 17, r[2]),
				v3(r[1] + 0.9, 17 - r[3] * 0.35, r[2] - 0.6),
				v3(r[1] - 0.4, 17 - r[3] * 0.7, r[2] - 0.2),
				v3(r[1] + 0.8, 17 - r[3] * 1.05, r[2] + 0.4),
				v3(r[1] + 0.1, 17 - r[3] * 1.4, r[2] + 0.7),
			}, 0.45, 0.16, rgb(98, 80, 62))
		end
		-- the idol, back left: a squat figure with a moss hood and an offering bowl
		local idol, k = ledge * CFrame.new(-5.4, 0, -1.8) * CFrame.Angles(0, -0.7, 0), 1.9
		local function part(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, hit: boolean?)
			block(name, size * k, idol * CFrame.new(x * k, y * k, z * k), color, hit)
		end
		local function worn(size: Vector3, at: CFrame, color: Color3, hit: boolean?) -- weathered stone, no straight edge
			rock(size * k, idol * CFrame.new(at.Position * k) * at.Rotation, color, hit)
		end
		worn(v3(4.2, 1.7, 3.8), CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0.5, 0), tone(STONE, 1.02), true)
		worn(v3(3.4, 3.3, 2.7), CFrame.new(0, 2, 0.1) * CFrame.Angles(0.06, 2.6, 0), tone(STONE, 1.5), true)
		worn(v3(2.6, 2.3, 2.4), CFrame.new(-0.11, 4.2, -0.1) * CFrame.Angles(math.pi, 0.17, 0), tone(STONE, 1.5)) -- the head: its evenest side
		worn(v3(2.8, 0.8, 1.1), CFrame.new(0, 4.75, -0.95), tone(STONE, 1.35)) -- its brow
		slope("IdolNose", v3(0.5, 1.2, 0.5) * k, idol * CFrame.new(0, 4.05 * k, -1.24 * k), tone(STONE, 1.6))
		worn(
			v3(2.9, 1.7, 2.6),
			CFrame.new(-0.31, 5.34, -0.3) * CFrame.Angles(0.32, 0, 0) * CFrame.Angles(0, 1, 0),
			tone(IVY, 1.1)
		) -- its middle, not its origin, over the head
		for _, x in { -0.5, 0.5 } do
			part("IdolEye", v3(0.42, 0.16, 0.1), x, 4.3, -1.2, rgb(40, 42, 46))
			worn(v3(1.1, 2.4, 1.3), CFrame.new(x * 3, 2, -0.6) * CFrame.Angles(0.5, 0, x * 0.5), tone(STONE, 1.6))
			worn(v3(1.5, 0.9, 2), CFrame.new(x * 2.3, 0.95, -1.4) * CFrame.Angles(0, x * -0.9, 0), tone(STONE, 1.24)) -- knees
		end
		drum("IdolBowl", 0.6 * k, 1.6 * k, idol * CFrame.new(0, 1.6 * k, -1.8 * k), rgb(176, 142, 96))
	end

	-- a squared timber or stone from `a` to `b` of the frame `at`
	local function beam(name: string, at: CFrame, a: Vector3, b: Vector3, w: number, color: Color3, hit: boolean?)
		local from, to = at * a, at * b
		block(name, v3(w, w, (to - from).Magnitude + w * 0.5), CFrame.lookAt((from + to) / 2, to), color, hit)
	end
	-- a stranded ship on the frame of its keel, bow toward -Z: ribs that stand free where the planks are gone, a mast
	-- that leans on what holds it, a torn sail. `hull` is the share of the length that still has its planks;
	-- a `bare` one, bleached to that colour, has lost its mast.
	local function hulk(at: CFrame, long: number, hull: number, seaward: number, bare: Color3?)
		local WOOD = bare or rgb(112, 92, 74)
		beam("ShipKeel", at, v3(0, 0, long * 0.48), v3(0, 0, -long * 0.42), 2.6, tone(WOOD, 0.66), true)
		local n = 9
		local function girth(share: number): number -- half the beam at `share` of the length from the stern
			return long * 0.19 * math.sqrt(math.max(0.12, 1 - (share * 2 - 0.9) ^ 2 * 0.86))
		end
		local function side(share: number, x: number, y: number): Vector3
			local w = girth(share)
			local bulge = if y < 0.25 then 0.62 elseif y < 0.6 then 1 else 0.93
			return v3(x * w * bulge, 1 + y * long * 0.27, (0.46 - share * 0.86) * long)
		end
		for i = 0, n - 1 do
			local share = i / (n - 1)
			for _, x in { -1, 1 } do
				local tall = if i % 4 == 1 and x ~= seaward then 0.62 elseif i % 3 == 2 then 0.86 else 1.04
				local color = tone(WOOD, 0.82 + 0.1 * (i % 3))
				local p0, p1, p2, p3 =
					v3(0, 0.4, side(share, x, 0).Z),
					side(share, x, 0.2),
					side(share, x, 0.55),
					side(share, x, math.max(tall, 0.56))
				beam("ShipRib", at, p0, p1, 1.6, tone(color, 0.86))
				beam("ShipRib", at, p1, p2, 1.4, color, true)
				if tall > 0.7 then
					beam("ShipRib", at, p2, p3, 1.1, tone(color, 1.14))
				end
			end
		end
		-- planks: whole on the weather side aft, a few strakes on the other
		for _, x in { -1, 1 } do
			local last = math.floor((n - 1) * (if x == seaward then hull else hull * 0.45) + 0.5)
			for row = 0, 4 do
				local stop = last - (row * 2 + (if x == 1 then 1 else 0)) % 3
				for i = 0, stop - 1 do
					local a = side(i / (n - 1), x, 0.12 + row * 0.2)
					local b = side((i + 1) / (n - 1), x, 0.12 + row * 0.2)
					local from, to = at * a, at * b
					local lean = if row == 0 then 0.6 elseif row == 1 then 0.25 else -0.05
					block(
						"ShipPlank",
						v3(0.6, long * 0.05, (to - from).Magnitude + 0.5),
						CFrame.lookAt((from + to) / 2, to, at.UpVector) * CFrame.Angles(0, 0, -x * lean),
						tone(WOOD, 0.74 + 0.09 * ((row + i) % 3)),
						true
					)
				end
			end
		end
		-- stem and bowsprit, stern board
		local bow = at * CFrame.new(0, 0, -long * 0.42)
		for k, s in
			{
				{ v3(0, 0, 0), v3(0, long * 0.12, -long * 0.09) },
				{ v3(0, long * 0.12, -long * 0.09), v3(0, long * 0.32, -long * 0.13) },
			}
		do
			beam("ShipStem", bow, s[1], s[2], 2.4 - 0.3 * k, tone(WOOD, 0.7 + 0.1 * k), true)
		end
		beam("ShipSprit", bow, v3(0, long * 0.26, -long * 0.06), v3(0, long * 0.42, -long * 0.36), 1.3, tone(WOOD, 1.1))
		for row = 0, 2 do
			block(
				"ShipStern",
				v3(girth(0) * (1.5 + 0.28 * row), long * 0.075, 1),
				at * CFrame.new(0, 3 + row * long * 0.08, long * 0.47),
				tone(WOOD, 0.78 + 0.12 * row),
				true
			)
		end
		if bare then
			return
		end
		-- the mast and what is left of its sail
		local mast = at * CFrame.new(0, 0, -long * 0.02) * CFrame.Angles(0.16, 0, -seaward * 0.2)
		beam("ShipMast", mast, v3(0, 0, 0), v3(0, long * 0.42, 0), 2.1, tone(WOOD, 0.84), true)
		beam("ShipMast", mast, v3(0, long * 0.42, 0), v3(0, long * 0.78, 0), 1.5, tone(WOOD, 1))
		local yard = mast * CFrame.new(0, long * 0.66, 0.9) * CFrame.Angles(0, 0, 0.16)
		beam("ShipYard", yard, v3(-long * 0.24, 0, 0), v3(long * 0.24, 0, 0), 1, tone(WOOD, 1.1))
		local CANVAS = rgb(196, 182, 156)
		tornBanner(yard * CFrame.new(-long * 0.12, -0.6, 0.6), long * 0.2, long * 0.3, CANVAS)
		tornBanner(yard * CFrame.new(long * 0.09, -0.6, 0.6), long * 0.16, long * 0.2, tone(CANVAS, 0.9))
		cord(
			yard,
			{ v3(long * 0.23, 0, 0), v3(long * 0.24, -long * 0.24, 1), v3(long * 0.22, -long * 0.42, 0) },
			0.4,
			0.3,
			tone(WOOD, 0.7)
		)
	end

	-- Harbour Reach: a harbour the water left. A ship lies on the hill meadow with its anchor and a row of mooring posts.
	local function harbour()
		local GREY = rgb(124, 110, 96)
		local a, b = v3(-2902, 0, 2954), v3(-2886, 0, 2898)
		local stern, bow = a + v3(0, ground(a.X, a.Z), 0), b + v3(0, ground(b.X, b.Z), 0)
		local keel = CFrame.lookAt((stern + bow) / 2, bow) * CFrame.new(0, -0.6, 0) * CFrame.Angles(0, 0, 0.16)
		hulk(keel, 66, 0.8, -1)
		for i, x in { -9, 9 } do -- shores that hold it up
			beam("ShipShore", keel, v3(x * 1.9, -1.5, 8 - i * 6), v3(x * 1.1, 9, 8 - i * 6), 1.3, tone(GREY, 0.8))
		end
		-- the mooring posts that led to the jetty
		local head = CFrame.lookAt(v3(-2866, 0, 2944), v3(-2852, 0, 2888))
		local last: Vector3?
		for i = 0, 4 do
			local p = head * v3(if i % 2 == 0 then 0 else 1.6, 0, -i * 12)
			local h = 6 + roll(-1, 2.4)
			local post = CFrame.new(p.X, foot(p.X, p.Z, 1), p.Z)
				* CFrame.Angles(roll(-0.12, 0.12), roll(0, 3), roll(-0.12, 0.12))
			block("MooringPost", v3(2, h, 2), post * CFrame.new(0, h / 2, 0), tone(GREY, 0.86 + 0.05 * i), true)
			block("MooringCap", v3(2.6, 0.7, 2.6), post * CFrame.new(0, h, 0), tone(GREY, 0.64))
			local tie = (post * CFrame.new(0, h - 1.4, 0)).Position
			if last and i ~= 3 then
				cord(CFrame.identity, { last, (last + tie) / 2 - v3(0, 2.2, 0), tie }, 0.5, 0.5, rgb(164, 142, 104))
			end
			last = tie
		end
		-- the jetty: planks on trestles, its far end down in the grass
		local jetty = CFrame.lookAt(v3(-2861, 0, 2930), v3(-2838, 0, 2936))
		for i = 0, 6 do
			local p = jetty * v3(0, 0, -i * 3.4)
			local y = ground(p.X, p.Z)
			local up = math.max(0.5, 3.2 - i * 0.5) + (if i == 4 then -0.8 else 0)
			local plank = CFrame.new(p.X, y + up, p.Z)
				* jetty.Rotation
				* CFrame.Angles(roll(-0.06, 0.06), roll(-0.05, 0.05), roll(-0.05, 0.05))
			block("JettyPlank", v3(8 - (i * 5 % 3), 0.6, 2.9), plank, tone(GREY, roll(0.9, 1.12)), true)
			if i % 2 == 0 then
				for _, x in { -3, 3 } do
					block("JettyLeg", v3(1, up + 2, 1), plank * CFrame.new(x, -up / 2 - 0.8, 0), tone(GREY, 0.62))
				end
			end
		end
		-- the anchor, close to the bow
		local ax, az = -2874, 2886
		local anchor = CFrame.new(ax, foot(ax, az, 3) - 0.4, az)
			* CFrame.Angles(0, 0.6, 0)
			* CFrame.Angles(-0.35, 0, 0.12)
		beam("Anchor", anchor, v3(0, 0, 0), v3(0, 12, 0), 1.3, rgb(70, 68, 76), true)
		beam("Anchor", anchor, v3(-3.2, 10.4, 0), v3(3.2, 10.4, 0), 0.9, rgb(108, 88, 70))
		for _, x in { -1, 1 } do
			beam("Anchor", anchor, v3(0, 0.6, 0), v3(x * 4, 1.8, 0), 1.2, rgb(78, 76, 84), true)
			beam("Anchor", anchor, v3(x * 4, 1.8, 0), v3(x * 5.4, 4.8, 0), 0.9, rgb(92, 90, 98))
			slope(
				"Anchor",
				v3(1.4, 2.4, 2.2),
				anchor * CFrame.new(x * 5.4, 5.4, 0) * CFrame.Angles(0, x * math.pi / 2, 0),
				rgb(104, 100, 106)
			)
		end
		drum(
			"AnchorRing",
			0.5,
			2.4,
			anchor * CFrame.new(0, 12.6, 0) * CFrame.Angles(math.pi / 2, 0, 0),
			rgb(92, 90, 98)
		)
		glow("ShipLamp", v3(1.3, 1.8, 1.3), keel * CFrame.new(0, 20.6, 33.4), 26)
		beam("ShipLampPost", keel, v3(0, 12, 31.6), v3(0, 22, 33), 0.7, tone(GREY, 0.7))
		-- what grew where she lies now stands beside her instead; "undo" moves it back. Every plant is looked up before the
		-- first one moves, and nothing is drawn after them: a draw that fails has moved none
		local moves: { [BasePart]: Vector3 } = {}
		for _, cluster in (workspace :: any).Map.OpenWorld.FoliageClusters:GetChildren() do
			for _, plant in cluster:GetChildren() do
				local first = plant:FindFirstChildWhichIsA("BasePart", true)
				if not first or first:GetAttribute(KEPT .. "CFrame") ~= nil then
					continue -- moved by an earlier draw
				end
				local p = first.CFrame.Position
				if p.X > -2925 and p.X < -2860 and p.Z > 2885 and p.Z < 2965 then
					local move = v3(-45, ground(p.X - 45, p.Z) - ground(p.X, p.Z), 0)
					for _, d in plant:GetDescendants() do
						if d:IsA("BasePart") then
							moves[d] = move
						end
					end
				end
			end
		end
		for d, move in moves do
			alter(d, { CFrame = d.CFrame + move })
		end
	end

	-- Driftwood Key: the greybox keel, two boards and mast become a wreck the same hand drew
	local function driftwood()
		local keel = (pieces("^Keel$")[1] or ServerStorage[REPLACED].Wreck.Keel).CFrame
		replace("^Keel$")
		replace("^Side$")
		replace("^Mast$")
		local WOOD = rgb(150, 132, 108)
		hulk(keel * CFrame.new(0, -1.4, 0), 50, 0.35, 1, WOOD)
		for i, m in -- the mast came down on the seaward side and broke; its yard lies across it
			{
				{ v3(13, 0.7, 9), v3(19, 0.7, -6), 2 :: any },
				{ v3(19.4, 0.6, -7), v3(23, 0.6, -22), 1.5 :: any },
				{ v3(14, 1.6, -9), v3(27, 1, -1), 1 :: any },
			}
		do
			local ends = {}
			for k = 1, 2 do
				local p = keel * (m[k] * v3(1, 0, 1))
				ends[k] = v3(p.X, ground(p.X, p.Z) + m[k].Y, p.Z)
			end
			beam("ShipMast", CFrame.identity, ends[1], ends[2], m[3] :: any, tone(WOOD, 0.78 + 0.12 * i), i < 3)
		end
		local GREY = rgb(124, 110, 96)
		for i, r in { { -14, 12, 0.4 }, { -17, 2, 1.2 }, { -12, -20, 2.2 } } do -- crates and a barrel washed up beside it
			local p = keel * v3(r[1], 0, r[2])
			local at = CFrame.new(p.X, ground(p.X, p.Z) + 1.2, p.Z) * CFrame.Angles(0.2, r[3], 0.14)
			block("ShipCrate", v3(4 - i * 0.5, 3.4 - i * 0.4, 3.6), at, tone(GREY, 0.94), true)
			block("ShipCrate", v3(4.3 - i * 0.5, 0.6, 3.9), at * CFrame.new(0, 0.6, 0), tone(GREY, 0.66))
		end
		-- the dune over the wreck: rocks the sand has half buried, dry grass in their lee and one dead tree on the
		-- shoulder. The top itself stays bare: people glide from it.
		local cx, cz = -2400, 5050
		for i, r in { { 86, 34, 32 }, { 97, 14, 15 }, { 30, 74, 20 }, { 76, -46, 17 }, { 112, -36, 13 } } do
			local size = v3(r[3] * 1.2, r[3] * 0.8, r[3])
			boulder(cx + r[1], cz + r[2], size, tone(rgb(142, 122, 104), 0.84 + 0.06 * (i % 3)), 0.16, true)
		end
		for i, t in
			{
				{ 76, 14, 1.7 },
				{ 70, 22, 1.3 },
				{ 44, 86, 1.6 },
				{ 36, 91, 1.2 },
				{ 104, 38, 2 },
				{ 46, 34, 1.5 },
				{ 38, 42, 1.1 },
			}
		do
			local at = CFrame.new(cx + t[1], foot(cx + t[1], cz + t[2], t[3]), cz + t[2])
			piece("GoldenTallGrass", at * CFrame.Angles(0, i * 1.7, 0), t[3], { Grass = rgb(146, 144, 76) })
		end
		local tx, tz = cx + 34, cz - 32
		local tree = CFrame.new(tx, foot(tx, tz, 2), tz) * CFrame.Angles(0.1, 0.6, -0.24)
		piece("DeadTree_A", tree, 1.3, { Bark = tone(WOOD, 0.72) }, true)
	end

	-- Astral & Abyssal Enclave: one great ring of two halves, pale star stone and black basalt, broken where they meet
	local function enclave()
		local STAR, VOID = rgb(188, 184, 206), rgb(64, 58, 76)
		local BRASS, VIOLET = rgb(196, 170, 118), rgb(116, 94, 150)
		local cx, cz = -404, 2898
		local ring = CFrame.new(cx, ground(cx, cz) + 7, cz) * CFrame.Angles(0, 0.2, 0) * CFrame.Angles(0.2, 0, 0.08)
		local R = 27
		for i = 1, 13 do -- its lowest stones lie in the slope
			local a = math.rad(-34 + i * 18)
			local pale = i >= 7
			if i == 6 or i == 7 then
				continue -- the break at the crown
			end
			local color = if pale then STAR else VOID
			local at = ring * CFrame.new(R * math.cos(a), R * math.sin(a), 0) * CFrame.Angles(0, 0, a)
			block("RingStone", v3(7, 9, 6 + i % 2 * 0.3), at, tone(color, 0.86 + 0.13 * (i % 2)), true)
			block("RingBand", v3(1.6, 8.6, 7), at * CFrame.new(3.1, 0, 0), tone(color, 0.72))
			block("RingInlay", v3(0.9, 8.4, 6.5), at * CFrame.new(-1.6, 0, 0), if pale then BRASS else VIOLET)
			if i % 3 == 0 then
				for _, z in { -3.2, 3.2 } do
					local mark = at * CFrame.new(0.8, 0, z) * CFrame.Angles(0, 0, math.pi / 4)
					block("RingMark", v3(2.4, 2.4, 0.5), mark, if pale then tone(BRASS, 1.16) else tone(VIOLET, 1.2))
				end
			end
		end
		for i, a in { 77, 97 } do -- the two torn ends
			local at = ring * CFrame.Angles(0, 0, math.rad(a)) * CFrame.new(R, 0, 0)
			local cut = at
				* CFrame.new(0, if i == 1 then -3 else 1, 0)
				* CFrame.Angles(if i == 1 then 0 else math.pi, math.pi / 2, 0)
			slope("PillarBreak", v3(5.6, 5, 6), cut, if i == 1 then tone(VOID, 1.1) else STAR)
		end
		for i, r in { { 8, 13, 0.5 }, { -5, 17, 1.4 }, { 15, 21, 2.3 } } do -- what fell lies downhill
			local p = (ring * CFrame.new(r[1], 0, r[2])).Position
			local at = CFrame.new(p.X, foot(p.X, p.Z, 3) + 2.2, p.Z) * CFrame.Angles(0.3, r[3], 0.24)
			block("RingStone", v3(6.4, 7 - i, 5.6), at, if i == 2 then STAR else VOID, true)
			block("RingInlay", v3(0.9, 7.2 - i, 5.9), at * CFrame.new(-1.4, 0, 0), if i == 2 then BRASS else VIOLET)
		end
		-- between the halves: a sky dial, half pale and half black, that no longer agrees with itself
		local dx, dz = cx + 1, cz + 3
		local high = ground(dx, dz) -- the slope's highest point under it: the dial lies level above that
		for i = 0, 7 do
			local a = i * math.pi / 4
			high = math.max(high, ground(dx + 7.4 * math.cos(a), dz + 7.4 * math.sin(a)))
		end
		local dial = CFrame.new(dx, high - 0.7, dz) * CFrame.Angles(0, 0.2, 0)
		local deep = high + 0.4 - foot(dx, dz, 8)
		drum("DialFoot", deep, 17, dial * CFrame.new(0, 1.1 - deep / 2, 0), rgb(116, 110, 128), true)
		drum("DialTop", 0.7, 14.6, dial * CFrame.new(0, 1.2, 0), tone(STAR, 0.94), true)
		block("DialHalf", v3(6.6, 0.3, 12), dial * CFrame.new(3.5, 1.5, 0), VOID)
		for i = 0, 7 do
			local at = dial * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 1.7, -5.6)
			block("DialMark", v3(0.6, 0.2, 2.4), at, if i % 2 == 0 then BRASS else VIOLET)
		end
		slope(
			"DialGnomon",
			v3(0.8, 6.4, 6.4),
			dial * CFrame.new(0, 4.8, 0.6) * CFrame.Angles(0, 0.5, 0),
			tone(BRASS, 0.9)
		)
		for i, r in { { 23, 9, 9 }, { 27, 4, 14 }, { 31, 11, 7 }, { 20, 15, 5 } } do -- dark crystal by the black half
			local p = (ring * CFrame.new(r[1], 0, r[2])).Position
			shard(
				CFrame.new(p.X, foot(p.X, p.Z, 1.4), p.Z) * CFrame.Angles(0.16, i, -0.2),
				2.4 + r[3] * 0.1,
				r[3],
				tone(VIOLET, 0.66 + 0.1 * i)
			)
		end
		for i, r in { { -24, 9, 8 }, { -30, 5, 12 }, { -33, 13, 6 } } do -- star steles by the pale half
			local p = (ring * CFrame.new(r[1], 0, r[2])).Position
			local at = CFrame.new(p.X, foot(p.X, p.Z, 2), p.Z) * CFrame.Angles(-0.06 * i, 0.3 * i, 0.05 * i)
			block("Stele", v3(4, r[3], 1.8), at * CFrame.new(0, r[3] / 2, 0), tone(STAR, 0.8 + 0.07 * i), true)
			block(
				"SteleMark",
				v3(1.6, 1.6, 2.1),
				at * CFrame.new(0, r[3] - 2, 0) * CFrame.Angles(0, 0, math.pi / 4),
				BRASS
			)
		end
		glow("DialLamp", v3(1.2, 1.6, 1.2), dial * CFrame.new(0, 2.3, 4.6), 26)
	end

	-- Mossmouth Strand: a stone head as big as a house, sunk to its chin in the dune, asleep with its mouth open
	local function mossmouth()
		local STONE, DARK = rgb(146, 146, 134), rgb(40, 42, 44)
		local hx, hz = -3606, 1092
		local h = CFrame.new(hx, ground(hx, hz) - 3.4, hz) * CFrame.Angles(0, 0.3, 0) * CFrame.Angles(-0.1, 0, 0.09)
		block("Head", v3(28, 24, 23), h * CFrame.new(0, 11, 2.6), tone(STONE, 0.8), true)
		rock(v3(35, 20, 31), h * CFrame.new(0, 26, 6), tone(STONE, 0.94), true)
		rock(v3(34, 20, 26), h * CFrame.new(0, 7, 7.6), tone(STONE, 0.72), true)
		block("Brow", v3(12.6, 3.6, 5), h * CFrame.new(-6.6, 21.6, -11.8) * CFrame.Angles(0, 0, 0.1), tone(STONE, 1.08))
		block("Brow", v3(12.6, 3.6, 5), h * CFrame.new(6.6, 21.6, -11.8) * CFrame.Angles(0, 0, -0.1), tone(STONE, 1.08))
		slope("Nose", v3(6, 13, 7), h * CFrame.new(0, 16, -13.4), tone(STONE, 1), true)
		block("Nose", v3(8, 2.4, 5), h * CFrame.new(0, 10.2, -13.4), tone(STONE, 0.84))
		for _, x in { -1, 1 } do
			block("EyeHollow", v3(7.4, 4.6, 1), h * CFrame.new(x * 7.6, 17.4, -10.4), DARK)
			block(
				"EyeLid",
				v3(7.8, 2.6, 2.4),
				h * CFrame.new(x * 7.6, 18.4, -11) * CFrame.Angles(0.2, 0, 0),
				tone(STONE, 0.92)
			)
			block("EyeLid", v3(7.4, 1, 2), h * CFrame.new(x * 7.6, 15.2, -11), tone(STONE, 1.12))
			rock(v3(9, 9, 6), h * CFrame.new(x * 10.6, 10.8, -10), tone(STONE, 0.98), true)
			block(
				"Ear",
				v3(3.4, 12, 6),
				h * CFrame.new(x * 15.4, 14, 0) * CFrame.Angles(0, x * 0.3, x * 0.06),
				tone(STONE, 0.9),
				true
			)
			block(
				"MouthSide",
				v3(4, 8.6, 5),
				h * CFrame.new(x * 9.4, 4.6, -12.2) * CFrame.Angles(0, 0, x * 0.1),
				tone(STONE, 0.86),
				true
			)
		end
		block("MouthDark", v3(16, 8.6, 1), h * CFrame.new(0, 4.4, -11), DARK)
		block("Lip", v3(20, 2.2, 5.6), h * CFrame.new(0, 8.4, -12.6), tone(STONE, 1.06), true)
		block("Lip", v3(18, 3, 6), h * CFrame.new(0, 0.6, -13.4), tone(STONE, 1.02), true)
		for i = 0, 3 do
			local tall = 1.6 + (i * 7 % 3) * 0.4
			block("Tooth", v3(2.6, tall, 1.6), h * CFrame.new(-4.6 + i * 3.1, 7.4 - tall / 2, -13.2), tone(STONE, 1.2))
		end
		for _, m in { { 0, 35, 7, 31, 6, 25 }, { -9, 31.6, -5, 14, 5, 9 }, { -15, 22, 7, 5, 9, 12 } } do
			rock(v3(m[4], m[5], m[6]), h * CFrame.new(m[1], m[2], m[3]), tone(IVY, roll(0.78, 1)), true)
		end
		-- moss draped over the brow, its foot swung out so that no edge of the brow cuts it in two
		for _, m in { { -10.6, 4.9, 0.14 }, { -7.7, 2.4, -0.07 }, { 10.1, 4, -0.17 } } do
			local long = roll(4, 9)
			local hang = h * CFrame.new(m[1], 24, -14.6) * CFrame.Angles(0, 0, m[3]) * CFrame.Angles(0.2, 0, 0)
			local at = hang * CFrame.new(0, -long * 0.36, 0.5)
			rock(v3(m[2], long * 1.25, 2.6), at, tone(IVY, roll(0.78, 1))).Name = "Moss"
		end
		piece(
			"WindsweptPine",
			h * CFrame.new(5, 35, 8) * CFrame.Angles(0.1, 2.2, -0.09),
			0.46,
			{ Bark = rgb(88, 70, 58), Leaf = rgb(92, 122, 72) }
		)
		-- four fingers of the hand under the sand, worn unlike: x, width, turn, lean, curl of the tip
		for n, f in
			{
				{ -20.4, 2.9, 0.1, -0.1, -0.8 },
				{ -24.1, 3.9, 0.34, -0.03, -1.05 },
				{ -28.2, 3, 0.3, 0.06, -0.65 },
				{ -32.2, 2.6, 0.62, 0.15, -0.9 },
			}
		do
			local i, x, w = n - 1, f[1], f[2]
			local p = (h * CFrame.new(x, 0, -9 + math.abs(i - 1.4) * 1.6)).Position
			local tall = 5.4 - math.abs(i - 1.3) * 1.2
			local at = CFrame.new(p.X, foot(p.X, p.Z, 1.4), p.Z)
				* CFrame.Angles(0, f[3], 0)
				* CFrame.Angles(-0.12, 0, f[4])
			-- two long stones deep in each other, each turned its own way, or the knuckle reads as a ball on a post
			local long = tall * 1.6 + 3
			local root = at * CFrame.new(0, tall + 1.4 - long / 2, 0) * CFrame.Angles(0, i * 0.6, 0)
			rock(v3(w * 1.3, long, w * 1.2), root, tone(STONE, 0.94), true).Name = "Finger"
			local tip = at * CFrame.new(0, tall - 0.6, 0) * CFrame.Angles(f[5], 0, 0) * CFrame.new(0, 1.6, -0.2)
			rock(v3(w * 1.05, 7, w * 1.05), tip * CFrame.Angles(0, 2.2 + i * 1.1, 0), tone(STONE, 0.98)).Name = "Finger"
		end
	end

	-- Sylvan Strand: two old trees that grew into one round gate toward the sea
	local function sylvan()
		local BARK, LEAF, BLOOM = rgb(112, 90, 74), rgb(96, 142, 88), rgb(222, 188, 200)
		local gx, gz = 3652, 2700
		local g = CFrame.lookAt(v3(gx, ground(gx, gz), gz), v3(gx - 10, ground(gx, gz), gz))
		local R = 15
		for _, side in { -1, 1 } do
			for strand = 0, 1 do -- a thick trunk and a thin one wound about it
				local points = {}
				for k = 0, 6 do
					local a = math.rad(-39 + k * 21)
					local r = R + (if strand == 1 then 2.2 * math.sin(k * 1.7) else 0.5 * math.sin(k * 2.1 + side))
					local z = if strand == 1 then 2.4 * math.cos(k * 1.7) else 0.8 * math.sin(k + side)
					table.insert(points, v3(side * r * math.cos(a), 12 + R * math.sin(a) + strand * 0.6, z))
				end
				points[1] = v3(side * (15 + strand * 1.6), -1, strand * 1.4) -- it stands, it does not curl in
				for k = 1, 6 do
					local w = (if strand == 0 then 5.4 else 2.3) * (1 - 0.075 * k)
					beam(
						"GateTrunk",
						g,
						points[k],
						points[k + 1],
						w,
						tone(BARK, 0.74 + 0.06 * k + strand * 0.14),
						strand == 0
					)
				end
			end
			for k = 0, 2 do -- roots that hold the sand
				local base = (
					g
					* CFrame.new(side * 14.6, 0, 0)
					* CFrame.Angles(0, (k - 1) * 0.9 - side * math.pi / 2, 0)
				)
				local out = (base * CFrame.new(0, 0, -9)).Position
				beam(
					"GateRoot",
					CFrame.identity,
					base.Position + v3(0, 2.6, 0),
					v3(out.X, ground(out.X, out.Z) - 0.4, out.Z),
					2.2,
					tone(BARK, 0.7 + 0.08 * k)
				)
			end
		end
		for i, c in
			{
				{ -13, 25, 0, 15, 9, 13 },
				{ -4, 31, 1, 17, 10, 14 },
				{ 7, 31, -1, 16, 9, 13 },
				{ 15, 24, 1, 13, 8, 12 },
				{ -18, 18, 1, 9, 7, 9 },
				{ 1, 35, 0, 12, 7, 11 },
				{ 19, 17, -1, 8, 6, 8 },
			}
		do
			rock(
				v3(c[4], c[5], c[6]),
				g * CFrame.new(c[1], c[2], c[3]) * CFrame.Angles(0, i, 0),
				tone(LEAF, if i % 3 == 0 then 1.22 else 0.8 + 0.07 * i),
				true
			)
		end
		for i, c in { { -8, 35.4, -3, 6 }, { 9, 35, -4, 5 }, { -17, 27, -4, 4.4 }, { 3, 27.4, -5.4, 5 } } do
			rock(v3(c[4], c[4] * 0.6, c[4]), g * CFrame.new(c[1], c[2], c[3]), tone(BLOOM, 0.9 + 0.04 * i))
		end
		for i, x in { -9, -5.4, 4.6, 8.4 } do -- flower strands in the gate's crown
			local long = 4 + (i * 5 % 4)
			local top = g * CFrame.new(x, 12 + math.sqrt(R * R - x * x) - 1.6, 0)
			block("GateVine", v3(0.3, long, 0.3), top * CFrame.new(0, -long / 2, 0), tone(LEAF, 0.8))
			block(
				"GateBloom",
				v3(1.1, 1.3, 1.1),
				top * CFrame.new(0, -long, 0) * CFrame.Angles(0, i, 0.4),
				tone(BLOOM, 0.96)
			)
		end
		block("GateVine", v3(0.3, 5.4, 0.3), g * CFrame.new(0, 23.4, 0), tone(BARK, 0.6))
		glow("GateLamp", v3(1.7, 2.3, 1.7), g * CFrame.new(0, 19.8, 0), 26)
		block("GateLampCap", v3(2.3, 0.5, 2.3), g * CFrame.new(0, 21.1, 0), rgb(74, 62, 58))
		for i = 0, 5 do -- stepping stones through it, down to the sea
			local p = g * v3(roll(-1.6, 1.6), 0, -12 + i * 5.6)
			local at = CFrame.new(p.X, ground(p.X, p.Z) + 0.1, p.Z) * CFrame.Angles(0, roll(0, 3), -0.06)
			block("GateStep", v3(roll(4.4, 6), 0.7, roll(3.4, 4.4)), at, tone(rgb(166, 158, 140), roll(0.88, 1.08)))
		end
	end

	-- Gullstone: a sea arch shaped like a gull that bows its head to the sand
	local function gullstone()
		local CHALK = rgb(170, 168, 170)
		local gx, gz = -752, 4338
		local g = CFrame.new(gx, ground(gx, gz), gz) * CFrame.Angles(0, 0.24, 0)
		local neck = {
			v3(-22, -5, 0),
			v3(-23, 9, 1),
			v3(-20, 22, 0),
			v3(-12, 33, -1),
			v3(0, 39, 0),
			v3(12, 38, 0),
			v3(21, 31, 0),
			v3(25, 22, 0),
			v3(25, 13, 0),
		}
		for i = 1, #neck - 1 do
			local w = ({ 15, 13, 12, 13, 14, 11, 7.6, 5 })[i]
			local color = if i >= 6 then rgb(178, 148, 104) else CHALK
			beam("ArchRock", g, neck[i], neck[i + 1], w, tone(color, 0.78 + 0.05 * (i % 3) + 0.02 * i), i < 6)
			if i < 6 then
				local at = g * CFrame.new((neck[i] + neck[i + 1]) / 2)
				rock(v3(w * 1.34, w * 1.2, w * 1.3), at * CFrame.Angles(0, i, 0), tone(CHALK, 0.72 + 0.05 * i), i < 4)
			end
		end
		rock(v3(22, 6, 15), g * CFrame.new(-1, 45.4, 0), rgb(226, 226, 222), true)
		rock(v3(11, 5, 13), g * CFrame.new(-14, 38.6, 0) * CFrame.Angles(0, 0, 0.7), rgb(214, 216, 216))
		for _, z in { -8.4, 8.4 } do -- the eye
			drum("ArchEye", 0.8, 3.4, g * CFrame.new(5, 40.6, z) * CFrame.Angles(math.pi / 2, 0, 0), rgb(54, 52, 60))
		end
		for i, r in { { -31, -7, 11 }, { -28, 9, 14 }, { -12, -8, 8 }, { 27, 6, 6 }, { 18, -11, 5 } } do
			local p = g * v3(r[1], 0, r[2])
			local s = boulder(p.X, p.Z, v3(r[3] * 1.2, r[3], r[3]), tone(CHALK, 0.7 + 0.05 * i), 0.14, true)
			rock(v3(r[3] * 0.9, r[3] * 0.3, r[3] * 0.8), s.CFrame * CFrame.new(0, r[3] * 0.4, 0), rgb(216, 218, 216))
		end
		-- up close, under the beak: a nest of driftwood with three eggs
		local p = g * v3(23, 0, -2)
		local nest = CFrame.new(p.X, ground(p.X, p.Z), p.Z)
		for i = 0, 8 do
			local at = nest
				* CFrame.Angles(0, i * 0.7, 0)
				* CFrame.new(0, 0.5 + 0.3 * (i % 3), -2.6)
				* CFrame.Angles(0, 0.2, roll(-0.2, 0.2))
			block("NestTwig", v3(roll(3, 4.6), 0.6, 0.6), at, tone(rgb(140, 118, 92), roll(0.8, 1.15)))
		end
		for i = 0, 2 do
			local egg = Instance.new("Part")
			egg.Shape = Enum.PartType.Ball
			egg.Size = v3(1.5, 1.5, 1.5)
			paint(egg, "NestEgg", nest * CFrame.Angles(0, i * 2.1, 0) * CFrame.new(0, 0.9, -0.9), rgb(196, 206, 208))
		end
	end

	-- hard bands of rock right through a sea stack, tilted and at uneven heights, so its wall never runs straight from the sea
	-- to its top. The one in the water is slim, for boats pass there, and so is the top one: a wide one looks like a hat.
	-- `lean` moves single bands off the middle (X, Z) and turns them (Y)
	local function bands(s: any, i: number, shares: { number }, lean: { Vector3 }?)
		local SEA: number = Kit.shared("WorldLayout").SEA_Y
		for k, share in shares do
			local low, top = share < 0.1, k == #shares
			local wide = 2 * s.r * (if low then roll(1.2, 1.36) elseif top then roll(1.1, 1.24) else roll(1.28, 1.48))
			local y = SEA + s.h * (share + roll(-0.05, 0.05))
			local high = if top then roll(10, 16) else roll(18, 32)
			local deep = wide * (if low then roll(0.88, 1) else roll(0.93, 1.05))
			local a, out = i % 3 * 0.5 + k * math.pi, if low then 0 else 0.12 * s.r
			local loose, tilt = if low then 4 else 2, if low then 0.12 else 0.22
			local off = if lean then lean[k] else Vector3.zero
			local x, z = s.c.X + math.cos(a) * out + off.X, s.c.Y + math.sin(a) * out + off.Z
			rock(
				v3(wide, high, deep),
				CFrame.new(x + roll(-loose, loose), y, z + roll(-loose, loose))
					* CFrame.Angles(0, roll(0, 6.28) + off.Y, 0)
					* CFrame.Angles(k % 2 * math.pi + roll(-tilt, tilt), 0, roll(-tilt, tilt)),
				tone(rgb(158, 140, 110), 0.86 + 0.09 * ((i + k) % 3)),
				true
			)
		end
	end
	-- Quill Stacks: a stone quill stands in the highest stack as if someone had stopped writing there
	local function quills()
		local IVORY, VANE, LEDGE = rgb(206, 196, 176), rgb(74, 80, 112), rgb(158, 140, 110)
		local SEA: number = Kit.shared("WorldLayout").SEA_Y
		local STACKS, ARCH = Kit.shared("SeaLayout").STACKS, Kit.shared("SeaLayout").ARCH
		local function quill(x: number, z: number, long: number, yaw: number, lean: number, torn: boolean)
			local at = CFrame.new(x, foot(x, z, 3) - 2, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, lean)
			local k = long / 70
			local bend = -0.05
			for i = 0, 7 do
				local w = (3.6 - 0.36 * i) * k
				local seg = long / 8
				beam("QuillShaft", at, v3(0, 0, 0), v3(0, seg, 0), w, tone(IVORY, 0.8 + 0.03 * i), true)
				if i >= 2 then
					local half = ({ 7, 11, 12.6, 11.6, 9, 5 })[i - 1] * k
					for _, side in { -1, 1 } do
						if torn and side == 1 and (i == 4 or i == 5) then
							continue
						end
						local reach = half * (if side == 1 then 0.72 else 1)
						for s = 0, 1 do
							local barb = at
								* CFrame.new(side * (reach / 2 + 0.4 * k), seg * (0.3 + 0.5 * s) + 2 * k, 0)
								* CFrame.Angles(0, 0, side * 0.62)
							local color = if i == 7
								then rgb(204, 208, 216)
								else tone(VANE, 0.5 + 0.06 * i + (if s == 1 then 0.1 else 0))
							block("QuillVane", v3(reach * 1.18, seg * 0.56, 1.5 * k + 0.3 * s), barb, color, true)
						end
					end
				end
				at = at * CFrame.new(0, seg, 0) * CFrame.Angles(0, 0, bend * (if lean > 0 then -1 else 1))
			end
			peak("QuillTip", at * CFrame.new(0, -1, 0), 4 * k, 9 * k, rgb(204, 208, 216))
		end
		far("QuillSkyline", function()
			quill(450, 4800, 210, 1.4, 0.38, true)
			quill(700, 4980, 140, -0.4, -0.3, false)
			-- the stacks they stand on: the ink that ran down from the great quill
			local INK = rgb(30, 28, 46)
			local function side(x: number, z: number, a: number, y: number): CFrame -- on the stack's wall, -Z outward
				local r = 48
				while r > 4 and ground(x + math.cos(a) * r, z + math.sin(a) * r) < y do
					r -= 1
				end
				return CFrame.new(x + math.cos(a) * r, y, z + math.sin(a) * r) * CFrame.Angles(0, -a - math.pi / 2, 0)
			end
			for _, a in { 1.2, -1.7 } do -- the sides where the bands below hardly stand out: they would hide it
				local top = side(450, 4800, a, 128).Position
				for i, y in { 112, 92, 66 } do
					local low = side(450, 4800, a + 0.04 * i, y).Position
					beam("StackInk", CFrame.new(), top, low, 7.6 - 1.6 * i, INK, true)
					top = low
				end
			end
		end)
		local LOW = { [2] = { 0.03, 0.49, 0.77 }, [4] = { 0.03, 0.53, 0.74 }, [6] = { 0.03, 0.47, 0.74 } }
		local LEAN = {
			[5] = { v3(0, 0, 0), v3(0, 0, 0), v3(0, 0, 0), v3(-1.5, 0, -13) }, -- its top band is a ledge on one side, no hat
			[6] = { v3(0, 0, 0), v3(-2.2, 0.4, 0.3), v3(3, 0.74, 3.9) },
		}
		for i = 1, 7 do
			bands(STACKS[i], i, LOW[i] or { 0.02, 0.3, 0.44, 0.78 }, LEAN[i])
		end
		for i, r in { { 440, 4790, 9 }, { 462, 4794, 7 }, { 452, 4812, 8 }, { 694, 4974, 6 }, { 707, 4983, 5 } } do
			boulder(r[1], r[2], v3(r[3] * 1.2, r[3] * 0.8, r[3]), tone(rgb(132, 134, 144), 0.76 + 0.06 * i), 0.1, true)
		end
		-- the three low stacks have room for few bands: a rock half sunk in the wall breaks the longest bare stretch of each
		for _, r in { { 2, 4.36, 35.5 }, { 4, 2.27, 34.8 }, { 6, 4.89, 27.2 } } do
			local s = STACKS[r[1]]
			local x, z = s.c.X + (s.r - 1.5) * math.cos(r[2]), s.c.Y + (s.r - 1.5) * math.sin(r[2])
			rock(
				v3(16, 20, 17),
				CFrame.new(x, SEA + r[3], z) * CFrame.Angles(0.2, r[2] * 3, 0.1),
				tone(LEDGE, 0.98),
				true
			)
		end
		-- the lone stacks that mark the sea's corners
		bands(STACKS[8], 8, { 0.27, 0.56, 0.74 })
		bands(STACKS[10], 10, { 0.22, 0.5, 0.78 })
		bands(STACKS[11], 11, { 0.21, 0.59, 0.78 })
		bands(STACKS[12], 12, { 0.18, 0.6, 0.73 })
		-- the ninth: the wind that lifts gliders climbs its south face, so its bands lean north
		bands(STACKS[9], 0, { 0.21, 0.59, 0.81 }, { v3(0.4, 2.76, -8.4), v3(0.2, 3.22, -0.9), v3(2.5, 1.53, -9) })
		-- the legs of the rock arch: in the water they lean away from the way between them, over the masts they need not
		bands(ARCH.legs[1], 1, { 0.03, 0.46, 0.72 }, { v3(-3.8, 0, -2.4), v3(0.1, 0, -1.6), v3(-3.3, 0, 6) })
		bands(ARCH.legs[2], 2, { 0.03, 0.54, 0.72 }, { v3(3.8, 0, 2.4), v3(-2, 0, -2.2), v3(-6, 0, 1.3) })
	end

	-- Inkwell Atoll: the pot itself, a broken ring of black basalt in the lagoon, still half full of ink
	local function inkwell()
		local STONE, INK = rgb(74, 72, 90), rgb(30, 28, 46)
		local SEA: number = Kit.shared("WorldLayout").SEA_Y
		local at = CFrame.new(1900, SEA, 5150) * CFrame.Angles(0, math.atan2(1130, 2200), 0) -- -Z toward the atoll's gap
		far("InkwellSkyline", function()
			-- a belly that leans out and a shoulder that leans in, under one rim; the pot is broken left and right of the way
			-- in (two stones are gone, 18.5 wide for a boat) and in two notches
			local n, RIM = 16, 28
			local shade = { 0.66, 1.24, 1.8, 1.2 }
			for i = 1, n - 2 do
				local turn = i + 0.5 + (7.5 - i) * 0.03 -- closer together than in a whole pot: their feet lean into the way in
				local out = at * CFrame.Angles(0, turn / n * 2 * math.pi, 0)
				local color = tone(STONE, shade[i % 4 + 1])
				local belly = out * CFrame.new(0, 6, -27.4) * CFrame.Angles(-0.3, 0, 0)
				block("PotSide", v3(11.9, 17, 5), belly, color, true)
				local shoulder = out * CFrame.new(0, 19.9, -27.6) * CFrame.Angles(0.32, 0, 0)
				if i == 1 or i == n - 2 or i % 5 == 0 then
					local fall = CFrame.Angles(0, if i == 1 or i == 5 then math.pi / 2 else -math.pi / 2, 0)
					slope(
						"PillarBreak",
						v3(5, 6, 11.4),
						shoulder * CFrame.new(0, -4.5, 0) * fall,
						tone(color, 1.12),
						true
					)
				else
					block("PotSide", v3(11.7, 15.4, 5), shoulder, tone(color, 1.12), true)
					block("PotLip", v3(11.4, 2.6, 7), out * CFrame.new(0, RIM, -26), tone(STONE, 1.5), true)
					block("PotLip", v3(11, 1, 6.4), out * CFrame.new(0, RIM - 1.7, -26), rgb(168, 138, 84))
				end
				if i % 3 == 0 then -- ink that ran over the rim
					local x, w = roll(-2.4, 2.4), 3 + i % 4
					block("PotInk", v3(w, 15, 0.8), shoulder * CFrame.new(x, 0, -2.7), INK)
					block("PotInk", v3(w * 0.55, 6 + i % 5, 0.8), belly * CFrame.new(x + w * 0.2, 5, -2.7), INK)
				end
			end
		end)
		for i = 1, 14 do -- the reef it sits on
			rock(
				v3(roll(13, 16), roll(8, 11), roll(8, 10)),
				at
					* CFrame.Angles(0, (i + roll(0.3, 0.7)) / 8 * math.pi, 0)
					* CFrame.new(0, -1, -28)
					* CFrame.Angles(0, roll(-0.3, 0.3), 0),
				tone(STONE, roll(0.56, 0.7)),
				true
			)
		end
		drum("PotInk", 1, 50, at * CFrame.new(0, 0.3, 0), INK)
		drum("PotInk", 1.1, 30, at * CFrame.new(3, 0.32, 4), tone(INK, 1.4))
		drum("PotInk", 0.8, 21, at * CFrame.new(1, 0.2, -31), INK) -- and out through the break
		for i, r in { { -13, -36, 12 }, { 15, -39, 8 }, { 19, -33, 16 }, { -19, -31, 7 } } do -- basalt posts at the gate
			local p = at * v3(r[1], 0, r[2])
			local low = foot(p.X, p.Z, 2)
			local h = SEA - low + r[3]
			local post = CFrame.new(p.X, low, p.Z) * CFrame.Angles(0.02 * i, i, 0.03 * i)
			local color = tone(STONE, 0.72 + 0.12 * i)
			block("PotPost", v3(5, h, 5), post * CFrame.new(0, h / 2, 0), color, true)
			local turned = post * CFrame.new(0, h / 2 - 0.4, 0) * CFrame.Angles(0, math.pi / 4, 0)
			block("PotPost", v3(4.9, h - 0.8, 4.9), turned, tone(color, 1.2), true)
			slope("PillarBreak", v3(4.6, 3, 4.6), post * CFrame.new(0, h + 1.4, 0), tone(STONE, 1.36), true)
		end
		bands(Kit.shared("SeaLayout").STACKS[13], 13, { 0.02, 0.3, 0.44, 0.78 }) -- the spire on the ring behind the pot
	end

	---------------------------------------------------------------- the World Tree
	-- Only the colour its five crowns glow in from afar (Ambience FarGlow). The old golds had a green cast (hue 48 to
	-- 51), so the client's noon dimming made them khaki and its evening haze mauve. Amber keeps its hue through both:
	-- lit at the top crown, in shade at the lowest.
	local function worldTree()
		local tones = {
			F = rgb(255, 176, 84),
			B = rgb(248, 150, 60),
			E = rgb(238, 134, 50),
			C = rgb(226, 118, 44),
			A = rgb(208, 100, 40),
		}
		for letter, color in tones do
			remark(site.Kit[`LmTreeCrown{letter}`].LeafGold, "GlowColor", color)
		end
	end

	-- a solid stone of the frame `f` at (x, z), from under the lowest ground of its foot up to `top`
	local function sunk(f: CFrame, name: string, x: number, z: number, size: Vector2, top: number, color: Color3): Part
		local at = f * CFrame.new(x, top, z)
		local high = at.Y - foot(at.X, at.Z, math.max(size.X, size.Y) / 2)
		return block(name, v3(size.X, high, size.Y), at * CFrame.new(0, -high / 2, 0), color, true)
	end
	-- a dark lancet under a stone hood on a wall whose face is the XY plane of `at`, looking along -Z
	local function lancet(at: CFrame, w: number, h: number, color: Color3)
		block("Lancet", v3(w, h, 0.6), at, rgb(48, 44, 52))
		block("LancetHood", v3(w * 1.7, 1.2, 1.8), at * CFrame.new(0, h / 2 + 0.5, -0.3), color)
	end

	-- Frontier Watch: a fort on the last road east. Its walls end in broken courses beside a gate arch that has lost its
	-- crown; the tall signal keep stands on a sloped foot between corner piers, with pointed turrets round its fire.
	local function frontierWatch()
		local WATCH, TILE = rgb(150, 138, 122), rgb(158, 88, 60)
		local f = wild()
		replace("^Merlon[LW]")
		replace("^GateBanner")
		repaint("^Wall[LFB]", WATCH)
		repaint("^Tower%-?1%-?1$", tone(WATCH, 0.95))
		repaint("^Keep[CPT]", tone(WATCH, 1.12))
		repaint("^Yard$", rgb(128, 120, 104))
		-- one wall run: +X points at its breach, `out` is the side (of Z) that looks away from the yard
		local function run(at: CFrame, long: number, out: number)
			block("WallFoot", v3(long, 3.4, 8.2), at * CFrame.new(0, 0.9, 0), tone(WATCH, 0.7), true)
			block("WallString", v3(long, 1, 7), at * CFrame.new(0, 15.2, 0), tone(WATCH, 1.14))
			for i, high in { 5.4, 3, 4.2, 1.4 } do -- the old top, worn down toward the breach
				local h = high * roll(0.8, 1.2)
				local x = ((i - 0.5) / 4 - 0.5) * long
				block(
					"WallCourse",
					v3(long / 4, h, 5.4),
					at * CFrame.new(x, 18 + h / 2, 0),
					tone(WATCH, roll(0.9, 1.08)),
					true
				)
			end
			local side = CFrame.new(roll(-3, 3), 6, out * 4.8) * CFrame.Angles(0, if out == 1 then math.pi else 0, 0)
			slope("Buttress", v3(3.4, 13, 3.8), at * side, tone(WATCH, 0.86), true)
		end
		for _, side in { -1, 1 } do
			for _, half in { -1, 1 } do
				run(f * CFrame.new(side * 40, 0, half * 24) * CFrame.Angles(0, half * math.pi / 2, 0), 28, side * half)
				local turn = CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
				run(f * CFrame.new(side * 24, 0, half * 40) * turn, 30, -side * half)
				if side ~= -1 or half ~= 1 then -- the three low towers
					local at = f * CFrame.new(side * 40, 0, half * 40)
					block("TowerFoot", v3(17.4, 7, 17.4), at * CFrame.new(0, 2.5, 0), tone(WATCH, 0.7), true)
					block("TowerCourse", v3(15.4, 1.4, 15.4), at * CFrame.new(0, 26, 0), tone(WATCH, 1.14))
					block("TowerCrown", v3(17.4, 3, 17.4), at * CFrame.new(0, 37.8, 0), tone(WATCH, 1.1), true)
					for k = 0, 3 do
						local h = roll(3, 6)
						local corner = CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(6.2, 39.3 + h / 2, 6.2)
						block("TowerMerlon", v3(4.6, h, 4.6), at * corner, tone(WATCH, roll(0.96, 1.12)), true)
					end
					lancet(at * CFrame.new(0, 18, -7.1), 2, 8, tone(WATCH, 1.14))
				end
			end
			-- the gate: a pier on each wall's end; the arch between them broke
			local pier = f * CFrame.new(side * 11.9, 0, -40)
			block("GatePier", v3(6, 28, 6.7), pier * CFrame.new(0, 13, 0), tone(WATCH, 1.04), true)
			block("GateCap", v3(7.6, 2, 8.4), pier * CFrame.new(0, 28, 0), tone(WATCH, 1.18), true)
			tornBanner(pier * CFrame.new(0, 23, -3.8), 4, 11, rgb(168, 78, 48))
			for k = 0, if side == -1 then 1 else 0 do
				local at = pier * CFrame.new(-side * (1.6 + k * 3.7), 31 + k * 3.7, 0)
				local size = v3(5.4, 5.4, 6 - k * 0.4)
				block(
					"ArchStone",
					size,
					at * CFrame.Angles(0, 0, side * (0.42 + k * 0.4)),
					tone(WATCH, 0.96 + 0.08 * k)
				)
			end
		end
		local keep = f * CFrame.new(-40, 0, 40)
		for i = 0, 3 do
			local face = keep * CFrame.Angles(0, i * math.pi / 2, 0) -- -Z looks out
			slope("KeepFoot", v3(20, 36, 7), face * CFrame.new(0, 17, -13.4), tone(WATCH, 0.74), true)
			local tall = 112 + 22 * (i % 2)
			block("KeepPier", v3(5, tall, 5), face * CFrame.new(10.6, tall / 2 - 1, -10.6), tone(WATCH, 0.84), true)
			local point = face * CFrame.new(10.6, tall + 4, -10.6)
			slope("PierPoint", v3(5, 10, 5), point, tone(WATCH, 1.1), true)
			for k = 0, 1 do
				lancet(face * CFrame.new(0, 64 + k * 92 + i * 9, -10.1), 3.2, 12, tone(WATCH, 1.16))
			end
			for _, x in { -7, 7 } do -- corbels carry the crown: their deep end is up
				local at = face * CFrame.new(x, 264.2, -12) * CFrame.Angles(0, 0, math.pi)
				slope("Corbel", v3(4, 5.8, 4), at, tone(WATCH, 0.8))
			end
			if i == 2 then
				slope("TurretBreak", v3(6, 5, 6), face * CFrame.new(12, 283.5, -12), tone(WATCH, 1.04))
			else
				peak("TurretRoof", face * CFrame.new(12, 281, -12), 8.6, 15 + i, TILE)
			end
		end
		for _, y in { 144, 202 } do
			block("KeepCourse", v3(22.6, 2.6, 22.6), keep * CFrame.new(0, y, 0), tone(WATCH, 1.16))
		end
		-- stones off the walls, outside the breaches and lower than a stride
		for _, s in { { 47, -4, 0.3 }, { -48, 2, 0.8 } } do
			local at = seat(f * CFrame.new(s[1], 0, s[2]), 2) * CFrame.new(0, 1.7, 0) * CFrame.Angles(0.22, s[3], 0.12)
			block("FallenStone", v3(5, 3.4, 4), at, tone(WATCH, roll(0.8, 1)), true)
		end
	end

	-- Sunwatch: a watchtower with half its roof gone. The four posts stand round a solid core with a broken wall on
	-- three sides, and the stair climbs a stone ramp instead of hanging in the air.
	local function sunwatch()
		local STONE, TILE, WOOD = rgb(178, 160, 128), rgb(162, 92, 58), rgb(106, 78, 56)
		local f = wild()
		repaint("^Base$", tone(STONE, 0.72))
		repaint("^Corner%d$", STONE)
		repaint("^Deck$", WOOD)
		repaint("^Step%d+$", tone(STONE, 1.12))
		repaint("^Merlon%d$", tone(STONE, 1.06))
		sunk(f, "TowerFoot", 0, 0, Vector2.new(21.6, 21.6), 2.2, tone(STONE, 0.62))
		-- up to just under the lowest wall's top, so nobody who drops in is caught
		block("TowerCore", v3(11, 14, 11), f * CFrame.new(0, 10.6, 0), tone(STONE, 0.6), true)
		for i, wall in { { -math.pi / 2, 33, 9 }, { 0, 26, 12 }, { math.pi, 18, 15 } } do
			local face = f * CFrame.Angles(0, wall[1], 0) * CFrame.new(0, 0, -7.6)
			local low, high, hand = wall[2], wall[3], if i == 2 then -1 else 1
			block("WallCourse", v3(10.6, low - 3, 2.6), face * CFrame.new(0, (low + 3) / 2, 0), tone(STONE, 0.9), true)
			local upper = face * CFrame.new(hand * 2.6, low + high / 2, 0)
			block("WallCourse", v3(5.4, high, 2.5), upper, tone(STONE, 0.98), true)
			for k, x in { hand * 2.6, -hand * 2.6 } do -- both halves end in a slope that falls away from the post
				local rise = if k == 1 then 6 else 4.4
				local y = low + (if k == 1 then high else 0) + rise / 2
				local fall = CFrame.Angles(0, hand * (if k == 1 then 1 else -1) * math.pi / 2, 0)
				slope("WallBreak", v3(2.4, rise, 5.2), face * CFrame.new(x, y, 0) * fall, tone(STONE, 1.08))
			end
			lancet(face * CFrame.new(0, 12, -1.4), 2.4, 8, tone(STONE, 1.16))
		end
		block("WallCourse", v3(2.6, 44, 10.6), f * CFrame.new(-7.6, 25, 0), tone(STONE, 0.86), true) -- behind the stair
		-- the ramp under the stair: a block and a wedge under every four steps, both below the treads
		for j = 0, 3 do
			local z, top = 26 - 8 * j, 1.8 + 11.6 * j
			sunk(f, "StairRamp", -12, z, Vector2.new(4.6, 8), top, tone(STONE, 0.8 + 0.04 * j))
			local at = f * CFrame.new(-12, top + 5.8, z) * CFrame.Angles(0, math.pi, 0)
			slope("StairRamp", v3(4.6, 11.6, 8), at, tone(STONE, 0.8 + 0.04 * j), true)
			if j >= 2 then
				local side = f * CFrame.new(-14.4, top - 12, z) * CFrame.Angles(0, math.pi / 2, 0)
				lancet(side, 3.4, 12, tone(STONE, 1.1))
			end
		end
		for _, x in { -4, 4 } do
			block("Joist", v3(1.2, 1.5, 22), f * CFrame.new(x, 48.4, 0), tone(WOOD, 0.76))
		end
		-- the roof still stands on the two tall posts; its rafters reach out over the half that fell
		block("RoofBeam", v3(3, 2.4, 21), f * CFrame.new(7, 65, 0), tone(WOOD, 0.8), true)
		for i, p in CapitalParts.spire(home, "TowerRoof", f * CFrame.new(0, 66, 0), 25, 18) do
			if i == 2 or i == 3 then -- the quarters toward +X
				paint(p, "TowerRoof", p.CFrame, TILE, true)
			else
				p:Destroy()
			end
		end
		for i, long in { 9, 14, 7 } do
			local turn = CFrame.new(0.4, 82.4, (i - 2) * 1.6) * CFrame.Angles(0, (i - 2) * 0.62, 0.96)
			block("Rafter", v3(long, 0.9, 0.9), f * turn * CFrame.new(-long / 2, 0, 0), tone(WOOD, 0.9))
		end
		for _, z in { -7, 7 } do
			local at = f * CFrame.new(-7, 56, z) * CFrame.Angles(0, if z < 0 then 0.5 * math.pi else math.pi, 0)
			slope("PostBreak", v3(4, 4, 4), at, tone(STONE, 1.1))
		end
		tornBanner(f * CFrame.new(-2.4, 48.6, -10.2), 5, 15, CLOTH)
		for _, s in { { 15, -9, 8 }, { 17, 5, 6 }, { 3, 17, 7 } } do
			local at = f * CFrame.new(s[1], 0, s[2])
			boulder(at.X, at.Z, v3(s[3], s[3] * 0.6, s[3] * 0.8), tone(STONE, roll(0.7, 0.95)), 0.15, true)
		end
		local tile = seat(f * CFrame.new(-19, 0, -9), 3) * CFrame.new(0, 1, 0) * CFrame.Angles(0.1, 0.7, 0.12)
		block("FallenRoof", v3(7, 1.2, 5), tile, tone(TILE, 0.86))
	end

	-- Pilgrim's Rest: a hooded traveller in stone under a curved tile roof, before the stump of a taller spire
	local function pilgrimsRest()
		local STONE, TILE, ROBE = rgb(198, 188, 166), rgb(152, 86, 62), rgb(134, 124, 112)
		local f = wild()
		replace("^Statue$")
		replace("^Spire$")
		replace("^Roof$")
		replace("^RoofCrown$")
		repaint("^Step$", tone(STONE, 0.72))
		repaint("^Plinth$", tone(STONE, 0.84))
		repaint("^Column%d$", STONE)
		for i = 0, 3 do
			local corner = f * CFrame.Angles(0, i * math.pi / 2, 0)
			block("ColumnBase", v3(4, 1.6, 4), corner * CFrame.new(9, 2.7, 9), tone(STONE, 0.78), true)
			block("ColumnCap", v3(4, 1.4, 4), corner * CFrame.new(9, 18.6, 9), tone(STONE, 1.12))
			block("Frieze", v3(20, 1.8, 2), corner * CFrame.new(0, 20.1, 9), tone(STONE, 1.04))
			local eave = corner * CFrame.Angles(0, math.pi / 4, 0) * CFrame.new(0, 22.6, 17.8)
			slope("EaveTip", v3(2.2, 3, 6.4), eave, tone(TILE, 1.2))
		end
		-- two pyramids, the upper one steeper: the line of the roof bends in
		block("Eaves", v3(28, 1.2, 28), f * CFrame.new(0, 21.4, 0), tone(TILE, 0.66), true)
		peak("ShrineRoof", f * CFrame.new(0, 21.9, 0), 29, 8, TILE)
		peak("ShrineRoof", f * CFrame.new(0, 25, 0), 17.8, 13, tone(TILE, 1.12))
		block("Finial", v3(1.1, 5, 1.1), f * CFrame.new(0, 39, 0), tone(STONE, 1.1))
		-- the traveller, looking down the way in: robe, cape, a hood that hides the face, a staff and a lamp
		local at = f * CFrame.new(0, 2, 0.9) -- clear of the chest behind it
		block("Pedestal", v3(7, 2, 6), at * CFrame.new(0, 1, 0), tone(STONE, 0.8), true)
		block("Robe", v3(4, 5.6, 3), at * CFrame.new(0, 4.8, 0.3), ROBE, true)
		slope("RobeHem", v3(4.4, 5, 1.8), at * CFrame.new(0, 4.4, -1.9), tone(ROBE, 0.9), true)
		slope(
			"RobeHem",
			v3(3.2, 6, 1.4),
			at * CFrame.new(-2.5, 5, 0.2) * CFrame.Angles(0, math.pi / 2, 0),
			tone(ROBE, 0.82)
		)
		slope(
			"RobeHem",
			v3(3.2, 6, 1.4),
			at * CFrame.new(2.5, 5, 0.2) * CFrame.Angles(0, -math.pi / 2, 0),
			tone(ROBE, 0.82)
		)
		block("Cape", v3(4.6, 2.6, 3.4), at * CFrame.new(0, 8.4, 0.2), tone(ROBE, 1.14), true)
		block(
			"Hood",
			v3(2.5, 2.6, 2.6),
			at * CFrame.new(0, 10.6, -0.2) * CFrame.Angles(-0.16, 0, 0),
			tone(ROBE, 1.06),
			true
		)
		peak("Hood", at * CFrame.new(0, 11.7, 0) * CFrame.Angles(0.2, 0, 0), 2.7, 2.2, tone(ROBE, 1.06))
		block(
			"HoodShade",
			v3(1.5, 1.8, 0.3),
			at * CFrame.new(0, 10.3, -1.6) * CFrame.Angles(-0.16, 0, 0),
			rgb(56, 50, 52)
		)
		block("Sleeve", v3(1.3, 1.3, 3.4), at * CFrame.new(-1.9, 7.6, -1.6) * CFrame.Angles(-0.3, -0.1, 0), ROBE)
		block("Sleeve", v3(1.3, 1.3, 2.8), at * CFrame.new(1.9, 7.8, -1.5) * CFrame.Angles(0.2, 0.1, 0), ROBE)
		block("Staff", v3(0.5, 12.4, 0.5), at * CFrame.new(2.2, 8, -2.9), rgb(98, 74, 54))
		glow("PilgrimLamp", v3(1.1, 1.5, 1.1), at * CFrame.new(-2, 6, -3.2))
		-- the spire behind: three courses that narrow, its point broken off
		sunk(f, "SpireFoot", 0, 19, Vector2.new(10, 10), 5, tone(STONE, 0.7))
		sunk(f, "SpireShaft", 0, 19, Vector2.new(6.8, 6.8), 30, tone(STONE, 0.88))
		block("SpireCourse", v3(8, 1.8, 8), f * CFrame.new(0, 30.4, 19), tone(STONE, 1.14), true)
		block("SpireShaft", v3(5.4, 20, 5.4), f * CFrame.new(0, 41, 19), tone(STONE, 0.98), true)
		block("SpireCourse", v3(6.4, 1.2, 6.4), f * CFrame.new(0, 51, 19), tone(STONE, 1.14))
		block("SpireShaft", v3(4.2, 8, 4.2), f * CFrame.new(0, 55.4, 19), tone(STONE, 1.06), true)
		slope("SpireBreak", v3(4.2, 7, 4.2), f * CFrame.new(0, 62.8, 19) * CFrame.Angles(0, 0.5 * math.pi, 0), STONE)
		tornBanner(f * CFrame.new(0, 48.4, 15.9), 3.6, 12, CLOTH)
		for _, side in { -1, 1 } do -- a bench between the columns on each side
			block("Bench", v3(2.4, 0.8, 9), f * CFrame.new(side * 9, 3.9, 0), tone(STONE, 1.08), true)
			for _, z in { -3, 3 } do
				block("BenchFoot", v3(1.8, 1.7, 1.2), f * CFrame.new(side * 9, 2.8, z), tone(STONE, 0.8))
			end
			block("Cloth", v3(2, 5, 0.2), f * CFrame.new(side * 4.4, 16.8, -9.4), tone(CLOTH, 1 + side * 0.1))
		end
		for i, x in { 0.8, -1, 0.6 } do -- slabs lead in from the road
			local slab = seat(f * CFrame.new(x, 0, -14.5 - i * 5.4), 2) * CFrame.new(0, 0.75, 0)
			block("Slab", v3(6.4, 0.7, 4), slab * CFrame.Angles(0, x * 0.12, 0), tone(STONE, 0.8 + 0.06 * i))
		end
		rock(v3(8, 3.4, 6), f * CFrame.new(5.4, 5, 16.4), tone(IVY, 0.9))
	end

	local PLACES: { [string]: Place } = {
		Noctis = {
			path = { "OpenWorld", "Landmarks", "Noctis" },
			seed = 1,
			draw = noctis,
			-- two stretches: the ramp's rocks, then the road beside the old broken wall
			ways = {
				{ from = v3(-2620, 0, 424), to = v3(-2540, 0, 424), least = 25.5 },
				{ from = v3(-2540, 0, 424), to = v3(-2400, 0, 424), least = 40.5 },
			},
			art = { "OpenWorld", "POIs", "Noctis" }, -- streams with the street; only NoctisNeedles is always loaded
		},
		Plateau = {
			path = { "SandstonePlateau" },
			seed = 2,
			draw = plateau,
			ways = { { from = v3(3217, 0, 90.5), to = v3(3255, 0, 101.5), least = 35 } },
		},
		Snowfield = { path = { "OpenWorld", "POIs", "SnowCamp" }, seed = 3, draw = snowfield, own = true },
		TrapWest = { path = { "OpenWorld", "POIs", "TrapRuinsWest" }, seed = 5, draw = trapWest },
		TrapEast = { path = { "OpenWorld", "POIs", "TrapRuinsEast" }, seed = 6, draw = trapEast },
		Arena = {
			path = { "OpenWorld", "WildSites", "CinderScar" },
			seed = 7,
			draw = cinderScar,
			ways = { { from = v3(-15, 0, -78), to = v3(-5.7, 0, -29.5), least = 19.5 } },
		},
		Barrow = {
			path = { "OpenWorld", "WildSites", "BarrowCamp" },
			seed = 8,
			draw = barrow,
			ways = {
				{ from = v3(-14.5, 0, -54), to = v3(-8.3, 0, -31), least = 17 },
				{ from = v3(14.5, 0, -54), to = v3(8.3, 0, -31), least = 16.5 },
			},
		},
		Ossuary = {
			path = { "OpenWorld", "WildSites", "AshenOssuary" },
			seed = 9,
			draw = ossuary,
			ways = {
				{ from = v3(-10, 0, -40), to = v3(-10, 0, 50), least = 14.5 },
				{ from = v3(10, 0, -40), to = v3(10, 0, 50), least = 14 },
			},
		},
		Roost = {
			path = { "OpenWorld", "WildSites", "WyvernRoost" },
			seed = 10,
			draw = roost,
			ways = { { from = v3(0, 0, -85), to = v3(0, 0, -40), least = 22 } },
		},
		Undercroft = {
			path = { "OpenWorld", "WildSites", "HollowrootGate" },
			seed = 11,
			draw = undercroft,
			ways = { { from = v3(0, 0, -40), to = v3(0, 0, -8), least = 17 } },
		},
		Falls = { path = { "OpenWorld", "POIs", "Falls" }, seed = 12, draw = waterfalls },
		Sunder = { path = { "OpenWorld", "POIs", "SunderBridge" }, seed = 13, draw = sunder, own = true },
		Hollowmere = { path = { "OpenWorld", "POIs", "DrownedChapel" }, seed = 14, draw = hollowmere, own = true },
		MistHollow = { path = { "OpenWorld", "Vines", "MistfallHollow" }, seed = 15, draw = mistHollow },
		Harbour = { path = { "OpenWorld", "POIs", "HarbourReach" }, seed = 16, draw = harbour, own = true },
		Driftwood = { path = { "OpenWorld", "Sea", "Wreck" }, seed = 17, draw = driftwood },
		Astral = { path = { "OpenWorld", "POIs", "TwinEnclave" }, seed = 18, draw = enclave, own = true },
		Mossmouth = { path = { "OpenWorld", "POIs", "MossmouthHead" }, seed = 19, draw = mossmouth, own = true },
		Sylvan = { path = { "OpenWorld", "POIs", "SylvanGate" }, seed = 20, draw = sylvan, own = true },
		Gullstone = { path = { "OpenWorld", "POIs", "GullstoneArch" }, seed = 21, draw = gullstone, own = true },
		Quill = { path = { "OpenWorld", "POIs", "QuillStacks" }, seed = 22, draw = quills, own = true },
		Inkwell = {
			path = { "OpenWorld", "POIs", "Inkwell" },
			seed = 23,
			draw = inkwell,
			own = true,
			ways = { { from = v3(1879, 0, 5109), to = v3(1891, 0, 5132), least = 18.5, floor = -12 } },
		},
		WorldTree = { path = { "OpenWorld", "LandmarkGreybox", "WorldTreeGreybox" }, seed = 24, draw = worldTree },
		FrontierWatch = {
			path = { "OpenWorld", "WildSites", "FrontierWatch" },
			seed = 25,
			draw = frontierWatch,
			ways = { { from = v3(0, 0, -60), to = v3(0, 0, -30), least = 17 } },
		},
		Sunwatch = { path = { "OpenWorld", "WildSites", "Sunwatch" }, seed = 26, draw = sunwatch },
		PilgrimsRest = { path = { "OpenWorld", "WildSites", "PilgrimsRest" }, seed = 27, draw = pilgrimsRest },
	}

	local map: any = workspace:FindFirstChild("Map")
	local function find(path: { string }): any
		local at: any = map
		for _, step in path do
			at = at and at:FindFirstChild(step)
		end
		return at
	end
	local function owned(name: string, at: Instance?)
		local owner, up = nil, at
		while up and owner == nil do
			owner, up = up:GetAttribute("Owner"), up.Parent
		end
		assert(owner == "jackon-jn", `SurfaceArt: {name} belongs to {owner}`)
	end
	-- the greybox of one place as its own builder left it: returns the pieces brought back and those dropped, because
	-- that builder has run again since and their like stand there already
	local function giveBack(at: Instance): (number, number)
		local replaced = ServerStorage:FindFirstChild(REPLACED)
		local kept, back, dropped = replaced and replaced:FindFirstChild(at.Name), 0, 0
		local fresh = {}
		for _, d in at:GetDescendants() do
			fresh[d.Name] = fresh[d.Name] or d:IsA("BasePart")
		end
		for _, d in if kept then kept:GetChildren() else {} do
			if fresh[d.Name] then
				d:Destroy()
				dropped += 1
			else
				local from = d:GetAttribute("SurfaceArtFrom")
				d.Parent = from and at:FindFirstChild(from, true) or at
				d:SetAttribute("SurfaceArtFrom", nil)
				back += 1
			end
		end
		if kept then
			kept:Destroy()
		end
		restore(at)
		return back, dropped
	end

	if only == "undo" then
		for name, place in PLACES do
			local at = find(place.path)
			if at then
				owned(name, at)
			end
		end
		local patch = snowBack()
		local back, dropped = 0, 0
		for _, place in PLACES do
			local at, under = find(place.path), find(place.art or place.path)
			local art = under and under:FindFirstChild("SpecialArt")
			if art then
				art:Destroy()
			end
			if under and (place.own or place.art) and #under:GetChildren() == 0 then
				under:Destroy()
			end
			if at and not place.own then
				local b, d = giveBack(at)
				back, dropped = back + b, dropped + d
			end
		end
		local plants = find({ "OpenWorld", "FoliageClusters" }) -- the Harbour's
		if plants then
			restore(plants)
		end
		local roads = find({ "OpenWorld", "KitDress", "Roads" }) -- TrapWest's lanterns
		if roads then
			restore(roads)
		end
		return `SurfaceArt: the snowfield's ground {patch}, {back} greybox pieces are back, {dropped} older than the ones `
			.. "their builder has made since are gone; repainted pieces have their old look"
	end

	local report = {}
	local checking = only ~= nil and string.sub(only, 1, 5) == "check"
	if checking then
		only = string.match(only :: string, "^check:(%w+)$") -- "check:Noctis" for one place
	end
	for name, place in PLACES do
		if only and only ~= name then
			continue
		end
		local at = find(place.path)
		if place.own and not checking then
			at = Kit.folder(find({ "OpenWorld", "POIs" }), place.path[#place.path])
		end
		if checking and place.own and not at then
			table.insert(report, `FAIL {name}: nothing is built`)
			continue
		end
		assert(at, `SurfaceArt: no {table.concat(place.path, ".")}; run its own builder first`)
		owned(name, at)
		local under = if place.art and not checking
			then Kit.folder(find({ "OpenWorld", "POIs" }), (place.art :: any)[#place.art])
			else find(place.art or place.path)
		local was = under and under:FindFirstChild("SpecialArt")
		if checking then
			local folder = was or Instance.new("Folder")
			site = at
			local frame = if table.find(place.path, "WildSites") then wild() else nil
			local faults, widths = check(Kit, map, at, folder, ground, frame, place.ways)
			if name ~= "WorldTree" and #folder:GetChildren() == 0 then
				table.insert(faults, "nothing is built")
			end
			if name == "Snowfield" and was and not keptGround() then
				table.insert(faults, "its ground is not under snow")
			end
			for _, d in at:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 1 and GRAIN[d.Material] then
					table.insert(faults, `{d.Name} has photo grain`)
				end
			end
			table.insert(
				report,
				if #faults == 0
					then `PASS {name}: {weigh(folder)}{widths}`
					else `FAIL {name}: {#faults}: {table.concat(faults, ", ", 1, math.min(#faults, 12))}`
			)
			continue
		end
		-- drawn beside the old art and then swapped: a draw that fails leaves what stood there
		local folder = Instance.new("Folder")
		folder.Name = "SpecialArt"
		home, site, seed, rolls = folder, at, place.seed, 0
		local tags = tagsIn(at)
		local drawn, why = pcall(place.draw :: () -> any)
		if not drawn then
			folder:Destroy()
			if not was then
				giveBack(at)
				if name == "Snowfield" then -- its ground; the other places never touch it
					snowBack()
				end
				if (place.own or place.art) and #under:GetChildren() == 0 then
					under:Destroy()
				end
			end
			error(`SurfaceArt: {name} is as it was: {why}`)
		end
		if was then
			was:Destroy()
		end
		folder.Parent = under
		local finished, fault = pcall(function()
			for _, d in at:GetDescendants() do -- what the greybox keeps loses its photo texture, not its colour
				if d:IsA("BasePart") and GRAIN[d.Material] then
					smooth(d)
				end
			end
			farCopies(folder)
			assert(tagsIn(at) == tags, `it had tags {tags}, now {tagsIn(at)}`)
		end)
		assert(finished, `SurfaceArt: {name} is drawn, but {fault}`)
		table.insert(report, `{name}: {Kit.tally(folder)}`)
		Kit.flush()
	end
	assert(#report > 0, `SurfaceArt: no place {only}`)
	table.sort(report)
	return table.concat(report, "; ")
end
