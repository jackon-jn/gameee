--!strict
-- Draws the mounts on this client: one under every player whose attribute "Riding" is on, and one at every waiting
-- anchor given to add(), each of the kind and skin its MountId and MountSkin name. It hangs from the rider's root by a
-- Motor6D, so it is never a frame behind. Riders are also seated (R6Pose). Hooves raise dust on dry ground. Nothing runs
-- without a mount.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local R6Pose = require(script.Parent.Parent.Parent.R6Pose)
local Visuals = require(script.Parent.Parent.Ecosystem.Visuals)

local STILL = 1 -- studs a second below which the mount stands
local DUST_FROM = 8
local DUST = Color3.fromRGB(214, 192, 152)
local SMOOTH = 8 -- per second, for the shown speed

local BEATS = 2 -- bobs a second at full speed, as the rider's motions in R6Pose

type Gait = { pose: string, lift: number, pitch: number }
local GAIT: { trot: Gait, gallop: Gait } = { -- lift in studs, pitch in radians
	trot = { pose = "RideTrot", lift = 0.12, pitch = 0.02 },
	gallop = { pose = "RideGallop", lift = 0.35, pitch = 0.06 },
}

type Drawn = {
	row: MountConfig.Mount,
	look: Visuals.Look,
	motor: Motor6D, -- from the root it hangs from to the mount's body
	dust: ParticleEmitter,
	speed: number,
	phase: number,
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

local function makeDust(look: Visuals.Look): ParticleEmitter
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
	at.Parent = look.model.PrimaryPart
	e.Parent = at
	at.WorldCFrame = CFrame.new(0, 0.2, 0)
	return e
end

-- Makes the look one body that a root can carry: every part welded to the main one, which a motor hangs `seat` studs
-- under that root. The look must stand at the origin. Its parts weigh nothing, so the rider moves as without it.
-- Not WeldConstraints: those measure the gap when a part enters the world, after the motor has moved the body away.
local function hang(look: Visuals.Look, seat: number): Motor6D
	local body = look.model.PrimaryPart :: BasePart
	for _, part in look.model:GetDescendants() do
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
		d.posed = nil
	end
end

local function seat(d: Drawn, figure: Model, gait: Gait, pace: number)
	if d.posed ~= figure or d.pose ~= gait.pose then
		unseat(d)
		d.posed, d.pose = figure, gait.pose
	end
	R6Pose.play(figure, gait.pose, pace)
end

local function draw(source: Instance, d: Drawn, dt: number, eye: Vector3)
	local figure = if source:IsA("Player") then source.Character else nil
	local part = if source:IsA("Player") then figure and figure:FindFirstChild("HumanoidRootPart") else source
	if not part or not part:IsA("BasePart") or (part.Position - eye).Magnitude > MountConfig.DRAW_RANGE then
		d.look.model.Parent = nil
		unseat(d)
		return
	end
	if d.motor.Part0 ~= part then -- a new ride, or a new character
		d.motor.Part0 = part
	end
	d.look.model.Parent = folder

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

	d.phase = (d.phase + dt * BEATS * pace * 2 * math.pi) % (2 * math.pi)
	d.motor.Transform = CFrame.new(0, gait.lift * share * (0.5 - 0.5 * math.cos(d.phase)), 0)
		* CFrame.Angles(gait.pitch * share * math.sin(d.phase), 0, 0)

	local dusty = false
	if d.speed > DUST_FROM then
		local hooves = (part.CFrame * d.motor.C0).Position
		local hit = workspace:Raycast(hooves + Vector3.yAxis, Vector3.new(0, -3, 0), ground)
		dusty = hit ~= nil and hit.Material ~= Enum.Material.Water
	end
	d.dust.Enabled = dusty
end

local function frame(dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	for source, d in herd do
		draw(source, d, dt, eye)
	end
end

-- `source`: a riding Player, or the anchor part of a waiting mount (its CFrame is where a rider's root would be).
function Look.add(source: Instance)
	local row = MountConfig.MOUNTS[source:GetAttribute("MountId") :: any]
	if herd[source] or not row then
		return
	end
	local skin = row.skins[source:GetAttribute("MountSkin") :: any] or row.skins[row.skin]
	local look = Visuals.build(skin.look)
	Visuals.pose(look, CFrame.identity, 0)
	herd[source] = {
		row = row,
		look = look,
		motor = hang(look, row.seat),
		dust = makeDust(look),
		speed = 0,
		phase = 0,
		posed = nil,
		pose = "",
	}
	if not conn then
		conn = RunService.PreRender:Connect(frame)
	end
end

function Look.remove(source: Instance)
	local d = herd[source]
	if not d then
		return
	end
	herd[source] = nil
	unseat(d)
	d.look.model:Destroy()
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
		sync()
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(Look.remove)
end

return Look
