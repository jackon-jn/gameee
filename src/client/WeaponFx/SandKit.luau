--!strict
-- What moves on the Sun Spear: the sand that winds round its head, the sand that runs in the hourglass, the small sun
-- over it, the ring, the floating blade halves and the two ribbons. In the hand and on the back; cosmetic and local.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ribbon = require(ReplicatedStorage.Shared.Ribbon)
local WeaponGuard = require(ReplicatedStorage.Shared.WeaponGuard)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local SoulKit = require(script.Parent.SoulKit)

local SandKit = {}

SandKit.ID = "SunSpear"

local GOLD = Color3.fromRGB(255, 190, 92)
local HEAD = Vector3.new(0, 3.3, 0) -- the middle of what the sand winds round
local WAIST = 3.132 -- where the hourglass is narrow
local WIDE = 0.95 -- how far from the shaft it winds
local LAG = 0.22 -- studs the winding sand may stay behind
local TILT = math.rad(11) -- more, and the heap comes through the glass
local FLIP = 0.45 -- seconds in which the hourglass turns over
local IN, OUT = 0.35, 0.25 -- seconds for the winding sand to come and go

local GRAIN: Kit.Spec = { -- loose grains that fall off the head
	texture = Kit.T.dot,
	size = { 0.05, 0.08, 0.03 },
	life = { 0.45, 1.1 },
	speed = { 0.2, 1.1 },
	accel = Vector3.new(0, -5, 0),
	drag = 1.2,
	emission = 0.35,
	brightness = 1.6,
	shades = { 0.25, 0, -0.25 },
	alpha = { 0, 0, 0.2, 1 },
}
local STREAM: Kit.Spec = { -- the thread of sand through the waist
	texture = Kit.T.dot,
	size = { 0.045, 0.055 },
	life = { 0.16, 0.22 },
	speed = { 0.8, 1 },
	spread = 3,
	emission = 0.3,
	brightness = 1.6,
	alpha = { 0, 0 },
	zOffset = 0.25, -- the glass would hide it
	locked = true,
}

type Piece = { part: BasePart, weld: Weld, middle: Vector3, size: Vector3 }

local function box(root: BasePart, size: Vector3, at: Vector3, parent: Instance): Part
	local part, weld = Instance.new("Part"), Instance.new("Weld")
	part.Name, part.Size, part.Transparency = "Sand", size, 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.Massless = false, false, false, false, true
	part.CFrame = root.CFrame * CFrame.new(at)
	weld.Part0, weld.Part1, weld.C0, weld.Parent = root, part, CFrame.new(at), part
	part.Parent = parent
	return part
end

-- `model`: a Sun Spear made by WeaponModels.attach on `root`.
function SandKit.wear(model: Model, root: BasePart): SoulKit.Worn
	local function piece(name: string): Piece
		local part = model:FindFirstChild(name) :: BasePart
		return {
			part = part,
			weld = part:FindFirstChildOfClass("Weld") :: Weld,
			middle = part:GetAttribute("Middle") :: Vector3,
			size = part.Size,
		}
	end
	local glass, heap, pool, sun, ring = piece("Glass"), piece("Heap"), piece("Pool"), piece("Sun"), piece("Ring")
	local swirls = { piece("SwirlLow"), piece("SwirlHigh") }
	local halves = { piece("BladeRight"), piece("BladeLeft") }

	local air = box(root, Vector3.new(0.9, 2.3, 0.9), HEAD, model)
	local grains = Kit.emitter(GRAIN, GOLD, 1)
	grains.Rate, grains.Enabled, grains.Parent = 0, true, air
	local dust = Kit.emitter(GRAIN, GOLD, 1.3) -- once, over the whole staff, when it forms
	dust.Parent = box(root, Vector3.new(0.4, 8, 0.4), Vector3.new(0, 0.6, 0), model)
	local waist = Instance.new("Attachment")
	waist.CFrame = CFrame.new(0, WAIST - HEAD.Y + 0.03, 0) * CFrame.Angles(math.pi, 0, 0)
	waist.Parent = air
	local stream = Kit.emitter(STREAM, GOLD, 1)
	stream.Rate, stream.Enabled, stream.Parent = 60, true, waist
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = GOLD, 8, 0, false, sun.part

	local ribbons = {}
	for i, name in { "RibbonLong", "RibbonShort" } do
		local cloth = piece(name)
		local bones: { Bone } = {}
		for _, bone in cloth.part:GetChildren() do
			if bone:IsA("Bone") then
				table.insert(bones, bone)
			end
		end
		table.sort(bones, function(a, b)
			return a.Name < b.Name
		end)
		-- tied at the side: +X leads away from the staff
		local tied = CFrame.new(cloth.middle) * CFrame.Angles(0, if i == 1 then 0 else math.pi, 0)
		local ribbon = Ribbon.new(#bones, cloth.size.Y / (#bones - 1), root.CFrame * tied)
		ribbon.t = i * 2.3 -- the two never wave together
		table.insert(ribbons, { part = cloth.part, weld = cloth.weld, bones = bones, tied = tied, ribbon = ribbon })
	end

	local level, t, turn, peak, flip = 0, 0, 0, 0, FLIP
	local tilt, tilting, tight = Vector3.zero, Vector3.zero, 1
	local last, follow, speed = root.CFrame * HEAD, root.CFrame * HEAD, Vector3.zero

	return {
		step = function(dt, goal, power, pose)
			dt = math.clamp(dt, 1e-3, 0.1)
			t += dt
			local at = if pose then pose.at else root.CFrame
			local body: { WeaponGuard.Block } = if pose then pose.body else {}
			local head = at * HEAD
			local moved = head - last
			if moved.Magnitude > 8 then -- carried off
				moved, follow, speed = Vector3.zero, head, Vector3.zero
			end
			last = head
			local now = speed:Lerp(moved / dt, 1 - math.exp(-20 * dt))
			local push = (now - speed) / dt
			speed = now
			local fast = math.min(speed.Magnitude, 60)

			-- the sand round the head: it seems to climb, faster in a swing, and stays behind a little
			if level == 0 and goal > 0 then
				dust:Emit(70)
			end
			level = if goal > level then math.min(level + dt / IN, goal) else math.max(level - dt / OUT, goal)
			turn -= dt * (1.7 + 2.2 * power + 0.12 * fast)
			follow = follow:Lerp(head, 1 - math.exp(-9 * dt))
			local behind = at:VectorToObjectSpace(follow - head)
			if behind.Magnitude > LAG then
				behind = behind.Unit * LAG
			end
			-- it winds tighter where the body is near
			local room = WIDE
			for _, block in body do
				local p = block.cf:PointToObjectSpace(head)
				local out = p:Abs() - block.half
				room = math.min(room, out:Max(Vector3.zero).Magnitude)
			end
			tight += (math.max(room / WIDE, 0.35) - tight) * (1 - math.exp(-20 * dt))
			for i, swirl in swirls do
				local breath = tight * (1 + 0.04 * math.sin(t * 2.2 + i * 2))
				swirl.part.Size = swirl.size * Vector3.new(breath, 1, breath)
				swirl.weld.C0 = CFrame.new(behind * (0.6 + 0.4 * i))
					* CFrame.Angles(0, turn * (if i == 1 then 1 else 1.25), 0)
					* CFrame.new(swirl.middle)
				swirl.part.LocalTransparencyModifier = math.max(swirl.part.LocalTransparencyModifier, 1 - level)
			end
			grains.Rate = level * (14 + 20 * power + 2.2 * fast)

			-- the hourglass: it fills with every hit and turns over when the sand is spent
			peak = math.max(peak, power)
			if peak - power > 0.5 then
				peak, flip = power, 0
			end
			flip = math.min(flip + dt, FLIP)
			local k = flip / FLIP
			local over = CFrame.new(0, WAIST, 0)
				* CFrame.Angles(0, 0, math.pi * k * k * (3 - 2 * k))
				* CFrame.new(0, -WAIST, 0)
			if k >= 1 then
				over = CFrame.new()
			end
			-- its surface wants to lie flat, and swings when the staff is swung
			local up = at:VectorToObjectSpace(Vector3.new(0, 60, 0) + push * 0.5)
			local flat = Vector3.new(math.atan2(up.Z, math.abs(up.Y)), 0, -math.atan2(up.X, math.abs(up.Y)))
			if flat.Magnitude > TILT then
				flat = flat.Unit * TILT
			end
			tilting += ((flat - tilt) * 160 - tilting * 9) * math.min(dt, 1 / 30)
			tilt += tilting * math.min(dt, 1 / 30)
			if tilt.Magnitude > TILT then
				tilt = tilt.Unit * TILT
			end
			local lean = CFrame.Angles(tilt.X, 0, tilt.Z)
			local full = 0.62 + 0.36 * power + 0.02 * math.sin(t * 1.7)
			local narrow = 0.9 + 0.08 * full
			heap.part.Size = heap.size * Vector3.new(narrow, full, narrow)
			heap.weld.C0 = over * CFrame.new(heap.middle - Vector3.new(0, heap.size.Y * (1 - full) / 2, 0)) * lean
			local left = 1 - 0.55 * power
			pool.part.Size = pool.size * Vector3.new(0.5 + 0.5 * left, left, 0.5 + 0.5 * left)
			pool.weld.C0 = over * CFrame.new(pool.middle - Vector3.new(0, pool.size.Y * (1 - left) / 2, 0)) * lean
			glass.weld.C0 = over * CFrame.new(glass.middle)
			stream.Enabled = k >= 1 and glass.part.LocalTransparencyModifier < 0.5

			sun.part.Size = sun.size * (0.94 + 0.05 * math.sin(t * 2.6) + 0.1 * power)
			sun.weld.C0 = CFrame.new(sun.middle + Vector3.new(0, 0.02 * math.sin(t * 1.6), 0))
			light.Brightness = level * (0.7 + 0.8 * power)
			ring.weld.C0 = CFrame.new(ring.middle) * CFrame.Angles(0, t * (0.8 + 2 * power), 0)
			for i, half in halves do
				local side = if i == 1 then 1 else -1
				local float = 0.022 * math.sin(t * 1.9 + i * 1.8)
				half.weld.C0 = CFrame.new(half.middle + Vector3.new(side * (0.012 + 0.06 * power), float, 0))
			end

			for _, one in ribbons do
				Ribbon.step(one.ribbon, dt, at * one.tied, body)
				local base = at * one.weld.C0
				for i, frame in Ribbon.frames(one.ribbon) do
					local bone = one.bones[i]
					bone.Transform = (base * bone.CFrame):Inverse() * frame * CFrame.Angles(0, math.pi, 0)
				end
			end
		end,
		drop = function() end, -- it goes with the staff
	}
end

return SandKit
