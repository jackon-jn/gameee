--!strict
-- The loose pieces of the Golden Repair: crumbs, drops, the plates and seams of the great vase and the bent strips, made
-- by art/goldenrepair/effects.py. One loop moves all of them.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)
local ViewAngle = require(script.Parent.Parent.Parent.ViewAngle)
local Shapes = require(script.Parent.Shapes)

local Shards = {}

local SKIN = script.Parent.Skins.Loose :: SurfaceAppearance
local MOST = 300 -- pieces at once; more are left out
local GRAVITY = 70
local NEAR = 4 -- studs from the camera within which a loose piece is not drawn

Shards.WHITE = Color3.fromRGB(241, 237, 228)
Shards.BLUE = Color3.fromRGB(31, 63, 168)
Shards.GOLD = Color3.fromRGB(255, 194, 74)

type Move = (part: MeshPart, age: number, dt: number) -> ()
export type Job = { part: MeshPart, age: number, life: number, step: Move } -- set `life` to 0 to end it early

local pieces: { [string]: MeshPart } = {}
local jobs: { Job } = {}
local looping = false

-- Gets every piece once, all at the same time, so the first blow already has them.
function Shards.load()
	local waiting = 0
	local thread = coroutine.running()
	for name, one in Shapes do
		if one.id == 0 or pieces[name] then
			continue
		end
		waiting += 1
		task.spawn(function()
			local ok, part = pcall(function(): MeshPart
				return AssetService:CreateMeshPartAsync(
					Content.fromAssetId(one.id),
					{ CollisionFidelity = Enum.CollisionFidelity.Box }
				)
			end)
			if ok then
				part.Name = name
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
				part.CastShadow, part.Massless = false, true
				part.Color = Shards.WHITE -- seen only while the skin is still loading
				SKIN:Clone().Parent = part
				pieces[name] = part
			else
				warn(`[GoldenRepair] {name}: {part}`)
			end
			waiting -= 1
			if waiting == 0 and coroutine.status(thread) == "suspended" then
				task.spawn(thread)
			end
		end)
	end
	if waiting > 0 then
		coroutine.yield()
	end
	local list: { Instance } = {}
	for _, part in pieces do
		table.insert(list, part)
	end
	ContentProvider:PreloadAsync(list)
end

-- How strongly the gold of a piece shines.
function Shards.glow(part: Instance, strength: number)
	local skin = part:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		skin.EmissiveStrength = strength
	end
end

-- Puts a piece with its own origin at `frame`, `x`, `y`, `z` times its size.
function Shards.put(part: BasePart, frame: CFrame, x: number, y: number?, z: number?)
	local one = Shapes[part.Name]
	local scale = Vector3.new(x, y or x, z or x)
	part.Size = one.size * scale
	part.CFrame = frame * CFrame.new(one.middle * scale)
end

-- Where the middle of a piece lies when the piece stands at `frame`.
function Shards.middle(name: string): Vector3
	return Shapes[name].middle
end

-- A loose piece, or nil while it is not loaded. The caller owns it.
function Shards.piece(name: string): MeshPart?
	local from = pieces[name]
	return if from then from:Clone() else nil
end

-- Every piece, almost invisible before the camera for some seconds: a picture that was never drawn is white at first.
-- One stays for good, because the engine drops the skin's pictures when nothing in the world wears them.
function Shards.warm(more: { BasePart })
	local parts = more
	for _, piece in pieces do
		table.insert(parts, 1, piece:Clone())
	end
	for _, part in parts do
		part.Anchored, part.CanCollide, part.CanQuery, part.CastShadow = true, false, false, false
		part.Size *= 0.6 / part.Size.Magnitude
		part.Transparency, part.LocalTransparencyModifier = 0.98, 0
		part.Parent = Kit.folder()
	end
	local link = RunService.PreRender:Connect(function()
		for i, part in parts do
			part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new((i % 7 - 3) * 0.5, (i // 7 - 2) * 0.4, -6)
		end
	end)
	task.delay(10, function()
		link:Disconnect()
		for i = #parts, 2, -1 do
			parts[i]:Destroy()
		end
		local last = parts[1]
		if last then
			last.Size *= 0.1
			RunService.PreRender:Connect(function()
				last.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -6)
			end)
		end
	end)
end

local function step(dt: number)
	for i = #jobs, 1, -1 do
		local job = jobs[i]
		job.age += dt
		if job.age >= job.life then
			table.remove(jobs, i)
			job.part:Destroy()
		elseif job.age >= 0 then
			job.step(job.part, job.age, dt)
			if job.part.Parent == nil then
				job.part.Parent = Kit.folder()
			end
		end
	end
end

-- Moves a loose part for `life` seconds after `wait`, then destroys it; `move` places it every frame.
function Shards.run(part: MeshPart, wait: number, life: number, move: Move): Job
	local job: Job = { part = part, age = -wait, life = life, step = move }
	table.insert(jobs, job)
	if not looping then
		looping = true
		RunService.PreRender:Connect(step)
	end
	return job
end

-- Whether there is room for `extra` pieces. Slashes ask, so that the summon always finds room.
function Shards.room(extra: number): boolean
	return #jobs + extra < MOST
end

function Shards.show(name: string, wait: number, life: number, move: Move): Job?
	local part = if #jobs < MOST then Shards.piece(name) else nil
	return if part then Shards.run(part, wait, life, move) else nil
end

local function between(a: number, b: number): number
	return a + (b - a) * math.random()
end

function Shards.turned(): CFrame
	return CFrame.Angles(between(0, 6.28), between(0, 6.28), between(0, 6.28))
end

-- 0 to 1 with a little too much on the way.
function Shards.spring(k: number): number
	k = math.clamp(k, 0, 1) - 1
	return 1 + 2.4 * k * k * k + 1.4 * k * k
end

export type Throw = {
	at: Vector3,
	way: Vector3, -- main direction and speed
	loose: number, -- how much the speed of each one differs, studs per second
	amount: number,
	size: number,
	life: number?,
	wait: number?,
	names: { string }?,
	floor: number?, -- height at which they come to lie
}
local CRUMBS = { "Crumb1", "Crumb2", "Crumb3" }

-- Throws crumbs of porcelain that turn, fall, lie still and shrink away.
function Shards.throw(t: Throw)
	local names = t.names or CRUMBS
	for _ = 1, t.amount do
		local pos = t.at
		local speed = t.way + Vector3.new(between(-1, 1), between(-0.6, 1), between(-1, 1)) * t.loose
		local turn, spin = Shards.turned(), Vector3.new(between(-14, 14), between(-14, 14), between(-14, 14))
		local size = t.size * between(0.5, 1.2)
		local life = (t.life or 0.9) * between(0.75, 1.25)
		Shards.show(names[math.random(#names)], (t.wait or 0) + between(0, 0.04), life, function(part, age, dt)
			if t.floor and pos.Y <= t.floor + size * 0.1 and speed.Y < 0 then
				speed = if speed.Y < -14 then speed * Vector3.new(0.45, -0.3, 0.45) else Vector3.zero
			else
				speed -= Vector3.yAxis * GRAVITY * dt
				pos += speed * dt
				turn *= CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
			end
			local far = (pos - workspace.CurrentCamera.CFrame.Position).Magnitude
			part.LocalTransparencyModifier = if far < NEAR then 1 else 0
			-- before the own eyes a near one would be a large flat blot
			local seen = if ViewAngle.first() then math.clamp((far - NEAR) / 8, 0.05, 1) else 1
			Shards.put(part, CFrame.new(pos) * turn, size * seen * math.min(1, (1 - age / life) * 4))
		end)
	end
end

return Shards
