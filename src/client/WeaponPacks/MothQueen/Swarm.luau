--!strict
-- The moths: small rigged creatures of a body and two beating wings. Each follows a guide (where to be, or on what to
-- sit), flutters on its way, and ends by closing its wings and falling to dust. All of them move in one loop.
local RunService = game:GetService("RunService")

local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)

local Swarm = {}

local MOST = 90 -- moths at once on this screen
local WAY = 9 -- how fast one turns into its way
local NEAR, CLEAR = 4.5, 10 -- studs from the eye: gone, and whole again, so none ever fills the screen
local rng = Random.new()

-- Where moth should be `age` seconds after it came. `sit`: 0 flying, 1 sitting still in that frame (+Y its head, -Z its
-- back). Nil ends it.
export type Guide = (age: number, dt: number) -> (CFrame?, number)
type Moth = {
	body: Stage.Piece,
	right: Stage.Piece,
	left: Stage.Piece,
	guide: Guide,
	age: number,
	size: number,
	seed: number,
	beat: number,
	at: Vector3?, -- without the flutter
	heading: Vector3,
	climb: number,
	ending: number?, -- seconds since it began to end
	last: CFrame,
}

local moths: { Moth } = {}
local link: RBXScriptConnection? = nil
local ENDING = 0.22

local function drop(moth: Moth)
	Stage.give(moth.body)
	Stage.give(moth.right)
	Stage.give(moth.left)
end

local function frameOf(moth: Moth, dt: number): (CFrame, number)
	local want, sit = moth.guide(moth.age, dt)
	if not want then
		moth.ending = 0
		return moth.last, 0
	end
	local at = want.Position
	local before = moth.at or at
	moth.at = at
	local velocity = (at - before) / math.max(dt, 1 / 240)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local blend = 1 - math.exp(-WAY * dt)
	if flat.Magnitude > 1 then
		local turned = moth.heading:Lerp(flat.Unit, blend)
		moth.heading = if turned.Magnitude > 0.05 then turned.Unit else flat.Unit
	end
	moth.climb += (math.clamp(velocity.Y / 14, -0.5, 0.7) - moth.climb) * blend
	-- it hangs from its wings: head up and forward, back to the sky, so it can be read from behind
	local s, t = moth.seed, moth.age
	local up = (moth.heading * 0.6 + Vector3.new(0, 0.8 + moth.climb, 0)).Unit
	local side = up:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.05 then side.Unit else moth.heading:Cross(Vector3.yAxis).Unit
	local fly = CFrame.fromMatrix(Vector3.zero, side, up)
	if fly.ZVector:Dot(moth.heading) < 0 then -- the back is behind
		fly = CFrame.fromMatrix(Vector3.zero, -side, up)
	end
	fly *= CFrame.Angles(0, 0, math.sin(t * 5 + s * 3) * 0.35)
	local jitter = Vector3.new(math.sin(t * 9 + s), math.sin(t * 13 + s * 2) * 1.2, math.cos(t * 8 + s * 5)) * 0.28
	fly += at + jitter * moth.size
	return if sit > 0 then fly:Lerp(want, sit) else fly, sit
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function step(dt: number)
	table.clear(parts)
	table.clear(frames)
	local eye = workspace.CurrentCamera.CFrame.Position
	for i = #moths, 1, -1 do
		local moth = moths[i]
		moth.age += dt
		local size, open = moth.size, 0.5
		if moth.ending then
			moth.ending += dt
			local gone = moth.ending / ENDING
			if gone >= 1 then
				drop(moth)
				table.remove(moths, i)
				continue
			end
			size *= 1 - gone * gone
			open = 1.45
			moth.last -= Vector3.new(0, dt * 1.5, 0)
		else
			local frame, sit = frameOf(moth, dt)
			moth.last = frame
			moth.beat += dt * (34 - 28 * sit)
			local wave = math.sin(moth.beat)
			-- flying: a full beat; sitting: it breathes, half open
			open = (0.25 + wave * 0.95) * (1 - sit) + (0.45 + wave * 0.3) * sit
			size *= math.min(moth.age / 0.12, 1)
			if moth.ending then
				Dust.puff(frame.Position, moth.size)
			end
		end
		local frame = moth.last
		size *= math.clamp(((frame.Position - eye).Magnitude - NEAR) / (CLEAR - NEAR), 0.01, 1)
		table.insert(parts, moth.body.part)
		table.insert(frames, Stage.at(moth.body, frame, size))
		table.insert(parts, moth.right.part)
		table.insert(frames, Stage.at(moth.right, frame * CFrame.Angles(0, open, 0), size))
		table.insert(parts, moth.left.part)
		table.insert(frames, Stage.at(moth.left, frame * CFrame.Angles(0, math.pi - open, 0), size))
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if #moths == 0 and link then
		link:Disconnect()
		link = nil
	end
end

-- One moth `size` studs across the wings.
function Swarm.add(size: number, guide: Guide)
	if #moths >= MOST then
		return
	end
	local body, right, left = Stage.take("Moth"), Stage.take("MothWing"), Stage.take("MothWing")
	if not (body and right and left) then
		return
	end
	table.insert(moths, {
		body = body,
		right = right,
		left = left,
		guide = guide,
		age = 0,
		size = size / 1.3,
		seed = rng:NextNumber(0, 40),
		beat = rng:NextNumber(0, 6),
		heading = rng:NextUnitVector() * Vector3.new(1, 0, 1) + Vector3.new(0.01, 0, 0),
		climb = 0,
		last = CFrame.new(),
	})
	if not link then
		link = RunService.PreRender:Connect(step)
	end
end

function Swarm.count(): number
	return #moths
end

-- A guide that flies off from `from` along `way` (studs a second), slows down and rises, for `life` seconds.
function Swarm.away(from: Vector3, way: Vector3, life: number): Guide
	local drift = rng:NextUnitVector() * 1.6
	return function(age)
		if age >= life then
			return nil, 0
		end
		local run = (1 - math.exp(-3.2 * age)) / 3.2
		return CFrame.new(from + way * run + Vector3.new(drift.X, 1.6 + drift.Y * 0.5, drift.Z) * age), 0
	end
end

-- A guide that circles `middle()` until it returns nil.
function Swarm.orbit(middle: () -> Vector3?, radius: number, turn: number, speed: number): Guide
	return function(age)
		local at = middle()
		if not at then
			return nil, 0
		end
		local a = turn + age * speed
		local r = radius * (1 + 0.18 * math.sin(age * 2.1 + turn))
		return CFrame.new(at + Vector3.new(math.cos(a) * r, math.sin(age * 1.7 + turn * 2) * 0.9, math.sin(a) * r)), 0
	end
end

return Swarm
