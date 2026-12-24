--!strict
-- The vortex rings: drawn near the camera from beams that flow round by themselves, and watched for the local swimmer
-- going through one. Local to this client; nothing collides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local SwimConfig = require(ReplicatedStorage.Shared.SwimConfig)

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local DISC = "rbxasset://textures/whiteCircle.png"
local FOAM = Color3.fromRGB(222, 236, 232) -- darker than this is lost against sunlit water
local CORNERS = 4
-- the Bezier handle that turns four beams into a circle of radius 1
local HANDLE = 4 / 3 * (math.sqrt(2) - 1)
-- The rim and a fainter, faster ring inside it, set back so the pair reads as a funnel.
local HOOPS = {
	{ radius = SwimConfig.RING_RADIUS, back = 0, width = 2.4, clear = 0, flow = 0.5 },
	{ radius = SwimConfig.RING_RADIUS * 0.6, back = 2.5, width = 1.4, clear = 0.3, flow = 0.9 },
}
local FLECKS = 9 -- a second, drifting the way the ring throws

local Vortex = {}

local folder = Instance.new("Folder")
folder.Name = "Vortexes"
folder.Parent = workspace
local drawn: { [number]: BasePart } = {}
local readyAt: { [number]: number } = {}
local watching: RBXScriptConnection? = nil

local function build(ring: SwimConfig.Ring): BasePart
	local core = Instance.new("Part")
	core.Name = "Vortex"
	core.Anchored = true
	core.CanCollide, core.CanTouch, core.CanQuery, core.CastShadow = false, false, false, false
	core.Transparency = 1
	core.Size = Vector3.new(SwimConfig.RING_RADIUS, SwimConfig.RING_RADIUS, 0.2)
	core.CFrame = CFrame.lookAt(ring.at, ring.at + ring.dir)
	for _, hoop in HOOPS do
		local points = {}
		for i = 1, CORNERS do
			local point = Instance.new("Attachment")
			-- on the hoop, with its X axis along the rim: beams leave along +X and arrive along -X
			point.CFrame = CFrame.new(0, 0, hoop.back)
				* CFrame.Angles(0, 0, i * 2 * math.pi / CORNERS)
				* CFrame.new(hoop.radius, 0, 0)
				* CFrame.Angles(0, 0, math.pi / 2)
			point.Parent = core
			points[i] = point
		end
		for i, point in points do
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = point, points[i % CORNERS + 1]
			beam.CurveSize0, beam.CurveSize1 = hoop.radius * HANDLE, hoop.radius * HANDLE
			beam.Segments = 12
			beam.Width0, beam.Width1 = hoop.width, hoop.width
			beam.FaceCamera = true
			beam.Texture = SMOKE
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = 7
			beam.TextureSpeed = hoop.flow
			beam.Color = ColorSequence.new(FOAM)
			beam.Transparency = NumberSequence.new(hoop.clear)
			beam.LightInfluence = 0.3
			beam.Parent = core
		end
	end
	local flecks = Instance.new("ParticleEmitter")
	flecks.Texture = DISC
	flecks.Color = ColorSequence.new(FOAM)
	flecks.Size = NumberSequence.new(0.25, 0.45)
	flecks.Transparency = NumberSequence.new(0.5, 1)
	flecks.Lifetime = NumberRange.new(1.5, 2.2)
	flecks.Speed = NumberRange.new(7, 10)
	flecks.SpreadAngle = Vector2.new(4, 4)
	flecks.EmissionDirection = Enum.NormalId.Front
	flecks.Rate = FLECKS
	flecks.LightInfluence = 0.5
	flecks.Parent = core
	return core
end

-- Keeps the rings within RING_DRAW of the eye in the world and the others out of it. Called on init's slow timer.
function Vortex.draw(eye: Vector3)
	for i, ring in SwimConfig.RINGS do
		local near = (ring.at - eye).Magnitude <= SwimConfig.RING_DRAW
		if near and not drawn[i] then
			drawn[i] = build(ring)
		end
		local core = drawn[i]
		if core and (core.Parent ~= nil) ~= near then
			core.Parent = if near then folder else nil
		end
	end
end

local function crossed(from: Vector3, to: Vector3): SwimConfig.Ring?
	local now = os.clock()
	for i, ring in SwimConfig.RINGS do
		local before, after = (from - ring.at):Dot(ring.dir), (to - ring.at):Dot(ring.dir)
		if (before < 0) ~= (after < 0) and now >= (readyAt[i] or 0) then
			local at = from:Lerp(to, before / (before - after))
			if (at - ring.at).Magnitude <= SwimConfig.RING_RADIUS then
				readyAt[i] = now + SwimConfig.RING_COOLDOWN
				return ring
			end
		end
	end
	return nil
end

-- Watches this swimmer against the rings until called with nil.
function Vortex.watch(root: BasePart?, onRing: (SwimConfig.Ring) -> ())
	if watching then
		watching:Disconnect()
		watching = nil
	end
	if not root then
		return
	end
	local last = root.Position
	watching = RunService.Heartbeat:Connect(function()
		local at = root.Position
		local ring = if (at - last).Magnitude <= SurfConfig.TELEPORT_JUMP then crossed(last, at) else nil
		last = at
		if ring then
			onRing(ring)
		end
	end)
end

return Vortex
