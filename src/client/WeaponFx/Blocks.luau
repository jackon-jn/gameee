--!strict
-- How the block of the weapon looks and sounds: when it is raised and when a blow lands on it. A parry is the same
-- answer, louder. Cosmetic and local; Systems/Combat calls it for every character in view.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Feel = require(script.Parent.Parent.Feel)
local ViewAngle = require(script.Parent.Parent.ViewAngle)
local Strokes = require(script.Parent.Strokes)

local Blocks = {}

local arc, burst, amount = Strokes.arc, Strokes.burst, Strokes.amount
local rad = math.rad
local STEEL = Color3.fromRGB(255, 226, 170) -- the light of the base weapons, which have no style
local DUST_COLOR = Color3.new(0.72, 0.66, 0.56)

local SPARK: Kit.Spec = {
	texture = Kit.T.dot, -- points of light: streaks read as little cones
	size = { 0.3, 0.2, 0 },
	life = { 0.2, 0.5 },
	speed = { 14, 36 },
	spread = 32,
	drag = 2,
	accel = Vector3.new(0, -60, 0),
	emission = 1,
	brightness = 4,
	shades = { 0.8, 0.2, -0.3 },
}
local DUST: Kit.Spec = {
	texture = Kit.T.smoke,
	size = { 1, 2.6, 3.4 },
	life = { 0.35, 0.7 },
	speed = { 6, 14 },
	spread = 50,
	drag = 4,
	rot = { 0, 360 },
	rotSpeed = { -40, 40 },
	emission = 0,
	brightness = 1,
	alpha = { 0.6, 0.82, 1 },
}

type Guard = { id: string, root: BasePart, look: Vector3, right: Vector3, at: Vector3, color: Color3, scale: number }

local function guardOf(id: string, root: BasePart, scale: number): Guard
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
	local style = WeaponStyles.DATA[id]
	return {
		id = id,
		root = root,
		look = look,
		right = look:Cross(Vector3.yAxis),
		at = root.Position + look * 2 + Vector3.new(0, 0.6, 0),
		color = if style then style.glow else STEEL,
		scale = scale,
	}
end

-- A plane facing the foe, its +X (the middle of an arc) `roll` degrees up from the right.
local function facing(g: Guard, at: Vector3, roll: number): CFrame
	return CFrame.fromMatrix(at, g.right, Vector3.yAxis, -g.look) * CFrame.Angles(0, 0, rad(roll))
end

-- One stroke that hangs where it was cut.
local function hang(g: Guard, kind: any, frame: CFrame, radius: number, sweep: number, width: number, fly: Vector3?)
	arc(g.id, kind, function()
		return frame
	end, { radius = radius, sweep = rad(sweep), width = width, head = 0.09, life = 0.36, grow = 0.18, fly = fly })
end

-- Points of light from the guard. Right before a first-person camera they would be blots: finer there, and further out.
local function lights(g: Guard, spec: Kit.Spec, dir: Vector3, count: number, size: number)
	local near = ViewAngle.first()
	local at = if near then g.at + g.look * 3 else g.at
	Kit.burst(spec, Kit.facing(at, dir), g.color, if near then size * 0.4 else size, amount(count, g.scale))
end

local function sparks(g: Guard, dir: Vector3, count: number, size: number)
	lights(g, SPARK, dir, count, size)
end

local function dust(g: Guard, ahead: number, dir: Vector3, count: number, size: number)
	local floor = Kit.ground(g.root.Position + g.look * ahead) + Vector3.new(0, 0.4, 0)
	Kit.burst(DUST, Kit.facing(floor, dir), DUST_COLOR, size, amount(count, g.scale))
end

-- The star where the blades meet: smaller in first person, so that the foe stays in sight.
local function star(g: Guard, radius: number)
	burst(g.id, g.at, nil, if ViewAngle.first() then radius * 0.65 else radius, 0.3, 0)
end

-- An enemy's blow met this character's guard: "blockHit", "parry" or "guardBreak".
function Blocks.hit(id: string, root: BasePart, outcome: string, scale: number, mine: boolean)
	local g = guardOf(id, root, scale)
	if outcome == "guardBreak" then
		star(g, 3)
		sparks(g, -g.look, 20, 1.2)
		dust(g, 0, -g.look, 6, 1)
		Kit.play("soul_block", root, { volume = 1.3, pitch = 0.85 })
		Kit.play("soul_thump", root, { volume = 1.1, pitch = 0.9 })
		if mine then
			Feel.shake(0.45)
		end
		return
	end
	local parry = outcome == "parry"
	local p = if parry then 1.45 else 1 -- knocked aside, up and to the right
	hang(g, "slash", facing(g, g.at, 40), 3 * p, 105, 0.3)
	sparks(g, (g.right + Vector3.yAxis - g.look * 0.3).Unit, 12 * p, p)
	if parry then
		star(g, 3.2)
		Kit.flash(g.at, g.color, 12)
	end
	Kit.play("soul_block", root, { volume = if parry then 1.3 else 1, pitch = if parry then 1.25 else 1 })
	Kit.play("soul_thump", root, { volume = if parry then 0.7 else 0.45, pitch = 1.1 })
	if parry then
		Kit.play("soul_breath", root, { volume = 0.5, pitch = 1.1 })
	end
	if mine then
		Feel.shake(if parry then 0.3 else 0.15)
	end
end

-- The guard goes up.
function Blocks.raise(root: BasePart)
	Kit.play("cloth", root, { volume = 0.45, pitch = 1.15 })
end

return Blocks
