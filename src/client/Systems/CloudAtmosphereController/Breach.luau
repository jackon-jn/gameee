--!strict
-- Punching through the clouds: a pooled ring of cumulus puffs that parts round the flight path, a burst of mist, two
-- short trails, a gust, a small shake and a brief widening of the view. Runs only while a breach is on screen.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local Cumulus = require(script.Parent.Cumulus)
local Feel = require(script.Parent.Parent.Parent.Feel)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local B = Config.BREACH
local FOV_STEP = "CloudBreachFov"
local FOV_SECONDS = 0.7
local TRAIL_SECONDS = 1.1

local Breach = {}

type Puff = { part: BasePart, size: Vector3, out: Vector3, spin: number }

local folder: Folder? = nil
local puffs: { Puff } = {}
local used = 0 -- how many of the pool this breach shows
local mist: ParticleEmitter? = nil
local mistPart: Part? = nil
local trails: { Trail } = {}
local ends: { Attachment } = {}
local running: RBXScriptConnection? = nil
local began = 0
local centre = Vector3.zero
local drift = Vector3.zero
local spread = 1

local fovBase: number? = nil
local fovLast = 0

function Breach.stopCamera()
	if not fovBase then
		return
	end
	RunService:UnbindFromRenderStep(FOV_STEP)
	local camera = Workspace.CurrentCamera
	if camera and math.abs(camera.FieldOfView - fovLast) < 0.05 then
		camera.FieldOfView = fovBase :: number
	end
	fovBase = nil
end

-- Widens the view and lets it settle. Another system that writes FieldOfView meanwhile (surf, fireball) wins.
local function widen(amount: number)
	local camera = Workspace.CurrentCamera
	if fovBase or not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local base = camera.FieldOfView
	fovBase, fovLast = base, base
	local from = os.clock()
	RunService:BindToRenderStep(FOV_STEP, Enum.RenderPriority.Camera.Value + 2, function()
		local t = (os.clock() - from) / FOV_SECONDS
		if t >= 1 or math.abs(camera.FieldOfView - fovLast) > 0.05 then
			Breach.stopCamera()
			return
		end
		local swell = if t < 0.2 then t / 0.2 else ((1 - t) / 0.8) ^ 2
		camera.FieldOfView = base + B.fov * amount * swell
		fovLast = camera.FieldOfView
	end)
end

local function stop()
	if running then
		running:Disconnect()
		running = nil
	end
	if folder then
		folder.Parent = nil
	end
end

local function update()
	local age = os.clock() - began
	for _, trail in trails do
		trail.Enabled = age < TRAIL_SECONDS
	end
	local t = age / B.seconds
	if t >= 1 then
		stop()
		return
	end
	local open = 1 - (1 - t) ^ 3 -- fast at first, then hanging
	local radius = (B.ring.X + (B.ring.Y - B.ring.X) * open) * spread
	for i = 1, used do
		local puff = puffs[i]
		puff.part.CFrame = CFrame.new(centre + puff.out * radius + drift * open)
			* CFrame.Angles(0, puff.spin * (1 + open), 0)
		puff.part.Size = puff.size * (0.5 + 0.7 * open)
		puff.part.Transparency = 0.1 + 0.9 * t * t
	end
end

function Breach.start()
	local made = Instance.new("Folder")
	made.Name = "CloudBreach"
	folder = made
	local holder = Instance.new("Part")
	holder.Name = "Mist"
	holder.Size = Vector3.new(50, 10, 50)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow = false, false, false, false
	local e = Instance.new("ParticleEmitter")
	e.Texture = VisualDirection.FIRE.SMOKE_TEXTURE
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.Size = NumberSequence.new(14, 42)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.6, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Color = ColorSequence.new(Color3.fromRGB(250, 248, 255))
	e.Lifetime = NumberRange.new(0.7, 1.3)
	e.Speed = NumberRange.new(30, 90)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.Drag = 2
	e.LightInfluence = 1
	e.Enabled = false
	e.Parent = holder
	holder.Parent = made
	mist, mistPart = e, holder

	for side = -1, 1, 2 do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = "CloudTrail", "CloudTrail"
		a.Position, b.Position = Vector3.new(side * 1.5, 0.35, 0), Vector3.new(side * 1.5, -0.35, 0)
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Lifetime = 0.7
		trail.LightEmission = 0.4
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 205, 255))
		trail.Transparency = NumberSequence.new(0.35, 1)
		trail.Enabled = false
		trail.Parent = a
		table.insert(trails, trail)
		table.insert(ends, a)
		table.insert(ends, b)
	end
end

-- `amount` 0 to 1.
function Breach.play(position: Vector3, velocity: Vector3, amount: number)
	local home, emitter, holder = folder, mist, mistPart
	if not home or not emitter or not holder or amount <= 0 then
		return
	end
	if #puffs == 0 then
		local rng = Random.new()
		for _ = 1, B.puffs do
			local part = Cumulus.make(rng, rng:NextNumber(B.puffSize.X, B.puffSize.Y))
			if not part then
				break
			end
			part.Parent = home
			table.insert(puffs, { part = part, size = part.Size, out = Vector3.zero, spin = rng:NextNumber(-0.4, 0.4) })
		end
	end
	local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
		or VisualDirection.TIERS.Ultra
	local share = 0.5 + 0.5 * tier.motes
	used = math.ceil(#puffs * share)

	centre = position
	spread = 0.7 + 0.5 * amount
	local way = if velocity.Magnitude > 1 then velocity.Unit else Vector3.yAxis
	drift = way * 25
	local side = if math.abs(way.Y) > 0.95 then Vector3.xAxis else way:Cross(Vector3.yAxis).Unit
	local other = way:Cross(side).Unit
	for i, puff in puffs do
		if i > used then
			puff.part.Transparency = 1
			continue
		end
		local a = i / used * 2 * math.pi
		puff.out = side * math.cos(a) + other * math.sin(a)
	end

	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	if root and (root.Position - position).Magnitude < 400 then -- trails only when it is the player who breaks through
		for _, attachment in ends do
			attachment.Parent = root
		end
	end

	began = os.clock()
	home.Parent = Workspace
	holder.Position = position
	update()
	if not running then
		running = RunService.Heartbeat:Connect(update)
	end
	emitter:Emit(math.ceil(B.burst * amount * share))
	Sounds.play("Whoosh", nil, 0.5 * amount)
	Sounds.play("WindGust", nil, 0.7 * amount)
	if not GuiService.ReducedMotionEnabled then
		Feel.shake(B.shake * amount)
		widen(amount)
	end
end

return Breach
