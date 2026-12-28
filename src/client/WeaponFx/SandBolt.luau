--!strict
-- What the Sun Spear throws: its own two blade halves with a white-hot core between them, a gold streak and loose sand
-- behind, and a burst of sand where it ends. The slam throws one as long as a man, which breaks the ground open.
-- Cosmetic and local: Systems/Combat moves it along the same flight the server works out (Shared.Shots).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Weapons = require(ReplicatedStorage.Shared.Weapons)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local WeaponModels = require(script.Parent.Parent.WeaponModels)
local SoulKit = require(script.Parent.SoulKit)

local SandBolt = {}

SandBolt.HEAD = Vector3.new(0, 3.7, 0) -- on the staff, the middle of the blade halves
local HALVES = { BladeRight = true, BladeLeft = true }
local JOIN = 0.12 -- seconds until it flies on the real line and not beside it, from the staff's head
local GROW = 0.07 -- seconds to its full size
local TURN = math.rad(900) -- per second, round its own axis
local CORE = Color3.fromRGB(255, 236, 190)
local SAND = Color3.fromRGB(226, 168, 88)
local DARK = Color3.fromRGB(122, 74, 26)

SandBolt.CORE, SandBolt.SAND, SandBolt.DARK = CORE, SAND, DARK
local GRAIN: Kit.Spec = { -- the sand it loses on its way
	texture = Kit.T.dot,
	size = { 0.16, 0.1, 0.03 },
	life = { 0.25, 0.6 },
	speed = { 1, 6 },
	spread = 180,
	accel = Vector3.new(0, -9, 0),
	drag = 2,
	emission = 0.4,
	brightness = 1.8,
	shades = { 0.3, 0, -0.3 },
	alpha = { 0, 0, 0.3, 1 },
}
local SPRAY: Kit.Spec = table.clone(GRAIN) -- the sand it throws up at the end
SPRAY.size, SPRAY.life, SPRAY.speed = { 0.28, 0.2, 0.05 }, { 0.35, 0.8 }, { 12, 34 }
SPRAY.spread, SPRAY.accel = 55, Vector3.new(0, -50, 0)

SandBolt.GRAIN, SandBolt.SPRAY = GRAIN, SPRAY

-- `where`: the place it is drawn at, for a shot that swings out of its line
export type Bolt = { move: (at: Vector3) -> (), stop: (at: Vector3, met: boolean) -> (), where: (() -> Vector3)? }

local function crash(at: Vector3, way: Vector3, shot: Weapons.Shot, glow: Color3)
	local size = shot.size
	local back = Kit.facing(at, -way)
	Kit.burst(SPRAY, back, SAND, size ^ 0.5, math.round(12 * size))
	Kit.burst(SoulKit.PUFF, CFrame.new(at), SAND, 0.45 * size, math.round(3 * size))
	Kit.shoot(SoulKit.LINES, back, glow, math.round(8 * size), 20, 50)
	Kit.burst(SoulKit.STAR, CFrame.new(at), CORE, 0.4 * size, 1)
	local blast = shot.blast
	local floor = if blast then Kit.floor(at) else nil
	if not (blast and floor) then
		return
	end
	local up = CFrame.new(floor.position)
	Kit.shape("ring", {
		cframe = up + Vector3.new(0, 0.3, 0),
		from = Vector3.new(2, 1, 2),
		to = Vector3.new(blast * 2, 0.3, blast * 2),
		color = glow,
		life = 0.32,
		alpha = { 0.2, 1 },
	})
	Kit.burst(SPRAY, up, SAND, size ^ 0.5, math.round(5 * blast))
	Kit.fling(floor, math.round(blast), 34, 0.16 * size)
	Kit.flash(floor.position + Vector3.new(0, 2, 0), glow, blast * 1.5)
	if blast < 8 then
		return
	end
	-- the giant one: stones stand up round it and the dust runs outward after the bright moment
	Kit.crater(floor, blast * 0.55, 9, 0.9, false)
	for i = 1, 10 do
		local turn = CFrame.Angles(0, i / 10 * math.pi * 2, 0)
		local out = up * turn * CFrame.new(0, 1, -blast * 0.4)
		Kit.shoot(SoulKit.PUFF, Kit.facing(out.Position, out.LookVector + Vector3.new(0, 0.35, 0)), SAND, 2, 14, 26)
		Kit.shoot(SoulKit.LINES, Kit.facing(out.Position, out.LookVector + Vector3.new(0, 1.2, 0)), glow, 3, 30, 60)
	end
	Kit.burst(SoulKit.INKBURST, up, DARK, 1, 6)
end

-- The spear itself: the two blade halves of `id` round a core of light, along the core's up axis.
function SandBolt.spear(id: string, frame: CFrame, whole: boolean?): (Model, Part, (size: number) -> ())
	local core = Kit.part("SandBolt") -- the halves hang on it
	core.Shape = Enum.PartType.Ball
	core.Material, core.Color, core.Transparency = Enum.Material.Neon, CORE, 0
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = core
	core.CFrame = frame
	local model = WeaponModels.attach(id, core, CFrame.new(-SandBolt.HEAD), Kit.folder(), if whole then nil else HALVES)
		or Instance.new("Model")
	core.Parent = model
	model.PrimaryPart = core
	model.Parent = Kit.folder()
	return model,
		core,
		function(size)
			if math.abs(model:GetScale() - size) > 0.01 then
				model:ScaleTo(size)
			end
			mesh.Scale = Vector3.new(0.15, 1.5, 0.15) * size / core.Size
		end
end

-- One shot of `id` that leaves the staff's head at `head` and flies from `from` along `way`.
function SandBolt.throw(id: string, head: Vector3, from: Vector3, way: Vector3, shot: Weapons.Shot): Bolt
	local glow, size = WeaponStyles.DATA[id].glow, shot.size
	local model, core, grow = SandBolt.spear(id, Kit.facing(head, way))
	local streak = Kit.trail(head, glow, 1.2 * size, 0.24)
	local tail = Kit.trail(head, DARK, 0.7 * size, 0.42)
	local dark = tail:FindFirstChildOfClass("Trail") :: Trail
	dark.LightEmission, dark.Brightness = 0, 1
	local grains = Kit.stream(GRAIN, core.CFrame, SAND, size ^ 0.5, 70)
	Kit.shoot(SoulKit.LINES, Kit.facing(head, way), glow, math.round(5 * size), 14, 36)
	Kit.burst(SoulKit.STAR, CFrame.new(head), CORE, 0.3 * size, 1)

	local born, off, goal = os.clock(), head - from, from
	local shown = from + off
	local function draw(_dt: number?)
		local age = os.clock() - born
		local grown = math.clamp(age / GROW, 0.25, 1) * size
		shown = goal + off * (1 - math.min(age / JOIN, 1)) ^ 2
		grow(grown)
		core.CFrame = Kit.facing(shown, way) * CFrame.Angles(0, TURN * age, 0)
		streak.Position, tail.Position = shown, shown - way * 0.6 * size
		grains.attachment.WorldCFrame = CFrame.new(shown)
	end
	draw()
	local drawing = RunService.PreRender:Connect(draw)
	return {
		move = function(at)
			goal = at
		end,
		stop = function(at, met)
			drawing:Disconnect()
			goal, off = at, Vector3.zero
			draw()
			model:Destroy()
			Kit.dropTrail(streak)
			Kit.dropTrail(tail)
			Kit.finish(grains)
			if met or shot.blast then
				crash(at, way, shot, glow)
			else
				Kit.burst(SPRAY, CFrame.new(at), SAND, 0.7, 6)
			end
		end,
	}
end

return SandBolt
