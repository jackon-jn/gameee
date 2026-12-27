--!strict
-- Far landmarks on low graphics quality: low quality levels stop drawing far parts and far terrain, so each
-- Skyline-tagged model (Persistent, so the client always has it) gets a flat copy in a BillboardGui behind it: one
-- Frame per part at that part's outline as seen from the camera (round for a ball), plus a hill under the model when
-- it stands above eye level (not under one with a true SkylineFloating attribute, the Book Tower's cloud),
-- snow-capped above the snow line. A part with a Peak attribute (the far-ridge slabs) is
-- drawn as a mountain peak instead: two flanks meeting at the top of its outline, lit on the sun's side. The engine
-- hazes the billboard like a far part. Where the engine does draw the real model (and its hill), they are nearer
-- than the copy and hide it. A ViewportFrame inside a BillboardGui draws nothing, so the copy is built from plain
-- Frames; a flank is a Frame cut along its diagonal by a hard-edged UIGradient. A BillboardGui faces the screen, not
-- the eye, so a copy far off to one side is drawn huge and can reach into view while its model is out of it: cull
-- shows a copy only while its model is in view, and its hill only while the hill's outline is. The landmark that
-- carries a floating one (the Book Tower, under its cloud) is one tapered outline with a darker foot, tinted with the
-- sky's haze, instead of a Frame per part; only its Neon accents and the parts with a SkylineOwn attribute (its bands,
-- upper shaft and cloud collar; the number is their ZIndex) keep their own. A model whose Impostor holds only such
-- parts (the rest of that shaft) has no outline, just those. A tree (its Impostor holds LobeClump
-- parts) gets the same treatment for its wood: trunk and roots are one outline tapering in four steps with a wedge at each side of
-- the foot, each limb a thin bar from it, and each leaf lobe three overlapping ellipses in the tone of its height (light
-- above, darker below). With the sun low a tree's real Neon leaf meshes are toned towards the haze too, or they glow
-- brighter than the sky; high in the sky they are only darkened, or their bloom washes the blossom out to white.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GlowConfig = require(ReplicatedStorage.Shared.GlowConfig)

local Skyline = {}

local TAG = "Skyline"
local INSET = 0.97 -- the copy is drawn a little smaller than the real silhouette, so no edge of it peeks out
local LIGHT = 1.3 -- copy colour = part colour x outdoor ambient x this, close to the lit model in daylight
local LIT = 1.15 -- a flank facing the sun
local SHADOWED = 0.75 -- a flank facing away from it
local PEAK_SPREAD = 1.4 -- a peak's flank runs this far out per unit down (about 35 degrees, like the terrain's slopes)
-- a part's PeakSpread attribute overrides it: a crystal spike is far narrower than a mountain
local HILL_COLOUR = Color3.fromRGB(78, 82, 88) -- the rock a raised landmark stands on
local SNOW_COLOUR = Color3.fromRGB(235, 238, 242)
local SNOW_LINE = 450 -- studs; a raised landmark whose foot is above this stands on snow (the Citadel, not Noctis)
local HILL_SNOW = 0.35 -- share of the hill above the horizon that is snow
local HILL_TOP = 0.45 -- hill half-width at the model's foot, as a share of the copy's width
local HILL_FOOT = 1.1 -- hill half-width at the horizon, as a share of the copy's width; it keeps widening below
local GROUND_STUDS = 200 -- the hill reaches down to sea level this far out, nearer than low quality stops drawing terrain
local BEHIND_RADII = 1 -- the copy sits at the back of the model's bounding sphere: behind every part, and no deeper in the haze
local HIDE_RADII = 1.5 -- nearer than this the outlines stop matching the model; the engine draws it anyway
local MOVE_STUDS = 2 -- outlines are recomputed after the camera moves this far (at least; grows with distance)
local MOVE_SHARE = 0.03 -- ...or this share of the camera-to-impostor distance
local LIGHT_STEP = 0.01 -- recolour only when the outdoor ambient moved more than this in a channel
local TAPER_WAIST = 0.62 -- where the tower's outline starts to flare, as a share of its height from the top
local TAPER_WAIST_WIDTH = 1.25 -- its width there, times the top's
local TAPER_FOOT_WIDTH = 0.9 -- its width at the foot, as a share of all its parts' width
-- share of the sky's haze colour in a tapered copy: little, as the engine hazes the billboard again. 0.6 made the Book
-- Tower a pale blue slab.
local TAPER_HAZE = 0.2
local TAPER_FOOT_SHADE = 0.6 -- the lower slope's colour, as a share of the upper one's
-- a tree outline's half-width at each quarter of its height, top to foot, times the trunk's
local TREE_WIDTHS = { 0.44, 0.65, 0.9, 1.3, 2 }
local TREE_ROOT = 3.4 -- how far out a root wedge reaches, times the trunk's half-width
local TREE_BRIGHTNESS = 2.5 -- the most its copy is brightened; more washes the leaves out
local LEAF_SATURATION = 0.5 -- the copy's leaves: over the real crowns' 0.3 to 0.45, as that brightness pales them
local LEAF_SHADE = 0.15 -- how much darker the lower two of a lobe's ellipses are
-- The copy's leaves at a share (0 to 1) of the crowns' height: sky blue, lavender in the middle, pink at the top.
local function farLeaf(share: number): Color3
	local tones = GlowConfig.CROWN_TONES
	local low, middle, top = tones.WtCrownA, tones.WtCrownE, tones.WtCrownD
	local tone = if share < 0.5 then low:Lerp(middle, share * 2) else middle:Lerp(top, share * 2 - 1)
	local hue, _, value = tone:ToHSV()
	return Color3.fromHSV(hue, LEAF_SATURATION, value)
end
-- a lobe's three ellipses, as shares of its box (left, top, width, height): two darker below, then the light one,
-- which domes above the box so the lobe reads as a clump from far off, not as a flat disc
local CROWN_BLOBS = { { 0, 0.2, 0.62, 0.8 }, { 0.38, 0.2, 0.62, 0.8 }, { 0.18, -0.35, 0.64, 1 } }
local LEAF_HAZE = 0.4 -- with the sun low, share of the haze colour in a tree's real Neon leaves
local LEAF_DIM = 0.25 -- ...and then this share towards black
local LEAF_NOON_DIM = 0.35 -- the share towards black by day (9 to 15 h): bright Neon blooms white
local LEAF_SCAN_SECONDS = 3 -- how often a tree is searched for leaf meshes that arrived since
local CIRCLE = "rbxasset://textures/whiteCircle.png" -- ships with the engine; stretched into an ellipse

-- Transparent before the middle, opaque after it: with the gradient turned across the frame's diagonal, the frame
-- keeps one triangle.
local CUT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 1),
	NumberSequenceKeypoint.new(0.501, 0),
	NumberSequenceKeypoint.new(1, 0),
})

type Piece = {
	part: BasePart,
	frames: { GuiObject }, -- one, a peak's left and right flank, or a leaf lobe's three ellipses
	layer: number, -- a peak's Peak attribute (1 rock, 2 snow cap), 0 for any other part
	spread: number, -- a peak's flank run per unit down
	own: boolean, -- a tapered copy's part with a SkylineOwn attribute: no part of the outline's shape or bounds
	band: boolean, -- a tapered copy's flat upright disc: a bar as thick as its rim
	-- a ball or sphere mesh: framed by its ellipse's box, drawn with fully rounded corners (a stadium); or a tapered
	-- copy's upright drum, whose box of corners would be up to 1.4x too wide, seen from a diagonal
	round: boolean,
	leaf: Color3?, -- a leaf lobe's tone, by its height in the tree
}

-- A trapezoid: a middle rectangle with a flank on each side.
type Slope = {
	middle: Frame,
	left: Frame,
	right: Frame,
}

-- The tapered outline: two slopes, and the colour of the part that tops the tower (a tree: of its trunk).
type Taper = {
	slopes: { Slope }, -- top to foot: two for a tower, four for a tree, none for a model of SkylineOwn parts only
	roots: { Frame }, -- a tree's two wedges, left and right
	colour: Color3,
}

type Impostor = {
	centre: Vector3,
	radius: number,
	foot: number, -- world height of the model's lowest point
	snowy: boolean,
	floating: boolean, -- nothing holds it up, so no hill is drawn under it
	aloft: boolean, -- SkylineOwn parts only, high over the ground: the copy hides by the distance along the ground
	anchor: Part,
	gui: BillboardGui,
	pieces: { Piece },
	taper: Taper?,
	tree: boolean, -- its taper is a trunk, shaped from the parts that have no frame of their own
	model: Model,
	leaves: { [BasePart]: Color3 }, -- a tree's real Neon leaves and strands, and their own colours
	nextScan: number, -- os.clock of the next search for more of them
	toned: { low: number, dim: number, haze: Color3 }?, -- what the leaves and crowns were last painted with
	peaked: boolean, -- its pieces are peaks, layered by distance from the camera
	hill: Slope,
	snow: Slope,
	right: Vector3, -- the view's right, to tell which flank faces the sun
	far: boolean, -- far enough for the copy to match the model (update)
	raised: boolean, -- it stands above eye level, so a hill is drawn under it (reshape)
	hillCorners: { Vector3 }, -- where that hill's four corners would stand in the world
	hillShown: boolean,
	lastEye: Vector3?,
	lastLight: Color3?,
}

local impostors: { [Instance]: Impostor } = {}

local function newFrame(parent: Instance, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

local function newFlank(parent: Instance, zIndex: number): Frame
	local frame = newFrame(parent, zIndex)
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = CUT
	gradient.Parent = frame
	return frame
end

local function newSlope(parent: Instance, zIndex: number): Slope
	return { middle = newFrame(parent, zIndex), left = newFlank(parent, zIndex), right = newFlank(parent, zIndex) }
end

-- A greybox block or ball blown up by a SpecialMesh (the World Tree's crown lobes are 4-stud parts scaled about 90x)
-- is drawn at its mesh size, not its part size.
local function sphereMesh(part: BasePart): SpecialMesh?
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	return if mesh and (mesh.MeshType == Enum.MeshType.Sphere or mesh.MeshType == Enum.MeshType.Brick)
		then mesh
		else nil
end

local function drawnSize(part: BasePart): Vector3
	local mesh = sphereMesh(part)
	return if mesh then part.Size * mesh.Scale else part.Size
end

-- The screen rectangle around a part's 8 corners, in billboard scale (0..1 is the billboard).
local function outline(part: BasePart, view: CFrame, scale: number): (number, number, number, number)
	local minU, minV, maxU, maxV = math.huge, math.huge, -math.huge, -math.huge
	local half = drawnSize(part) / 2
	for corner = 0, 7 do
		local offset = Vector3.new(
			if corner % 2 == 0 then -half.X else half.X,
			if corner // 2 % 2 == 0 then -half.Y else half.Y,
			if corner // 4 == 0 then -half.Z else half.Z
		)
		local point = view:PointToObjectSpace(part.CFrame:PointToWorldSpace(offset))
		local u = 0.5 + scale * point.X / -point.Z
		local v = 0.5 - scale * point.Y / -point.Z
		minU, maxU = math.min(minU, u), math.max(maxU, u)
		minV, maxV = math.min(minV, v), math.max(maxV, v)
	end
	return minU, minV, maxU, maxV
end

-- The box round the screen ellipse of a ball or sphere-meshed part. A box of its 8 corners would overshoot a turned
-- ellipsoid by up to 1.4x, a rim of copy round the real billows. Seen from far enough, the projection is nearly parallel.
local function ellipseOutline(part: BasePart, view: CFrame, scale: number): (number, number, number, number)
	local half = drawnSize(part) / 2
	local cf = part.CFrame
	local function extent(direction: Vector3): number
		return math.sqrt(
			(half.X * cf.RightVector:Dot(direction)) ^ 2
				+ (half.Y * cf.UpVector:Dot(direction)) ^ 2
				+ (half.Z * cf.LookVector:Dot(direction)) ^ 2
		)
	end
	local point = view:PointToObjectSpace(part.Position)
	local depth = -point.Z
	local u, v = 0.5 + scale * point.X / depth, 0.5 - scale * point.Y / depth
	local du, dv = scale * extent(view.RightVector) / depth, scale * extent(view.UpVector) / depth
	return u - du, v - dv, u + du, v + dv
end

-- A flat upright disc's rim as a bar. The box of its corners would be as tall as the disc is wide, seen from below:
-- the tower's gold rings were a gold block.
local function bandOutline(part: BasePart, view: CFrame, scale: number): (number, number, number, number)
	local half = part.Size / 2 -- a cylinder's axis is its X
	local point = view:PointToObjectSpace(part.Position)
	local depth = -point.Z
	local u, v = 0.5 + scale * point.X / depth, 0.5 - scale * point.Y / depth
	local du, dv = scale * half.Y / depth, scale * half.X * view.UpVector.Y / depth
	return u - du, v - dv, u + du, v + dv
end

local function place(frame: GuiObject, minU: number, minV: number, maxU: number, maxV: number)
	frame.Position = UDim2.fromScale(minU, minV)
	frame.Size = UDim2.fromScale(maxU - minU, maxV - minV)
end

-- Keeps the part of the rectangle below its diagonal from the outer foot to the inner top. UIGradient turns in
-- screen pixels about the frame's centre, and the billboard is square, so u and v are the same size on screen.
local function placeFlank(frame: GuiObject, minU: number, minV: number, maxU: number, maxV: number, outerLeft: boolean)
	place(frame, minU, minV, maxU, maxV)
	local angle = math.deg(math.atan2(maxU - minU, maxV - minV))
	local gradient = frame:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Rotation = if outerLeft then angle else 180 - angle
end

-- A trapezoid from top to bottom, half-width topHalf at the top and bottomHalf at the bottom, about middle.
local function placeSlope(
	slope: Slope,
	middle: number,
	top: number,
	bottom: number,
	topHalf: number,
	bottomHalf: number
)
	place(slope.middle, middle - topHalf, top, middle + topHalf, bottom)
	placeFlank(slope.left, middle - bottomHalf, top, middle - topHalf, bottom, true)
	placeFlank(slope.right, middle + topHalf, top, middle + bottomHalf, bottom, false)
end

-- A tree's limb, as one bar turned along the part's long (Z) axis. The billboard is square, so screen angles hold.
local function placeBar(frame: GuiObject, part: BasePart, view: CFrame, scale: number)
	local function project(at: Vector3): Vector2
		local point = view:PointToObjectSpace(at)
		return Vector2.new(0.5 + scale * point.X / -point.Z, 0.5 - scale * point.Y / -point.Z)
	end
	local half = part.CFrame.LookVector * part.Size.Z / 2
	local from, to = project(part.Position - half), project(part.Position + half)
	local length = (to - from).Magnitude
	local width = scale * part.Size.X / -view:PointToObjectSpace(part.Position).Z
	local middle = (from + to) / 2
	place(frame, middle.X - length / 2, middle.Y - width / 2, middle.X + length / 2, middle.Y + width / 2)
	frame.Rotation = math.deg(math.atan2(to.Y - from.Y, to.X - from.X))
end

local function showSlope(slope: Slope, visible: boolean)
	slope.middle.Visible = visible
	slope.left.Visible = visible
	slope.right.Visible = visible
end

local function reshape(impostor: Impostor, eye: Vector3, distance: number)
	local view = CFrame.lookAt(eye, impostor.centre)
	impostor.right = view.RightVector
	impostor.lastLight = nil -- the sunny flank may have changed sides
	local scale = 0.5 * INSET * distance / impostor.radius
	if impostor.peaked then
		-- All frames of a billboard lie in one plane, so a nearer peak must sit above a farther one's snow cap. A cap
		-- shares its rock's ground spot and counts a little nearer, so it stays on its own rock.
		local depth = {}
		for _, piece in impostor.pieces do
			local at = piece.part.Position
			depth[piece] = Vector2.new(at.X - eye.X, at.Z - eye.Z).Magnitude - piece.layer
		end
		table.sort(impostor.pieces, function(a: Piece, b: Piece)
			return depth[a] > depth[b]
		end)
		for index, piece in impostor.pieces do
			for _, frame in piece.frames do
				frame.ZIndex = 2 + index
			end
		end
	end
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	local crownLeft, crownTop, crownRight = 0, math.huge, 0
	local trunkTop, rootTop, trunkFoot, trunkMiddle, trunkHalf = math.huge, math.huge, -math.huge, 0, 0
	for _, piece in impostor.pieces do
		local name = piece.part.Name
		-- a trunk cylinder's cross-section is round, so the ellipse gives its true width; the corner box would not
		local trunk = impostor.tree and string.match(name, "^Trunk") ~= nil
		local shape: typeof(outline) = if piece.round or trunk
			then ellipseOutline
			elseif piece.band then bandOutline
			else outline
		local minU, minV, maxU, maxV = shape(piece.part, view, scale)
		if #piece.frames == 3 then
			local width, height = maxU - minU, maxV - minV
			for index, frame in piece.frames do
				local blob = CROWN_BLOBS[index]
				local u, v = minU + blob[1] * width, minV + blob[2] * height
				place(frame, u, v, u + blob[3] * width, v + blob[4] * height)
			end
		elseif #piece.frames == 2 then
			local middle, spread = (minU + maxU) / 2, (maxV - minV) * piece.spread
			placeFlank(piece.frames[1], middle - spread, minV, middle, maxV, true)
			placeFlank(piece.frames[2], middle, minV, middle + spread, maxV, false)
		elseif impostor.tree and string.match(name, "^Limb") then
			placeBar(piece.frames[1], piece.part, view, scale)
		elseif piece.frames[1] then
			place(piece.frames[1], minU, minV, maxU, maxV)
		end
		if piece.own then
			continue
		end
		local taper = impostor.taper
		if impostor.tree then
			if taper and #piece.frames == 0 then
				if string.match(name, "^RootArch") then
					rootTop = math.min(rootTop, minV)
				else
					trunkTop = math.min(trunkTop, minV)
				end
				trunkFoot = math.max(trunkFoot, maxV)
				if trunk and (maxU - minU) / 2 > trunkHalf then
					trunkHalf, trunkMiddle = (maxU - minU) / 2, (minU + maxU) / 2
					taper.colour = piece.part.Color
				end
			end
		elseif taper and minV < crownTop then
			crownLeft, crownTop, crownRight = minU, minV, maxU
			taper.colour = piece.part.Color
		end
		left, top, right, bottom =
			math.min(left, minU), math.min(top, minV), math.max(right, maxU), math.max(bottom, maxV)
	end
	local raised = not impostor.floating and impostor.foot > eye.Y
	impostor.raised = raised
	local taper = impostor.taper
	if taper and impostor.tree then
		local step = (trunkFoot - trunkTop) / #taper.slopes
		for index, slope in taper.slopes do
			local y = trunkTop + step * (index - 1)
			local topHalf, bottomHalf = trunkHalf * TREE_WIDTHS[index], trunkHalf * TREE_WIDTHS[index + 1]
			placeSlope(slope, trunkMiddle, y, y + step, topHalf, bottomHalf)
		end
		local rootHeight = math.min(rootTop, trunkFoot)
		local out, inner = trunkHalf * TREE_ROOT, trunkHalf * TREE_WIDTHS[#taper.slopes] -- starts inside the trunk
		placeFlank(taper.roots[1], trunkMiddle - out, rootHeight, trunkMiddle - inner, trunkFoot, true)
		placeFlank(taper.roots[2], trunkMiddle + inner, rootHeight, trunkMiddle + out, trunkFoot, false)
	elseif taper and taper.slopes[1] then
		local middle, topHalf = (crownLeft + crownRight) / 2, (crownRight - crownLeft) / 2
		local waist = crownTop + (bottom - crownTop) * TAPER_WAIST
		local waistHalf = topHalf * TAPER_WAIST_WIDTH
		placeSlope(taper.slopes[1], middle, crownTop, waist, topHalf, waistHalf)
		local footHalf = math.max((right - left) / 2 * TAPER_FOOT_WIDTH, waistHalf)
		local base = bottom
		if not raised then
			-- INSET lifts the foot (the Book Tower's by some 25 studs) and there is no hill under it: the slope runs on to
			-- sea level at the same flare, and the nearer ground hides what is too much
			local sea = view:PointToObjectSpace(Vector3.new(impostor.centre.X, 0, impostor.centre.Z))
			base = math.max(bottom, 0.5 - scale / INSET * sea.Y / -sea.Z)
		end
		local flare = (footHalf - waistHalf) * (base - waist) / (bottom - waist)
		placeSlope(taper.slopes[2], middle, waist, base, waistHalf, waistHalf + flare)
	end
	-- Hill: from the model's foot down to sea level GROUND_STUDS out, widening, so no sky shows between it and the
	-- farthest terrain low quality still draws. That nearer terrain hides the rest of the hill.
	if not raised then
		return
	end
	local toward = Vector3.new(impostor.centre.X - eye.X, 0, impostor.centre.Z - eye.Z).Unit
	local horizon = view:PointToObjectSpace(Vector3.new(impostor.centre.X, eye.Y, impostor.centre.Z))
	local ground = view:PointToObjectSpace(Vector3.new(eye.X, 0, eye.Z) + toward * GROUND_STUDS)
	local level = 0.5 - scale * horizon.Y / -horizon.Z
	local base = 0.5 - scale * math.min(horizon.Y / -horizon.Z, ground.Y / -ground.Z) + 0.02 -- the lower of the two
	local middle = (left + right) / 2
	local topHalf = (right - left) * HILL_TOP
	local widen = (right - left) * (HILL_FOOT - HILL_TOP) / math.max(level - bottom, 0.05) -- half-width per unit down
	local baseHalf = topHalf + widen * (base - bottom)
	placeSlope(impostor.hill, middle, bottom, base, topHalf, baseHalf)
	-- where the hill's corners lie in the world, at the model's depth, in outline order, for cull
	local function at(u: number, v: number): Vector3
		return view:PointToWorldSpace(Vector3.new((u - 0.5) / scale, (0.5 - v) / scale, -1) * distance)
	end
	impostor.hillCorners = {
		at(middle - topHalf, bottom),
		at(middle + topHalf, bottom),
		at(middle + baseHalf, base),
		at(middle - baseHalf, base),
	}
	local snowBottom = bottom + (level - bottom) * HILL_SNOW
	placeSlope(impostor.snow, middle, bottom, snowBottom, topHalf, topHalf + widen * (snowBottom - bottom))
end

-- A crown is a picture of a circle, everything else a plain Frame.
local function paint(object: GuiObject, colour: Color3)
	if object:IsA("ImageLabel") then
		object.ImageColor3 = colour
	else
		object.BackgroundColor3 = colour
	end
end

local function shade(colour: Color3, light: Color3, gain: number): Color3
	return Color3.new(
		math.min(1, colour.R * light.R * LIGHT * gain),
		math.min(1, colour.G * light.G * LIGHT * gain),
		math.min(1, colour.B * light.B * LIGHT * gain)
	)
end

local function colourSlope(slope: Slope, colour: Color3, light: Color3, sunRight: boolean)
	slope.middle.BackgroundColor3 = shade(colour, light, 1)
	slope.left.BackgroundColor3 = shade(colour, light, if sunRight then SHADOWED else LIT)
	slope.right.BackgroundColor3 = shade(colour, light, if sunRight then LIT else SHADOWED)
end

-- The bounds of the hidden greybox in a kit-mesh landmark's Impostor folder, so a tall beacon beam beside it does not
-- inflate the radius (and with it the distance inside which the copy hides); the whole model when it has none.
-- SkylineOwn parts don't count either: they are drawn past the billboard's edge, which doesn't clip. The third value is
-- true for an Impostor of nothing else (the Book Tower's shaft between its drum and the cloud): those bound themselves.
local function bounds(model: Model): (CFrame, Vector3, boolean)
	local source = model:FindFirstChild("Impostor")
	if source then
		for _, own in { false, true } do
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, part in source:GetDescendants() do
				if part:IsA("BasePart") and (own or not part:GetAttribute("SkylineOwn")) then
					local h, r = drawnSize(part) / 2, part.CFrame
					local e = Vector3.new(
						math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z,
						math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z,
						math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z
					)
					lo, hi = lo:Min(r.Position - e), hi:Max(r.Position + e)
				end
			end
			if lo.X <= hi.X then
				return CFrame.new((lo + hi) / 2), hi - lo, own
			end
		end
	end
	local cf, size = model:GetBoundingBox()
	return cf, size, false
end

-- the parts a tree's trunk outline is shaped from and stands in for
local function inTrunk(name: string): boolean
	-- the flat deck round the trunk would read as a step in it
	return string.match(name, "^Trunk") ~= nil or string.match(name, "^RootArch") ~= nil or name == "HeartDeck"
end

-- shortcut: snapshots the model's parts once when its tag arrives (Persistent models arrive whole); rebuild if a landmark ever changes in play.
local function add(model: Instance)
	if impostors[model] or not model:IsA("Model") then
		return
	end
	local cf, size, ownOnly = bounds(model)
	local anchor = Instance.new("Part")
	anchor.Name = "SkylineImpostor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence = 0 -- lit by hand in update, from the outdoor ambient
	-- a model's SkylineBrightness lifts its copy through the haze (the World Tree's crown)
	local brightness = model:GetAttribute("SkylineBrightness")
	gui.Brightness = if type(brightness) == "number" then brightness else 1
	gui.MaxDistance = math.huge
	gui.AlwaysOnTop = false
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = anchor
	-- A kit-mesh landmark keeps its greybox, hidden, in an Impostor folder: one mesh per material would give one
	-- frame the size of the whole model. Those parts keep their old transparency in a Transparency attribute.
	local source = model:FindFirstChild("Impostor")
	local pieces = {}
	local peaked = false
	local tapered = ownOnly -- hazed like the tower it goes on from, but with no slopes of its own
	for _, child in model:GetChildren() do
		tapered = tapered or child:GetAttribute("SkylineFloating") == true
	end
	local tree = source ~= nil and source:FindFirstChild("LobeClump", true) ~= nil
	if tree then
		gui.Brightness = math.min(gui.Brightness, TREE_BRIGHTNESS)
	end
	for _, part in (source or model):GetDescendants() do
		if part:IsA("BasePart") and (source ~= nil or part.Transparency < 1) then
			-- see-through discs and smoke stay see-through
			local transparency = if source
				then (part:GetAttribute("Transparency") :: number?) or 0
				else part.Transparency
			local layer = part:GetAttribute("Peak")
			local ownLayer = part:GetAttribute("SkylineOwn") :: number?
			local frames
			local round = false
			if type(layer) == "number" then
				frames = { newFlank(gui, ownLayer or 3) :: GuiObject, newFlank(gui, ownLayer or 3) }
				peaked = peaked or not ownLayer -- layered in reshape
			elseif tapered and part.Material ~= Enum.Material.Neon and not ownLayer or tree and inTrunk(part.Name) then
				layer = 0
				frames = {} -- inside the tapered outline
			else
				layer = 0
				-- a tree's limbs stay under its crowns, level with the trunk
				local zIndex = ownLayer or if tapered or tree and not string.match(part.Name, "^Limb") then 4 else 3
				local mesh = sphereMesh(part)
				if
					part:IsA("Part") and part.Shape == Enum.PartType.Ball
					or mesh and mesh.MeshType == Enum.MeshType.Sphere
				then
					round = true
				end
				if round and tree then
					frames = {}
					for _ = 1, if string.match(part.Name, "^Lobe") then #CROWN_BLOBS else 1 do
						local image = Instance.new("ImageLabel")
						image.BackgroundTransparency = 1
						image.Image = CIRCLE
						image.ImageTransparency = transparency
						image.ZIndex = zIndex
						image.Parent = gui
						table.insert(frames, image)
					end
				else
					frames = { newFrame(gui, zIndex) :: GuiObject }
					frames[1].BackgroundTransparency = transparency
					if round then
						local corner = Instance.new("UICorner")
						corner.CornerRadius = UDim.new(0.5, 0)
						corner.Parent = frames[1]
					end
				end
			end
			if #frames == 2 then
				for _, frame in frames do
					frame.BackgroundTransparency = transparency
				end
			end
			local drum = tapered and part:IsA("Part") and part.Shape == Enum.PartType.Cylinder
			local band = drum and part.Size.X < part.Size.Y / 4
			local spread = part:GetAttribute("PeakSpread")
			table.insert(pieces, {
				part = part,
				frames = frames,
				layer = layer :: number,
				spread = if type(spread) == "number" then spread else PEAK_SPREAD,
				own = ownLayer ~= nil,
				band = band,
				round = round or drum and not band,
			})
		end
	end
	if tree then
		local low, high = math.huge, -math.huge
		for _, piece in pieces do
			if #piece.frames == #CROWN_BLOBS then
				low, high = math.min(low, piece.part.Position.Y), math.max(high, piece.part.Position.Y)
			end
		end
		for _, piece in pieces do
			if #piece.frames == #CROWN_BLOBS then
				piece.leaf = farLeaf((piece.part.Position.Y - low) / math.max(high - low, 1))
			end
		end
	end
	local taper: Taper?
	if tapered or tree then
		local slopes = {}
		for index = 1, if tree then #TREE_WIDTHS - 1 elseif ownOnly then 0 else 2 do
			slopes[index] = newSlope(gui, 3)
		end
		local roots = if tree then { newFlank(gui, 3), newFlank(gui, 3) } else {}
		taper = { slopes = slopes, roots = roots, colour = Color3.new(1, 1, 1) }
	end
	anchor.Parent = workspace
	local foot = cf.Position.Y - size.Y / 2
	impostors[model] = {
		centre = cf.Position,
		radius = size.Magnitude / 2,
		foot = foot,
		snowy = foot > SNOW_LINE,
		floating = ownOnly or model:GetAttribute("SkylineFloating") == true,
		aloft = ownOnly,
		anchor = anchor,
		gui = gui,
		pieces = pieces,
		taper = taper,
		tree = tree,
		model = model,
		leaves = {},
		nextScan = 0,
		peaked = peaked,
		hill = newSlope(gui, 1),
		snow = newSlope(gui, 2),
		right = Vector3.xAxis,
		far = false,
		raised = false,
		hillCorners = {},
		hillShown = true, -- new frames start visible; the first cull hides them
	}
end

-- Distances in studs, positive inside, from a point to the view's right, left, top and bottom planes. All four pass
-- through the eye, so a point behind it is outside one of them.
local function sides(view: CFrame, tanX: number, tanY: number, point: Vector3): (number, number, number, number)
	local p = view:PointToObjectSpace(point)
	local depth = -p.Z
	local kx, ky = 1 / math.sqrt(1 + tanX * tanX), 1 / math.sqrt(1 + tanY * tanY)
	return (depth * tanX - p.X) * kx, (depth * tanX + p.X) * kx, (depth * tanY - p.Y) * ky, (depth * tanY + p.Y) * ky
end

-- Whether a flat convex outline (corners in order) reaches into view: it is clipped against the four planes in turn,
-- as a hill's outline spans so wide that some corner is inside each plane while none is in view.
local function outlineInView(view: CFrame, tanX: number, tanY: number, corners: { Vector3 }): boolean
	local polygon = {}
	for index, corner in corners do
		polygon[index] = view:PointToObjectSpace(corner)
	end
	for plane = 1, 4 do
		local function inside(p: Vector3): number -- unnormalised distance, positive inside
			local depth = -p.Z
			return if plane == 1
				then depth * tanX - p.X
				elseif plane == 2 then depth * tanX + p.X
				elseif plane == 3 then depth * tanY - p.Y
				else depth * tanY + p.Y
		end
		local kept = {}
		for index, a in polygon do
			local b = polygon[index % #polygon + 1]
			local da, db = inside(a), inside(b)
			if da >= 0 then
				table.insert(kept, a)
			end
			if (da >= 0) ~= (db >= 0) then
				table.insert(kept, a:Lerp(b, da / (da - db)))
			end
		end
		if #kept == 0 then
			return false
		end
		polygon = kept
	end
	return true
end

function Skyline.start()
	for _, model in CollectionService:GetTagged(TAG) do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model: Instance)
		local impostor = impostors[model]
		if impostor then
			impostor.anchor:Destroy()
			impostors[model] = nil
		end
	end)
end

local function moved(a: Color3, b: Color3): boolean
	return math.max(math.abs(a.R - b.R), math.abs(a.G - b.G), math.abs(a.B - b.B)) > LIGHT_STEP
end

-- A tree's real Neon leaves and its copy's crowns, toned by the sun's height and the haze.
local function toneTree(impostor: Impostor, haze: Color3, low: number, leafDim: number)
	-- searched again now and then: the leaf meshes replicate, and turn Neon, after the tagged model
	if os.clock() >= impostor.nextScan then
		impostor.nextScan = os.clock() + LEAF_SCAN_SECONDS
		local source = impostor.model:FindFirstChild("Impostor")
		for _, part in impostor.model:GetDescendants() do
			if
				(part:IsA("MeshPart") or part:IsA("Part") and part.Name == "BlossomStrand")
				and part.Material == Enum.Material.Neon
				and not impostor.leaves[part]
				and not (source and part:IsDescendantOf(source))
			then
				impostor.leaves[part] = part.Color
			end
		end
	end
	-- every time, not only when the light moved: FarGlow (Ambience) switches the crowns to and from Neon by distance,
	-- and up close they keep their own material and colour
	for part, colour in impostor.leaves do
		local tone = colour:Lerp(haze, LEAF_HAZE * low):Lerp(Color3.new(), leafDim)
		if part.Material == Enum.Material.Neon and moved(part.Color, tone) then
			part.Color = tone
		end
	end
	local last = impostor.toned
	if
		last
		and math.abs(low - last.low) <= LIGHT_STEP
		and math.abs(leafDim - last.dim) <= LIGHT_STEP
		and not moved(haze, last.haze)
	then
		return
	end
	impostor.toned = { low = low, dim = leafDim, haze = haze }
	for _, piece in impostor.pieces do
		local leaf = piece.leaf
		if leaf then
			for index, frame in piece.frames do
				local tone = if index == #piece.frames then leaf else leaf:Lerp(Color3.new(), LEAF_SHADE)
				paint(frame, tone:Lerp(haze, LEAF_HAZE * low):Lerp(Color3.new(), LEAF_DIM * low))
			end
		end
	end
end

-- Called at Ambience's lighting rate with the camera position and the current outdoor ambient.
function Skyline.update(eye: Vector3, light: Color3)
	local sun = Lighting:GetSunDirection()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	-- 0 by day and with the sun down (the night glow stays), up to 1 while it sits low over the horizon
	local low = math.clamp((0.6 - sun.Y) / 0.25, 0, 1) * math.clamp(sun.Y / 0.1, 0, 1)
	-- the real leaves only: 0 at 16 h, 1 from about 15 h back to the morning
	local noon = math.clamp((sun.Y - 0.5) / 0.2, 0, 1)
	local leafDim = math.max(LEAF_DIM * low, LEAF_NOON_DIM * noon)
	for _, impostor in impostors do
		if atmosphere and impostor.tree then
			toneTree(impostor, atmosphere.Color, low, leafDim)
		end
		local offset = impostor.centre - eye
		local distance = offset.Magnitude
		-- along the ground for one aloft: from its foot it is far off, but the real one stands right there
		local away = if impostor.aloft then Vector2.new(offset.X, offset.Z).Magnitude else distance
		local show = away > impostor.radius * HIDE_RADII
		impostor.far = show -- cull turns the copy on and off
		if show then
			-- The billboard covers exactly the model's bounding sphere as seen from the eye.
			local far = distance + impostor.radius * BEHIND_RADII
			local studs = 2 * impostor.radius * far / distance
			impostor.anchor.Position = impostor.centre + offset.Unit * impostor.radius * BEHIND_RADII
			impostor.gui.Size = UDim2.fromScale(studs, studs)
			local last = impostor.lastEye
			if not last or (eye - last).Magnitude > math.max(MOVE_STUDS, distance * MOVE_SHARE) then
				impostor.lastEye = eye
				reshape(impostor, eye, distance)
			end
			local lastLight = impostor.lastLight
			if not lastLight or moved(light, lastLight) then
				impostor.lastLight = light
				local sunRight = sun:Dot(impostor.right) > 0
				local day = math.clamp((sun.Y - 0.15) / 0.25, 0, 1) -- 0 with the sun low, 1 well up
				for _, piece in impostor.pieces do
					local part = piece.part
					if #piece.frames == 2 then
						paint(piece.frames[1], shade(part.Color, light, if sunRight then SHADOWED else LIT))
						paint(piece.frames[2], shade(part.Color, light, if sunRight then LIT else SHADOWED))
					elseif #piece.frames == 1 then
						-- Neon glows at its own colour whatever the light, so the gold and cyan accents read at dusk; by day
						-- that is a flat block, so it sinks halfway into the haze
						if part.Material ~= Enum.Material.Neon then
							paint(piece.frames[1], shade(part.Color, light, 1))
						elseif atmosphere then
							paint(piece.frames[1], part.Color:Lerp(atmosphere.Color, 0.5 * day))
						else
							paint(piece.frames[1], part.Color)
						end
					end
				end
				colourSlope(impostor.hill, HILL_COLOUR, light, sunRight)
				colourSlope(impostor.snow, SNOW_COLOUR, light, sunRight)
			end
			-- every time, as the haze colour moves on its own; a few Frames
			local taper = impostor.taper
			if taper then
				local sunRight = sun:Dot(impostor.right) > 0
				-- a tree's crowns and limbs and a tower's own parts are hazed like the outline (Neon ones already sink
				-- halfway above)
				for _, piece in impostor.pieces do
					local part, count = piece.part, #piece.frames
					if atmosphere and part.Material ~= Enum.Material.Neon and (count == 1 or piece.own) then
						for index, frame in piece.frames do
							local gain = if count == 1 then 1 elseif (index == 2) == sunRight then LIT else SHADOWED
							paint(frame, shade(part.Color, light, gain):Lerp(atmosphere.Color, TAPER_HAZE))
						end
					end
				end
				for index, slope in taper.slopes do
					local foot = not impostor.tree and index == #taper.slopes
					local colour = if foot then taper.colour:Lerp(Color3.new(), 1 - TAPER_FOOT_SHADE) else taper.colour
					colourSlope(slope, colour, light, sunRight)
					if atmosphere then
						for _, frame in { slope.middle, slope.left, slope.right } do
							frame.BackgroundColor3 = frame.BackgroundColor3:Lerp(atmosphere.Color, TAPER_HAZE)
						end
					end
				end
				for _, root in taper.roots do
					local wood = shade(taper.colour, light, SHADOWED)
					root.BackgroundColor3 = if atmosphere then wood:Lerp(atmosphere.Color, TAPER_HAZE) else wood
				end
			end
		end
	end
end

-- Called every frame, as the camera turns faster than update runs.
function Skyline.cull(camera: Camera)
	local view = camera.CFrame
	local tanY = math.tan(math.rad(camera.FieldOfView) / 2) -- FieldOfView is vertical
	local tanX = tanY * camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	for _, impostor in impostors do
		local hill = impostor.far and impostor.raised and outlineInView(view, tanX, tanY, impostor.hillCorners)
		-- shortcut: with only the hill in view the whole copy shows, its pieces just outside the screen's top edge;
		-- hide the piece frames too if a stretched peak is ever seen there.
		local seen = hill
		if impostor.far and not seen then
			local right, left, top, bottom = sides(view, tanX, tanY, impostor.centre)
			seen = math.min(right, left, top, bottom) > -impostor.radius -- its bounding sphere reaches into view
		end
		if impostor.gui.Enabled ~= seen then
			impostor.gui.Enabled = seen
		end
		if impostor.hillShown ~= hill then
			impostor.hillShown = hill
			showSlope(impostor.hill, hill)
			showSlope(impostor.snow, hill and impostor.snowy)
		end
	end
end

return Skyline
