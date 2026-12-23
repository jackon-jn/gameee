--!strict
-- Draws the rune stags on this client: one under every player whose attribute "Riding" is on, and one at every waiting
-- anchor given to add(). Riders are also seated (R6Pose). Hooves raise dust on dry ground. Nothing runs without a stag.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local R6Pose = require(script.Parent.Parent.Parent.R6Pose)
local Visuals = require(script.Parent.Parent.Ecosystem.Visuals)

-- From the seat down to the hooves. ponytail: it fits the kit's stag (back about 4.5 studs up); on the part-built
-- stand-in, whose back is higher, the rider sits a little deep.
local TO_HOOVES = CFrame.new(0, -MountConfig.SEAT_HEIGHT, 0)
local GALLOP_FROM = (MountConfig.TROT + MountConfig.GALLOP) / 2
local STILL = 1 -- studs a second below which the stag stands
local DUST_FROM = 8
local DUST = Color3.fromRGB(214, 192, 152)
local SMOOTH = 8 -- per second, for the shown speed

local BEATS = 2 -- bobs a second at full speed, as the rider's motions in R6Pose

type Gait = { pose: string, full: number, lift: number, pitch: number }
local GAIT: { trot: Gait, gallop: Gait } = { -- lift in studs, pitch in radians
	trot = { pose = "RideTrot", full = MountConfig.TROT, lift = 0.12, pitch = 0.02 },
	gallop = { pose = "RideGallop", full = MountConfig.GALLOP, lift = 0.35, pitch = 0.06 },
}

type Drawn = {
	look: Visuals.Look,
	dust: ParticleEmitter,
	speed: number,
	phase: number,
	posed: Model?, -- the rider figure now seated, and in which motion
	pose: string,
}

local Stag = {}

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
	at.Parent = look.model.PrimaryPart or look.parts[1]
	e.Parent = at
	Visuals.pose(look, CFrame.identity, 0)
	at.WorldCFrame = CFrame.new(0, 0.2, 0)
	return e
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
	d.look.model.Parent = folder

	local velocity = part.AssemblyLinearVelocity
	local now = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	d.speed += (now - d.speed) * (1 - math.exp(-SMOOTH * dt))
	local gait = if d.speed > GALLOP_FROM then GAIT.gallop else GAIT.trot
	local share = if d.speed < STILL then 0 else math.min(d.speed / gait.full, 1)
	local pace = if share == 0 then 0 else math.max(share, 0.5) -- 0 stops the clock: both stand quietly
	if figure then
		seat(d, figure, gait, pace)
	end

	local base = part.CFrame * TO_HOOVES
	d.phase = (d.phase + dt * BEATS * pace * 2 * math.pi) % (2 * math.pi)
	local bob = CFrame.new(0, gait.lift * share * (0.5 - 0.5 * math.cos(d.phase)), 0)
		* CFrame.Angles(gait.pitch * share * math.sin(d.phase), 0, 0)
	Visuals.pose(d.look, base * bob, 0)

	local dusty = false
	if d.speed > DUST_FROM then
		local hit = workspace:Raycast(base.Position + Vector3.yAxis, Vector3.new(0, -3, 0), ground)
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

-- `source`: a riding Player, or the anchor part of a waiting stag (its CFrame is where a rider's root would be).
function Stag.add(source: Instance)
	if herd[source] then
		return
	end
	local look = Visuals.build("Stag")
	herd[source] = { look = look, dust = makeDust(look), speed = 0, phase = 0, posed = nil, pose = "" }
	if not conn then
		conn = RunService.PreRender:Connect(frame)
	end
end

function Stag.remove(source: Instance)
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

function Stag.start()
	folder = Instance.new("Folder")
	folder.Name = "RuneStags"
	folder.Parent = workspace

	local function track(player: Player)
		local function sync()
			if player:GetAttribute("Riding") == true then
				Stag.add(player)
			else
				Stag.remove(player)
			end
		end
		player:GetAttributeChangedSignal("Riding"):Connect(sync)
		sync()
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(Stag.remove)
end

return Stag
