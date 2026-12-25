--!strict
-- The royal capital's pilot district from src/shared/CapitalLayout: the south gatehouse players arrive in, the plaza's
-- stalls and the west shop street, built from the capital kit (art/capital). Builds Workspace.Map.SpawnHub.CapitalStreet
-- at its final height (VillageLift leaves it alone).
--   MapBuilder("CapitalStreet", "assemble")  makes ServerStorage.HubHeroKit.Cap_<Asset> from the uploaded meshes in
--                                            ServerStorage.CapitalKitRaw.<gates|houses|props>; once per upload
--   MapBuilder("CapitalStreet", "dry")       only lists what stands in the lots
--   MapBuilder("CapitalStreet")              moves that to ServerStorage.MapArchive.CapitalStreet, builds, moves the spawn
--   MapBuilder("CapitalStreet", "revert")    removes the district and puts everything back
-- A thing that carries a gameplay tag, is in KEEP or is larger than LARGEST is never moved, only listed as "left".
local HK = require(script.Parent.HubHeroKit)
local P = require(script.Parent.HubParts)
local COLLISION: any = require(script.Parent.CapitalCollision)
local V3 = Vector3.new

local LARGEST = 60 -- studs: anything wider is ground, a building or a whole group
local LOW = 2 -- paving, kerbs and grass tufts under this height may stay in a lot
local COSMETIC = { NightGlow = true, WindSway = true, Hover = true, Slim = true } -- tags that only change the look
local GATE_STEP = 0.1 -- the passage floor lies this much over the plaza paving and its gold ring, so none flicker
-- never moved, nor anything inside them: a lot only brushes their bounding boxes
local KEEP = { "PotionShop", "Blacksmith", "ImpossibleLedger", "BulletinRoof" }

local LEAF_GREEN = Color3.fromRGB(98, 130, 62)
-- the look each mesh suffix wears; the suffixes not listed are named like their look
local LOOKS = {
	Stone = "CastleAshlar",
	Plaster = "CreamPlaster",
	Timber = "DarkTimber",
	Wood = "WoodPlanks",
	Roof = "SlateRoof",
	RoofRed = "TerracottaRoof",
	Paving = "PlazaPaving",
	Moss = "MossyCliff",
	Rock = "Marble",
	Canvas = "CreamCanvas",
}
-- printed by art/capital/build.py
local KITS: { [string]: HK.KitSpec } = {
	gates = {
		ref = "Gatehouse_Stone",
		centre = V3(0.013, 22.998, 0.015),
		looks = LOOKS,
		origins = { Gatehouse = 0, MarketGate = 120, BridgeHouse = 240, StreetLamp = 360, WallLantern = 480 },
	},
	houses = {
		ref = "Bookbinder_Stone",
		centre = V3(-0.029, 21.753, -0.442),
		looks = LOOKS,
		origins = {
			Bookbinder = 0,
			Tailor = 80,
			Bakery = 160,
			Mapmaker = 240,
			Candlemaker = 320,
			Fishmonger = 400,
			Cobbler = 480,
		},
	},
	props = {
		ref = "FruitStall_Timber",
		centre = V3(-0.068, 5.975, 0),
		looks = LOOKS,
		origins = {
			FruitStall = 0,
			ClothStall = 40,
			BreadStall = 80,
			FlowerStall = 120,
			SpiceStall = 160,
			BookStall = 200,
			FishStall = 240,
			HayCart = 280,
			WineCart = 320,
			PotionCart = 360,
			MerchantCart = 400,
			OldWell = 440,
			StonePlanter = 480,
			MusicStage = 520,
			Signpost = 560,
			FounderStatue = 600,
			Windmill = 640,
			WindmillSails = 680,
			CrateSet = 720,
			BarrelSet = 760,
			Bunting = 800,
		},
	},
}
-- meshes that fill several blocks and spans of the layout at once; yaw turns their front (-z)
local GATES = {
	{ asset = "Gatehouse", at = Vector2.new(0, 156), yaw = 0 },
	{ asset = "MarketGate", at = Vector2.new(-147, -4), yaw = -90 }, -- its board to the plaza
	{ asset = "BridgeHouse", at = Vector2.new(-297, -11.5), yaw = 90 },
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
		if b.kind == "Lamp" then
			-- a lamp takes the place of the old post beside it; the paving under both stays, also where it slopes
			add(b.id, b.c, b.size + Vector2.new(7, 7), LOW + 3, b.height)
		else
			add(b.id, b.c, b.size, LOW, b.height)
		end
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

-- The frame of a stall or cart: its long side along x, its front to the plaza's middle or, in the street, to the road.
local function longFrame(b: any, y: number): CFrame
	if b.size.X >= b.size.Y then
		return P.cf(b.c.X, y, b.c.Y, if b.c.Y < 0 then 180 else 0)
	end
	return P.cf(b.c.X, y, b.c.Y, if b.c.X > 0 then 270 else 90)
end

local BUNTING_LENGTH = 34 -- of the model, in studs

-- Where the lanterns of the big meshes hang, in the model's own space: a light on the merged mesh itself would sit at
-- the mesh's centre, inside the masonry.
local LAMPS: { [string]: { Vector3 } } = {
	Gatehouse = { V3(-14.7, 10.4, -9), V3(14.7, 10.4, -9), V3(-14.7, 10.4, 9), V3(14.7, 10.4, 9) },
	MarketGate = { V3(-16.8, 10.4, -9.3), V3(16.8, 10.4, -9.3) },
	BridgeHouse = { V3(-13, 9.4, -9.3), V3(13, 9.4, -9.3), V3(0, 19, 0) },
}

-- By day a lantern is pale unlit glass and a window blue-grey; at night NightGlow lights them.
local DAY_LANTERN, DAY_PANE = Color3.fromRGB(214, 194, 158), Color3.fromRGB(62, 74, 92)

-- The hub's own ground (HubGround) in the pilot: { with the district, without it }.
local PAVING: { [string]: { string } } = {
	Plaza = { "PlazaPaving", "Paving" },
	AvenueWest = { "PlazaPaving", "Cobble" },
	AvenueSouth = { "PlazaPaving", "Cobble" },
}

-- The default camera stops only at opaque, collidable parts, and here the walls are walk-through meshes and the
-- collision boxes are invisible. So each box hides an opaque core, set back deeper than the 2-stud window recesses.
local CORE_INSET = 2.5
local CORE_TOP = { Tower = 6, Pier = 6 } -- studs below the box's top: these end in a parapet that is open above
local NO_CORE = { Turret = true } -- round: a square core would show

-- Small or thin pieces beside a wall that already casts a shadow.
local NO_SHADOW =
	{ Glass = true, Glow = true, Iron = true, Leaf = true, Petal = true, Paper = true, Gold = true, Sign = true }

-- A piece of the capital kit, named like its asset.
local function asset(name: string, parent: Instance, cf: CFrame, scale: Vector3?): Model
	return HK.place("Cap_" .. name, parent, cf, scale, name)
end

local function cameraCore(Kit: any, box: BasePart)
	local top = CORE_TOP[box.Name] or 0.5
	local size = box.Size - V3(2 * CORE_INSET, top + 0.5, 2 * CORE_INSET)
	if NO_CORE[box.Name] or math.min(size.X, size.Y, size.Z) < 2 then
		return
	end
	local cf = box.CFrame * CFrame.new(0, (0.5 - top) / 2, 0)
	local core = Kit.part(box.Parent, "CameraCore", size, cf, "CastleAshlar", true)
	core.CanTouch = false
	core.CastShadow = false
end

-- `which` 1 is the district's paving, which also turns reflective in rain (tag WetPaving); 2 puts the hub's own back.
local function pave(Kit: any, hub: Instance, which: number)
	for _, d in (hub:FindFirstChild("Streets") :: Instance):GetDescendants() do
		local looks = PAVING[d.Name]
		if looks and d:IsA("BasePart") then
			Kit.apply(d, looks[which])
			if which == 1 then
				d:AddTag("WetPaving")
			else
				d:RemoveTag("WetPaving")
			end
		end
	end
end

-- Masonry down to the lowest corner, where the ground falls more than the `base` studs a mesh reaches below its floor.
local function foundation(Kit: any, parent: Instance, b: any, y: number, low: number, base: number)
	if y - low > base then
		local deep = y - low + 1
		local put = placer(Kit, parent, CFrame.new(b.c.X, y, b.c.Y))
		put("Foundation", V3(0, -0.05 - deep / 2, 0), V3(b.size.X - 0.4, deep, b.size.Y - 0.4), "CastleAshlar")
	end
end

-- A board with writing on one face.
local function board(Kit: any, parent: Instance, cf: CFrame, size: Vector3, text: string, face: Enum.NormalId)
	local part = placer(Kit, parent, cf)("Sign", Vector3.zero, size, "WoodPlanks", false)
	P.signText(part, text, Color3.fromRGB(250, 236, 200))
	local gui = part:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
	gui.Face = face
end

-- An oak of the foliage kit in summer green.
local function tree(parent: Instance, cf: CFrame, name: string, height: number)
	local oak = (game:GetService("ServerStorage") :: any).GameeeKit[name]:Clone() :: Model
	oak:ScaleTo(oak:GetScale() * height / oak:GetExtentsSize().Y)
	oak:PivotTo(cf)
	for _, d in oak:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if string.find(d.Name, "Leaf") then
				d.CanCollide, d.CanQuery, d.Color = false, false, LEAF_GREEN
			end
		end
	end
	oak.Parent = parent
end

local BUILD: { [string]: (Kit: any, parent: Instance, b: any, y: number, low: number) -> () } = {}

function BUILD.House(Kit, parent, b, y, low)
	local bearing = if b.door == "S" then 180 else 0
	local house = asset(b.id, parent, P.cf(b.c.X, y, b.c.Y, bearing))
	foundation(Kit, parent, b, y, low, 2)
	-- a lantern between the door and the corner, on the ground floor's wall: the floor above it juts out
	local x = Kit.shared("CapitalLayout").doorX(b)
	local storey = house:FindFirstChild("Ground") :: BasePart
	local wall = (storey.CFrame * CFrame.new(0, 0, -storey.Size.Z / 2)).Z
	asset("WallLantern", parent, P.cf(x + math.sign(x - b.c.X) * 5, y + 8.5, wall, bearing))
end

-- The gate's own mesh (GATES) is the pier.
function BUILD.Pier(Kit, parent, b, y, low)
	foundation(Kit, parent, b, y, low, 0)
end

function BUILD.Stall(_Kit, parent, b, y)
	asset(b.id, parent, longFrame(b, y))
end

BUILD.Cart = BUILD.Stall

function BUILD.Stock(_Kit, parent, b, y)
	asset(b.asset, parent, longFrame(b, y))
end

function BUILD.Lamp(_Kit, parent, b, y)
	asset("StreetLamp", parent, P.cf(b.c.X, y, b.c.Y, if b.c.Y < 0 then 90 else 270))
end

function BUILD.Well(_Kit, parent, b, y)
	asset(b.id, parent, P.cf(b.c.X, y, b.c.Y))
end

-- Looks east over the plaza.
function BUILD.Statue(_Kit, parent, b, y)
	asset("FounderStatue", parent, P.cf(b.c.X, y, b.c.Y, 90))
end

function BUILD.Planter(_Kit, parent, b, y)
	local base = P.cf(b.c.X, y, b.c.Y)
	asset("StonePlanter", parent, base, Vector3.one * (b.size.X / 18))
	tree(parent, base * CFrame.new(0, 2, 0), if b.size.X > 17 then "Oak_A" else "Oak_C", b.height - 2)
end

-- Its front with the sails faces the plaza; HubFx turns them around their pivot's y axis.
function BUILD.Mill(Kit, parent, b, y, low)
	local base = P.cf(b.c.X, y, b.c.Y, 90)
	asset("Windmill", parent, base)
	foundation(Kit, parent, b, y, low, 0)
	local hub = base * CFrame.new(0, b.height - 13, 0.8 - b.size.X / 2) -- the end of the mesh's axle
	local sails = asset("WindmillSails", parent, hub)
	sails.WorldPivot = hub * CFrame.Angles(math.pi / 2, 0, 0)
	sails.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- a sail that streams in late would keep a wrong angle
	Kit.tag(sails, "Hover", { Hover = true, Spin = 20, HoverRange = 1400 })
end

-- Two arms for people coming out of the gatehouse: the forge street to the left, the shrine and the inn to the right.
function BUILD.Signpost(Kit, parent, b, y)
	local base = P.cf(b.c.X, y, b.c.Y)
	local post = asset("Signpost", parent, base)
	post:FindFirstChild("Wood"):Destroy() -- its own blank arms stand in front of the lettered boards
	for i, arm in { { -1, "\u{2190} Forge & Market" }, { 1, "Shrine & Inn \u{2192}" } } do
		local at = base * CFrame.new(arm[1] * 2.5, b.height + 1.5 - i * 2.7, 0.6)
		board(Kit, parent, at, V3(10, 2.4, 0.4), arm[2], Enum.NormalId.Back)
	end
end

-- The city's own sounds (tag AmbientLoop): unseen points at the forge, the tavern door and the bell tower.
local SOUNDS = {
	{ loop = "ForgeLoop", spot = "FORGE", height = 6, range = 40 },
	{ loop = "TavernLoop", spot = "Tavern", height = 8, range = 50 },
	{ loop = "BellTower", spot = "BELL_TOWER", height = 60, range = 900 },
}

local function sounds(Kit: any, parent: Instance, HL: any)
	for _, s in SOUNDS do
		local house = HL.BUILDINGS[s.spot]
		-- the tavern's door is on its south side
		local at: Vector2 = HL[s.spot] or house.c + Vector2.new(0, house.size.Y / 2 + 2)
		local part =
			Kit.part(parent, s.loop, Vector3.one, P.cf(at.X, HL.groundY(at.X, at.Y) + s.height, at.Y), "Iron", false)
		part.Transparency = 1
		Kit.tag(part, "AmbientLoop", { Loop = s.loop, Range = s.range })
		if s.spot == "BELL_TOWER" then -- heard from farther than parts are streamed
			local own = Kit.model(parent, "Bell")
			own.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			part.Parent = own
		end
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
		pad:AddTag("ArrivalPad")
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

-- Where a thing stands. Not its pivot: a model without a primary part can have that at the origin.
local function spot(unit: Instance): Vector3
	return if unit:IsA("Model") then (unit:GetBoundingBox()).Position else (unit :: BasePart).Position
end

-- HubAll builds the dressing anew, so the copy of `unit` that an earlier run archived is out of date.
local function dropOldCopy(archive: Folder, unit: PVInstance)
	for _, old in archive:GetChildren() do
		local home = old:FindFirstChild("ArchivedFrom") :: ObjectValue?
		if old.Name == unit.Name and home and home.Value == unit.Parent then
			if (spot(old) - spot(unit)).Magnitude < 0.1 then
				old:Destroy()
			end
		end
	end
end

local function putBack(archive: Folder): (number, number)
	local n, lost = 0, 0
	for _, unit in archive:GetChildren() do
		local home = unit:FindFirstChild("ArchivedFrom") :: ObjectValue?
		if home and home.Value and home.Value:IsDescendantOf(workspace) then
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
	assert(mode == nil or mode == "assemble" or mode == "dry" or mode == "revert", `CapitalStreet: unknown mode {mode}`)
	if mode == "assemble" then
		local raw = game:GetService("ServerStorage"):FindFirstChild("CapitalKitRaw")
		assert(raw, "CapitalStreet: put the uploaded kits in ServerStorage.CapitalKitRaw.<gates|houses|props> first")
		return HK.assembleAll(Kit, raw, KITS, COLLISION, "Cap_")
	end
	local HL, CL, Glow = Kit.shared("HubLayout"), Kit.shared("CapitalLayout"), Kit.shared("GlowConfig")
	local hub = Kit.area("SpawnHub", "jackon-jn")
	local own = Kit.folder(hub, "CapitalStreet")
	local archive = Kit.folder(Kit.folder(game:GetService("ServerStorage"), "MapArchive"), "CapitalStreet")

	if mode == "revert" then
		own:Destroy()
		pave(Kit, hub, 2)
		local pads = oldPads(hub, own, false)
		local n, lost = putBack(archive)
		return `reverted: {n} things put back, {lost} without a home, {pads} old pads on`
	end

	for _, kit in KITS do
		for name in kit.origins do
			assert(HK.has("Cap_" .. name), `CapitalStreet: no model {name}; run ("CapitalStreet", "assemble") first`)
		end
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
				dropOldCopy(archive, unit)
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
		local model = Kit.model(if string.find(b.id, "^GateTower") then gate else own, b.id)
		BUILD[b.kind](Kit, model, b, y, low)
		if #model:GetChildren() == 0 then -- a gate's pier on level ground is all in the gate's mesh
			model:Destroy()
		end
	end
	for _, g in GATES do
		local cf = CFrame.new(g.at.X, HL.groundY(g.at.X, g.at.Y), g.at.Y) * CFrame.Angles(0, math.rad(g.yaw), 0)
		local model = asset(g.asset, if g.asset == "Gatehouse" then gate else own, cf)
		for _, at in LAMPS[g.asset] do
			local lamp = Kit.part(model, "LampLight", Vector3.one, cf * CFrame.new(at), "Iron", false)
			lamp.Transparency = 1
			P.night(lamp)
			Kit.light(lamp, P.WARM, 12, 1.6) -- the bright inner light
			Kit.light(lamp, P.WARM, 36, 0.9) -- and the wide soft one
		end
	end
	for _, s in CL.SPANS do
		if s.sign then -- on the market gate's blank board, read from the plaza
			local cf = CFrame.new(s.c.X + 7.75, HL.groundY(s.c.X, s.c.Y) + 28, s.c.Y)
			board(Kit, own, cf, V3(0.1, 4, 14), s.sign, Enum.NormalId.Right)
		end
	end
	local strings = Kit.model(own, "Bunting")
	for _, ends in CL.BUNTING do
		local a, z = ends[1], ends[2]
		a += Vector3.yAxis * HL.groundY(a.X, a.Z)
		z += Vector3.yAxis * HL.groundY(z.X, z.Z)
		local along = (z - a).Unit
		local cf = CFrame.fromMatrix((a + z) / 2, along, Vector3.yAxis)
		asset("Bunting", strings, cf, V3((z - a).Magnitude / BUNTING_LENGTH, 1, 1))
	end
	arrival(Kit, Kit.model(gate, "Arrival"), HL, CL)
	sounds(Kit, Kit.model(own, "Sounds"), HL)
	for _, name in { "Floor", "Ramp" } do
		(gate:FindFirstChild(name, true) :: Instance):AddTag("WetPaving")
	end
	for _, d in own:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanTouch = d:IsA("SpawnLocation")
			d.CastShadow = d.CastShadow and not NO_SHADOW[d.Name]
			if d:GetAttribute("Collision") then
				cameraCore(Kit, d)
			elseif d.Name == "Glass" then
				d.Color = DAY_PANE
				d:SetAttribute("GlowVariant", "Cap_LitWindow") -- leaded panes at night instead of a flat slab
				P.night(d, Glow.NIGHT_WINDOW:Lerp(Color3.new(), 0.3)) -- softer: these fronts are mostly window
			elseif d.Name == "Glow" then
				d.Material, d.Color = Enum.Material.SmoothPlastic, DAY_LANTERN
				P.night(d)
				if d.Parent and d.Parent.Name == "StreetLamp" then
					Kit.light(d, P.WARM, 30, 1.1)
				end
			end
		end
	end
	pave(Kit, hub, 1)
	local pads = oldPads(hub, own, true)
	return `{P.countParts(own)} parts, {moved} things archived, {pads} old pads off\nleft standing: {table.concat(
		left,
		"; "
	)}`
end
