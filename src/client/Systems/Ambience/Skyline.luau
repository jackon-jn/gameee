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
-- carries a floating one (the Book Tower, under its cloud) is one tapered outline, tinted with the sky's haze, instead
-- of a Frame per part; only its Neon accents keep their own. A tree (its Impostor holds LobeClump parts) gets the
-- same treatment for its wood: trunk and roots are one tapered outline, each limb a thin bar from it, and each round
-- crown a true ellipse, all hazed with the sky.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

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
local TAPER_HAZE = 0.6 -- share of the sky's haze colour in the tapered copy
local TREE_TOP = 0.44 -- a tree outline's half-width at its top (inside the crowns), times the trunk's
local TREE_FOOT = 2 -- ...and at its foot, over the roots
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
	frames: { GuiObject }, -- one, or a peak's left and right flank
	layer: number, -- a peak's Peak attribute (1 rock, 2 snow cap), 0 for any other part
	spread: number, -- a peak's flank run per unit down
	round: boolean, -- a ball or sphere mesh: framed by its ellipse's box, drawn with fully rounded corners (a stadium)
}

-- A trapezoid: a middle rectangle with a flank on each side.
type Slope = {
	middle: Frame,
	left: Frame,
	right: Frame,
}

-- The tapered outline: two slopes, and the colour of the part that tops the tower (a tree: of its trunk).
type Taper = {
	upper: Slope,
	lower: Slope,
	colour: Color3,
}

type Impostor = {
	centre: Vector3,
	radius: number,
	foot: number, -- world height of the model's lowest point
	snowy: boolean,
	floating: boolean, -- nothing holds it up, so no hill is drawn under it
	anchor: Part,
	gui: BillboardGui,
	pieces: { Piece },
	taper: Taper?,
	tree: boolean, -- its taper is a trunk, shaped from the parts that have no frame of their own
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
		local shape: typeof(outline) = if piece.round or trunk then ellipseOutline else outline
		local minU, minV, maxU, maxV = shape(piece.part, view, scale)
		if #piece.frames == 2 then
			local middle, spread = (minU + maxU) / 2, (maxV - minV) * piece.spread
			placeFlank(piece.frames[1], middle - spread, minV, middle, maxV, true)
			placeFlank(piece.frames[2], middle, minV, middle + spread, maxV, false)
		elseif impostor.tree and string.match(name, "^Limb") then
			placeBar(piece.frames[1], piece.part, view, scale)
		elseif piece.frames[1] then
			place(piece.frames[1], minU, minV, maxU, maxV)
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
	local taper = impostor.taper
	if taper and impostor.tree then
		local waist = math.min(rootTop, trunkFoot)
		placeSlope(taper.upper, trunkMiddle, trunkTop, waist, trunkHalf * TREE_TOP, trunkHalf)
		placeSlope(taper.lower, trunkMiddle, waist, trunkFoot, trunkHalf, trunkHalf * TREE_FOOT)
	elseif taper then
		local middle, topHalf = (crownLeft + crownRight) / 2, (crownRight - crownLeft) / 2
		local waist = crownTop + (bottom - crownTop) * TAPER_WAIST
		local waistHalf = topHalf * TAPER_WAIST_WIDTH
		placeSlope(taper.upper, middle, crownTop, waist, topHalf, waistHalf)
		local footHalf = math.max((right - left) / 2 * TAPER_FOOT_WIDTH, waistHalf)
		placeSlope(taper.lower, middle, waist, bottom, waistHalf, footHalf)
	end
	-- Hill: from the model's foot down to sea level GROUND_STUDS out, widening, so no sky shows between it and the
	-- farthest terrain low quality still draws. That nearer terrain hides the rest of the hill.
	local raised = not impostor.floating and impostor.foot > eye.Y
	impostor.raised = raised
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
local function bounds(model: Model): (CFrame, Vector3)
	local source = model:FindFirstChild("Impostor")
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local parts: { Instance } = if source then source:GetDescendants() else {}
	for _, part in parts do
		if part:IsA("BasePart") then
			local h, r = drawnSize(part) / 2, part.CFrame
			local e = Vector3.new(
				math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z,
				math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z,
				math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z
			)
			lo, hi = lo:Min(r.Position - e), hi:Max(r.Position + e)
		end
	end
	if lo.X > hi.X then
		return model:GetBoundingBox()
	end
	return CFrame.new((lo + hi) / 2), hi - lo
end

-- the parts a tree's trunk outline is shaped from and stands in for
local function inTrunk(name: string): boolean
	return string.match(name, "^Trunk") ~= nil or string.match(name, "^RootArch") ~= nil
end

-- shortcut: snapshots the model's parts once when its tag arrives (Persistent models arrive whole); rebuild if a landmark ever changes in play.
local function add(model: Instance)
	if impostors[model] or not model:IsA("Model") then
		return
	end
	local cf, size = bounds(model)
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
	-- a model's SkylineBrightness lifts its copy through the haze (the World Tree's gold crown)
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
	local tapered = false
	for _, child in model:GetChildren() do
		tapered = tapered or child:GetAttribute("SkylineFloating") == true
	end
	local tree = source ~= nil and source:FindFirstChild("LobeClump", true) ~= nil
	for _, part in (source or model):GetDescendants() do
		if part:IsA("BasePart") and (source ~= nil or part.Transparency < 1) then
			-- see-through discs and smoke stay see-through
			local transparency = if source
				then (part:GetAttribute("Transparency") :: number?) or 0
				else part.Transparency
			local layer = part:GetAttribute("Peak")
			local frames
			local round = false
			if type(layer) == "number" then
				frames = { newFlank(gui, 3) :: GuiObject, newFlank(gui, 3) } -- layered in reshape
				peaked = true
			elseif tapered and part.Material ~= Enum.Material.Neon or tree and inTrunk(part.Name) then
				layer = 0
				frames = {} -- inside the tapered outline
			else
				layer = 0
				-- a tree's limbs stay under its crowns, level with the trunk
				local zIndex = if tapered or tree and not string.match(part.Name, "^Limb") then 4 else 3
				local mesh = sphereMesh(part)
				if
					part:IsA("Part") and part.Shape == Enum.PartType.Ball
					or mesh and mesh.MeshType == Enum.MeshType.Sphere
				then
					round = true
				end
				if round and tree then
					local image = Instance.new("ImageLabel")
					image.BackgroundTransparency = 1
					image.Image = CIRCLE
					image.ImageTransparency = transparency
					image.ZIndex = zIndex
					image.Parent = gui
					frames = { image :: GuiObject }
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
			local spread = part:GetAttribute("PeakSpread")
			table.insert(pieces, {
				part = part,
				frames = frames,
				layer = layer :: number,
				spread = if type(spread) == "number" then spread else PEAK_SPREAD,
				round = round,
			})
		end
	end
	anchor.Parent = workspace
	local foot = cf.Position.Y - size.Y / 2
	impostors[model] = {
		centre = cf.Position,
		radius = size.Magnitude / 2,
		foot = foot,
		snowy = foot > SNOW_LINE,
		floating = model:GetAttribute("SkylineFloating") == true,
		anchor = anchor,
		gui = gui,
		pieces = pieces,
		taper = if tapered or tree
			then { upper = newSlope(gui, 3), lower = newSlope(gui, 3), colour = Color3.new(1, 1, 1) }
			else nil,
		tree = tree,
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

-- Called at Ambience's lighting rate with the camera position and the current outdoor ambient.
function Skyline.update(eye: Vector3, light: Color3)
	local sun = Lighting:GetSunDirection()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	for _, impostor in impostors do
		local offset = impostor.centre - eye
		local distance = offset.Magnitude
		local show = distance > impostor.radius * HIDE_RADII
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
			if
				not lastLight
				or math.max(
						math.abs(light.R - lastLight.R),
						math.abs(light.G - lastLight.G),
						math.abs(light.B - lastLight.B)
					)
					> LIGHT_STEP
			then
				impostor.lastLight = light
				local sunRight = sun:Dot(impostor.right) > 0
				local day = math.clamp((sun.Y - 0.15) / 0.25, 0, 1) -- 0 with the sun low, 1 well up
				for _, piece in impostor.pieces do
					local part = piece.part
					if #piece.frames == 2 then
						paint(piece.frames[1], shade(part.Color, light, if sunRight then SHADOWED else LIT))
						paint(piece.frames[2], shade(part.Color, light, if sunRight then LIT else SHADOWED))
					elseif piece.frames[1] then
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
			-- every time, as the haze colour moves on its own; 6 Frames
			local taper = impostor.taper
			-- a tree's crowns and limbs are hazed like its trunk (Neon ones already sink halfway above)
			if impostor.tree and atmosphere then
				for _, piece in impostor.pieces do
					local part = piece.part
					if #piece.frames == 1 and part.Material ~= Enum.Material.Neon then
						paint(piece.frames[1], shade(part.Color, light, 1):Lerp(atmosphere.Color, TAPER_HAZE))
					end
				end
			end
			if taper then
				for _, slope in { taper.upper, taper.lower } do
					colourSlope(slope, taper.colour, light, sun:Dot(impostor.right) > 0)
					if atmosphere then
						for _, frame in { slope.middle, slope.left, slope.right } do
							frame.BackgroundColor3 = frame.BackgroundColor3:Lerp(atmosphere.Color, TAPER_HAZE)
						end
					end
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
