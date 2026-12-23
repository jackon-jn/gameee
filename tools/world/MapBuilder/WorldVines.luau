--!strict
-- Vine crossings (docs/MVP-SPEC.md, Playground, "Vines"): swing vines (tag SwingVine, Playground client) on a rope
-- line between two ruined towers over the Mistfall Ravine, on a bough of the World Tree and on a leaning dead tree
-- over the Mossrun; climb vines (an invisible TrussPart under ivy, native climbing) up to the secret spots
-- WorldLayout.VINE_SPOTS (Mistfall Hollow, Seedkeeper's Ledge), each its own zone; and a wind column (Updraft) out of
-- the ravine for anyone who falls. Read off the built terrain, so run it after WorldTerrain. Builds
-- Workspace.Map.OpenWorld.Vines, cleared each run. Props use the Kenney CC0 meshes in ServerStorage.KenneyKit
-- (docs/CREDITS.md) where they are there, and part-built stand-ins where they are not.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("WorldVines")
local SS = game:GetService("ServerStorage")

local VINE_COLOR = Color3.fromRGB(104, 128, 62)
local ROPE_COLOR = Color3.fromRGB(122, 98, 66)
local FIRE = Color3.fromRGB(255, 170, 90)
local LEAF_STEP = 3 -- studs between leaves on a swing vine
local IVY_STEP = 2.5 -- studs between ivy leaves on a climb vine
local TREE_TRUNK = Vector2.new(2356, 2032) -- the World Tree trunk's centre (LandmarkGreybox WorldTreeGreybox kit)
-- The kit's meshes come untextured, one mesh per Kenney material, named <Prop>_<Material>: each takes this look.
local PROP_LOOKS = { Stone = "DarkAshlar", Timber = "Timber", Metal = "Iron" }

type Frame = { at: (along: number, off: number, y: number) -> Vector3, along: Vector3, across: Vector3 }

return function(Kit: any): string
	local W = Kit.shared("WorldLayout")
	local C = Kit.shared("VineConfig")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Vines")
	if old then
		old:Destroy()
	end
	local root = Kit.folder(area, "Vines")
	local kenney: Instance? = SS:FindFirstChild("KenneyKit")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local out = {}

	local function ground(p: Vector3): number
		local hit = workspace:Raycast(Vector3.new(p.X, 1500, p.Z), Vector3.new(0, -2000, 0), params)
		return if hit then hit.Position.Y else 0
	end

	-- A frame on the map: `along` and `across` are flat unit directions, positions are (along, off, y).
	local function frame(c: Vector2, along: Vector2, across: Vector2): Frame
		local a = Vector3.new(along.X, 0, along.Y)
		local n = Vector3.new(across.X, 0, across.Y)
		return {
			at = function(s: number, off: number, y: number): Vector3
				return Vector3.new(c.X, y, c.Y) + a * s + n * off
			end,
			along = a,
			across = n,
		}
	end

	-- A cylinder from a to b.
	local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, d: number, look: string): Part
		local p = Kit.part(
			parent,
			name,
			Vector3.new((b - a).Magnitude, d, d),
			CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0),
			look,
			false
		)
		p.Shape = Enum.PartType.Cylinder
		return p
	end

	-- A Kenney prop scaled to `height`, its base at `cf`; false when the kit has no such mesh.
	local function prop(parent: Instance, name: string, cf: CFrame, height: number): boolean
		local template = kenney and kenney:FindFirstChild(name)
		if not template then
			return false
		end
		local copy = template:Clone()
		local link = copy:FindFirstChildWhichIsA("PackageLink", true)
		if link then
			link:Destroy()
		end
		local model: Model
		if copy:IsA("Model") then
			model = copy
		else
			model = Instance.new("Model")
			copy.Parent = model
		end
		model.Name = name
		local _, size = model:GetBoundingBox()
		model:ScaleTo(model:GetScale() * height / size.Y)
		local box, scaled = model:GetBoundingBox()
		model.WorldPivot = box * CFrame.new(0, -scaled.Y / 2, 0) -- the base centre, as the kit exports them
		model:PivotTo(cf)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				local look = PROP_LOOKS[d.Name:match("_(%a+)$") or ""]
				if look then
					Kit.apply(d, look)
				end
			end
		end
		model.Parent = parent
		return true
	end

	-- A swing vine hanging from `anchor`, swinging along the flat `look`, its root resting at `bottom`.
	local function swingVine(parent: Instance, id: string, anchor: Vector3, look: Vector3, bottom: number)
		local length = math.round(anchor.Y - C.HANG - bottom)
		local model = Kit.model(parent, `Vine_{id}`)
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local cf = CFrame.lookAt(anchor, anchor + look)
		local a = Kit.part(model, "Anchor", Vector3.one, cf, "Glass", false)
		a.Transparency = 1
		Kit.tag(a, "SwingVine", { VineId = id, Length = length })
		local rope = Kit.model(model, "Rope")
		local pivot = Kit.part(rope, "RopePivot", Vector3.one * 0.2, cf, "Glass", false)
		pivot.Transparency = 1
		rope.PrimaryPart = pivot
		local stem = rod(rope, "Stem", anchor, anchor - Vector3.yAxis * length, 0.65, "Moss")
		stem.Color = VINE_COLOR
		local grip =
			Kit.part(rope, "Grip", Vector3.new(0.8, 2.4, 0.8), cf * CFrame.new(0, -length + 0.6, 0), "Moss", false)
		grip.Color = VINE_COLOR
		local side = 1
		for y = LEAF_STEP, length - 3, LEAF_STEP do
			local leaf = Kit.part(
				rope,
				"Leaf",
				Vector3.new(1.9, 0.15, 1.2),
				cf * CFrame.new(side * 0.7, -y, 0) * CFrame.Angles(0, y, side * 0.5),
				"Leaf",
				false
			)
			leaf.CastShadow = false
			side = -side
		end
		table.insert(out, `{id} L{length}`)
	end

	-- A climb vine: an invisible truss from `base` up to `top`, faced toward the flat `facing`, with ivy on that face.
	local function climbVine(parent: Instance, id: string, base: Vector3, top: number, facing: Vector3)
		local h = math.max(2, math.round((top - base.Y) / 2) * 2)
		local model = Kit.model(parent, `ClimbVine_{id}`)
		local mid = Vector3.new(base.X, top - h / 2, base.Z)
		local cf = CFrame.lookAt(mid, mid + facing)
		local truss = Instance.new("TrussPart")
		truss.Name = "Truss"
		truss.Size = Vector3.new(2, h, 2)
		truss.CFrame = cf
		truss.Anchored = true
		truss.Transparency = 1
		truss.CanTouch = false
		truss.Style = Enum.Style.NoSupports
		truss.Parent = model
		for _, x in { -0.7, 0.1, 0.8 } do
			local strand =
				Kit.part(model, "Strand", Vector3.new(0.3, h, 0.3), cf * CFrame.new(x, 0, -1.05), "Moss", false)
			strand.Color = VINE_COLOR
			for y = 1 - h / 2, h / 2 - 0.5, IVY_STEP do
				local leaf = Kit.part(
					model,
					"Ivy",
					Vector3.new(1.3, 1, 0.15),
					cf * CFrame.new(x + math.sin(y * 3) * 0.35, y, -1.2) * CFrame.Angles(0.3, 0, y),
					"LeafDark",
					false
				)
				leaf.CastShadow = false
			end
		end
		table.insert(out, `{id} climb {h}`)
	end

	local function tower(parent: Instance, base: Vector3, top: number, toward: Vector3, reach: number): Vector3
		local model = Kit.model(parent, "RuinedTower")
		local g = math.huge
		for _, x in { -6.5, 6.5 } do
			for _, z in { -6.5, 6.5 } do
				g = math.min(g, ground(base + Vector3.new(x, 0, z)))
			end
		end
		local cf = CFrame.lookAt(Vector3.new(base.X, g - 2, base.Z), Vector3.new(base.X, g - 2, base.Z) + toward)
		if not prop(model, "RuinedTower", cf, top - g + 2) then
			local h = top - g + 2
			Kit.part(model, "Plinth", Vector3.new(13, 6, 13), cf * CFrame.new(0, 3, 0), "DarkAshlar", true)
			Kit.part(model, "Shaft", Vector3.new(10, h, 10), cf * CFrame.new(0, h / 2, 0), "DarkStone", true)
			Kit.part(model, "Band", Vector3.new(11, 1.5, 11), cf * CFrame.new(0, h * 0.62, 0), "DarkAshlar", true)
			Kit.part(model, "Cap", Vector3.new(12, 2, 12), cf * CFrame.new(0, h + 1, 0), "DarkAshlar", true)
			Kit.part(model, "Slit", Vector3.new(1.6, 6, 0.4), cf * CFrame.new(0, h * 0.78, -5.05), "DarkAshlar", false)
			for i, corner in { Vector3.new(-4.5, 0, -4.5), Vector3.new(4.5, 0, -4.5), Vector3.new(-4.5, 0, 4.5) } do
				Kit.part(
					model,
					`Crenel{i}`,
					Vector3.new(3, 4 - i * 0.6, 3),
					cf * CFrame.new(corner + Vector3.new(0, h + 3.5, 0)),
					"DarkStone",
					true
				)
			end
		end
		-- the beam the rope line is tied to, out over the drop
		local tie = Vector3.new(base.X, top - 1, base.Z) + toward * reach
		rod(model, "Beam", Vector3.new(base.X, top - 1, base.Z) - toward * 3, tie, 1.6, "Timber")
		return tie
	end

	-- A wind column `width` across from the lowest floor under it up to `top`: it stands at the foot of a rim wall
	-- and tops out above the rim, so a faller who rides it out lands on the rim.
	local function windColumn(parent: Instance, f: Frame, s: number, off: number, top: number, width: number)
		local surface = ground(f.at(s, off, 0))
		local floor = surface
		for _, ds in { -width / 2, width / 2 } do
			for _, doff in { -width / 2, width / 2 } do
				floor = math.min(floor, ground(f.at(s + ds, off + doff, 0)))
			end
		end
		local size = Vector3.new(width, top - floor + 8, width)
		local centre = f.at(s, off, (top + floor - 8) / 2)
		local wind = Kit.part(parent, "WindColumn", size, CFrame.lookAt(centre, centre + f.across), "Glass", false)
		wind.Transparency = 1
		Kit.tag(wind, "Updraft", { Power = 60 })
		local ring = Kit.column(parent, "WindRing", f.at(s, off, surface), 0.4, width - 1, "Glass", false)
		ring.Color = Color3.fromRGB(180, 240, 255)
		Kit.tag(ring, "Pulse", { PulseLow = 0.3, PulseHigh = 0.8, PulsePeriod = 2 })
	end

	local function campfire(parent: Instance, at: Vector3)
		local cf = CFrame.new(at)
		if not prop(parent, "Campfire", cf, 1.6) then
			for i = 0, 6 do
				local a = i / 7 * math.pi * 2
				Kit.part(
					parent,
					"FireStone",
					Vector3.new(1.2, 0.9, 1.2),
					cf * CFrame.new(math.cos(a) * 1.8, 0.45, math.sin(a) * 1.8),
					"Rock",
					false
				)
			end
		end
		local flame = Kit.ball(parent, "Flame", at + Vector3.new(0, 0.9, 0), 1.1, "Firelight", false)
		Kit.light(flame, FIRE, 22, 1.6)
		local fire = Instance.new("Fire")
		fire.Size = 3
		fire.Heat = 4
		fire.Color = FIRE
		fire.SecondaryColor = Color3.fromRGB(200, 70, 20)
		fire.Parent = flame
	end

	-- Mistfall Ravine ---------------------------------------------------------------------------------
	do
		local site = Kit.model(root, "MistfallCrossing")
		local f = frame(Vector2.new(1650, 1155), Vector2.new(0.986, -0.164), Vector2.new(0.164, 0.986))
		local ropeTop = 106
		-- the towers stand beside the swing line, their beams out over it: a swing or a throw to a rim meets no tower
		local hubTie = tower(site, f.at(-12, -58, 0), ropeTop, f.along, 12)
		local farTie = tower(site, f.at(-12, 58, 0), ropeTop, f.along, 12)
		local anchors = { f.at(0, -34, 100), f.at(0, 0, 98), f.at(0, 34, 100) }
		local line = { hubTie, anchors[1], anchors[2], anchors[3], farTie }
		for i = 1, #line - 1 do
			local seg = rod(site, "RopeLine", line[i], line[i + 1], 0.7, "Timber")
			seg.Color = ROPE_COLOR
		end
		for i, a in anchors do
			swingVine(site, `Mistfall{i}`, a, f.across, 62)
		end
		-- old bridge stones at the hub-side rim, and the way out for anyone who falls
		for i, off in { -64, -70 } do
			local p = f.at(4 - i * 9, off, 0)
			if
				not prop(
					site,
					"BrokenWall",
					CFrame.lookAt(Vector3.new(p.X, ground(p) - 1, p.Z), Vector3.new(p.X, ground(p) - 1, p.Z) + f.along),
					6
				)
			then
				local y = ground(p)
				Kit.part(
					site,
					"BridgeStone",
					Vector3.new(9, 5 - i, 3),
					CFrame.lookAt(Vector3.new(p.X, y + 1.5, p.Z), Vector3.new(p.X, y + 1.5, p.Z) + f.along),
					"DarkAshlar",
					true
				)
			end
		end
		windColumn(site, f, -16, -31, 80, 24)

		-- Mistfall Hollow: a ledge in the Sylvana wall below an overhang, reached by a climb vine from the water
		local spot = W.VINE_SPOTS.MistfallHollow
		local hollow = Kit.model(root, "MistfallHollow")
		local out3 = -f.across -- from the wall toward the middle of the ravine
		local ledge = CFrame.lookAt(spot, spot + out3)
		Kit.part(hollow, "Ledge", Vector3.new(18, 3, 15), ledge * CFrame.new(0, -1.5, 0.5), "DarkAshlar", true)
		Kit.part(hollow, "Overhang", Vector3.new(24, 4, 18), ledge * CFrame.new(0, 18, -0.5), "Rock", true)
		for _, x in { -7, 7 } do
			rod(
				hollow,
				"Strut",
				(ledge * CFrame.new(x, -3, -7)).Position,
				(ledge * CFrame.new(x, -10, 2)).Position,
				1.2,
				"Timber"
			)
		end
		campfire(hollow, (ledge * CFrame.new(-2, 0, 2)).Position)
		local bedroll = Kit.part(
			hollow,
			"Bedroll",
			Vector3.new(3, 0.6, 6),
			ledge * CFrame.new(4, 0.3, 3) * CFrame.Angles(0, 0.3, 0),
			"Canvas",
			false
		)
		bedroll.CastShadow = false
		if not prop(hollow, "LogPile", ledge * CFrame.new(-6.5, 0, 4), 1.6) then
			for i = 0, 2 do
				rod(
					hollow,
					"Log",
					(ledge * CFrame.new(-8, 0.5 + i * 0.4, 4 + (i % 2) * 0.8)).Position,
					(ledge * CFrame.new(-5, 0.5 + i * 0.4, 4 + (i % 2) * 0.8)).Position,
					0.8,
					"Bark"
				)
			end
		end
		prop(hollow, "Barrel", ledge * CFrame.new(6.5, 0, 5), 3.2)
		climbVine(
			hollow,
			"MistfallHollow",
			(ledge * CFrame.new(0, 0, -8.5)).Position - Vector3.yAxis * (spot.Y - ground(spot + out3 * 8.5) + 4),
			spot.Y,
			out3
		)
	end

	-- World Tree: Seedkeeper's Ledge on the trunk, a climb vine up to it and a bough of swing vines out from it ----
	do
		local site = Kit.model(root, "SeedkeeperLedge")
		local spot = W.VINE_SPOTS.SeedkeeperLedge
		local trunk = Vector3.new(TREE_TRUNK.X, spot.Y, TREE_TRUNK.Y)
		local u = Vector3.new(spot.X - trunk.X, 0, spot.Z - trunk.Z).Unit
		local deck = CFrame.lookAt(spot, spot + u)
		Kit.part(site, "Deck", Vector3.new(30, 2, 34), deck * CFrame.new(0, -1, 0), "Timber", true)
		for _, x in { -12, 12 } do
			rod(
				site,
				"Strut",
				(deck * CFrame.new(x, -2, -15)).Position,
				(deck * CFrame.new(x, -26, 12)).Position,
				1.6,
				"Timber"
			)
			Kit.column(site, "Post", (deck * CFrame.new(x, 0, -15.5)).Position, 5, 0.7, "Timber")
		end
		local lamp = Kit.ball(site, "Lantern", (deck * CFrame.new(12, 5.6, -15.5)).Position, 1.2, "Firelight", false)
		Kit.light(lamp, FIRE, 26, 1.4)
		campfire(site, (deck * CFrame.new(-4, 0, 4)).Position)
		prop(site, "Barrel", deck * CFrame.new(9, 0, 8), 3.2)
		prop(site, "Signpost", deck * CFrame.new(-11, 0, -12), 5)
		local outer = deck * CFrame.new(0, 0, -18)
		climbVine(
			site,
			"SeedkeeperLedge",
			outer.Position - Vector3.yAxis * (spot.Y - ground(outer.Position)),
			spot.Y,
			u
		)
		-- the bough, 45 studs up, and its swing vines; let go of the last one and glide down to the meadow
		local function bough(r: number): Vector3
			return Vector3.new(trunk.X, 0, trunk.Z) + u * r + Vector3.yAxis * (263 - (r - 186) / 106 * 4)
		end
		rod(site, "Bough", bough(178), bough(292), 5, "Bark")
		rod(site, "Twig", bough(262), bough(300) + Vector3.new(0, 14, 0) + u:Cross(Vector3.yAxis) * 10, 2, "Bark")
		for i = 0, 2 do
			Kit.ball(
				site,
				"Leaves",
				bough(286 + i * 6) + Vector3.new(0, 3 + i * 3, 0) + u:Cross(Vector3.yAxis) * (i * 4 - 4),
				9 - i,
				"LeafGold",
				false
			)
		end
		for i, r in { 234, 268 } do
			swingVine(site, `Seedkeeper{i}`, bough(r) - Vector3.yAxis * 2.5, u, spot.Y + 1.5)
		end
	end

	-- Mossrun: a leaning dead tree on the south-west bank with two swing vines over the river ------------------
	do
		local site = Kit.model(root, "MossrunCrossing")
		local f = frame(Vector2.new(-3365, -525), Vector2.new(-0.549, 0.836), Vector2.new(-0.836, -0.549))
		local g = ground(f.at(0, -50, 0))
		-- a crooked trunk, thinner as it leans out, knotted where it bends
		local trunk = { f.at(0, -50, g - 4), f.at(2, -47, g + 18), f.at(-1, -41, g + 36), f.at(0, -36, 128) }
		for i = 1, #trunk - 1 do
			rod(site, "Trunk", trunk[i], trunk[i + 1], 7 - i, "Bark")
			Kit.ball(site, "Knot", trunk[i + 1], 7 - i, "Bark", false)
		end
		-- the bough rises off the trunk and droops out over the water, moss on its back
		local bough = { f.at(0, -40, 118), f.at(0, -26, 127), f.at(0, -6, 126), f.at(0, 12, 120) }
		for i = 1, #bough - 1 do
			rod(site, "Bough", bough[i], bough[i + 1], 3.8 - i * 0.5, "Bark")
			if i > 1 then
				Kit.ball(site, "Knot", bough[i], 3.8 - i * 0.5, "Bark", false)
				Kit.ball(site, "Moss", bough[i] + Vector3.new(0, 1.4, 0), 4.5, "LeafDark", false)
			end
		end
		rod(site, "Snag", trunk[4], f.at(5, -40, 146), 1.6, "Bark")
		rod(site, "Snag", bough[2], f.at(-6, -24, 140), 1.3, "Bark")
		rod(site, "Snag", bough[3], f.at(5, -4, 136), 1.1, "Bark")
		for i, dir in { Vector2.new(-6, 4), Vector2.new(5, 5), Vector2.new(0, -7) } do
			rod(site, `Root{i}`, f.at(0, -50, g + 1), f.at(dir.Y, -50 + dir.X, g - 2), 2.6, "Bark")
		end
		-- the vines hang from the bough's underside, where it passes these offsets
		for i, a in { f.at(0, -30, 123), f.at(0, 4, 121.3) } do
			swingVine(site, `Mossrun{i}`, a, f.across, g - 3)
		end
	end

	return table.concat(out, ", ")
end
