--!strict
-- The first walk, finished looks: the west gate and its wall, the clock tower, the stone arch, the lake's bridge, the
-- market street, the cart and the signpost. Ground read by raycast. Run MapBuilder("ArrivalGrey"); it rebuilds Workspace.Map.ArrivalPlan.Grey and touches nothing else.
local P = require(script.Parent.HubParts)
local CapitalParts = require(script.Parent.CapitalParts)

local V3 = Vector3.new
local C = Color3.fromRGB

-- `byRun`: one tone for a whole run of wall. A new tone on every block made the wall a chequerboard.
type Finish = { look: string, tones: { Color3 }, byRun: boolean? }
-- The capital's painted materials. The tints keep the wall warmer and darker than the Book Tower and the clock tower.
local STONE: Finish =
	{ look = "CastleAshlar", tones = { C(232, 216, 192), C(212, 202, 186), C(240, 222, 190) }, byRun = true }
local DRESSED: Finish = { look = "CreamPlaster", tones = { C(232, 224, 208) } } -- the cap line and every edge: flat paint
local BASE: Finish =
	{ look = "CastleAshlar", tones = { C(150, 138, 122), C(138, 131, 122), C(158, 144, 122) }, byRun = true }
local MENDED: Finish = { look = "CastleAshlar", tones = { C(255, 222, 168) } }
local DEEP: Finish = { look = "CastleAshlar", tones = { C(164, 142, 122) } } -- every second stone of the gate's arch
local PALE: Finish = { look = "CastleAshlar", tones = { C(255, 252, 246) } }
local PAVING: Finish = { look = "PlazaPaving", tones = { C(222, 220, 216), C(214, 211, 206) } }
local SLATE: Finish =
	{ look = "SlateRoof", tones = { C(255, 255, 255), C(222, 230, 248), C(238, 228, 246) }, byRun = true }
local VERDIGRIS: Finish = { look = "CreamPlaster", tones = { C(108, 196, 170) } } -- its map is smooth, like old copper
local TIMBER: Finish = { look = "DarkTimber", tones = { C(255, 255, 255), C(236, 226, 218) } }
local PLANK: Finish = { look = "WoodPlanks", tones = { C(236, 214, 190), C(222, 200, 178) } }
local IRON: Finish = { look = "Iron", tones = { C(84, 82, 84) } }
local BRONZE: Finish = { look = "Iron", tones = { C(255, 190, 112) } }
local DIAL: Finish = { look = "CreamPlaster", tones = { C(255, 252, 242) } }
local DARK: Finish = { look = "NightStone", tones = { C(46, 40, 44) } }
-- smooth: leaf materials go black at night; muted: brighter greens read as lime paint on the pale wall
local LEAF: Finish = { look = "CreamPlaster", tones = { C(66, 98, 52), C(80, 114, 60), C(92, 124, 66) } }
local CRIMSON: Finish = { look = "Cloth", tones = { C(150, 40, 46) } }
local BLUE: Finish = { look = "Cloth", tones = { C(38, 74, 142) } }
local GOLD: Finish = { look = "CreamPlaster", tones = { C(216, 169, 74) } }

return function(Kit: any): string
	local H = Kit.shared("HubLayout")
	local Glow = Kit.shared("GlowConfig")
	local PANE: Finish = { look = "Glass", tones = { Glow.DAY_GLASS.color } }
	local EMBER: Finish = { look = "Glow", tones = { Glow.FLAME } }
	local folder = Kit.folder(Kit.area("ArrivalPlan", "jackon-jn"), "Grey")
	Kit.clear(folder)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): Vector3
		local hit = workspace:Raycast(V3(x, 600, z), V3(0, -900, 0), params)
		return V3(x, if hit then hit.Position.Y else 0, z)
	end

	local into: Instance = folder -- the slot model being built
	local count, stretch = 0, 0 -- `stretch`: which straight run of the wall is being built
	local function paint(part: BasePart, finish: Finish): BasePart
		Kit.apply(part, finish.look)
		part.CanTouch = false
		part.Color = finish.tones[1 + (if finish.byRun then stretch else count * 5) % #finish.tones]
		count += 1
		return part
	end
	-- Parts that are never looked at: the far stand-in, the NPC spots and the windmill's marker.
	local function flat(part: BasePart, colour: Color3): BasePart
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = ""
		part.Color = colour
		part.CastShadow = false
		count += 1
		return part
	end
	local function plain(name: string, size: Vector3, cf: CFrame, colour: Color3): BasePart
		return flat(Kit.part(into, name, size, cf, "HStone", false), colour)
	end
	local function box(name: string, size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return paint(Kit.part(into, name, size, cf, finish.look, collide or false), finish)
	end
	local function trim(name: string, size: Vector3, cf: CFrame, finish: Finish): BasePart
		return Kit.small(folder, box(name, size, cf, finish))
	end
	-- A cylinder along the frame's X axis.
	local function round(name: string, length: number, across: number, cf: CFrame, finish: Finish): BasePart
		local part = box(name, V3(length, across, across), cf, finish) :: Part
		part.Shape = Enum.PartType.Cylinder
		return part
	end
	local function column(name: string, at: Vector3, height: number, width: number, finish: Finish, collide: boolean?)
		return paint(Kit.column(into, name, at, height, width, finish.look, collide or false), finish)
	end
	-- A slope whose high side looks along the frame's +Z.
	local function slope(name: string, size: Vector3, cf: CFrame, finish: Finish): BasePart
		return paint(Kit.wedge(into, name, size, cf, finish.look, false), finish)
	end
	-- The same slope upside down: a bracket under a flat edge, its deep side along +Z.
	local function bracket(name: string, size: Vector3, cf: CFrame, finish: Finish): BasePart
		return slope(name, size, cf * CFrame.Angles(0, 0, math.pi), finish)
	end
	local function spire(name: string, eaves: CFrame, across: number, high: number, finish: Finish)
		for _, part in CapitalParts.spire(into, name, eaves, across, high) do
			paint(part, finish)
		end
	end
	-- Dark glass by day, lit by NightGlow after dusk.
	local function pane(name: string, size: Vector3, cf: CFrame): BasePart
		local part = box(name, size, cf, PANE)
		P.night(part, Glow.NIGHT_WINDOW)
		return part
	end
	local function lantern(at: Vector3, size: number, range: number)
		local glass = box("Lantern", V3(size * 0.7, size, size * 0.7), CFrame.new(at), PANE)
		P.night(glass, Glow.NIGHT_LAMP)
		Kit.light(glass, Glow.NIGHT_LAMP, range, 1.4)
		-- an iron foot, four corner bars and a stepped roof, so by day it is a lantern and not a black block
		for _, y in { -0.58, 0.58 } do
			trim("LanternCap", V3(size, size * 0.16, size), CFrame.new(at + Vector3.yAxis * size * y), IRON)
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local bar = V3(size * 0.14, size, size * 0.14)
				trim("LanternBar", bar, CFrame.new(at + V3(sx, 0, sz) * size * 0.38), IRON)
			end
		end
		trim("LanternCap", V3(size * 0.6, size * 0.3, size * 0.6), CFrame.new(at + Vector3.yAxis * size * 0.8), BRONZE)
	end
	local OUT = CFrame.Angles(0, math.pi / 2, 0) -- a slope that rises towards the city (+x)
	local function yaw(side: number): CFrame -- +Z of a slope turned to z = side
		return CFrame.Angles(0, if side > 0 then 0 else math.pi, 0)
	end
	-- A long gold-edged cloth that hangs from a pole and looks at the hill, with a lozenge and a forked end.
	local function banner(top: Vector3, long: number, wide: number)
		box("BannerPole", V3(0.9, 0.9, wide + 2.4), CFrame.new(top), TIMBER)
		box("BannerEdge", V3(0.3, long, wide + 1.2), CFrame.new(top + V3(0.2, -long / 2, 0)), GOLD)
		box("Banner", V3(0.5, long, wide), CFrame.new(top - Vector3.yAxis * long / 2), BLUE)
		local mark = CFrame.new(top + V3(-0.1, -long * 0.3, 0)) * CFrame.Angles(math.pi / 4, 0, 0)
		box("BannerMark", V3(0.5, wide * 0.5, wide * 0.5), mark, GOLD)
		for _, side in { -1, 1 } do
			local tail = CFrame.new(top + V3(0, -long - wide * 0.35, side * wide / 4))
			bracket("BannerTail", V3(0.5, wide * 0.7, wide / 2), tail * yaw(side), BLUE)
		end
	end
	local hill = H.HILL.at

	-- A far landmark is one model that every client keeps.
	local function landmark(name: string, pivot: Vector3): Model
		local m = Kit.slot(folder, name, CFrame.new(pivot))
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		return m
	end
	-- The great wall on the hub edge and its west gate: two heavy gate towers over a 24 stud opening, then curtain wall
	-- in runs of unequal height, tone and crown, with a tower at every change. From the hill the line has to break often
	-- and never at an even step. 13 pieces of 40 studs carry each side out to about 550.
	local PIECES = 13
	-- -1 is the north side, 1 the south, pieces count from the gate outwards. A run: its last piece, the wall's height,
	-- its x offset (-7 is 7 studs nearer the hill) and its crown: 4 or 3 merlons a piece, or a roofed walk (0).
	-- `towers`: the piece it stands after, height, width, the roof's height as a share of the width; `round` ones are the
	-- great ones, `turn` is in degrees, `flag` carries a banner. South runs 1 and 2 stay low in front of the clock tower.
	-- `looks` is each piece's face: Slits, Arches, Plain, Leaves or Repaired.
	local SIDES: { [number]: any } = {
		[-1] = {
			runs = { { 4, 70, 0, 4 }, { 7, 62, 0, 0 }, { 9, 78, -7, 3 }, { 13, 66, 0, 4 } },
			towers = {
				[0] = { height = 104, width = 22, roof = 1.25, round = true, flag = true },
				[1] = { height = 84, width = 13, roof = 1.5 },
				[4] = { height = 126, width = 25, roof = 1.45, round = true, flag = true },
				[7] = { height = 92, width = 15, roof = 1.7, turn = 45 },
				[9] = { height = 108, width = 18, roof = 1.2 },
				[13] = { height = 86, width = 16, roof = 1.4, turn = 20 },
			} :: { [number]: any },
			looks = { "S", "L", "P", "S", "A", "S", "P", "S", "A", "P", "L", "S", "P" },
		},
		[1] = {
			runs = { { 2, 66, 0, 4 }, { 5, 78, -6, 3 }, { 9, 70, 0, 4 }, { 11, 62, 0, 0 }, { 13, 74, 6, 3 } },
			towers = {
				[0] = { height = 118, width = 22, roof = 1.5, round = true, flag = true },
				[2] = { height = 90, width = 14, roof = 1.35 },
				[5] = { height = 101, width = 17, roof = 1.6, turn = 45 },
				[9] = { height = 138, width = 28, roof = 1.3, round = true },
				[11] = { height = 88, width = 14, roof = 1.75, turn = 12 },
				[13] = { height = 104, width = 20, roof = 1.25 },
			} :: { [number]: any },
			looks = { "P", "S", "A", "R", "S", "P", "L", "S", "P", "S", "A", "P", "S" },
		},
	}
	local stands: { any } = {} -- the towers and runs as built, for the far stand-in
	-- Dark foot, body, pale corbel, a wider head and a roof in two pitches that overhangs it.
	local function tower(at: Vector3, plan: any)
		local height, width = plan.height, plan.width
		local frame = CFrame.new(at) * CFrame.Angles(0, math.rad(plan.turn or 0), 0)
		local head = height - 16
		local function part(name: string, y: number, high: number, wide: number, finish: Finish, collide: boolean?)
			if plan.round then
				column(name, at + Vector3.yAxis * y, high, wide, finish, collide)
			else
				box(name, V3(wide, high, wide), frame * CFrame.new(0, y + high / 2, 0), finish, collide)
			end
		end
		part("TowerFoot", 0, 14, width + 2, BASE, true)
		part("Tower", 14, head - 14, width, STONE, true)
		part("TowerCorbel", head, 2.5, width + 3, DRESSED)
		part("TowerHead", head + 2.5, 13.5, width + 2, STONE, true)
		local eaves = frame * CFrame.new(0, height, 0)
		box("TowerEave", V3(width + 4, 1, width + 4), eaves * CFrame.new(0, 0.2, 0), TIMBER)
		local rise = width * plan.roof
		for quarter = 0, if plan.round then 1 else 0 do -- a second pyramid, turned, rounds the roof of the great ones
			local turned = eaves * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, quarter * math.pi / 4, 0)
			spire("TowerRoof", turned, width + 8, width * 0.45, SLATE)
			spire("TowerRoof", turned * CFrame.new(0, width * 0.12, 0), width + 1, rise, SLATE)
		end
		box("TowerFinial", V3(0.9, 7, 0.9), eaves * CFrame.new(0, rise + width * 0.12 + 2.5, 0), GOLD)
		-- arrow slits up the body at uneven heights, and the watch room's windows
		local face = -width / 2 - (if plan.turn == 45 then 0.05 else 0.15)
		for i, share in { 0.36, 0.62 } do
			local aside = if plan.round then 0 else (if i == 1 then -0.18 else 0.14) * width
			pane("TowerSlit", V3(0.8, 8, 1.8), frame * CFrame.new(face, head * share, aside))
		end
		local panes: { number } = if width > 16 then { -3.6, 3.6 } else { 0 }
		for _, aside in panes do
			local out = if plan.round then math.sqrt((width / 2 + 1) ^ 2 - aside ^ 2) else width / 2 + 1
			pane("TowerWindow", V3(0.8, 6, 2.6), frame * CFrame.new(-out, head + 9, aside))
		end
		if plan.flag then
			banner(at + V3(-width / 2 - 0.7, head - 2, 0), width * 1.7, width * 0.4)
		end
		table.insert(stands, { at = at, height = height, width = width, rise = rise })
	end

	-- The faces of a wall piece. `at` is its frame on the ground; its outer face is at x -4 and a buttress may stand at
	-- z 13 to 19. A piece with `flip` -1 is mirrored and has no buttress, so no rhythm repeats along the wall.
	local FACES: { [string]: (CFrame, number, number) -> () } = {}
	local function course(at: CFrame, y: number)
		box("Course", V3(9, 1.6, 40), at * CFrame.new(0, y, 0), DRESSED)
	end
	local function slit(at: CFrame, y: number, z: number)
		box("SlitFrame", V3(1, 12, 4), at * CFrame.new(-4, y, z), DRESSED)
		pane("Slit", V3(1, 9, 1.6), at * CFrame.new(-4.2, y, z))
	end
	function FACES.S(at: CFrame, top: number, flip: number)
		course(at, 30)
		slit(at, top - 24, -14 * flip)
		slit(at, top - 24, -6 * flip)
		slit(at, top - 24, 7 * flip)
	end
	function FACES.P(at: CFrame, top: number, flip: number)
		course(at, 38)
		slit(at, top - 22, -3 * flip)
	end
	-- Two blind arches of unequal width.
	function FACES.A(at: CFrame, top: number, flip: number)
		local spring = top - 25
		for _, z in { -18.6, -1, 11.4 } do
			box("Pilaster", V3(1.4, spring - 6, 2.4), at * CFrame.new(-4, spring / 2 + 6, z * flip), DRESSED)
		end
		for _, bay in { { -9.8, 7.6 }, { 5.2, 5 } } do
			for _, side in { -1, 1 } do
				local head = at * CFrame.new(-4, spring, bay[1] * flip + side * bay[2] / 2) * yaw(side)
				bracket("BlindArch", V3(1.2, 7, bay[2]), head, DRESSED)
			end
		end
		box("ArchBand", V3(1.6, 3, 33), at * CFrame.new(-4, spring + 4.8, -3.6 * flip), DRESSED)
	end
	-- Ivy: three stems that climb from the foot and lean, each a thin vine under small turned clumps that overlap, widest
	-- where it spreads under the top, with a tip that hangs from the crown. Big flat pieces read as zigzag paint from the
	-- hill, loose ones as paper. Stem: z at the foot, z at the top, its height as a share of the wall's, its clumps.
	function FACES.L(at: CFrame, top: number, flip: number)
		course(at, 30)
		slit(at, top - 22, 8 * flip)
		local rng = Random.new(math.round(math.abs(at.Z)))
		local function leaf(size: Vector3, y: number, z: number, turn: number)
			local cf = at * CFrame.new(-4 - rng:NextNumber(0.2, 0.8), y, z * flip) * CFrame.Angles(turn * flip, 0, 0)
			box("LeafMass", size, cf * CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12)), LEAF).CastShadow = false
		end
		for _, stem in { { -12, -16, 0.6, 9 }, { -9, -8, 0.92, 14 }, { -3, 0, 0.5, 8 } } do
			local from, to, high, clumps = stem[1], stem[2], top * stem[3], stem[4]
			leaf(V3(0.6, high, 2.2), high / 2, (from + to) / 2, math.atan2(to - from, high))
			for n = 1, clumps do
				local share = (n - 0.5) / clumps
				local wide = 1.2 + 2.6 * math.sin(math.pi * math.min(share ^ 1.6 + 0.12, 1)) -- how far the clumps stray
				local size = rng:NextNumber(3.2, 5.2) * (if share > 0.9 then 0.7 else 1)
				local z = from + (to - from) * share + rng:NextNumber(-wide, wide)
				leaf(V3(0.9, size * 1.3, size), 1 + share * high, z, rng:NextNumber(0, math.pi))
			end
			leaf(V3(0.7, 8, 1.6), high * 0.72 - 5, to - 3.4, 0.1)
		end
	end

	-- A roofed timber walk in place of the merlons, 12 high.
	local function walk(at: CFrame, top: number)
		box("WallWalk", V3(9.4, 5.5, 40), at * CFrame.new(0, top + 2.7, 0), TIMBER)
		for _, side in { -1, 1 } do
			local cf = at * CFrame.new(side * 3.4, top + 8.6, 0) * (if side < 0 then OUT else OUT:Inverse())
			slope("WalkRoof", V3(40, 6.6, 6.8), cf, SLATE)
		end
		for _, z in { -11, 4 } do
			pane("WalkWindow", V3(0.6, 2.6, 5), at * CFrame.new(-4.7, top + 3, z))
		end
	end
	-- The one breach: the wall fell to this height, was patched with paler stone and closed with a timber hoarding.
	local BROKEN = 52
	local function repaired(at: CFrame, top: number)
		local low = BROKEN
		box("Wall", V3(8, low, 40), at * CFrame.new(0, low / 2, 0), STONE, true)
		box("Wall", V3(8, top - low, 9), at * CFrame.new(0, (top + low) / 2, 15.5), STONE, true)
		box("Wall", V3(7.8, 11, 5), at * CFrame.new(0, low + 5.5, 8.5), STONE, true)
		box("Parapet", V3(11, 3, 9), at * CFrame.new(0, top - 1.5, 15.5), DRESSED)
		box("Mend", V3(1.2, 26, 25), at * CFrame.new(-4.1, 27, -6), MENDED)
		box("Mend", V3(1, 14, 14), at * CFrame.new(-4.1, 45, -11), MENDED)
		for _, z in { -17, -6, 4 } do
			bracket("HoardingBracket", V3(1.6, 9, 5), at * CFrame.new(-6.4, 48, z) * OUT, TIMBER)
		end
		box("Hoarding", V3(13, 13, 27), at * CFrame.new(-2.4, low + 6.8, -6.5), PLANK, true)
		box("HoardingBeam", V3(13.6, 1.2, 28), at * CFrame.new(-2.4, low + 0.6, -6.5), TIMBER)
		for _, z in { -14, -5, 2.5 } do
			pane("HoardingWindow", V3(0.6, 3, 4), at * CFrame.new(-9, low + 8, z))
		end
		slope("HoardingRoof", V3(30, 8, 16), at * CFrame.new(-2.6, low + 17.2, -6.5) * OUT, SLATE)
	end

	local gate = ground(-552, 0)
	local westGate = landmark("WestGate", gate)
	for _, side in { -1, 1 } do
		local plan = SIDES[side]
		local index, first = 1, 1
		stretch = 1
		into = westGate
		tower(ground(-552, side * 24), plan.towers[0]) -- its foot stops at the edge of the opening
		for i = 1, PIECES do -- one WallSection each
			local last, top, dx, crown = table.unpack(plan.runs[index])
			local look = plan.looks[i]
			local foot = ground(-552 + dx, side * (34 + i * 40 - 20))
			into = Kit.slot(folder, "WallSection", CFrame.new(foot))
			local flip = if (i * 7) % 5 < 2 then -1 else 1
			local at = CFrame.new(foot)
			if look == "R" then
				repaired(at, top)
			else
				box("Wall", V3(8, top, 40), at * CFrame.new(0, top / 2, 0), STONE, true)
				box("Parapet", V3(11, 3, 40), at * CFrame.new(0, top - 1.5, 0), DRESSED)
				if crown == 0 then
					walk(at, top)
				end
				for m = 1, crown do
					local wide = if crown == 3 then 8 else 6
					local z = (m - (crown + 1) / 2) * 40 / crown
					box("Merlon", V3(3.5, 6.5, wide), at * CFrame.new(-2.75, top + 3.25, z), STONE)
				end
				FACES[look](at, top, flip)
			end
			slope("Plinth", V3(40, 13, 3.4), at * CFrame.new(-5.7, 6.5, 0) * OUT, BASE)
			if flip == 1 and look ~= "R" then
				local high = top - 17
				box("Buttress", V3(5, high, 6), at * CFrame.new(-6, high / 2, 16), STONE, true)
				slope("ButtressCap", V3(6.6, 7, 5), at * CFrame.new(-6.3, high + 3.5, 16) * OUT, SLATE)
			end
			local after = plan.runs[index + 1]
			if plan.towers[i] then
				local beyond = if i == last and after then after[3] else dx
				tower(ground(-552 + (dx + beyond) / 2, side * (34 + i * 40)), plan.towers[i])
			end
			-- one stand for each run, but the breach has its own, so no far wall stands in the hoarding's place; the run
			-- before it stops a stud short, so the two end faces never share a plane
			local short = if plan.looks[i + 1] == "R" and i < last then 1 else 0
			if i == last or look == "R" or short == 1 then
				table.insert(stands, {
					x = -552 + dx,
					z0 = side * (34 + (first - 1) * 40),
					z1 = side * (34 + i * 40 - short),
					top = if look == "R" then BROKEN else top,
				})
				first = i + 1
			end
			if i == last then
				index += 1
				stretch += 1
			end
		end
	end
	stretch = 0
	into = westGate
	box("GateArch", V3(10, 20, 28), CFrame.new(gate + Vector3.yAxis * 36), STONE, true)
	box("GateCrown", V3(12, 6, 30), CFrame.new(gate + Vector3.yAxis * 49), DRESSED)
	for _, z in { -8.5, 0, 8.5 } do
		box("Merlon", V3(3.5, 5.5, 5), CFrame.new(gate + V3(-4.2, 54.75, z)), STONE)
	end
	for _, face in { -5, 5 } do -- the arch springs at the lintel's foot, so all of the opening under it stays free
		for i = -4, 4 do
			local key = i == 0
			local size = V3(if i % 2 == 0 then 1.9 else 1.5, if key then 4.8 else 3.2, 4.6)
			local cf = CFrame.new(gate + V3(face, 26, 0)) * CFrame.Angles(math.rad(i * 20), 0, 0)
			local finish = if key then PALE elseif i % 2 == 0 then DRESSED else DEEP
			box("Voussoir", size, cf * CFrame.new(0, if key then 14.1 else 13.4, 0), finish)
		end
	end
	box("GateShade", V3(0.6, 7.4, 19.6), CFrame.new(gate + V3(-5, 29.7, 0)), DARK)
	box("GateShade", V3(0.6, 4, 11.4), CFrame.new(gate + V3(-5, 35.4, 0)), DARK)
	for _, z in { -8, -4, 0, 4, 8 } do -- the raised portcullis, its points just under the lintel
		local top = if math.abs(z) > 5 then 34 else 38
		box("Portcullis", V3(0.7, top - 24.4, 0.8), CFrame.new(gate + V3(-5.5, (top + 24.4) / 2, z)), IRON)
	end
	for _, y in { 27.4, 31.4 } do
		box("Portcullis", V3(0.6, 0.8, 20), CFrame.new(gate + V3(-5.6, y, 0)), IRON)
	end
	for _, side in { -1, 1 } do
		-- the leaf stands open towards the hill, between its tower and the market
		local leaf = CFrame.new(gate + V3(-5, 11.5, side * 12.8)) * CFrame.Angles(0, side * 0.6, 0)
		box("GateDoor", V3(10, 23, 0.9), leaf * CFrame.new(-5, 0, 0), PLANK)
		for _, y in { -8, 0, 8 } do
			trim("DoorStrap", V3(9.4, 1.2, 1.3), leaf * CFrame.new(-5, y, 0), IRON)
		end
		-- a fire basket on the tower's shoulder, over the door
		local basket = gate + V3(-10.8, 28, side * 14.2)
		local arm = CFrame.lookAt(basket, gate + V3(0, 28, side * 24)) * CFrame.new(0, -0.6, -2.4)
		trim("BasketArm", V3(0.8, 0.8, 4), arm, IRON)
		column("FireBasket", basket - Vector3.yAxis * 1.2, 2.4, 4.8, IRON)
		local coals = box("Coals", V3(3, 0.8, 3), CFrame.new(basket + Vector3.yAxis * 1.4), EMBER)
		Kit.light(coals, Glow.FLAME, 45, 2)
		P.fire(coals, 8)
	end

	-- The wall's line, towers and roofs, hidden inside them: what a far player still sees when the pieces are not sent.
	into = landmark("WallSkyline", gate)
	local FAR_WALL, FAR_TOWER, FAR_ROOF = C(176, 164, 146), C(196, 183, 162), C(104, 116, 138)
	for _, stand in stands do
		if stand.top then
			local length = math.abs(stand.z1 - stand.z0)
			local at = ground(stand.x, (stand.z0 + stand.z1) / 2)
			local high = stand.top - 4
			plain("Line", V3(6, high, length), CFrame.new(at + Vector3.yAxis * high / 2), FAR_WALL)
		else
			local thick, high = stand.width * 0.65, stand.height - 2
			local at = stand.at
			plain("Core", V3(thick, high, thick), CFrame.new(at + Vector3.yAxis * high / 2), FAR_TOWER)
			-- a thin gable that fits inside the pointed roof and still draws its outline
			local half, rise = stand.width * 0.4, stand.rise * 0.8
			for _, side in { -1, 1 } do
				local cf = CFrame.new(at + V3(0, stand.height + 0.6 + rise / 2, -side * half / 2)) * yaw(side)
				flat(Kit.wedge(into, "FarRoof", V3(1.6, rise, half), cf, "SlateRoof", false), FAR_ROOF)
			end
		end
	end

	-- The clock tower behind the wall, south of the avenue: from the hill it stands clear of the Book Tower. Pale stone
	-- and a green copper roof, which nothing else on that skyline has.
	local clock = ground(-470, 74)
	into = landmark("ClockTower", clock)
	local function up(y: number): CFrame
		return CFrame.new(clock + Vector3.yAxis * y)
	end
	box("ClockTower", V3(30, 112, 30), up(56), PALE, true)
	box("ClockPlinth", V3(34, 9, 34), up(4.5), BASE)
	for _, y in { 36, 74 } do
		box("ClockBand", V3(32.6, 2, 32.6), up(y), DRESSED)
	end
	box("ClockBand", V3(33, 4, 33), up(114), DRESSED)
	Kit.tag(box("ClockBelfry", V3(36, 4, 36), up(118), PALE), "AmbientLoop", { Loop = "BellTower" })
	for quarter = 0, 3 do
		-- one side of the tower; -X looks out of it, and the third quarter looks at the road
		local face = up(0) * CFrame.Angles(0, quarter * math.pi / 2, 0)
		box("ClockQuoin", V3(4, 103, 4), face * CFrame.new(-14, 60.5, -14), STONE)
		round("ClockRim", 0.8, 24, face * CFrame.new(-15.2, 93, 0), BRONZE)
		P.night(round("ClockFace", 0.8, 21.6, face * CFrame.new(-15.5, 93, 0), DIAL), Glow.NIGHT_LAMP)
		for hour = 0, 5 do -- a bar across the dial is two hour marks
			local turn = face * CFrame.new(-15.8, 93, 0) * CFrame.Angles(math.rad(hour * 30), 0, 0)
			box("HourMark", V3(0.4, 20, if hour % 3 == 0 then 1.8 else 0.9), turn, DARK)
		end
		P.night(round("ClockFace", 0.8, 14.6, face * CFrame.new(-15.8, 93, 0), DIAL), Glow.NIGHT_LAMP)
		for _, hand in { { 305, 5.4, 1.6 }, { 60, 8.6, 1 } } do -- ten past ten
			local turn = face * CFrame.new(-16.3, 93, 0) * CFrame.Angles(math.rad(hand[1]), 0, 0)
			box("ClockHand", V3(0.4, hand[2], hand[3]), turn * CFrame.new(0, hand[2] / 2 - 0.8, 0), DARK)
		end
		for _, y in { 22, 55 } do
			box("SlitFrame", V3(1, 13, 5), face * CFrame.new(-15, y, 0), DRESSED)
			pane("Slit", V3(1, 10, 2.4), face * CFrame.new(-15.2, y, 0))
		end
		-- the open belfry: a pier, a pointed arch and a low wall on every side
		box("BelfryPier", V3(6, 18, 6), face * CFrame.new(-13, 129, -13), PALE)
		box("BelfryWall", V3(1.6, 3, 20), face * CFrame.new(-14.6, 121.5, 0), DRESSED)
		for _, side in { -1, 1 } do
			bracket("BelfryArch", V3(3, 7, 10), face * CFrame.new(-13.5, 134.5, side * 5) * yaw(side), PALE)
		end
	end
	box("ClockDoor", V3(8, 12, 1), CFrame.new(clock + V3(0, 6, -17)), TIMBER)
	box("ClockBand", V3(34, 3, 34), up(139.5), DRESSED)
	spire("ClockSpire", up(141), 39, 23, VERDIGRIS)
	box("ClockFinial", V3(1.2, 6, 1.2), up(165), BRONZE)
	box("BellBeam", V3(26, 1.6, 1.6), up(137), TIMBER)
	column("Bell", clock + Vector3.yAxis * 134, 2, 4.4, BRONZE)
	column("Bell", clock + Vector3.yAxis * 128, 6, 7.4, BRONZE)
	column("Bell", clock + Vector3.yAxis * 126, 2, 10, BRONZE)
	lantern(clock + Vector3.yAxis * 122, 2.4, 40)

	-- Stone arch over the path, the lake's bridge, the market street up to the gate, a fruit cart. The path and the
	-- water are terrain (ArrivalTerrain).
	into = folder
	local arch = ground(-815, 3)
	for _, side in { -1, 1 } do
		local foot = ground(-815, 3 + side * 13)
		column("ArchPier", foot, 18, 5, STONE, true)
		box("ArchFoot", V3(6.6, 2.4, 6.6), CFrame.new(foot + Vector3.yAxis * 1.2), DRESSED)
		box("ArchCap", V3(6.4, 1.4, 6.4), CFrame.new(foot + Vector3.yAxis * 16.3), DRESSED)
		bracket("ArchHaunch", V3(4, 5, 8), CFrame.new(arch + V3(0, 14.5, side * 6.5)) * yaw(side), STONE)
		slope("ArchBack", V3(5, 3, 15.5), CFrame.new(arch + V3(0, 22.5, side * 7.75)) * yaw(-side), STONE)
		for _, leaf in { { 17, 1, 3.6 }, { 13.6, 1.7, 2.8 }, { 10.8, 1, 2 } } do
			local cf = CFrame.new(foot + V3(-0.7, leaf[1] + side, side * leaf[2])) * CFrame.Angles(0.8, 0, 0)
			trim("Ivy", V3(5.6, leaf[3], leaf[3]), cf, LEAF)
		end
	end
	box("Arch", V3(5, 4, 31), CFrame.new(arch + Vector3.yAxis * 19), STONE)
	box("ArchKey", V3(6.2, 6.4, 2.6), CFrame.new(arch + Vector3.yAxis * 19.4), DRESSED)
	trim("Ivy", V3(5.4, 1.4, 11), CFrame.new(arch + V3(0, 22.6, -9)) * CFrame.Angles(-0.19, 0, 0), LEAF)

	-- An arched deck of six segments over broad piers, so the hill reads arches and not a plank.
	local water = V3(-676, H.LAKE.y + 0.5, 6)
	local DECK, RUN = 20, 20 -- deck and ramp width; a ramp's least run
	local SEGMENTS, HALF, END, RISE = 6, 42, 5, 5 -- half span; the deck's height at its ends and how much the middle adds
	local function deck(dx: number): Vector3 -- a point on the deck's top
		return water + V3(dx, END + RISE * (1 - (dx / HALF) ^ 2), 0)
	end
	into = Kit.slot(folder, "StoneArchBridge", CFrame.lookAt(water, water + Vector3.xAxis))
	local function parapet(a: Vector3, b: Vector3) -- `a` and `b` are on the floor's edge
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, 1.75, 0)
		box("BridgeParapet", V3(1.2, 3.5, (b - a).Magnitude + 0.3), cf, STONE, true).CastShadow = false
		box("BridgeCoping", V3(1.9, 0.6, (b - a).Magnitude + 0.3), cf * CFrame.new(0, 2, 0), DRESSED).CastShadow = false
	end
	local edge = V3(0, 0, DECK / 2 - 0.6)
	for i = 1, SEGMENTS do
		local a, b = deck(-HALF + (i - 1) * 2 * HALF / SEGMENTS), deck(-HALF + i * 2 * HALF / SEGMENTS)
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -1, 0)
		box("Bridge", V3(DECK, 2, (b - a).Magnitude + 0.3), cf, PAVING, true)
		parapet(a + edge, b + edge)
		parapet(a - edge, b - edge)
	end
	for _, side in { -1, 1 } do -- a ramp up to the deck at each end: its top face runs from the ground to the deck's
		local top = deck(side * HALF)
		-- low ground at the foot lengthens the ramp, so it stays under 25 degrees
		local foot = ground(top.X + side * RUN, water.Z)
		local run = math.max(RUN, (top.Y - foot.Y) / math.tan(math.rad(24)))
		foot = ground(top.X + side * run, water.Z)
		local ramp = CFrame.lookAt((top + foot) / 2, top) * CFrame.new(0, -0.5, 0)
		box("BridgeRamp", V3(DECK, 1, (top - foot).Magnitude), ramp, PAVING, true)
		parapet(foot + edge, top + edge)
		parapet(foot - edge, top - edge)
		for _, z in { -11.8, 11.8 } do -- lantern posts outside the parapets, on the end piers
			local stand = top + V3(0, -2, z)
			box("BridgePost", V3(3.6, 12, 3.6), CFrame.new(stand + Vector3.yAxis * 6), DRESSED)
			box("BridgePostCap", V3(4.8, 1, 4.8), CFrame.new(stand + Vector3.yAxis * 12.5), PALE)
			lantern(stand + Vector3.yAxis * 14.7, 2.4, 32)
		end
	end
	for _, dx in { -HALF, -HALF / 3, HALF / 3, HALF } do
		local high = deck(dx).Y - 2 - (water.Y - 6)
		local at = V3(water.X + dx, water.Y - 6 + high / 2, water.Z)
		box("BridgePier", V3(8, high, DECK + 5), CFrame.new(at), STONE)
	end
	for _, middle in { -2 * HALF / 3, 0, 2 * HALF / 3 } do -- an arch ring and its spandrels on both sides of each span
		local rise = deck(middle).Y - 2.8 - water.Y
		for _, z in { -10.2, 10.2 } do
			local spring = CFrame.new(water + V3(middle, 0, z))
			for _, side in { -1, 1 } do
				-- from inside the deck down to the ring, which it touches at its shoulder
				local top = deck(middle + side * 10).Y - 1 - water.Y
				local foot = 0.41 * rise
				local wide = 10 * (top - foot) / rise
				local corner = spring * CFrame.new(side * (10 - wide / 2), (top + foot) / 2, 0)
				local turn = if side > 0 then OUT else OUT:Inverse()
				Kit.small(folder, bracket("Spandrel", V3(1, top - foot, wide), corner * turn, STONE))
			end
			for i = 1, 7 do
				local t = math.rad(i * 22.5)
				local cf = spring * CFrame.new(-10 * math.cos(t), rise * math.sin(t), 0)
				local lean = CFrame.Angles(0, 0, math.atan2(rise * math.cos(t), 10 * math.sin(t)))
				trim("ArchRing", V3(3.6, 1.6, 1.8), cf * lean, DRESSED)
			end
		end
	end

	-- A market street: each stall turned to the road and a little to the hill, on corner posts. South of the road a low
	-- pair and, past them, one tall gabled stall with a pennant.
	into = folder
	local CREAM = C(238, 228, 204)
	-- `along` runs from -1 to 1 over the counter; `size` is length, height, depth.
	local function good(shape: string, along: number, size: Vector3, colour: Color3)
		return { shape = shape, along = along, size = size, colour = colour }
	end
	local STALLS: { any } = {
		{
			at = { -640, -13 },
			width = 9,
			high = 9,
			cloth = { C(178, 44, 40), CREAM },
			lamp = true,
			goods = {
				good("box", -0.55, V3(3, 1.2, 2), C(168, 124, 84)),
				good("ball", -0.75, V3(1.3, 1.9, 1.3), C(186, 46, 36)),
				good("ball", -0.35, V3(1.3, 1.9, 1.3), C(204, 70, 40)),
				good("box", 0.5, V3(3, 1.6, 2), C(112, 150, 62)),
			},
		},
		{
			at = { -610, 27 },
			width = 13,
			high = 10.5,
			cloth = { C(44, 88, 152), CREAM },
			lamp = true,
			goods = { -- bolts of cloth
				good("roll", -0.6, V3(4, 1.5, 1.5), C(196, 142, 46)),
				good("roll", 0, V3(3.6, 1.5, 1.5), C(150, 44, 70)),
				good("roll", 0.6, V3(4, 1.5, 1.5), C(70, 124, 96)),
			},
		},
		{
			at = { -592, 25 },
			width = 8,
			high = 7.5,
			cloth = { C(220, 164, 48), C(132, 48, 40) },
			goods = { -- loaves and a cheese
				good("roll", -0.6, V3(2.4, 1.1, 1.1), C(196, 136, 76)),
				good("roll", 0, V3(2.4, 1.1, 1.1), C(178, 118, 62)),
				good("jar", 0.65, V3(2, 1, 2), C(236, 198, 104)),
			},
		},
		{
			at = { -574, 29 },
			width = 15,
			high = 14,
			cloth = { C(46, 124, 78), CREAM },
			gabled = true,
			lamp = true,
			goods = { -- pots
				good("jar", -0.7, V3(1.9, 2.8, 1.9), C(186, 98, 62)),
				good("jar", -0.4, V3(1.5, 1.7, 1.5), C(214, 150, 98)),
				good("jar", 0.1, V3(2.2, 2.2, 2.2), C(76, 112, 138)),
				good("jar", 0.6, V3(1.7, 3.2, 1.7), C(186, 98, 62)),
			},
		},
		{
			at = { -536, -18 },
			width = 11,
			high = 8.5,
			cloth = { C(214, 104, 38), CREAM },
			goods = { -- cheeses and a box
				good("jar", -0.6, V3(2.4, 1.2, 2.4), C(232, 190, 92)),
				good("jar", -0.1, V3(2, 2, 2), C(222, 206, 160)),
				good("box", 0.6, V3(2.6, 1.4, 1.8), C(140, 100, 70)),
			},
		},
		{
			at = { -512, 17 },
			width = 9,
			high = 10,
			cloth = { C(116, 66, 142), CREAM },
			goods = { -- boxed books and a flask
				good("box", -0.5, V3(2.8, 1.6, 2), C(120, 44, 46)),
				good("box", 0.1, V3(1.6, 2.2, 2), C(52, 78, 116)),
				good("jar", 0.65, V3(1.3, 2.2, 1.3), C(74, 130, 110)),
			},
		},
	}
	-- A striped cloth on `top`, `wide` along X and 9 deep, with a hem over its front edge.
	local function awning(top: CFrame, wide: number, stripes: number, pair: { Color3 })
		box("StallAwning", V3(wide, 0.8, 9), top, { look = "Cloth", tones = { pair[1] } })
		box("StallHem", V3(wide, 1.7, 0.4), top * CFrame.new(0, -0.6, -4.5), { look = "Cloth", tones = { pair[1] } })
		local band = wide / (stripes * 2 + 1)
		for i = 1, stripes do
			local x = -wide / 2 + band * (2 * i - 0.5)
			box("StallStripe", V3(band, 1.1, 9.3), top * CFrame.new(x, 0, 0), { look = "Cloth", tones = { pair[2] } })
		end
	end
	for _, stall in STALLS do
		local width, high, gabled = stall.width, stall.high, stall.gabled
		local at = ground(stall.at[1], stall.at[2])
		local frame = CFrame.lookAt(at, at + V3(-0.35, 0, -math.sign(stall.at[2])))
		box("Stall", V3(width, 3.5, 3), frame * CFrame.new(0, 1.75, -2), PLANK, true)
		trim("StallTop", V3(width + 0.8, 0.4, 3.8), frame * CFrame.new(0, 3.6, -2), TIMBER)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local post = high + (if sz > 0 and not gabled then 2.5 else 0)
				box("StallPost", V3(0.8, post, 0.8), frame * CFrame.new(sx * width / 2, post / 2, sz * 3.5), TIMBER)
			end
		end
		if gabled then
			for _, s in { -1, 1 } do
				local lean = CFrame.new(s * (width / 4 + 0.4), high + 2, 0) * CFrame.Angles(0, 0, -s * 0.48)
				awning(frame * lean, width / 2 + 2, 2, stall.cloth)
			end
			box("StallPost", V3(0.6, 9, 0.6), frame * CFrame.new(0, high + 7.5, 0), TIMBER)
			box("StallPennant", V3(5, 2.6, 0.3), frame * CFrame.new(2.8, high + 10.5, 0), CRIMSON)
		else
			local lean = CFrame.new(0, high + 1.25, 0) * CFrame.Angles(-math.atan(2.5 / 7), 0, 0)
			awning(frame * lean, width + 2, 3, stall.cloth)
		end
		for _, item in stall.goods do
			local shape, along, size, colour = item.shape, item.along, item.size, item.colour
			local spot = frame * CFrame.new(along * (width / 2 - 1), 3.8, -2)
			local finish: Finish = { look = if shape == "roll" then "Cloth" else "CreamPlaster", tones = { colour } }
			if shape == "box" then
				trim("Goods", size, spot * CFrame.new(0, size.Y / 2, 0), finish)
			elseif shape == "roll" then
				Kit.small(folder, round("Goods", size.X, size.Y, spot * CFrame.new(0, size.Y / 2, 0), finish))
			elseif shape == "jar" then
				Kit.small(folder, column("Goods", spot.Position, size.Y, size.X, finish))
			else
				local ball =
					Kit.ball(folder, "Goods", spot.Position + Vector3.yAxis * size.Y / 2, size.X, finish.look, false)
				Kit.small(folder, paint(ball, finish))
			end
		end
		if stall.lamp then
			lantern((frame * CFrame.new(-width / 2 + 1.2, high - 3, -3.2)).Position, 1.2, 24)
		end
	end

	-- The cart's solid box stays and is not seen; a two-wheeled barrow of apples fills it.
	local cart = ground(-762, 23)
	local solid = box("Cart", V3(10, 6, 6), CFrame.new(cart + Vector3.yAxis * 3), TIMBER, true)
	solid.Transparency = 1
	solid.CastShadow = false
	local bed = CFrame.new(cart + Vector3.yAxis * 2.8)
	box("CartBed", V3(9, 0.6, 5), bed, PLANK)
	for _, side in { -1, 1 } do
		box("CartBoard", V3(9, 2, 0.4), bed * CFrame.new(0, 1.2, side * 2.5), PLANK)
		box("CartBoard", V3(0.4, 2, 5), bed * CFrame.new(side * 4.4, 1.2, 0), TIMBER)
		box("CartShaft", V3(5, 0.5, 0.5), bed * CFrame.new(-6.6, 0, side * 1.9), TIMBER)
		local wheel = bed * CFrame.new(0.8, -0.3, side * 3.1) * CFrame.Angles(0, math.pi / 2, 0)
		round("CartWheel", 0.6, 5, wheel, TIMBER)
		round("CartHub", 1, 1.4, wheel, IRON)
	end
	box("CartLoad", V3(8.4, 1.6, 4.6), bed * CFrame.new(0, 1, 0), { look = "CreamPlaster", tones = { C(150, 44, 34) } })
	local APPLES: Finish = { look = "CreamPlaster", tones = { C(188, 46, 36), C(206, 74, 42), C(170, 38, 36) } }
	local function apple(at: Vector3, size: number)
		Kit.small(folder, paint(Kit.ball(folder, "Apple", at, size, "CreamPlaster", false), APPLES))
	end
	for _, a in { { -3, -4 }, { -1.5, -4.6 }, { 0.5, -4.2 } } do -- apples spilt on the path side
		apple(cart + V3(a[1], 0.6, a[2]), 1.2)
	end
	for _, a in { { -2.8, -1 }, { -0.6, 0.9 }, { 1.2, -1.1 }, { 3, 0.6 } } do -- the top of the load
		apple(cart + V3(a[1], 4.7, a[2]), 1.8)
	end

	-- The signpost on the way down, a traveller by it and a keeper at the first stall. Their words are data elsewhere.
	local post = ground(-880, -30)
	box("SignpostPole", V3(0.8, 7, 0.8), CFrame.new(post + Vector3.yAxis * 3.5), TIMBER, true).CastShadow = false
	local board = CFrame.new(post + Vector3.yAxis * 6)
	Kit.tag(box("Signpost", V3(0.4, 2, 6), board, PLANK), "Readable", { Page = "HillSignpost" })
	trim("SignpostTip", V3(0.38, 1.41, 1.41), board * CFrame.new(0, 0, 3) * CFrame.Angles(math.pi / 4, 0, 0), PLANK)
	trim("SignpostCap", V3(1.2, 0.5, 1.2), board * CFrame.new(0, 1.2, 0), IRON)
	for _, line in { { 0.45, 4.2, -0.2 }, { -0.4, 3, -0.8 } } do -- carved writing, so the board is not blank
		trim("SignpostLine", V3(0.5, 0.22, line[2]), board * CFrame.new(0, line[1], line[3]), DARK)
	end
	for _, npc in
		{
			{ x = -874, z = -27, label = "Traveller", giver = "hilltraveller" },
			{ x = -640, z = -8, label = "Stallkeeper", giver = "stallkeeper" },
		}
	do
		local at = ground(npc.x, npc.z) + Vector3.yAxis * 2.5
		local anchor = plain("NpcAnchor", V3(2, 5, 2), CFrame.new(at), C(180, 180, 180))
		anchor.Transparency = 1
		Kit.tag(anchor, "NPC_Anchor", { Role = "Townsfolk", Label = npc.label, Giver = npc.giver })
	end

	-- The windmill stands on its hill already; the unseen marker says which way it must face the path.
	local mill = ground(-1043, 8)
	plain("WindmillFace", V3(1, 1, 30), CFrame.new(mill + V3(20, 40, 0)), C(90, 90, 90)).Transparency = 1

	return `{CapitalParts.tally({ folder })}, path {math.round((-440 - hill.X))} studs`
end
