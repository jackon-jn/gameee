--!strict
-- Draws the mounts on this client: one under every player whose attribute "Riding" is on, and one at every waiting
-- anchor given to add(), each of the kind and skin its MountId and MountSkin name. It hangs from the rider's root by a
-- Motor6D, so it is never a frame behind. Riders are also seated (R6Pose). Near the camera hooves also beat on the floor
-- they meet and raise dust on dry ground, a mount rears when its rider's attribute "MountRear" is stamped, and a sea
-- mount splashes in and out of the water and trails bubbles under it. Nothing runs without a mount.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local Horse = require(script.Parent.Horse)
local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local R6Pose = require(script.Parent.Parent.Parent.R6Pose)
local Shark = require(script.Parent.Shark)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local StepSounds = require(ReplicatedStorage.Shared.StepSounds)
local SwimFx = require(script.Parent.Parent.OceanSwim.Fx)
local Visuals = require(script.Parent.Parent.Ecosystem.Visuals)
local depthAt = require(ReplicatedStorage.Shared.WaterDepth)

local STILL = 1 -- studs a second below which the mount stands
local DUST_FROM = 8
local DUST = Color3.fromRGB(214, 192, 152)
local SMOOTH = 8 -- per second, for the shown speed

local REAR_UP, REAR_DOWN = 0.35, 0.4 -- seconds, within MountConfig.REAR_TIME
local REAR_TILT = math.rad(35)
local SADDLE = 1 -- studs under the rider's root, where a rearing mount turns
local AIR = 10 -- per second, how fast the legs fold in a jump

local RETRY = 3 -- seconds until a mesh that did not load is asked for again
local HOOF_RANGE = 90 -- studs
local HOOF_PITCH = 0.72 -- of a person's step: heavier
local WET, WET_PITCH = 0.25, 1.6 -- a hoof in water: volume, and a pitch that keeps the splash short
local OTHERS = 0.45 -- how loud the hooves of the mounts of others are

local AIRBORNE, SUNK = 2.5, 1.5 -- studs the water line of a sea mount is over and under the surface to count as such
local LOOK_UP = 16 -- studs of water read over it, whole cells: enough to tell the surface from a dive
local SPLASH, SPLASH_EVERY = 1.8, 0.4 -- of a swimmer's splash; seconds between two
local BUBBLES_FROM = 6 -- studs a second
local BUBBLES = Color3.fromRGB(205, 222, 230)

local BEATS = 2 -- bobs a second at full speed, as the rider's motions in R6Pose

type Gait = { pose: string, lift: number, pitch: number }
local GAIT: { trot: Gait, gallop: Gait } = { -- lift in studs, pitch in radians
	trot = { pose = "RideTrot", lift = 0.12, pitch = 0.02 },
	gallop = { pose = "RideGallop", lift = 0.35, pitch = 0.06 },
}

type Drawn = {
	row: MountConfig.Mount,
	model: Model,
	horse: Horse.Body?, -- a skinned one, which moves its own legs; the others are only rocked
	shark: Shark.Body?,
	motor: Motor6D, -- from the root it hangs from to the mount's body
	dust: ParticleEmitter, -- a sea mount's are bubbles
	speed: number,
	phase: number,
	rearedAt: number, -- os.clock
	leap: number, -- 0 on the ground to 1 in the air
	aloft: boolean, -- off the ground long enough for its landing to be heard
	far: boolean, -- past the detail range, already put to stand
	heavy: boolean, -- whether the last hoof had the bass under it
	level: string?, -- where a sea mount was a frame ago: "air", "surface" or "under"
	splashedAt: number, -- os.clock
	seaY: number?, -- the height of the water it was last in
	posed: Model?, -- the rider figure now seated, and in which motion
	pose: string,
}

local Look = {}

local herd: { [Instance]: Drawn } = {} -- by rider (Player) or waiting anchor (BasePart)
local folder: Folder
local conn: RBXScriptConnection? = nil

local ground = RaycastParams.new()
ground.RespectCanCollide = true
ground.IgnoreWater = false

local function makeDust(model: Model): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(DUST)
	e.Rate = 26
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(35, 25)
	e.Acceleration = Vector3.new(0, -12, 0)
	e.Drag = 2
	e.Size = NumberSequence.new(1.2, 2.4)
	e.Transparency = NumberSequence.new(0.45, 1)
	local at = Instance.new("Attachment")
	at.Name = "Hooves"
	at.Parent = model.PrimaryPart
	e.Parent = at
	at.WorldCFrame = CFrame.new(0, 0.2, 0)
	return e
end

local function makeBubbles(model: Model): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = "rbxasset://textures/whiteCircle.png"
	e.Color = ColorSequence.new(BUBBLES)
	e.Rate = 40
	e.Lifetime = NumberRange.new(0.8, 1.8)
	e.Speed = NumberRange.new(0.5, 2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 3, 0)
	e.Size = NumberSequence.new(0.25, 0.6)
	e.Transparency = NumberSequence.new(0.45, 1)
	e.LightInfluence = 1
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Parent = model.PrimaryPart -- all along the body
	return e
end

-- Makes the model one body that a root can carry: every part welded to the main one, which a motor hangs `seat` studs
-- under that root. The model must stand at the origin. Its parts weigh nothing, so the rider moves as without it.
-- Not WeldConstraints: those measure the gap when a part enters the world, after the motor has moved the body away.
local function hang(model: Model, seat: number): Motor6D
	local body = model.PrimaryPart :: BasePart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part ~= body then
				local weld = Instance.new("Weld")
				weld.C0 = body.CFrame:ToObjectSpace(part.CFrame)
				weld.Part0, weld.Part1 = body, part
				weld.Parent = part
			end
			part.Anchored = false
		end
	end
	local motor = Instance.new("Motor6D")
	motor.Name = "Saddle"
	motor.C0 = CFrame.new(0, -seat, 0)
	motor.C1 = body.CFrame:Inverse()
	motor.Part1 = body
	motor.Parent = body
	return motor
end

local function unseat(d: Drawn)
	if d.posed then
		R6Pose.stop(d.posed, d.pose)
		R6Pose.stop(d.posed, "RideRear")
		d.posed = nil
	end
end

local function seat(d: Drawn, figure: Model, gait: Gait, pace: number)
	local reared = os.clock() - d.rearedAt < MountConfig.REAR_TIME -- a gait begun now would lie over the arms of the rear
	if d.posed ~= figure or (d.pose ~= gait.pose and not reared) then
		unseat(d)
		d.posed, d.pose = figure, gait.pose
	end
	R6Pose.play(figure, d.pose, pace)
end

-- How far up a rear is: 0 on four legs to 1 at its height.
local function rearing(d: Drawn): number
	local t = os.clock() - d.rearedAt
	local up = math.clamp(math.min(t / REAR_UP, (MountConfig.REAR_TIME - t) / REAR_DOWN), 0, 1)
	return TweenService:GetValue(up, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

-- Hooves on the floor: its own step sound, deeper, under the clop. In shallow water they splash.
local function beat(kind: StepSounds.Kind, hit: RaycastResult, speed: number, loud: number, heavy: boolean)
	local pace = StepSounds.pace(speed)
	local vary = 0.92 + 0.16 * math.random()
	local pitch = HOOF_PITCH * vary
	if hit.Material == Enum.Material.Water then
		Sounds.play("Splash", hit.Position, WET * pace * loud, HOOF_RANGE, WET_PITCH * vary)
	else
		local ids = StepSounds.ids(kind, hit.Material.Name)
		Sounds.play(`Floor{ids[math.random(#ids)]}`, hit.Position, kind.volume * pace * loud, HOOF_RANGE, pitch)
	end
	if heavy then
		local bass = kind.sounds.Bass -- the weight of the animal, on every floor
		Sounds.play(`Floor{bass[math.random(#bass)]}`, hit.Position, kind.bass * pace * loud, HOOF_RANGE, pitch)
	end
end

-- A sea mount near the camera. `line`: where its water line is now.
local function swim(d: Drawn, shark: Shark.Body, line: Vector3, turn: number, share: number, loud: number, dt: number)
	local low = line - Vector3.new(0, AIRBORNE, 0)
	local over = depthAt(low, LOOK_UP)
	local level = if not over then "air" elseif over > AIRBORNE + SUNK then "under" else "surface"
	if over then
		d.seaY = low.Y + over
	end
	if d.level and level ~= d.level and os.clock() - d.splashedAt > SPLASH_EVERY then
		d.splashedAt = os.clock()
		local at = Vector3.new(low.X, d.seaY or low.Y, low.Z) -- on the water, also when it has just left it
		SwimFx.splash(at, SPLASH, loud * AudioMix.CUES.Splash.volume)
	end
	d.level = level
	d.leap += ((if level == "air" then 1 else 0) - d.leap) * (1 - math.exp(-AIR * dt))
	d.dust.Enabled = level == "under" and d.speed > BUBBLES_FROM
	Shark.pose(shark, d.speed, share, turn, d.leap, dt)
end

local function draw(source: Instance, d: Drawn, dt: number, eye: Vector3)
	local figure = if source:IsA("Player") then source.Character else nil
	local part = if source:IsA("Player") then figure and figure:FindFirstChild("HumanoidRootPart") else source
	local away = if part and part:IsA("BasePart") then (part.Position - eye).Magnitude else math.huge
	if not part or not part:IsA("BasePart") or away > MountConfig.DRAW_RANGE then
		d.model.Parent = nil
		unseat(d)
		return
	end
	if d.motor.Part0 ~= part then -- a new ride, or a new character
		d.motor.Part0 = part
	end
	d.model.Parent = folder

	local velocity = part.AssemblyLinearVelocity
	local now = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	d.speed += (now - d.speed) * (1 - math.exp(-SMOOTH * dt))
	local row = d.row
	local fast = d.speed > (row.trot + row.gallop) / 2
	local gait = if fast then GAIT.gallop else GAIT.trot
	local share = if d.speed < STILL then 0 else math.min(d.speed / MountConfig.topSpeed(row, fast), 1)
	local pace = if share == 0 then 0 else math.max(share, 0.5) -- 0 stops the clock: both stand quietly
	if figure then
		seat(d, figure, gait, pace)
	end

	if away > MountConfig.DETAIL_RANGE then -- only a shape from here
		if d.horse and not d.far then
			Horse.pose(d.horse, row, 0, 0, 0, dt) -- on four legs, not stopped in mid-stride
		elseif d.shark and not d.far then
			Shark.pose(d.shark, 0, 0, 0, 0, dt)
		end
		d.far = true
		d.motor.Transform = CFrame.identity
		d.dust.Enabled = false
		return
	end
	d.far = false

	local loud = if source == Players.LocalPlayer then 1 else OTHERS
	local hooves = (part.CFrame * d.motor.C0).Position
	if d.shark then
		return swim(d, d.shark, hooves, part.AssemblyAngularVelocity.Y, share, loud, dt)
	end
	local hit = workspace:Raycast(hooves + Vector3.yAxis, Vector3.new(0, -3, 0), ground)
	local landed = hit ~= nil and d.aloft
	d.leap += ((if hit then 0 else 1) - d.leap) * (1 - math.exp(-AIR * dt))
	d.aloft = hit == nil and d.leap > 0.8 -- one landing is heard once
	local rear = rearing(d)

	local before = d.phase
	d.phase = (d.phase + dt * BEATS * pace * 2 * math.pi) % (2 * math.pi)
	local pose = CFrame.identity
	local steps: number
	if d.horse then
		steps = Horse.pose(d.horse, row, d.speed, rear, d.leap, dt)
	else
		steps = if (before < math.pi) ~= (d.phase < math.pi) then 1 else 0
		pose = CFrame.new(0, gait.lift * share * (0.5 - 0.5 * math.cos(d.phase)), 0)
			* CFrame.Angles(gait.pitch * share * math.sin(d.phase), 0, 0)
	end
	if rear > 0 then -- the saddle stays under the rider, and the hind legs step in under the body
		local saddle = CFrame.new(0, row.seat - SADDLE, 0)
		pose = saddle * CFrame.Angles(REAR_TILT * rear, 0, 0) * saddle:Inverse() * pose
	end
	d.motor.Transform = pose

	d.dust.Enabled = hit ~= nil and d.speed > DUST_FROM and hit.Material ~= Enum.Material.Water
	if hit and (landed or steps > 0) then
		local own = source == Players.LocalPlayer
		d.heavy = own and not d.heavy -- a gallop with bass under every hoof fills a phone's voices and cuts other sounds
		if landed then
			beat(StepSounds.land, hit, math.max(d.speed, row.trot), loud, true) -- a jump on the spot comes down too
		else
			beat(StepSounds.step, hit, d.speed, loud, d.heavy)
		end
	end
end

local function frame(dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	for source, d in herd do
		draw(source, d, dt, eye)
	end
end

-- Whether a mount is still to be drawn at `source`, after a wait.
local function wanted(source: Instance): boolean
	return if source:IsA("Player")
		then source.Parent ~= nil and source:GetAttribute("Riding") == true
		else source:IsDescendantOf(workspace)
end

-- `source`: a riding Player, or the anchor part of a waiting mount (its CFrame is where a rider's root would be).
-- Yields when the kind's mesh is still to come.
function Look.add(source: Instance)
	local row = MountConfig.MOUNTS[source:GetAttribute("MountId") :: any]
	if herd[source] or not row then
		return
	end
	local skin = row.skins[source:GetAttribute("MountSkin") :: any] or row.skins[row.skin]
	local body = if row.kind == "Water" then Shark else Horse
	local horse = if skin.coat and body == Horse then Horse.build(skin.coat) else nil
	local shark = if skin.coat and body == Shark then Shark.build(skin.coat) else nil
	if skin.coat and not horse and not shark then
		if not body.load() then
			task.wait(RETRY)
		end
		if wanted(source) then
			Look.add(source)
		end
		return
	end
	local model: Model
	if horse then
		model = horse.model
	elseif shark then
		model = shark.model
	else
		local look = Visuals.build(skin.look :: string)
		Visuals.pose(look, CFrame.identity, 0)
		model = look.model
	end
	herd[source] = {
		row = row,
		model = model,
		horse = horse,
		shark = shark,
		motor = hang(model, row.seat),
		dust = if row.kind == "Water" then makeBubbles(model) else makeDust(model),
		speed = 0,
		phase = 0,
		rearedAt = -math.huge,
		leap = 0,
		aloft = false,
		far = false,
		heavy = false,
		level = nil,
		splashedAt = 0,
		posed = nil,
		pose = "",
	}
	if not conn then
		conn = RunService.PreRender:Connect(frame)
	end
	if row.kind == "Water" and source:IsA("BasePart") then -- up from below, at a call that has its own sound
		SwimFx.splash(source.Position - Vector3.new(0, row.seat, 0), SPLASH, 0)
	end
end

-- The rider's mount rears once.
function Look.rear(player: Player)
	local d = herd[player]
	local figure = player.Character
	local root = figure and figure:FindFirstChild("HumanoidRootPart")
	local cry = d and d.row.sounds.rear
	if not d or not cry or not figure or not root or not root:IsA("BasePart") then
		return
	end
	d.rearedAt = os.clock()
	R6Pose.play(figure, "RideRear", 1)
	local loud = AudioMix.CUES[cry].volume * (if player == Players.LocalPlayer then 1 else OTHERS)
	Sounds.play(cry, root, loud, MountConfig.DETAIL_RANGE)
end

function Look.remove(source: Instance)
	local d = herd[source]
	if not d then
		return
	end
	herd[source] = nil
	unseat(d)
	d.model:Destroy()
	if conn and next(herd) == nil then
		conn:Disconnect()
		conn = nil
	end
end

function Look.start()
	folder = Instance.new("Folder")
	folder.Name = "Mounts"
	folder.Parent = workspace

	local function track(player: Player)
		local function sync()
			if player:GetAttribute("Riding") == true then
				Look.add(player)
			else
				Look.remove(player)
			end
		end
		player:GetAttributeChangedSignal("Riding"):Connect(sync)
		if player ~= Players.LocalPlayer then -- the own mount rears before the server hears of it
			player:GetAttributeChangedSignal("MountRear"):Connect(function()
				Look.rear(player)
			end)
		end
		task.spawn(sync) -- a mesh still to come must not hold up the next player
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(Look.remove)
end

return Look
