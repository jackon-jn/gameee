--!strict
-- Far landmarks on low graphics quality: low quality levels stop drawing far parts and far terrain, so each
-- Skyline-tagged model (Persistent, so the client always has it) gets a flat copy in a BillboardGui behind it: one
-- Frame per part at that part's outline as seen from the camera, plus a stepped hill under the model when it stands
-- above eye level. The engine hazes the billboard like a far part. Where the engine does draw the real model (and
-- its hill), they are nearer than the copy and hide it. A ViewportFrame inside a BillboardGui draws nothing, so the
-- copy is built from plain Frames.
local CollectionService = game:GetService("CollectionService")

local Skyline = {}

local TAG = "Skyline"
local INSET = 0.97 -- the copy is drawn a little smaller than the real silhouette, so no edge of it peeks out
local LIGHT = 1.3 -- copy colour = part colour x outdoor ambient x this, close to the lit model in daylight
local HILL_COLOUR = Color3.fromRGB(78, 82, 88) -- the rock a raised landmark stands on
local HILL_STEPS = 32
local HILL_TOP = 0.45 -- hill half-width at the model's foot, as a share of the copy's width
local HILL_FOOT = 1.1 -- hill half-width at the horizon, as a share of the copy's width; it keeps widening below
local GROUND_STUDS = 200 -- the hill reaches down to sea level this far out, nearer than low quality stops drawing terrain
local BEHIND_RADII = 2 -- the copy sits this many radii past the centre, behind every part of the model
local HIDE_RADII = 1.5 -- nearer than this the outlines stop matching the model; the engine draws it anyway
local MOVE_STUDS = 2 -- outlines are recomputed after the camera moves this far (at least; grows with distance)
local MOVE_SHARE = 0.03 -- ...or this share of the camera-to-impostor distance
local LIGHT_STEP = 0.01 -- recolour only when the outdoor ambient moved more than this in a channel

type Piece = {
	part: BasePart,
	frame: Frame,
}

type Impostor = {
	centre: Vector3,
	radius: number,
	foot: number, -- world height of the model's lowest point
	anchor: Part,
	gui: BillboardGui,
	pieces: { Piece },
	hill: { Frame },
	lastEye: Vector3?,
	lastLight: Color3?,
}

local impostors: { [Instance]: Impostor } = {}

local function newFrame(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

-- The screen rectangle around a part's 8 corners, in billboard scale (0..1 is the billboard).
local function outline(part: BasePart, view: CFrame, scale: number): (number, number, number, number)
	local minU, minV, maxU, maxV = math.huge, math.huge, -math.huge, -math.huge
	local half = part.Size / 2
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

local function place(frame: Frame, minU: number, minV: number, maxU: number, maxV: number)
	frame.Position = UDim2.fromScale(minU, minV)
	frame.Size = UDim2.fromScale(maxU - minU, maxV - minV)
end

local function reshape(impostor: Impostor, eye: Vector3, distance: number)
	local view = CFrame.lookAt(eye, impostor.centre)
	local scale = 0.5 * INSET * distance / impostor.radius
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	for _, piece in impostor.pieces do
		local minU, minV, maxU, maxV = outline(piece.part, view, scale)
		place(piece.frame, minU, minV, maxU, maxV)
		left, top, right, bottom =
			math.min(left, minU), math.min(top, minV), math.max(right, maxU), math.max(bottom, maxV)
	end
	-- Hill: from the model's foot down to sea level GROUND_STUDS out, widening in steps, so no sky shows between it
	-- and the farthest terrain low quality still draws. That nearer terrain hides the rest of the hill.
	local raised = impostor.foot > eye.Y
	local toward = Vector3.new(impostor.centre.X - eye.X, 0, impostor.centre.Z - eye.Z).Unit
	local horizon = view:PointToObjectSpace(Vector3.new(impostor.centre.X, eye.Y, impostor.centre.Z))
	local ground = view:PointToObjectSpace(Vector3.new(eye.X, 0, eye.Z) + toward * GROUND_STUDS)
	local level = 0.5 - scale * horizon.Y / -horizon.Z
	local base = 0.5 - scale * math.min(horizon.Y / -horizon.Z, ground.Y / -ground.Z) + 0.02 -- the lower of the two
	local widen = (HILL_FOOT - HILL_TOP) / math.max(level - bottom, 0.05) -- half-width gained per billboard unit down
	local middle = (left + right) / 2
	local width = right - left
	for step, frame in impostor.hill do
		frame.Visible = raised
		if raised then
			local half = width * (HILL_TOP + widen * (base - bottom) * step / HILL_STEPS)
			place(frame, middle - half, bottom + (base - bottom) * (step - 1) / HILL_STEPS, middle + half, base)
		end
	end
end

local function shade(colour: Color3, light: Color3): Color3
	return Color3.new(
		math.min(1, colour.R * light.R * LIGHT),
		math.min(1, colour.G * light.G * LIGHT),
		math.min(1, colour.B * light.B * LIGHT)
	)
end

-- shortcut: snapshots the model's parts once when its tag arrives (Persistent models arrive whole); rebuild if a landmark ever changes in play.
local function add(model: Instance)
	if impostors[model] or not model:IsA("Model") then
		return
	end
	local cf, size = model:GetBoundingBox()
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
	gui.MaxDistance = math.huge
	gui.AlwaysOnTop = false
	gui.Enabled = false
	gui.Parent = anchor
	local hill = {}
	for step = 1, HILL_STEPS do
		hill[step] = newFrame(gui)
	end
	-- A kit-mesh landmark keeps its greybox, hidden, in an Impostor folder: one mesh per material would give one
	-- frame the size of the whole model. Those parts keep their old transparency in a Transparency attribute.
	local source = model:FindFirstChild("Impostor")
	local pieces = {}
	for _, part in (source or model):GetDescendants() do
		if part:IsA("BasePart") and (source ~= nil or part.Transparency < 1) then
			local frame = newFrame(gui)
			-- see-through discs and smoke stay see-through
			frame.BackgroundTransparency = if source
				then (part:GetAttribute("Transparency") :: number?) or 0
				else part.Transparency
			table.insert(pieces, { part = part, frame = frame })
		end
	end
	anchor.Parent = workspace
	impostors[model] = {
		centre = cf.Position,
		radius = size.Magnitude / 2,
		foot = cf.Position.Y - size.Y / 2,
		anchor = anchor,
		gui = gui,
		pieces = pieces,
		hill = hill,
	}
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
	local hillColour = shade(HILL_COLOUR, light)
	for _, impostor in impostors do
		local offset = impostor.centre - eye
		local distance = offset.Magnitude
		local show = distance > impostor.radius * HIDE_RADII
		impostor.gui.Enabled = show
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
				for _, piece in impostor.pieces do
					-- Neon glows at its own colour whatever the light, so the gold and cyan accents still read at dusk
					piece.frame.BackgroundColor3 = if piece.part.Material == Enum.Material.Neon
						then piece.part.Color
						else shade(piece.part.Color, light)
				end
				for _, frame in impostor.hill do
					frame.BackgroundColor3 = hillColour
				end
			end
		end
	end
end

return Skyline
