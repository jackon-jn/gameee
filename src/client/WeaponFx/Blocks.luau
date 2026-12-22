--!strict
-- How a block looks and sounds, one way per weapon type (Shared.WeaponBlocks, docs/anims/block.md): when it is raised,
-- while it is held (types that spin or conjure something) and when a blow lands on it. A parry is the same answer, louder.
-- Cosmetic and local; Systems/Combat calls it for every character in view.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeaponBlocks = require(ReplicatedStorage.Shared.WeaponBlocks)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Feel = require(script.Parent.Parent.Feel)
local Skins = require(script.Parent.Skins)
local Spirits = require(script.Parent.Spirits)
local Strokes = require(script.Parent.Strokes)

local Blocks = {}

local arc, stab, burst, amount = Strokes.arc, Strokes.stab, Strokes.burst, Strokes.amount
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
local MOTE: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0, 0.34, 0.2, 0 },
	life = { 0.35, 0.8 },
	speed = { 3, 12 },
	spread = 180,
	drag = 2,
	emission = 1,
	brightness = 3,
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

-- A plane lying level, its +X straight ahead, or `turn` degrees off to the left.
local function level(g: Guard, at: Vector3, turn: number): CFrame
	return CFrame.fromMatrix(at, g.look, -g.right, Vector3.yAxis) * CFrame.Angles(0, 0, rad(turn))
end

-- One stroke that hangs where it was cut.
local function hang(g: Guard, kind: any, frame: CFrame, radius: number, sweep: number, width: number, fly: Vector3?)
	-- a weapon whose strokes still carry its old painted pattern answers in plain light
	arc(g.id, if Skins.OF[g.id] then "strands" else kind, function()
		return frame
	end, { radius = radius, sweep = rad(sweep), width = width, head = 0.09, life = 0.36, grow = 0.18, fly = fly })
end

-- Points of light from the guard. Right before a first-person camera they would be blots: finer there, and further out.
local function lights(g: Guard, spec: Kit.Spec, dir: Vector3, count: number, size: number)
	local near = (workspace.CurrentCamera.CFrame.Position - g.root.Position).Magnitude < 3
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

-- What a blow does when it meets the guard; `p` is 1, or more for a parry.
local HIT: { [string]: (Guard, number) -> () } = {
	Sword = function(g, p) -- knocked aside, up and to the right
		hang(g, "body", facing(g, g.at, 40), 3 * p, 105, 0.3)
		sparks(g, (g.right + Vector3.yAxis - g.look * 0.3).Unit, 12 * p, p)
	end,
	Katana = function(g, p) -- the blow slides off down the hanging blade: one thin line
		local dir = (-g.right - Vector3.yAxis * 0.3).Unit
		local at = g.at + Vector3.new(0, 1.2, 0) -- where the blade hangs, over the shoulder
		stab(g.id, at - dir * 3.6 * p, dir, 7.2 * p, 1.3, 0.07, 0.3, 0)
		sparks(g, dir, 16 * p, 0.8 * p)
	end,
	Daggers = function(g, p) -- caught in the cross
		for _, roll in { 45, 135 } do
			hang(g, "body", facing(g, g.at, roll), 2.5 * p, 120, 0.26)
		end
		sparks(g, Vector3.yAxis, 12 * p, 0.8 * p)
	end,
	Gauntlets = function(g, p) -- fists like a wall
		burst(g.id, g.at + g.look * 0.4, facing(g, g.at + g.look * 0.4, 0), 2.6 * p, 0.32, 0)
		hang(g, "body", facing(g, g.at, 90), 2.8 * p, 170, 0.3)
		dust(g, 0.5, -g.look, 4 * p, 0.7 * p)
	end,
	Axe = function(g, p) -- shoved back off the haft
		hang(g, "body", level(g, g.at, 0), 3.3 * p, 150, 0.4, g.look * 14)
		dust(g, 2.5, (g.look + Vector3.yAxis * 0.4).Unit, 7 * p, p)
	end,
	Scythe = function(g, p) -- hooked and swept away
		hang(g, "body", level(g, g.at - Vector3.new(0, 1.2, 0), 35) * CFrame.Angles(rad(16), 0, 0), 4 * p, 200, 0.24)
		sparks(g, (g.right * -1 + g.look * 0.4).Unit, 10 * p, p)
	end,
	Spear = function(g, p) -- thrown off the rim of the wheel
		hang(g, "body", facing(g, g.at, math.random(0, 360)), 4 * p, 320, 0.16)
		sparks(g, (g.right + Vector3.yAxis * 0.4).Unit, 9 * p, p)
		sparks(g, (-g.right + Vector3.yAxis * 0.4).Unit, 9 * p, p)
	end,
	Warhammer = function(g, p) -- into the hammer, down the haft and out through the ground
		local ground = Kit.ground(g.at) + Vector3.new(0, 0.5, 0)
		hang(g, "body", level(g, ground, 90), 4.4 * p, 200, 0.22)
		hang(g, "body", level(g, ground, -90), 4.4 * p, 200, 0.22)
		local floor = Kit.floor(g.at)
		if floor then
			Kit.crater(floor, 1.8 * p, amount(5, g.scale), 1.2, false)
		end
		dust(g, 2, Vector3.yAxis, 8 * p, p)
	end,
	Greatsword = function(g, p) -- the wall holds; the blow breaks around it
		hang(g, "body", facing(g, g.at, 0), 3.4 * p, 150, 0.24)
		hang(g, "body", facing(g, g.at, 180), 3.4 * p, 150, 0.24)
		dust(g, 1.2, (g.right - g.look * 0.4).Unit, 5 * p, p)
		dust(g, 1.2, (-g.right - g.look * 0.4).Unit, 5 * p, p)
	end,
	Staff = function(g, p) -- ripples running out over the ward
		for i = 0, 2 do
			hang(g, "strands", facing(g, g.at + g.look * (0.8 - i * 0.4), i * 120), (1.7 + i * 0.7) * p, 330, 0.24)
		end
		lights(g, MOTE, Vector3.yAxis, 14 * p, 1)
	end,
	Book = function(g, p) -- the pages close up and their writing flares
		hang(g, "strands", level(g, g.at, 0), 2.6 * p, 200, 0.4)
		lights(g, MOTE, Vector3.yAxis, 20 * p, 0.8)
	end,
	Bow = function(g, p) -- the wind parts on the bow and carries the blow past on both sides
		for _, side in { 1, -1 } do
			hang(g, "strands", level(g, g.at, side * -60), 2.6 * p, 100, 0.4, (g.right * side - g.look * 0.6) * 12)
		end
		dust(g, 1, -g.look, 3 * p, 0.7)
	end,
}

local SOFT = { Staff = true, Book = true, Bow = true } -- magic and wind, no steel
local HEAVY = { Warhammer = true, Greatsword = true, Axe = true, Gauntlets = true }

-- An enemy's blow met this character's guard: "blockHit", "parry" or "guardBreak".
function Blocks.hit(id: string, root: BasePart, outcome: string, scale: number, mine: boolean)
	local kind = WeaponBlocks.kind(id)
	local g = guardOf(id, root, scale)
	if outcome == "guardBreak" then
		burst(id, g.at, nil, 3, 0.35, 0)
		sparks(g, -g.look, 20, 1.2)
		dust(g, 0, -g.look, 6, 1)
		Kit.play("heavy_hit", root)
		Kit.play("bass_boom", root, { volume = 0.5 })
		if mine then
			Feel.shake(0.45)
		end
		return
	end
	local parry = outcome == "parry"
	local show = HIT[kind]
	if show then
		show(g, if parry then 1.45 else 1)
	end
	if parry then
		burst(id, g.at, nil, 3.2, 0.3, 0)
		Kit.flash(g.at, g.color, 12)
	end
	local style = WeaponStyles.DATA[id]
	local legend = style ~= nil and style.tier == 10 -- no ringing steel on a legendary
	local role = if SOFT[kind]
		then (if kind == "Bow" then "whoosh_light" else "glow")
		elseif HEAVY[kind] or legend then "block_hit"
		else "blade_hit"
	Kit.play(role, root, { volume = 0.9, pitch = if parry then 1.2 else 0.95 })
	if parry then
		Kit.play(if SOFT[kind] then "sparkle" else "thin_swish", root, { volume = 0.9, pitch = 1.1 })
		Kit.play("bass_boom", root, { volume = 0.4, pitch = 1.3 })
	elseif HEAVY[kind] then
		Kit.play("bass_boom", root, { volume = 0.3, pitch = 1.1 })
	end
	if mine then
		Feel.shake(if parry then 0.3 elseif HEAVY[kind] then 0.22 else 0.15)
	end
end

-- The guard goes up.
function Blocks.raise(id: string, root: BasePart, scale: number)
	local kind = WeaponBlocks.kind(id)
	Kit.play(if SOFT[kind] and kind ~= "Bow" then "glow" else "cloth", root, { volume = 0.45, pitch = 1.15 })
	if kind == "Warhammer" then
		dust(guardOf(id, root, scale), 2, Vector3.yAxis, 4, 0.7)
		Kit.play("block_hit", root, { volume = 0.5, pitch = 0.7 })
	end
end

-- Goes once around its wielder, coming out of the book and going back into it: a page where the book has 3D ones, a
-- streak of its light elsewhere.
local ROUND = 1.3 -- seconds
local function page(id: string, root: BasePart, color: Color3)
	local leaf = Spirits.copy(id, 1.1)
	local tail = Kit.trail(root.Position, color, if leaf then 0.5 else 0.9, 0.28)
	local t, height = 0, math.random() * 1.6 - 0.4
	local step: RBXScriptConnection
	step = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local k = t / ROUND
		if k >= 1 or not root.Parent then
			step:Disconnect()
			Kit.dropTrail(tail)
			if leaf then
				leaf:Destroy()
			end
			return
		end
		local out = 1.2 + 1.6 * math.min(k * 5, (1 - k) * 5, 1)
		local turn = root.CFrame.Rotation * CFrame.Angles(0, k * math.pi * 2, 0)
		local at = root.Position + turn.LookVector * out + Vector3.new(0, height + math.sin(k * 9) * 0.25, 0)
		tail.Position = at
		if leaf then
			leaf:PivotTo(CFrame.lookAt(at, at + turn.LookVector) * CFrame.Angles(rad(8), 0, k * 5))
		end
	end)
end

-- Called every frame a guard is up; `turn` is how far a spinning weapon has turned (radians), `centre` its middle.
-- Returns when to call it again (os.clock()).
function Blocks.hold(id: string, root: BasePart, centre: CFrame, scale: number): number
	local kind, now = WeaponBlocks.kind(id), os.clock()
	local g = guardOf(id, root, scale)
	if kind == "Spear" then
		for half = 0, 1 do
			local frame = centre * CFrame.Angles(0, 0, math.pi * half)
			arc(id, "strands", function()
				return frame
			end, { radius = 4, sweep = rad(150), width = 0.16, head = 0.1, life = 0.26, grow = 0 })
		end
		Kit.play("whoosh_light", root, { volume = 0.3, pitch = 1.2 })
		return now + 0.2
	elseif kind == "Staff" then
		local spin, height = math.random() * 360, math.random() * 2.4 - 1.4
		arc(id, "strands", function()
			return level(g, root.Position + Vector3.new(0, height, 0), spin) * CFrame.Angles(rad(12), 0, 0)
		end, { radius = 2.7, sweep = rad(210), width = 0.2, head = 0.34, life = 0.75, grow = 0.04 })
		lights(g, MOTE, Vector3.yAxis, 1, 0.6)
		return now + 0.26
	elseif kind == "Book" then
		page(id, root, g.color)
		return now + ROUND / 5
	end
	return math.huge
end

return Blocks
