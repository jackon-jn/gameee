--!strict
-- Light drawn with beams instead of Neon parts: a shaft (a soft strip, clear at both sides and both ends) and a flat
-- ring on the ground. Positions are in the host part's own space; `host` stands at the world's origin unless moved.
-- Destroying the host removes everything on it.
local LightShaft = {}

export type Shaft = { from: Attachment, to: Attachment, beam: Beam, flat: boolean, shown: number }

local STRIP = "rbxassetid://79892533546000" -- the soft strip of the leash and the trails
local RING = "rbxassetid://116604875426361" -- the thin drawn ring of the impacts
local RING_REACH = 0.41 -- the drawn ring's radius, as a share of its picture's side

function LightShaft.host(name: string, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.identity
	part.Parent = parent or workspace.CurrentCamera
	return part
end

local function add(host: BasePart, texture: string, color: Color3, emission: number, flat: boolean): Shaft
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = host, host
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = texture, Enum.TextureMode.Stretch, 1, 0
	beam.Color = ColorSequence.new(color)
	beam.LightEmission, beam.LightInfluence = emission, 0
	beam.FaceCamera = not flat
	beam.Segments = if flat then 1 else 16 -- the fade at the ends is worked out per segment
	beam.Enabled = false
	beam.Parent = host
	return { from = from, to = to, beam = beam, flat = flat, shown = 0 }
end

-- `emission` 1 adds light, for the dark and the deep; about 0.5 keeps the colour in front of a bright sky.
function LightShaft.shaft(host: BasePart, color: Color3, emission: number): Shaft
	return add(host, STRIP, color, emission, false)
end

function LightShaft.ring(host: BasePart, color: Color3, emission: number): Shaft
	return add(host, RING, color, emission, true)
end

function LightShaft.place(shaft: Shaft, from: Vector3, to: Vector3, width: number, farWidth: number)
	shaft.from.Position, shaft.to.Position = from, to
	shaft.beam.Width0, shaft.beam.Width1 = width, farWidth
end

-- A flat ring round `at` (one beam holds the whole picture: it runs along X and its width along Z).
function LightShaft.placeRing(ring: Shaft, at: Vector3, radius: number)
	local side = radius / RING_REACH
	local along = Vector3.xAxis * side / 2
	ring.from.CFrame = CFrame.fromMatrix(at - along, Vector3.xAxis, Vector3.zAxis)
	ring.to.CFrame = CFrame.fromMatrix(at + along, Vector3.xAxis, Vector3.zAxis)
	ring.beam.Width0, ring.beam.Width1 = side, side
end

-- 0 is gone, 1 is solid. A shaft is strongest a little way in from `from` and thins out toward `to`.
function LightShaft.show(shaft: Shaft, strength: number)
	local shown = math.round(math.clamp(strength, 0, 1) * 100) / 100 -- in steps, so a slow fade is not a write a frame
	if shown == shaft.shown then
		return
	end
	shaft.shown = shown
	shaft.beam.Enabled = shown > 0
	shaft.beam.Transparency = if shaft.flat
		then NumberSequence.new(1 - shown)
		else NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.12, 1 - shown),
			NumberSequenceKeypoint.new(0.5, 1 - shown * 0.7),
			NumberSequenceKeypoint.new(1, 1),
		})
end

return LightShaft
