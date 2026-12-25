--!strict
-- Parkour for the local character (spec: docs/anims/parkour.md): climb onto ledges up to about head height and a half
-- when jumping at them, wall run after jumping onto a wall at speed (Space, or Space held until the wall ends, jumps off it),
-- and slide with C while sprinting (Space in a slide leaps far ahead). Rules come from Shared.Parkour; the body is moved only by setting the root's velocity each
-- Heartbeat, as Movement does for the dash. CharacterAnims poses it from Parkour.state() and tells the server,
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
	dir: Vector3, -- wall run: flat travel direction
	normal: Vector3, -- ledge and wall run: wall normal (flat, out of the wall)
	topY: number, -- ledge: height of the top
	from: Vector3, -- ledge: hang point
	to: Vector3, -- ledge: end point on the top
	speed: number, -- slide: the running speed it started from
	holdY: number, -- wall run: height it keeps
	off: number, -- slide: seconds without ground
	moved: number, -- slide: speed set last frame
}

local move: Move? = nil
local airTime = 0
local cooldownUntil = 0
local wallLocked = false -- a wall run ended without a jump: none again until the ground
local jumpQueued = false
local kick: { untilT: number, vel: Vector3 }? = nil -- wall jump push, held for WALL.kickTime (slide jump: SLIDE.jumpHold)
local slideReadyAt = 0

function Parkour.state(): Rules.Kind?
	return if move then move.kind else nil
end

-- True while a jump press belongs to the move (wall jump, slide jump) and not to the double jump.
function Parkour.takesJump(): boolean
	return move ~= nil and move.kind ~= "ledge"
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

-- The nearest wall to one side, looking level with the body and a little ahead of and behind it.
local function sideWall(pos: Vector3, along: Vector3, side: Vector3, length: number): RaycastResult?
	local best: RaycastResult? = nil
	for _, offset in { 0, 1, -1 } do
		local hit = wallHit(pos + along * offset * Rules.WALL.spread, side, length)
		if hit and (best == nil or hit.Distance < best.Distance) then
			best = hit
		end
	end
	return best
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
		holdY = 0,
		off = 0,
		moved = 0,
	}
	for k, v in fields do
		(m :: any)[k] = v
	end
	move = m :: Move
	kick = nil
end

-- Ends the move at once.
local function drop()
	if move and move.kind == "slide" then
		slideReadyAt = os.clock() + Rules.SLIDE.cooldown
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.AutoRotate = true
		end
	end
	move = nil
end

local function finish()
	drop()
	cooldownUntil = os.clock() + Rules.WALL.cooldown
end

-- Another move (the dash) takes over the body: a slide or a wall run ends.
function Parkour.cancel()
	if Parkour.takesJump() then
		finish()
	end
	kick = nil
end

-- C while sprinting on the ground: starts a slide the way the body moves.
function Parkour.slide()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if move or os.clock() < slideReadyAt or not hum or hum.PlatformStand or not root or not root:IsA("BasePart") then
		return
	end
	local v = flat(root.AssemblyLinearVelocity)
	if v.Magnitude < 1 then
		return
	end
	begin("slide", { dir = v.Unit, speed = math.min(v.Magnitude, hum.WalkSpeed) })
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

	-- Ledge: a wall in the direction the player pushes, while in the air.
	local front = if onGround
		then nil
		else wallHit(pos - UP * 1, wish, Rules.LEDGE.reach) or wallHit(pos + UP * 0.5, wish, Rules.LEDGE.reach)
	if front and wish:Dot(-front.Normal) > 0.6 then
		local into = -flat(front.Normal).Unit
		local topY = topOf(front, into, Rules.LEDGE.maxHeight + 1)
		if topY and Rules.classify(topY - feetY) == "ledge" then
			local l = Rules.LEDGE
			local edge = front.Position -- the wall face under the edge
			local hangAt = Vector3.new(edge.X, topY - l.hangBelow, edge.Z) + front.Normal * 0.9
			local topAt = Vector3.new(edge.X, topY + FEET + 0.1, edge.Z) + into * l.inset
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
		local hit = sideWall(pos, hv.Unit, right * side, Rules.WALL.reach)
		if hit then
			local n = flat(hit.Normal).Unit
			if Rules.canWallRun(speed, hv.Unit:Dot(n), airTime) then
				local along = (hv - n * hv:Dot(n)).Unit
				begin(if side == 1 then "wallR" else "wallL", {
					dir = along,
					normal = n,
					speed = math.clamp(speed, Rules.WALL.holdSpeed, Rules.WALL.maxSpeed),
					holdY = pos.Y + Rules.WALL.rise,
				})
				return
			end
		end
	end
end

-- One frame of a slide: along the ground, slowing down, steered by the move keys.
local function slide(m: Move, root: BasePart, hum: Humanoid, jump: boolean, dt: number)
	local s = Rules.SLIDE
	local vel = root.AssemblyLinearVelocity
	local wish = flat(hum.MoveDirection)
	if jump then
		local ahead = (m.dir * (1 - s.jumpSteer) + wish * s.jumpSteer).Unit
		drop()
		local push = ahead * m.speed * s.jumpAlong
		root.AssemblyLinearVelocity = push + UP * s.jumpUp
		kick = { untilT = os.clock() + s.jumpHold, vel = push }
		slideReadyAt = os.clock() + s.jumpCooldown
		airTime = Rules.WALL.minAir -- the leap may go straight into a wall run
		return
	end
	local floor = workspace:Raycast(root.Position, -UP * (FEET + 1.5), params)
	m.off = if floor then 0 else m.off + dt
	local blocked = m.t > 0.1 and flat(vel).Magnitude < m.moved * s.blocked
	if m.t >= s.duration or m.off > s.air or blocked then
		finish()
		return
	end
	if wish.Magnitude > 0.1 and wish.Unit:Dot(m.dir) > -0.5 then
		m.dir = m.dir:Lerp(wish.Unit, 1 - math.exp(-s.turn * dt)).Unit
	end
	hum.AutoRotate = false -- every frame: the shift lock switches it on once as it lets go
	root.CFrame = CFrame.lookAlong(root.Position, m.dir)
	if floor then
		local n = if floor.Normal.Y > 0.6 then floor.Normal else UP
		local along = (m.dir - n * m.dir:Dot(n)).Unit
		m.t -= dt * (1 - Rules.slideClock(along.Y))
		local v = along * m.speed * Rules.slideSpeed(m.t, along.Y)
		m.moved = flat(v).Magnitude
		root.AssemblyLinearVelocity = v
	else
		root.AssemblyLinearVelocity = m.dir * m.moved + UP * vel.Y
	end
end

local function step(dt: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if
		not char
		or not hum
		or not root
		or not root:IsA("BasePart")
		or hum.Health <= 0
		or hum.Sit
		or hum.PlatformStand
	then
		drop()
		return
	end
	local state = hum:GetState()
	if state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Climbing then
		drop()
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

	if m.kind == "ledge" then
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
	elseif m.kind == "slide" then
		slide(m, root, hum, jump, dt)
	else
		local w = Rules.WALL
		local side = if m.kind == "wallR" then 1 else -1
		local right = m.dir:Cross(UP)
		local hit = sideWall(pos, m.dir, right * side, w.reach + 0.6)
		local over = not hit or m.t >= w.duration
		if jump or (over and hum.Jump and not onGround) then
			local push = m.normal * w.jumpOut + m.dir * m.speed * w.jumpAlong
			root.AssemblyLinearVelocity = push + UP * w.jumpUp
			kick = { untilT = os.clock() + w.kickTime, vel = push }
			move = nil
			cooldownUntil = os.clock() + w.cooldown
			airTime = w.minAir -- a jump to the next wall may run it
			return
		end
		if not hit or over or onGround or hum.MoveDirection.Magnitude < 0.1 then
			wallLocked = true
			finish()
			return
		end
		local n = flat(hit.Normal).Unit
		m.normal = n
		m.dir = (m.dir - n * m.dir:Dot(n)).Unit
		local gap = (pos - hit.Position):Dot(n) - w.keep -- positive: too far from the wall
		-- Set after physics: add back half a frame of gravity so the run does not sag.
		local vy = Rules.wallLift(m.holdY - pos.Y) + workspace.Gravity * dt / 2
		root.AssemblyLinearVelocity = m.dir * m.speed - n * math.clamp(gap * w.snap, -w.maxSnap, w.maxSnap) + UP * vy
	end
end

function Parkour.start()
	-- JumpRequest repeats while Space is held; only the first one in a move counts.
	UserInputService.JumpRequest:Connect(function()
		if Parkour.takesJump() then
			jumpQueued = true
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return Parkour
