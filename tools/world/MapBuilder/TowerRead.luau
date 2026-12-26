--!strict
-- Makes the Book Tower read from afar: paints the kit meshes of Map.SpawnHub.LandmarkGreybox.TowerGreybox in smooth
-- tones that pale upward (no triangles added), and adds a dark plinth with fins under the buttresses, pale band rings,
-- windows that light at night, a collar of cloud and four stair lamps. Also gives its flat far copy (client
-- Ambience/Skyline.luau) the same bands and collar, and the shaft that goes on above it into the cloud crown, so the
-- tower keeps its shape when the engine swaps one for the other. Run it after landmark_dress and HubBookTower.
-- Heights are world studs, as the kit meshes stand; a bearing is degrees round the tower from its front (+Z) to +X,
-- so the arrival hill lies at about -75.
local CapitalParts = require(script.Parent.CapitalParts)

type Finish = CapitalParts.Finish

local C = Color3.fromRGB
local V3 = Vector3.new

local PLINTH: Finish = { look = "CreamPlaster", tone = C(116, 115, 118) }
local BAND: Finish = { look = "CreamPlaster", tone = C(250, 246, 240) }
local RECESS: Finish = { look = "CreamPlaster", tone = C(104, 118, 146) } -- slate blue at the back of every lancet
local SIDE: Finish = { look = "CreamPlaster", tone = C(178, 180, 192) } -- satellites and flyers step back
local LOW: Finish = { look = "CreamPlaster", tone = C(204, 200, 196) }
local MIDDLE: Finish = { look = "CreamPlaster", tone = C(220, 218, 216) }
local HIGH: Finish = { look = "CreamPlaster", tone = C(236, 235, 236) }
-- A kit model's stone, by the first pattern that fits its name.
local STONE: { { name: string, finish: Finish } } = {
	{ name = "^LmTowerShaft1", finish = LOW },
	{ name = "^LmTowerShaft2", finish = MIDDLE },
	{ name = "^LmTowerMidRing", finish = BAND },
	{ name = "^LmTowerGallery", finish = BAND },
	{ name = "^LmTowerSat", finish = SIDE },
	{ name = "^LmTowerBridge", finish = SIDE },
	{ name = "^LmTowerFlyer", finish = SIDE },
	{ name = "^LmTower", finish = HIGH },
}

local PLINTH_FOOT, PLINTH_TOP = 38, 172
local FIN_TOP = 216 -- where the kit's buttresses start, 13 studs out from the wall below them
local PORTAL_TOP = 150 -- the gold portal and its crags stand in front of the wall up to here
local PORTAL_HALF = 30 -- degrees each side of the front that they cover

-- Rings at the shaft's setbacks, just wider than the buttresses below each.
local BANDS = {
	{ y = 350, r = 113 },
	{ y = 490, r = 109 },
	{ y = 625, r = 106 },
	{ y = 940, r = 100 },
	{ y = 1075, r = 99 },
}

-- The lancets of the shaft's stages: wall distance from the axis, foot and height, half-width, and how far off the
-- bay's middle they stand (0: one per bay).
local STAGES = {
	{ wall = 97, foot = 240, high = 88, half = 4.8, off = 19.3 },
	{ wall = 95, foot = 374, high = 94, half = 7, off = 0 },
	{ wall = 93, foot = 514, high = 89, half = 4.8, off = 18.5 },
	{ wall = 91.5, foot = 649, high = 132, half = 7, off = 0 },
	{ wall = 90, foot = 827, high = 91, half = 4.8, off = 17.9 },
	{ wall = 89.2, foot = 964, high = 89, half = 7, off = 0 },
}
-- Lit panes: bay, stage, side of the bay (0 where it has one lancet), and the pane's foot and height as shares of
-- the lancet. Uneven on purpose, and only on the bays that the hill and the square see.
local PANES: { { number } } = {
	{ -90, 1, -1, 0.1, 0.4 },
	{ -90, 1, 1, 0.3, 0.35 },
	{ -90, 2, 0, 0.1, 0.45 },
	{ -90, 3, 1, 0.12, 0.4 },
	{ -90, 4, 0, 0.35, 0.3 },
	{ -90, 5, -1, 0.1, 0.4 },
	{ -90, 6, 0, 0.2, 0.4 },
	{ -45, 1, 1, 0.1, 0.4 },
	{ -45, 2, 0, 0.35, 0.4 },
	{ -45, 3, -1, 0.1, 0.35 },
	{ -45, 3, 1, 0.38, 0.35 },
	{ -45, 4, 0, 0.1, 0.35 },
	{ -45, 5, 1, 0.25, 0.4 },
	{ 0, 1, -1, 0.1, 0.4 },
	{ 0, 1, 1, 0.1, 0.4 },
	{ 0, 2, 0, 0.1, 0.5 },
	{ 0, 3, -1, 0.3, 0.35 },
	{ 0, 4, 0, 0.15, 0.3 },
	{ 45, 1, -1, 0.32, 0.35 },
	{ 45, 2, 0, 0.1, 0.4 },
	{ 45, 3, 1, 0.1, 0.4 },
	{ 45, 4, 0, 0.4, 0.3 },
}

-- The collar: the hero kit's cloud ring (2,920 triangles), widened. The gallery under it hides the gap round the drum.
local CLOUD_SCALE = V3(1.3, 2.1, 1.3)
local CLOUD_Y = 1690
local CLOUD_TONE = C(236, 236, 244)

-- The far copy's own parts: invisible, drawn only by Skyline.luau. Its hidden greybox ends with the drum at 1750, but
-- the real shaft goes on (tower_rise's six copies, 186 wide) until the cloud crown swallows it, whose own copy starts
-- at 4336. A far copy is a flat board at its model's middle, so what is high above that middle drifts up and sideways on
-- the screen when a player looks up past the tower: a piece of the shaft on the drum's board stood as a second shaft
-- beside the real one. So the shaft has three Skyline models of its own, each short enough to stay on the real shaft
-- (within 20 px up to 20 degrees to the side and up to pitch 30). They overlap, because the boards drift apart. The
-- lowest starts inside the drum: higher, sky shows over the collar; lower, it hangs out of the collar beside the drum.
-- The upper two are equally tall, so they go off at the same distance: if the middle one went first, it left a hole.
-- Two pieces each, because one is drawn as wide as it looks at its middle, and the shaft narrows upward.
local FAR_SHAFT_R = 87
local FAR_SHAFT: { { name: string, foot: number, top: number } } = {
	{ name = "FarShaftLow", foot = 1590, top = 2500 },
	{ name = "FarShaftMiddle", foot = 2300, top = 3400 },
	{ name = "FarShaftHigh", foot = 3150, top = 4250 },
}
-- The collar as it stands: 548 across, 1635 to 1764 high. Bearing, distance from the axis, height, width, thickness.
local FAR_CLOUD: { { number } } = {
	{ -90, 164, 1699, 220, 126 },
	{ -30, 162, 1689, 214, 106 },
	{ 30, 164, 1702, 220, 118 },
	{ 90, 164, 1692, 220, 112 },
	{ 150, 162, 1700, 222, 124 },
	{ 210, 163, 1690, 216, 108 },
	{ 0, 0, 1695, 260, 100 }, -- the middle, which would show as a hole from below
}

return function(Kit: any): string
	local H = Kit.shared("HubLayout")
	local Glow = Kit.shared("GlowConfig")
	local P = require(script.Parent.HubParts)
	local hub = Kit.area("SpawnHub", "jackon-jn")
	local greybox = hub:FindFirstChild("LandmarkGreybox")
	local tower = greybox and greybox:FindFirstChild("TowerGreybox")
	local impostor: any = tower and tower:FindFirstChild("Impostor")
	local kit: any = tower and tower:FindFirstChild("Kit")
	if not (impostor and kit and kit:FindFirstChildWhichIsA("MeshPart", true)) then
		return "no tower kit, nothing painted: run landmark_dress first" -- a new map: HubAll goes on without it
	end
	for _, home in { tower, impostor } do
		for _, name in { "TowerRead", "FarShaftLow", "FarShaftMiddle", "FarShaftHigh" } do
			local old = home:FindFirstChild(name)
			if old then
				old:Destroy()
			end
		end
	end
	local model = Kit.model(tower, "TowerRead")
	local axis = CFrame.new(H.BOOK_TOWER.c.X, 0, H.BOOK_TOWER.c.Y)

	local function around(bearing: number, r: number, y: number): CFrame -- +Z looks away from the axis
		return axis * CFrame.Angles(0, math.rad(bearing), 0) * CFrame.new(0, y, r)
	end
	local function box(name: string, size: Vector3, cf: CFrame, finish: Finish, collide: boolean?): BasePart
		return CapitalParts.paint(Kit, Kit.part(model, name, size, cf, finish.look, collide or false), finish)
	end
	local function ring(name: string, y: number, high: number, r: number, finish: Finish)
		local at = V3(axis.X, y, axis.Z)
		CapitalParts.paint(Kit, Kit.column(model, name, at, high, r * 2, finish.look, false), finish).CastShadow = false
	end
	-- 1. the kit's own meshes, by role
	local painted = 0
	for _, part in kit:GetDescendants() do
		if part:IsA("MeshPart") and (part.Name == "Stone" or part.Name == "DarkStone") then
			local finish = RECESS
			if part.Name == "Stone" then
				for _, row in STONE do
					if string.match((part.Parent :: Instance).Name, row.name) then
						finish = row.finish
						break
					end
				end
			end
			CapitalParts.paint(Kit, part, finish)
			painted += 1
		end
	end
	assert(painted > 0, "no kit meshes: run landmark_dress first")

	-- 2. the plinth: a dark skirt with a pale cap, and a fin down to the ground under each buttress
	local side = 2 * 94 * math.tan(math.rad(7.5)) + 0.4
	for bearing = 0, 345, 15 do
		local fromFront = math.min(bearing, 360 - bearing)
		local foot = if fromFront < PORTAL_HALF then PORTAL_TOP else PLINTH_FOOT
		local size = V3(side, PLINTH_TOP - foot, 6)
		box("Plinth", size, around(bearing, 91, (foot + PLINTH_TOP) / 2), PLINTH, true)
	end
	ring("PlinthCap", PLINTH_TOP, 8, 97, BAND)
	for bearing = 22.5, 337.5, 45 do
		local foot = if math.min(bearing, 360 - bearing) < PORTAL_HALF then PORTAL_TOP else PLINTH_FOOT
		box("PlinthFin", V3(22, FIN_TOP - foot, 13), around(bearing, 94.5, (foot + FIN_TOP) / 2), PLINTH, true)
		-- its deep side against the fin, so it carries the buttress above like a bracket
		local cf = around(bearing, 105.5, FIN_TOP - 13) * CFrame.Angles(math.pi, 0, 0)
		CapitalParts.paint(Kit, Kit.wedge(model, "FinCorbel", V3(22, 26, 9), cf, PLINTH.look, false), PLINTH)
	end

	-- the lobby wall's 192 gold trim boxes now lie hidden behind the plinth; the collar replaces the old cloud discs
	for _, part in hub.BookTowerEntrance:GetChildren() do
		if part.Name == "WallBandLow" or part.Name == "WallBandHigh" or part.Name == "CloudBank" then
			part:Destroy()
		end
	end

	-- 3. rings and windows
	for _, band in BANDS do
		ring("Band", band.y - 5, 10, band.r, BAND)
	end
	for _, plan in PANES do
		local stage = STAGES[plan[2]]
		local foot, high = stage.foot + stage.high * plan[4], stage.high * plan[5]
		local cf = around(plan[1], 0, 0) * CFrame.new(stage.off * plan[3], foot + high / 2, stage.wall - 1.2)
		local pane = Kit.part(model, "Window", V3(stage.half * 2 - 1.6, high, 0.8), cf, "Glass", false)
		pane.Color = Glow.DAY_GLASS.color
		pane.CastShadow = false
		P.night(pane, Glow.NIGHT_WINDOW)
	end

	-- 4. the cloud collar
	local mesh: MeshPart = game:GetService("ServerStorage").HubHeroKit.HubTowerCloudA.HCloud
	local cloud = mesh:Clone()
	cloud.Name = "Cloud"
	cloud.Size = mesh.Size * CLOUD_SCALE
	cloud.CFrame = around(0, 0, CLOUD_Y) * CFrame.new(mesh.CFrame.Position * CLOUD_SCALE)
	cloud.Material = Enum.Material.SmoothPlastic
	cloud.Color = CLOUD_TONE
	cloud.Anchored = true
	cloud.CanCollide, cloud.CanTouch, cloud.CanQuery, cloud.CastShadow = false, false, false, false
	cloud.Parent = model

	-- 5. warm lamps at both ends of the stair's side walls; glow only, as the lantern posts there light the ground
	for _, x in { -26.1, 26.1 } do
		for _, lamp in { V3(x, 58, -139), V3(x, 72, -170) } do
			box("StairLampPost", V3(1.6, 14, 1.6), CFrame.new(lamp - Vector3.yAxis * 7), PLINTH)
			local glass =
				Kit.part(model, "StairLamp", V3(2.4, 3.4, 2.4), CFrame.new(lamp + V3(0, 1.7, 0)), "Glass", false)
			glass.Color = Glow.DAY_GLASS.color
			P.night(glass, Glow.NIGHT_LAMP)
			box("StairLampCap", V3(3.4, 0.8, 3.4), CFrame.new(lamp + V3(0, 3.8, 0)), RECESS)
		end
	end

	-- 6. the far copy
	local far = Kit.folder(impostor, "TowerRead")
	local function own(part: BasePart, layer: number, colour: Color3) -- `layer`: a higher one is drawn over a lower
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = ""
		part.Color = colour
		part.Transparency = 1
		part.CastShadow = false
		part:SetAttribute("Transparency", 0)
		part:SetAttribute("SkylineOwn", layer)
	end
	local stone = MIDDLE.tone -- a shade under the real HIGH, which the dark lancets dull from afar
	impostor.UpperDrum.Color = stone -- Skyline paints the whole outline in this part's tone
	for _, name in { "MidRing", "GalleryDeck", "GalleryRoof" } do -- greybox discs that stand out from the shaft
		own(impostor:FindFirstChild(name, true) :: BasePart, 4, BAND.tone)
	end
	for _, band in BANDS do
		local at = V3(axis.X, band.y - 5, axis.Z)
		own(Kit.column(far, "FarBand", at, 10, band.r * 2, BAND.look, false), 4, BAND.tone)
	end
	for _, plan in FAR_SHAFT do
		local board = Kit.model(tower, plan.name)
		local drawn, piece = Kit.folder(board, "Impostor"), (plan.top - plan.foot) / 2
		for i = 0, 1 do
			local at = V3(axis.X, plan.foot + i * piece, axis.Z)
			own(Kit.column(drawn, "FarShaft", at, piece, FAR_SHAFT_R * 2, HIGH.look, false), 4, stone)
		end
		board.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		board:AddTag("Skyline") -- last, so its copy is made from all the pieces
	end
	for _, plan in FAR_CLOUD do
		local puff: Part = Kit.part(
			far,
			"FarCloud",
			V3(plan[4], plan[5], plan[4]),
			around(plan[1], plan[2], plan[3]),
			"CreamPlaster",
			false
		)
		puff.Shape = Enum.PartType.Ball
		own(puff, 5, CLOUD_TONE)
	end
	return `{CapitalParts.tally({ model })}, {painted} meshes painted, 1 cloud mesh of 2920`
end
