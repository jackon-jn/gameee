--!strict
-- Greybox of the royal capital's pilot district from src/shared/CapitalLayout: the south gatehouse players arrive in,
-- the plaza's stalls and the west shop street. Flat colours, one per material, so lanes and sightlines can be judged
-- before any finished art. Builds Workspace.Map.SpawnHub.CapitalStreet at its final height (VillageLift leaves it alone).
--   MapBuilder("CapitalStreet", "dry")     only lists what stands in the lots
--   MapBuilder("CapitalStreet")            moves that to ServerStorage.MapArchive.CapitalStreet, builds, moves the spawn
--   MapBuilder("CapitalStreet", "revert")  removes the greybox and puts everything back
-- A thing that carries a gameplay tag, is in KEEP or is larger than LARGEST is never moved, only listed as "left".
local P = require(script.Parent.HubParts)
local V3 = Vector3.new

local LARGEST = 60 -- studs: anything wider is ground, a building or a whole group
local LOW = 2 -- paving, kerbs and grass tufts under this height may stay in a lot
local COSMETIC = { NightGlow = true, WindSway = true, Hover = true, Slim = true } -- tags that only change the look
local GATE_STEP = 0.1 -- the passage floor lies this much over the plaza paving and its gold ring, so none flicker
-- never moved, nor anything inside them: a lot only brushes their bounding boxes
local KEEP = { "PotionShop", "Blacksmith", "ImpossibleLedger", "BulletinRoof" }

-- greybox colour of each material the finished district uses, and of the plain looks beside them
local GREY: { [string]: Color3 } = {
	Cap_CreamPlaster = Color3.fromRGB(226, 214, 190),
	Cap_DarkTimber = Color3.fromRGB(74, 47, 30),
	Cap_SlateRoof = Color3.fromRGB(75, 85, 99),
	Cap_TerracottaRoof = Color3.fromRGB(181, 82, 59),
	Cap_CastleAshlar = Color3.fromRGB(190, 184, 168),
	Cap_PlazaPaving = Color3.fromRGB(205, 198, 182),
	Cap_WoodPlanks = Color3.fromRGB(140, 98, 62),
	Cap_MossyCliff = Color3.fromRGB(74, 110, 52), -- stands in for hedges and tree crowns
}

type Box = { id: string, min: Vector3, max: Vector3 }
type Put = (name: string, at: Vector3, size: Vector3, look: string, collide: boolean?) -> Part

-- Height of the ground under a footprint: the middle, and the lowest corner for foundations.
local function ground(HL: any, c: Vector2, size: Vector2): (number, number)
	local low = HL.groundY(c.X, c.Y)
	for _, sx in { -0.5, 0.5 } do
		for _, sz in { -0.5, 0.5 } do
			low = math.min(low, HL.groundY(c.X + size.X * sx, c.Y + size.Y * sz))
		end
	end
	return HL.groundY(c.X, c.Y), low
end

-- What each block and span will fill.
local function lots(HL: any, CL: any): { Box }
	local out: { Box } = {}
	local function add(id: string, c: Vector2, size: Vector2, bottom: number, top: number)
		local y = HL.groundY(c.X, c.Y)
		table.insert(out, {
			id = id,
			min = V3(c.X - size.X / 2, y + bottom, c.Y - size.Y / 2),
			max = V3(c.X + size.X / 2, y + top, c.Y + size.Y / 2),
		})
	end
	for _, b in CL.BLOCKS do
		add(b.id, b.c, b.size, LOW, b.height)
	end
	for _, s in CL.SPANS do
		add(s.id, s.c, s.size, s.bottom, s.top)
	end
	local pass = CL.SPAWN.passage
	add(
		"Passage",
		Vector2.new((pass.x0 + pass.x1) / 2, (pass.z0 + CL.SPAWN.rampEnd) / 2),
		Vector2.new(pass.x1 - pass.x0, CL.SPAWN.rampEnd - pass.z0),
		LOW + 2, -- the avenue's paving slopes through here and stays, under the passage floor
		CL.SPAWN.ceiling
	)
	return out
end

-- Half extents of a part's world bounding box.
local function halfBounds(p: BasePart): Vector3
	local _, _, _, a, b, c, d, e, f, g, h, i = p.CFrame:GetComponents()
	local s = p.Size / 2
	return V3(
		math.abs(a) * s.X + math.abs(b) * s.Y + math.abs(c) * s.Z,
		math.abs(d) * s.X + math.abs(e) * s.Y + math.abs(f) * s.Z,
		math.abs(g) * s.X + math.abs(h) * s.Y + math.abs(i) * s.Z
	)
end

-- The whole thing a part belongs to: its outermost Model that is still small enough to be one prop.
local function unitOf(part: BasePart, hub: Instance): PVInstance
	local unit: PVInstance = part
	local at: Instance? = part.Parent
	while at and at ~= hub do
		if at:IsA("Model") then
			local size = at:GetExtentsSize()
			if math.max(size.X, size.Z) > LARGEST then
				break
			end
			unit = at
		end
		at = at.Parent
	end
	return unit
end

-- Why a unit may not be moved, or nil if it may.
local function reasonToStay(unit: PVInstance): string?
	for _, name in KEEP do
		if unit.Name == name or unit:FindFirstAncestor(name) then
			return "kept"
		end
	end
	local size = if unit:IsA("Model") then unit:GetExtentsSize() else (unit :: BasePart).Size
	if math.max(size.X, size.Z) > LARGEST then
		return "large"
	end
	local all = unit:GetDescendants()
	table.insert(all, unit)
	for _, d in all do
		for _, tag in d:GetTags() do
			if not COSMETIC[tag] then
				return tag
			end
		end
		if d:IsA("ProximityPrompt") or d:IsA("SpawnLocation") then
			return d.ClassName
		end
	end
	return nil
end

-- Everything of the old hub that stands in a lot: unit -> the lot it is in.
local function inTheWay(hub: Instance, skip: Instance, boxes: { Box }): { [PVInstance]: string }
	local found: { [PVInstance]: string } = {}
	for n, d in hub:GetDescendants() do
		if n % 4000 == 0 then
			task.wait()
		end
		if d:IsA("BasePart") and d.Transparency < 1 and not d:IsDescendantOf(skip) then
			local half = halfBounds(d)
			local lo, hi = d.Position - half, d.Position + half
			for _, b in boxes do
				if
					hi.X > b.min.X
					and lo.X < b.max.X
					and hi.Z > b.min.Z
					and lo.Z < b.max.Z
					and hi.Y > b.min.Y
					and lo.Y < b.max.Y
				then
					found[unitOf(d, hub)] = b.id
					break
				end
			end
		end
	end
	return found
end

-- A part placer in a block's own frame: x along the front, y up from the ground, -z toward the front.
local function placer(Kit: any, parent: Instance, base: CFrame): Put
	return function(name, at, size, look, collide)
		return P.rel(Kit, parent, name, base, at, size, look, collide)
	end
end

-- The frame of a stall or cart: its long side along x. Returns the length and the depth too.
local function longFrame(b: any, y: number): (CFrame, number, number)
	local along = b.size.X >= b.size.Y
	return P.cf(b.c.X, y, b.c.Y, if along then 0 else 90), math.max(b.size.X, b.size.Y), math.min(b.size.X, b.size.Y)
end

local function sign(put: Put, text: string, at: Vector3)
	put("SignArm", at + V3(0, 2.6, 0.8), V3(0.4, 0.4, 5.6), "DarkTimber", false)
	local board = put("Sign", at, V3(0.4, 4, 4), "WoodPlanks", false)
	P.signText(board, text, Color3.fromRGB(250, 236, 200))
	local gui = board:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
	gui.Face = Enum.NormalId.Right -- both sides face walkers along the street
	local back = gui:Clone()
	back.Face = Enum.NormalId.Left
	back.Parent = board
end

-- Thin pieces on a wall that already casts a shadow.
local NO_SHADOW = {
	Awning = true,
	Band = true,
	Beam = true,
	Door = true,
	Post = true,
	ShopWindow = true,
	Sign = true,
	SignArm = true,
	Window = true,
}

local BUILD: { [string]: (Kit: any, parent: Instance, b: any, y: number, low: number) -> () } = {}

-- Stone shop floor, plaster storeys that jut out over it, timber bands, a pitched roof. Solid: nobody goes in yet.
function BUILD.House(Kit, parent, b, y, low)
	local w, d, h = b.size.X, b.size.Y, b.height
	local put = placer(Kit, parent, P.cf(b.c.X, y, b.c.Y, if b.door == "S" then 180 else 0))
	local floor = 13.5
	put("Plinth", V3(0, (0.5 + low - y - 2) / 2, 0), V3(w, 2.5 + y - low, d), "CastleAshlar")
	put("Shop", V3(0, floor / 2 + 0.25, 0.75), V3(w - 1, floor - 0.5, d - 1.5), "CastleAshlar")
	put("Storeys", V3(0, (floor + h) / 2, 0), V3(w, h - floor, d), "CreamPlaster")
	put("Band", V3(0, floor + 0.5, 0), V3(w + 0.8, 1, d + 0.8), "DarkTimber")
	put("Band", V3(0, h - 0.4, 0), V3(w + 0.8, 0.8, d + 0.8), "DarkTimber")
	for _, side in { -1, 1 } do
		put("Post", V3(side * (w / 2 - 0.4), (floor + h) / 2, -d / 2), V3(1, h - floor, 0.6), "DarkTimber", false)
		put("Window", V3(side * w / 4, floor + 5.5, -d / 2), V3(4, 5, 0.4), "HPaper", false)
	end
	-- the door sits to one side, the shop window and its awning fill the rest of the front
	local front = -d / 2 + 1.5
	local shopSide = if b.flip then -1 else 1
	put("Door", V3(-shopSide * w / 4, 5.5, front), V3(8, 10, 0.6), "WoodPlanks", false)
	put("ShopWindow", V3(shopSide * w / 4, 6, front), V3(w / 2 - 4, 6, 0.4), "HPaper", false)
	put("Awning", V3(shopSide * w / 4, 10.5, front - 1.8), V3(w / 2 - 2, 0.4, 3.6), "BanBlue", false)
	put("Chimney", V3(w / 2 - 4, h + 6, d / 4), V3(3, 14, 3), "CastleAshlar")
	if b.sign then
		sign(put, b.sign, V3(0, 13.2, -d / 2 - 2.4)) -- above the awnings, so a row of them never hides it
	end
	local rect = { x0 = b.c.X - w / 2, z0 = b.c.Y - d / 2, x1 = b.c.X + w / 2, z1 = b.c.Y + d / 2 }
	local look = if b.roof == "Slate" then "SlateRoof" else "TerracottaRoof"
	Kit.gable(parent, "Roof", rect, y + h, math.min(w, d) * 0.55, 1.5, look)
end

-- Solid masonry; the tall ones are towers with a parapet.
function BUILD.Pier(Kit, parent, b, y, low)
	local put = placer(Kit, parent, P.cf(b.c.X, y, b.c.Y))
	local w, d, h = b.size.X, b.size.Y, b.height
	put("Shaft", V3(0, (h + low - y - 2) / 2, 0), V3(w, h + 2 + y - low, d), "CastleAshlar")
	if h > 30 then
		put("Cornice", V3(0, h - 1, 0), V3(w + 2, 2, d + 2), "CastleAshlar")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 0, 1 } do
				put("Merlon", V3(sx * (w / 2 - 0.5), h + 1.5, sz * (d / 2 - 1.5)), V3(3, 3, 4), "CastleAshlar")
			end
		end
	end
end

-- Counters on both long sides of a full shelf board, so a stall also closes the view across the square.
function BUILD.Stall(Kit, parent, b, y)
	local base, len, deep = longFrame(b, y)
	local put = placer(Kit, parent, base)
	local eave = b.height - 3
	put("Shelves", V3(0, eave / 2, 0), V3(len - 2, eave, 1), "WoodPlanks")
	for _, side in { -1, 1 } do
		put("Counter", V3(0, 1.9, side * (deep / 2 - 1.2)), V3(len - 2, 3.8, 2.4), "WoodPlanks")
		for _, e in { -1, 1 } do
			put("Post", V3(e * (len / 2 - 0.4), eave / 2, side * (deep / 2 - 0.4)), V3(0.8, eave, 0.8), "DarkTimber")
		end
	end
	local half = b.size / 2
	local rect = { x0 = b.c.X - half.X, z0 = b.c.Y - half.Y, x1 = b.c.X + half.X, z1 = b.c.Y + half.Y }
	Kit.gable(parent, "Canopy", rect, y + eave, 3, 0.5, "HCloth")
end

function BUILD.Cart(Kit, parent, b, y)
	local base, len, deep = longFrame(b, y)
	local put = placer(Kit, parent, base)
	put("Bed", V3(0, 3.2, 0), V3(len, 1, deep - 1.6), "WoodPlanks")
	put("Load", V3(0, (3.7 + b.height) / 2, 0), V3(len - 3, b.height - 3.7, deep - 2.4), "BanIvory")
	for _, side in { -1, 1 } do
		for _, e in { -1, 1 } do
			local wheel = put("Wheel", V3(e * len / 3.2, 2.4, side * (deep / 2 - 0.4)), V3(0.8, 4.8, 4.8), "DarkTimber")
			wheel.Shape = Enum.PartType.Cylinder
			wheel.CFrame *= CFrame.Angles(0, math.pi / 2, 0)
		end
	end
end

function BUILD.Well(Kit, parent, b, y)
	local put = placer(Kit, parent, P.cf(b.c.X, y, b.c.Y))
	local w = b.size.X
	local ring = put("Ring", V3(0, 1.5, 0), V3(4, w - 2, w - 2), "CastleAshlar")
	ring.Shape = Enum.PartType.Cylinder
	ring.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
	for _, side in { -1, 1 } do
		-- boarded ends: open to the lane, closed along the street
		put("End", V3(side * (w / 2 - 0.5), (b.height - 4) / 2, 0), V3(1, b.height - 4, w), "DarkTimber")
	end
	local half = w / 2
	local rect = { x0 = b.c.X - half, z0 = b.c.Y - half, x1 = b.c.X + half, z1 = b.c.Y + half }
	Kit.gable(parent, "Roof", rect, y + b.height - 4, 4, 0.5, "TerracottaRoof")
end

function BUILD.Statue(Kit, parent, b, y)
	local put = placer(Kit, parent, P.cf(b.c.X, y, b.c.Y))
	local w = b.size.X
	put("Step", V3(0, 0.5, 0), V3(w, 3, w), "CastleAshlar")
	put("Plinth", V3(0, 8, 0), V3(w - 6, 12, w - 6), "CastleAshlar")
	put("Figure", V3(0, (14 + b.height) / 2, 0), V3(5, b.height - 14, 4), "PlazaPaving")
	put("Book", V3(0, b.height - 8, -3), V3(6, 4, 1.5), "InlayGold", false)
end

function BUILD.Planter(Kit, parent, b, y)
	local put = placer(Kit, parent, P.cf(b.c.X, y, b.c.Y))
	local w, d, h = b.size.X, b.size.Y, b.height
	put("Bench", V3(0, 1, 0), V3(w, 3, d), "CastleAshlar")
	put("Hedge", V3(0, 6.5, 0), V3(w - 4, 8, d - 4), "MossyCliff")
	put("Trunk", V3(0, h / 2, 0), V3(2.4, h - 6, 2.4), "DarkTimber")
	put("Crown", V3(0, h - 6, 0), V3(w - 1, 12, d - 1), "MossyCliff", false)
end

-- The landmark at the street's west end; its sails face the people walking towards it.
function BUILD.Mill(Kit, parent, b, y, low)
	local base = P.cf(b.c.X, y, b.c.Y)
	local put = placer(Kit, parent, base)
	local w, h = b.size.X, b.height
	put("Base", V3(0, (14 + low - y - 2) / 2, 0), V3(w, 16 + y - low, w), "CastleAshlar")
	put("Tower", V3(0, 22, 0), V3(w - 4, 16, w - 4), "CreamPlaster")
	put("Tower", V3(0, (30 + h - 8) / 2, 0), V3(w - 8, h - 38, w - 8), "CreamPlaster")
	put("Door", V3(0, 5.5, -w / 2), V3(8, 10, 0.6), "WoodPlanks", false)
	local half = w / 2 - 4
	local rect = { x0 = b.c.X - half, z0 = b.c.Y - half, x1 = b.c.X + half, z1 = b.c.Y + half }
	Kit.gable(parent, "Roof", rect, y + h - 8, 8, 1.5, "SlateRoof")
	local hub = V3(half + 2, h - 13, 0)
	put("Axle", V3(half + 1, hub.Y, 0), V3(4, 2, 2), "DarkTimber", false)
	for i = 0, 3 do
		local sail = put("Sail", hub, V3(0.6, 17, 4.5), "HCloth", false)
		sail.CFrame = base * CFrame.new(hub) * CFrame.Angles(math.pi / 4 + i * math.pi / 2, 0, 0) * CFrame.new(0, 10, 0)
	end
end

-- Two arms for people coming out of the gatehouse: the forge street to the left, the shrine and the inn to the right.
function BUILD.Signpost(Kit, parent, b, y)
	local put = placer(Kit, parent, P.cf(b.c.X, y, b.c.Y))
	put("Pole", V3(0, b.height / 2, 0), V3(0.8, b.height, 0.8), "DarkTimber")
	for i, arm in { { -1, "\u{2190} Forge & Market" }, { 1, "Shrine & Inn \u{2192}" } } do
		local at = V3(arm[1] * 2.5, b.height + 1.5 - i * 2.7, 0.6)
		local board = put("Sign", at, V3(10, 2.4, 0.4), "WoodPlanks", false)
		P.signText(board, arm[2], Color3.fromRGB(250, 236, 200))
		local gui = board:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
		gui.Face = Enum.NormalId.Back
	end
end

local function isGate(s: any): boolean
	return string.sub(s.id, 1, 9) == "Gatehouse"
end

-- A house or gate arch over the way.
local function span(Kit: any, parent: Instance, HL: any, s: any)
	local y = HL.groundY(s.c.X, s.c.Y)
	local put = placer(Kit, parent, P.cf(s.c.X, y, s.c.Y))
	local w, d = s.size.X, s.size.Y
	local stone = isGate(s)
	put( -- stands on its beam: overlapping, the two flicker
		"Hall",
		V3(0, (s.bottom + 1 + s.top) / 2, 0),
		V3(w, s.top - s.bottom - 1, d),
		if stone then "CastleAshlar" else "CreamPlaster"
	)
	put("Beam", V3(0, s.bottom + 0.5, 0), V3(w + 0.8, 1, d), "DarkTimber")
	if s.sign then -- read from the plaza, east of the arch
		local board = put("Sign", V3(w / 2 + 0.6, (s.bottom + s.top) / 2, 0), V3(0.4, 6, d - 8), "WoodPlanks", false)
		P.signText(board, s.sign, Color3.fromRGB(250, 236, 200))
		local gui = board:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
		gui.Face = Enum.NormalId.Right
	elseif not stone then -- the gatehouse's sides stand against its towers
		for _, side in { -1, 1 } do
			put("Window", V3(side * w / 2, (s.bottom + s.top) / 2, 0), V3(0.4, 5, 4), "HPaper", false)
		end
	end
	if s.roof then
		local rect = { x0 = s.c.X - w / 2, z0 = s.c.Y - d / 2, x1 = s.c.X + w / 2, z1 = s.c.Y + d / 2 }
		Kit.gable(parent, "Roof", rect, y + s.top, math.min(w, d) * 0.5, 1, "SlateRoof")
	end
end

-- The passage floor, level with the plaza, its ramp down to the falling avenue, and the pads players arrive on.
local function arrival(Kit: any, parent: Instance, HL: any, CL: any)
	local s, pass = CL.SPAWN, CL.SPAWN.passage
	local top = HL.groundY(0, pass.z0) + HL.PAVE_Y + GATE_STEP
	local foot = HL.groundY(0, s.rampEnd) + HL.PAVE_Y
	Kit.box(parent, "Floor", V3(pass.x0, foot - 2, pass.z0), V3(pass.x1, top, pass.z1), "PlazaPaving")
	Kit.wedge(
		parent,
		"Ramp",
		V3(pass.x1 - pass.x0, top - foot, s.rampEnd - pass.z1),
		CFrame.new((pass.x0 + pass.x1) / 2, (top + foot) / 2, (pass.z1 + s.rampEnd) / 2) * CFrame.Angles(0, math.pi, 0),
		"PlazaPaving"
	)
	for _, at in s.pads do
		local pad = Instance.new("SpawnLocation")
		pad.Name = "ArrivalPad"
		pad.Size = V3(s.padSize, 1, s.padSize)
		pad.Anchored = true
		pad.Neutral = true
		pad.Duration = 0
		pad.CFrame = P.cf(at.X, top - 0.45, at.Y, 0) -- facing north, out of the passage to the tower
		pad.TopSurface = Enum.SurfaceType.Smooth
		Kit.apply(pad, "PlazaPaving")
		pad.Parent = parent
	end
end

-- The gazebo's old pads: off while the gatehouse stands, back to what they were on a revert.
local function oldPads(hub: Instance, own: Instance, off: boolean): number
	local n = 0
	for _, d in hub:GetDescendants() do
		if d:IsA("SpawnLocation") and not d:IsDescendantOf(own) then
			if off and d.Enabled then
				d.Enabled = false
				d:SetAttribute("OffForCapital", true)
				n += 1
			elseif not off and d:GetAttribute("OffForCapital") then
				d.Enabled = true
				d:SetAttribute("OffForCapital", nil)
				n += 1
			end
		end
	end
	return n
end

local function putBack(archive: Folder): (number, number)
	local n, lost = 0, 0
	for _, unit in archive:GetChildren() do
		local home = unit:FindFirstChild("ArchivedFrom") :: ObjectValue?
		if home and home.Value then
			unit.Parent = home.Value
			home:Destroy()
			n += 1
		else
			lost += 1 -- its old folder was rebuilt meanwhile: it stays in the archive
		end
	end
	return n, lost
end

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "dry" or mode == "revert", `CapitalStreet: unknown mode {mode}`)
	local HL, CL = Kit.shared("HubLayout"), Kit.shared("CapitalLayout")
	local hub = Kit.area("SpawnHub", "jackon-jn")
	local own = Kit.folder(hub, "CapitalStreet")
	local archive = Kit.folder(Kit.folder(game:GetService("ServerStorage"), "MapArchive"), "CapitalStreet")

	if mode == "revert" then
		own:Destroy()
		local pads = oldPads(hub, own, false)
		local n, lost = putBack(archive)
		return `reverted: {n} things put back, {lost} without a home, {pads} old pads on`
	end

	local moved, left = 0, {}
	for unit, lot in inTheWay(hub, own, lots(HL, CL)) do
		local why = reasonToStay(unit)
		if why then
			table.insert(left, `{lot}: {unit:GetFullName():gsub("^Workspace%.Map%.SpawnHub%.", "")} ({why})`)
		else
			moved += 1
			if mode == "dry" then
				table.insert(left, `{lot}: {unit.Name} would move`)
			else
				local home = Instance.new("ObjectValue")
				home.Name = "ArchivedFrom"
				home.Value = unit.Parent
				home.Parent = unit
				unit.Parent = archive
			end
		end
	end
	table.sort(left)
	if mode == "dry" then
		return `dry: {moved} would move\n{table.concat(left, "\n")}`
	end

	P.section(Kit, "CapitalStreet")
	-- what a new player stands on and in arrives in one piece
	local gate = Kit.model(own, "Gatehouse")
	gate.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for _, b in CL.BLOCKS do
		local y, low = ground(HL, b.c, b.size)
		BUILD[b.kind](Kit, Kit.model(if string.find(b.id, "^GateTower") then gate else own, b.id), b, y, low)
	end
	for _, s in CL.SPANS do
		span(Kit, Kit.model(if isGate(s) then gate else own, s.id), HL, s)
	end
	arrival(Kit, Kit.model(gate, "Arrival"), HL, CL)
	for _, d in own:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanTouch = d:IsA("SpawnLocation")
			d.CastShadow = d.CastShadow and not NO_SHADOW[d.Name]
			d.Color = GREY[d.MaterialVariant] or d.Color
			d.Material, d.MaterialVariant = Enum.Material.SmoothPlastic, ""
		end
	end
	local pads = oldPads(hub, own, true)
	return `{P.countParts(own)} parts, {moved} things archived, {pads} old pads off\nleft standing: {table.concat(
		left,
		"; "
	)}`
end
