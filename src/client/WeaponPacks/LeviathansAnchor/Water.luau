--!strict
-- The pieces of the sea that the anchor calls: foam, columns, whirl, wave and the beast, all meshes made by
-- art/leviathansanchor. This module loads them, moves them with one loop, and throws drops.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Water = {}

type Shape = { id: number, size: Vector3, middle: Vector3, skin: string }

-- `middle` is the middle of the piece seen from its own origin: the foot, the neck or the hinge.
Water.SHAPES = {
	Crest = {
		id = 102019473289671,
		size = Vector3.new(2.624, 7.182, 0.13),
		middle = Vector3.new(0.4432, 3.6168, 0),
		skin = "Water",
	},
	Wall = {
		id = 112166812759268,
		size = Vector3.new(28.553, 15.477, 9.069),
		middle = Vector3.new(-0.4302, 7.7386, -2.5061),
		skin = "Water",
	},
	Splash = {
		id = 125810996301716,
		size = Vector3.new(9.413, 6.952, 9.162),
		middle = Vector3.new(0.1898, 3.468, -0.056),
		skin = "Water",
	},
	Spout = {
		id = 108749938218519,
		size = Vector3.new(5.007, 12.473, 5.422),
		middle = Vector3.new(0.2422, 6.2308, -0.0262),
		skin = "Water",
	},
	Whirl = {
		id = 128724917929385,
		size = Vector3.new(11.25, 11.343, 0.865),
		middle = Vector3.new(0.3188, 0.2694, 0.3076),
		skin = "Water",
	},
	Drop = {
		id = 132898861661490,
		size = Vector3.new(0.34, 0.721, 0.34),
		middle = Vector3.new(0, -0.1396, 0),
		skin = "Water",
	},
	Head = {
		id = 134246905874782,
		size = Vector3.new(7.07, 6.419, 10.006),
		middle = Vector3.new(0, 1.3905, -0.856),
		skin = "Hide",
	},
	Jaw = {
		id = 128448341550431,
		size = Vector3.new(5.353, 2.507, 7.172),
		middle = Vector3.new(0, -0.6955, -1.862),
		skin = "Hide",
	},
	Eyes = {
		id = 104875407503342,
		size = Vector3.new(4.318, 0.654, 1.133),
		middle = Vector3.new(0, 0.74, -1.4965),
		skin = "Beast",
	},
	Body = {
		id = 87989769442015,
		size = Vector3.new(13.185, 26.52, 7.099),
		middle = Vector3.new(0, -12.92, 1.0425),
		skin = "Hide",
	},
	Fluke = {
		id = 82868693125778,
		size = Vector3.new(10.881, 10.215, 3.962),
		middle = Vector3.new(0, 5.1075, -0.015),
		skin = "Hide",
	},
} :: { [string]: Shape }

local GRAVITY = 70
local MOST = 240 -- pieces at one time, all wielders together
local NEAR = 4 -- studs before the camera in which nothing flies

export type Job = { wait: number, life: number }
type Run = Job & { part: MeshPart, age: number, move: (part: MeshPart, age: number, dt: number) -> () }

local built: { [string]: MeshPart } = {}
local jobs: { Run } = {}
local loop: RBXScriptConnection?

-- Loads every piece at once; calls again do nothing.
function Water.load()
	local left = 0
	for name, shape in Water.SHAPES do
		if built[name] then
			continue
		end
		left += 1
		task.spawn(function()
			local good, part = pcall(function()
				return AssetService:CreateMeshPartAsync(
					Content.fromAssetId(shape.id),
					{ CollisionFidelity = Enum.CollisionFidelity.Box }
				)
			end)
			if good and part then
				part.Name = name
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
				part.CastShadow, part.Massless = false, true
				part.Size = shape.size
				local skin = (script.Parent :: any).Skins[shape.skin]:Clone()
				skin.Parent = part
				built[name] = part
				pcall(ContentProvider.PreloadAsync, ContentProvider, { part, skin } :: { any })
			else
				warn(`[LeviathansAnchor] no piece {name}: {part}`)
			end
			left -= 1
		end)
	end
	while left > 0 do
		task.wait()
	end
end

function Water.piece(name: string): MeshPart?
	local part = built[name]
	if not part then
		return nil
	end
	local one = part:Clone()
	local skin = one:FindFirstChildOfClass("SurfaceAppearance")
	if skin and Water.SHAPES[name].skin ~= "Beast" then -- a mask still loading glows all over, so: none by day
		skin.EmissiveStrength = 1.3 * Water.night()
	end
	return one
end

-- 0 by day, 1 at night: dark water would be black without a faint light of its own.
function Water.night(): number
	return 1 - math.clamp(Lighting:GetSunDirection().Y * 5, 0, 1)
end

function Water.room(extra: number): boolean
	return #jobs + extra <= MOST
end

local function step(dt: number)
	for i = #jobs, 1, -1 do
		local job = jobs[i]
		job.age += dt
		if job.age >= job.life then
			job.part:Destroy()
			jobs[i] = jobs[#jobs]
			table.remove(jobs)
		elseif job.age >= 0 then
			job.move(job.part, job.age, dt)
			if not job.part.Parent then
				job.part.Parent = Kit.folder()
			end
		end
	end
	if #jobs == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end

-- `part` lives for `life` seconds after `wait`, moved every frame; `job.life = 0` ends it.
function Water.run(part: MeshPart, wait: number, life: number, move: (MeshPart, number, number) -> ()): Job
	local job: Run = { part = part, wait = wait, life = life, age = -wait, move = move }
	table.insert(jobs, job)
	loop = loop or RunService.PreRender:Connect(step)
	return job
end

-- Puts a piece with its origin at `frame`, stretched along its axes.
function Water.put(part: MeshPart, frame: CFrame, x: number, y: number?, z: number?)
	local shape = Water.SHAPES[part.Name]
	local scale = Vector3.new(x, y or x, z or x)
	part.Size = shape.size * scale
	part.CFrame = frame * CFrame.new(shape.middle * scale)
end

function Water.show(name: string, wait: number, life: number, move: (MeshPart, number, number) -> ()): Job?
	local part = if Water.room(1) then Water.piece(name) else nil
	if not part then
		return nil
	end
	return Water.run(part, wait, life, function(it, age, dt)
		it.Transparency = 0
		move(it, age, dt)
		-- a wave that a runner passes makes room right before the camera behind them
		if not ViewAngle.first() then
			local eye = it.CFrame:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
			local past = (eye:Abs() - it.Size / 2):Max(Vector3.zero).Magnitude
			it.Transparency = math.max(it.Transparency, 0.95 * (1 - math.clamp((past - 1.5) / 5, 0, 1)))
		end
	end)
end

-- 0 to 1 with a short step past the goal.
function Water.spring(k: number): number
	k = math.clamp(k, 0, 1) - 1
	return 1 + 2.4 * k ^ 3 + 1.4 * k * k
end

function Water.smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

export type Floor = { position: Vector3, normal: Vector3 }

-- A frame that stands on the floor, +Y along its normal.
function Water.frame(floor: Floor, turn: number): CFrame
	local up = floor.normal
	local side = if math.abs(up.X) > 0.9 then Vector3.zAxis else Vector3.xAxis
	return CFrame.fromMatrix(floor.position, (side - up * side:Dot(up)).Unit, up) * CFrame.Angles(0, turn, 0)
end

export type Throw = {
	at: Vector3,
	way: Vector3, -- the middle of the spray, studs a second
	loose: number, -- how far the ways differ, studs a second
	amount: number,
	size: number,
	life: number?,
	wait: number?,
	floor: number?, -- height at which they are gone
}

-- Drops with weight: long while they are fast, gone where they land.
function Water.throw(spray: Throw)
	local close = ViewAngle.first()
	for _ = 1, spray.amount do
		local part = if Water.room(1) then Water.piece("Drop") else nil
		if not part then
			return
		end
		local at = spray.at
		local way = spray.way + Random.new():NextUnitVector() * spray.loose * (0.4 + 0.6 * math.random())
		local size = spray.size * (0.5 + 0.9 * math.random() ^ 2)
		local life = (spray.life or 0.8) * (0.7 + 0.5 * math.random())
		local job: Job
		job = Water.run(part, (spray.wait or 0) + math.random() * 0.05, life, function(_, age, dt)
			way -= Vector3.yAxis * GRAVITY * dt
			at += way * dt
			if spray.floor and at.Y < spray.floor then
				job.life = 0
			end
			local far = (workspace.CurrentCamera.CFrame.Position - at).Magnitude
			local seen = math.clamp((far - NEAR) / (if close then 8 else 3), 0.01, 1)
			local thick = size * seen * (1 - (age / life) ^ 3)
			Water.put(part, Kit.facing(at, way), thick, thick * (1 + math.min(way.Magnitude / 22, 2.2)))
		end)
	end
end

-- A crown of foam that opens and falls. `frame` stands on the floor.
function Water.splash(frame: CFrame, size: number, wait: number?, life: number?)
	local long = life or 0.42 + 0.1 * size
	local turn = math.random() * 6.28
	Water.show("Splash", wait or 0, long, function(part, age)
		local k = age / long
		local wide = size * (0.35 + 0.75 * (1 - (1 - k) ^ 3))
		local tall = size * (0.3 + 0.9 * math.sin(math.min(k / 0.3, 1) * 1.57))
		-- it goes back into the ground whole: flat it would lie there as a white ring
		local sunk = 5.2 * tall * math.max((k - 0.35) / 0.65, 0) ^ 1.8
		Water.put(part, frame * CFrame.new(0, -0.15 - sunk, 0) * CFrame.Angles(0, turn, 0), wide, tall, wide)
		part.Transparency = 0.85 * Water.smooth((k - 0.3) / 0.7) -- thinner and thinner: it does not hide the fight
	end)
end

-- A column: up in a jerk, turning, and back into the ground.
function Water.spout(frame: CFrame, size: number, wait: number?, stay: number?)
	local up, hold, down = 0.16, stay or 0.18, 0.4
	local life, turn = up + hold + down, math.random() * 6.28
	Water.show("Spout", wait or 0, life, function(part, age)
		local rise = Water.spring(age / up)
		local sink = Water.smooth((age - up - hold) / down)
		local wide = size * (0.55 + 0.45 * rise) * (1 - 0.45 * sink)
		local tall = size * math.max(rise * (1 - sink), 0.02)
		Water.put(part, frame * CFrame.new(0, -0.3, 0) * CFrame.Angles(0, turn + 5 * age, 0), wide, tall, wide)
	end)
end

-- A whirl that lies on the floor and turns; it comes and goes by its size.
function Water.whirl(frame: CFrame, size: number, wait: number, life: number, spin: number?)
	Water.show("Whirl", wait, life, function(part, age)
		local open = Water.smooth(age / 0.3) * (1 - Water.smooth((age - life + 0.45) / 0.45))
		local wide = math.max(size * open, 0.02)
		Water.put(
			part,
			frame * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, -(spin or 5) * age, 0) * CFrame.Angles(-math.pi / 2, 0, 0),
			wide,
			wide,
			math.max(0.7 * open, 0.02)
		)
	end)
end

-- Draws every piece almost unseen before the camera, so that the first real one is not blank. One small one stays.
function Water.warm()
	local n = 0
	for name, shape in Water.SHAPES do
		local part = Water.piece(name)
		if not part then
			continue
		end
		n += 1
		local index = n
		local small = 0.5 / math.max(shape.size.X, shape.size.Y, shape.size.Z)
		part.Transparency = 0.98
		Water.run(part, 0, if name == "Drop" or name == "Eyes" then math.huge else 12, function()
			local eye = workspace.CurrentCamera.CFrame
			Water.put(part, eye * CFrame.new(-1.6 + 0.3 * index, -1, -7), small)
		end)
	end
end

return Water
