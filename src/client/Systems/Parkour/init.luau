--!strict
-- Parkour for the local character (spec: docs/anims/parkour.md): vault low walls when running at them, climb onto
-- ledges up to about head height and a half when jumping at them, and wall run after jumping onto a wall at speed,
-- with Space to wall jump. Rules come from Shared.Parkour; the body is moved only by setting the root's velocity each
-- Heartbeat, as Movement does for dash and glide. CharacterAnims poses it from Parkour.state() and tells the server,
-- which shows it to other players as the character attribute Parkour.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Rules = require(ReplicatedStorage.Shared.Parkour)

local UP = Vector3.yAxis
local FEET = 3 -- an R6 root stands 3 studs above its feet
local GROUND_RAY = 3.6

local player = Players.LocalPlayer
local Parkour = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

type Move = {
	kind: Rules.Kind,
	t: number,
	dir: Vector3, -- vault and wall run: flat travel direction
	normal: Vector3, -- ledge and wall run: wall normal (flat, out of the wall)
	topY: number, -- vault and ledge: height of the top
	from: Vector3, -- ledge: hang point
	to: Vector3, -- ledge: end point on the top
	speed: number,
}

local move: Move? = nil
local airTime = 0
local cooldownUntil = 0
local wallLocked = false -- a wall run ended without a jump: none again until the ground
local jumpQueued = false
local kick: { untilT: number, vel: Vector3 }? = nil -- wall jump push, held for WALL.kickTime

function Parkour.state(): Rules.Kind?
	return if move then move.kind else nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function wallHit(origin: Vector3, dir: Vector3, length: number): RaycastResult?
	local hit = workspace:Raycast(origin, dir * length, params)
	if hit and math.abs(hit.Normal.Y) < 0.3 then
		return hit
	end
	return nil
end

-- Top of the obstacle behind a wall hit: its height, if the top is flat and there is room above it.
local function topOf(hit: RaycastResult, into: Vector3, maxUp: number): number?
	local probe = hit.Position + into * 0.6 + UP * (maxUp + 0.5)
	local down = workspace:Raycast(probe, -UP * (maxUp + 1), params)
	if not down or down.Normal.Y < 0.7 then
		return nil
	end
	local room = workspace:Raycast(down.Position + UP * 0.1, UP * 3.5, params)
	return if room then nil else down.Position.Y
end

local function begin(kind: Rules.Kind, fields: { [string]: any })
	local m = {
		kind = kind,
		t = 0,
		dir = Vector3.zero,
		normal = Vector3.zero,
		topY = 0,
		from = Vector3.zero,
		to = Vector3.zero,
		speed = 0,
	}
	for k, v in fields do
		(m :: any)[k] = v
	end
	move = m :: Move
end

local function finish()
	move = nil
	cooldownUntil = os.clock() + Rules.WALL.cooldown
end

-- Looks for a move to start, toward where the player pushes (MoveDirection).
local function detect(root: BasePart, hum: Humanoid, onGround: boolean)
	local vel = root.AssemblyLinearVelocity
	local hv = flat(vel)
	local speed = hv.Magnitude
	local pos = root.Position
	local wish = flat(hum.MoveDirection)
	if wish.Magnitude < 0.1 then
		return
	end
	wish = wish.Unit
	local feetY = pos.Y - FEET

	-- Vault and ledge: a wall in the direction the player pushes.
	local v = Rules.VAULT
	local reach = if onGround then v.reach + speed * v.reachPerSpeed else Rules.LEDGE.reach
	local front = wallHit(pos - UP * 1, wish, reach) or wallHit(pos + UP * 0.5, wish, reach)
	if front and wish:Dot(-front.Normal) > 0.6 then
		local into = -flat(front.Normal).Unit
		local topY = topOf(front, into, Rules.LEDGE.maxHeight + 1)
		local kind = if topY then Rules.classify(topY - feetY, onGround) else nil
		if kind == "vault" and speed >= v.minSpeed then
			begin("vault", { dir = wish, topY = topY, speed = math.max(speed, v.minForward) })
			return
		elseif kind == "ledge" and not onGround then
			local l = Rules.LEDGE
			local edge = front.Position -- the wall face under the edge
			local hangAt = Vector3.new(edge.X, (topY :: number) - l.hangBelow, edge.Z) + front.Normal * 0.9
			local topAt = Vector3.new(edge.X, (topY :: number) + FEET + 0.1, edge.Z) + into * l.inset
			begin("ledge", { normal = flat(front.Normal).Unit, topY = topY, from = hangAt, to = topAt })
			return
		end
	end

	-- Wall run: in the air after a jump, a wall on one side, moving along it.
	if onGround or wallLocked or speed < 1 then
		return
	end
	local right = hv.Unit:Cross(UP)
	for _, side in { 1, -1 } do
		local hit = wallHit(pos, right * side, Rules.WALL.reach)
		if hit then
			local n = flat(hit.Normal).Unit
			if Rules.canWallRun(speed, hv.Unit:Dot(n), airTime) then
				local along = (hv - n * hv:Dot(n)).Unit
				begin(if side == 1 then "wallR" else "wallL", {
					dir = along,
					normal = n,
					speed = math.max(speed, Rules.WALL.holdSpeed),
				})
				local vy = math.clamp(vel.Y, Rules.WALL.startVy, Rules.WALL.maxStartVy)
				root.AssemblyLinearVelocity = along * (move :: Move).speed + UP * vy
				return
			end
		end
	end
end

local function step(dt: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not hum or not root or not root:IsA("BasePart") or hum.Health <= 0 or hum.Sit then
		move = nil
		return
	end
	local state = hum:GetState()
	if state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Climbing then
		move = nil
		return
	end
	params.FilterDescendantsInstances = { char }
	local onGround = workspace:Raycast(root.Position, -UP * GROUND_RAY, params) ~= nil
		and math.abs(root.AssemblyLinearVelocity.Y) < 6
	airTime = if onGround then 0 else airTime + dt
	if onGround then
		wallLocked = false
	end
	local jump = jumpQueued
	jumpQueued = false

	local k = kick
	if k then
		if os.clock() < k.untilT and not onGround then
			root.AssemblyLinearVelocity = k.vel + UP * root.AssemblyLinearVelocity.Y
		else
			kick = nil
		end
	end

	local m = move
	if m == nil then
		if os.clock() >= cooldownUntil then
			detect(root, hum, onGround)
		end
		return
	end
	m.t += dt
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity

	if m.kind == "vault" then
		local v = Rules.VAULT
		local goalY = m.topY + v.clear + FEET
		-- Rise to clear the top for the first part, then let gravity bring the body down on the far side or the top.
		local vy = vel.Y
		if m.t < v.duration * 0.55 then
			vy = math.clamp((goalY - pos.Y) * v.riseRate, -5, v.maxRise)
		end
		root.AssemblyLinearVelocity = m.dir * m.speed + UP * vy
		if m.t >= v.duration or (m.t > 0.25 and onGround) then
			finish()
		end
	elseif m.kind == "ledge" then
		local l = Rules.LEDGE
		local up, inward = Rules.ledgePath(m.t)
		local y = m.from.Y + (m.to.Y - m.from.Y) * up
		local h = m.from:Lerp(m.to, inward)
		local goal = Vector3.new(h.X, y, h.Z)
		local need = (goal - pos) / math.max(dt, 1 / 240)
		if need.Magnitude > l.maxSpeed then
			need = need.Unit * l.maxSpeed
		end
		-- Set after physics: add back half a frame of gravity so the hold does not sag.
		root.AssemblyLinearVelocity = need + UP * workspace.Gravity * dt / 2
		if Rules.ledgeDone(m.t) then
			root.AssemblyLinearVelocity = -m.normal * 6
			finish()
		end
	else
		local w = Rules.WALL
		local side = if m.kind == "wallR" then 1 else -1
		local right = m.dir:Cross(UP)
		local hit = wallHit(pos, right * side, w.reach + 0.6)
		if jump then
			local push = m.normal * w.jumpOut + m.dir * m.speed * w.jumpAlong
			root.AssemblyLinearVelocity = push + UP * w.jumpUp
			kick = { untilT = os.clock() + w.kickTime, vel = push }
			move = nil
			cooldownUntil = os.clock() + w.cooldown
			airTime = w.minAir -- a jump to the next wall may run it
			return
		end
		if not hit or onGround or m.t >= w.duration or hum.MoveDirection.Magnitude < 0.1 then
			wallLocked = true
			finish()
			return
		end
		local n = flat(hit.Normal).Unit
		m.normal = n
		m.dir = (m.dir - n * m.dir:Dot(n)).Unit
		local gap = (pos - hit.Position):Dot(n) - w.keep -- positive: too far from the wall
		local vy = math.max(vel.Y + workspace.Gravity * w.lift * dt, w.minVy)
		root.AssemblyLinearVelocity = m.dir * m.speed - n * gap * 8 + UP * vy
	end
end

function Parkour.start()
	-- JumpRequest repeats while Space is held; only the first one in a wall run counts.
	UserInputService.JumpRequest:Connect(function()
		if move and (move.kind == "wallL" or move.kind == "wallR") then
			jumpQueued = true
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return Parkour
