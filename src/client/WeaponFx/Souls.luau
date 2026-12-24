--!strict
-- The souls of the soul sword: the lost ones that gather in the hand and become the sword, those it takes from whom it
-- strikes, and the soul a full blade throws out of a body, drinks from and pulls back in. A spirit is smoke
-- (SoulKit.wisp), never a solid model; `fly` is a smaller one: a point of light with a long soft tail.
-- The blade itself (forming, burning) is moved by Systems/Combat/Look. Cosmetic and local.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Client = script.Parent.Parent
local Feel = require(Client.Feel)
local ViewAngle = require(Client.ViewAngle)
local Kit = require(Client.FireballFx.Kit)
local Cinema = require(script.Parent.Cinema)
local SoulKit = require(script.Parent.SoulKit)
local Strokes = require(script.Parent.Strokes)

local Souls = {}

local amount = Strokes.amount
local rad = math.rad
local UP = Vector3.yAxis
local SWEEP_DOWN = 1.42 -- seconds into the first drawing at which the blade is swept down (StyleClips, `summon`)

local HEAD: Kit.Spec = { -- the bright point of a soul
	texture = Kit.T.dot,
	size = { 0.62, 0.3, 0 },
	life = { 0.16, 0.26 },
	speed = { 0, 0.4 },
	spread = 180,
	emission = 0.7,
	brightness = 2.4,
	shades = { 0.55, 0.1 },
}
local MOTE: Kit.Spec = { -- the light it sheds
	texture = Kit.T.dot,
	size = { 0, 0.26, 0.14, 0 },
	life = { 0.45, 1 },
	speed = { 2, 9 },
	spread = 180,
	drag = 2.5,
	accel = Vector3.new(0, 3, 0),
	emission = 0.8,
	brightness = 2.4,
}
local MIST: Kit.Spec = {
	texture = Kit.T.smoke,
	size = { 0.8, 2.4, 3 },
	life = { 0.4, 0.8 },
	speed = { 5, 13 },
	spread = 60,
	drag = 4,
	rot = { 0, 360 },
	rotSpeed = { -50, 50 },
	emission = 0.7,
	brightness = 1.2,
	alpha = { 0.72, 0.86, 1 },
}

-- One soul along `path` (0..1 over `seconds`); `done` runs where it ends.
local function fly(color: Color3, width: number, seconds: number, path: (number) -> Vector3, done: ((Vector3) -> ())?)
	local at = path(0)
	local tail = Kit.trail(at, color, width, 0.34)
	local head = Kit.stream(HEAD, CFrame.new(at), color, width, 60)
	local t = 0
	local step: RBXScriptConnection
	step = RunService.PreRender:Connect(function(dt)
		t += dt
		local k = math.min(t / seconds, 1)
		at = path(k)
		tail.Position = at
		head.attachment.WorldPosition = at
		if k >= 1 then
			step:Disconnect()
			Kit.finish(head)
			Kit.dropTrail(tail)
			if done then
				done(at)
			end
		end
	end)
end

-- A bent way from `from` to a place that may move.
local function bend(from: Vector3, to: () -> Vector3, bow: Vector3): (number) -> Vector3
	return function(k)
		local goal = to()
		local over = (from + goal) / 2 + bow
		return from:Lerp(over, k):Lerp(over:Lerp(goal, k), k)
	end
end

-- A place on the blade, `share` of the way from the guard to the point.
local function on(handle: CFrame, reach: number, share: number): Vector3
	return handle * Vector3.new(0, 0.7 + (reach - 0.7) * share, 0)
end

-- A ring of light running out over the ground under `at`.
local function ring(id: string, at: Vector3, radius: number, life: number)
	Strokes.ring(id, CFrame.lookAlong(Kit.ground(at) + Vector3.new(0, 0.4, 0), UP, Vector3.zAxis), radius, life, 0)
end

-- The first drawing: lost souls rise out of the ground, circle the wielder and rush into the open hand, where the sword
-- forms out of them; then it is swept down.
function Souls.reveal(char: Model, id: string, handle: BasePart, scale: number)
	local style = WeaponStyles.DATA[id]
	local glow, soft = style.glow, style.deep:Lerp(style.glow, 0.55)
	local function alive(): boolean
		return char.Parent ~= nil and handle.Parent ~= nil
	end
	ring(id, char:GetPivot().Position, 5, 0.8)
	local count = amount(10, scale)
	for i = 1, count do
		local late = i / count
		task.delay(0.22 * late, function()
			if not alive() then
				return
			end
			local start, far, tall = i * 2.4, 5.5 + math.random() * 2.5, 1 + math.random() * 4
			-- the first ones land in the palm, the last ones run along the blade that is there by then
			local share = math.max(late * 1.5 - 0.6, -0.1)
			local big = i % 2 == 0
			local size = if big then 0.75 + 0.35 * math.random() else 0.5 + 0.35 * math.random()
			local function path(k: number): Vector3
				local turn = start + k * math.pi * 1.5
				local out = far * (1 - 0.3 * k)
				local circle = char:GetPivot().Position
					+ Vector3.new(
						math.cos(turn) * out,
						-3.5 + (tall + 1.5) * math.min(k * 1.8, 1),
						math.sin(turn) * out
					)
				local into = math.clamp((k - 0.45) / 0.55, 0, 1) ^ 2
				return circle:Lerp(on(handle.CFrame, style.reach, share), into)
			end
			local function land(at: Vector3)
				Kit.burst(MOTE, CFrame.new(at), glow, 0.8, 4)
			end
			local color, seconds = if i % 3 == 0 then soft else glow, 0.5 + 0.35 * late
			if big then
				SoulKit.wisp(color, size, seconds, path, land)
			else
				fly(color, size, seconds, path, land)
			end
		end)
	end
	task.delay(SWEEP_DOWN, function()
		if not alive() then
			return
		end
		local at = char:GetPivot().Position
		ring(id, at, 9, 0.7)
		local floor = CFrame.new(Kit.ground(at) + Vector3.new(0, 0.5, 0))
		for i = 1, 6 do
			local out = floor * CFrame.Angles(0, i / 6 * math.pi * 2, 0) * CFrame.new(0, 0, -2)
			Kit.burst(MIST, out * CFrame.Angles(rad(-75), 0, 0), soft, 1, 2)
		end
		Kit.burst(MOTE, CFrame.new(on(handle.CFrame, style.reach, 0.5)), glow, 1.2, amount(26, scale))
		Kit.flash(on(handle.CFrame, style.reach, 0.5), glow, 9)
		Cinema.lens(char, 2, 0.06, 4)
		Feel.shake(0.3, at, 40)
	end)
end

-- Every later drawing: the light along the blade wakes as it comes off the back.
function Souls.draw(_char: Model, id: string, handle: BasePart, scale: number)
	local style = WeaponStyles.DATA[id]
	for i = 1, 3 do
		task.delay(0.08 * i, function()
			if handle.Parent then
				Kit.burst(MOTE, CFrame.new(on(handle.CFrame, style.reach, i / 3)), style.glow, 0.7, amount(4, scale))
			end
		end)
	end
end

-- A struck enemy's soul leaves its body and goes into the blade.
function Souls.take(id: string, from: Vector3, handle: BasePart, share: number)
	local style = WeaponStyles.DATA[id]
	local side = (from - handle.Position):Cross(UP)
	local bow = (if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis) * (math.random() - 0.5) * 6
	SoulKit.wisp(
		SoulKit.TEAL,
		if ViewAngle.first() then 0.3 else 0.62, -- it flies right at the eye there
		0.44,
		bend(from, function()
			return on(handle.CFrame, style.reach, share)
		end, bow + Vector3.new(0, 2.2, 0)),
		function(at)
			Kit.burst(MOTE, CFrame.new(at), style.glow, 0.6, 4)
		end
	)
end

type Shade = {
	part: BasePart,
	mesh: SpecialMesh?,
	size: Vector3,
	source: BasePart,
	frame: CFrame,
	order: number,
}

-- What the player sees of a target: creatures are drawn by the client, apart from the model that takes the damage.
function Souls.bodyOf(target: Model): Model
	local link = target:FindFirstChild("ClientBody")
	local body = if link and link:IsA("ObjectValue") then link.Value else nil
	return if body and body:IsA("Model") and body.Parent then body else target
end

local function middleOf(body: Model): Vector3
	return if body:FindFirstChildOfClass("Humanoid") then body:GetPivot().Position else body:GetBoundingBox().Position
end

-- A see-through copy of a body, each part with how far it is from the chest (`order`, 0..1).
local function shadesOf(target: Model, middle: Vector3, build: number, color: Color3, into: Instance): { Shade }
	local list: { Shade } = {}
	for _, source in target:GetDescendants() do
		if #list >= 30 then
			break
		end
		if not source:IsA("BasePart") or source.Transparency > 0.9 or source:FindFirstAncestorOfClass("Tool") then
			continue
		end
		local part = source:Clone()
		if not part then
			continue -- not Archivable
		end
		local mesh: SpecialMesh? = nil
		for _, child in part:GetChildren() do
			if child:IsA("SpecialMesh") then
				child.TextureId = ""
				mesh = child
			else
				child:Destroy()
			end
		end
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
		part.Name = "Soul"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material, part.Color, part.Transparency = Enum.Material.Neon, color, 1 -- ForceField shows only the edges of a box
		part.Parent = into
		table.insert(list, {
			part = part,
			mesh = mesh,
			size = if mesh and mesh.MeshType == Enum.MeshType.FileMesh then mesh.Scale else part.Size,
			source = source,
			frame = source.CFrame,
			order = math.min((source.Position - middle).Magnitude / (3.5 * build), 1),
		})
	end
	return list
end

-- Shares of the time from the stab to the cut (Shared.StyleMoves, `drain`): the blade starts to come out, and the soul is
-- back in its body, which is when the second blow lands.
Souls.RIP, Souls.HOME = 0.744, 0.82
local THROW = 0.09 -- the soul is out by then
local MOST = 3 -- souls thrown out at once
local drained = 0

-- How far out a soul is (0..1, a little more when it is thrown).
local function thrown(k: number): number
	if k <= 0 then
		return 0
	elseif k < Souls.RIP then
		local a = math.min(k / THROW, 1) - 1
		return 1 + 2.7 * a ^ 3 + 1.7 * a ^ 2
	end
	return 1 - math.min((k - Souls.RIP) / (Souls.HOME - Souls.RIP), 1) ^ 2
end

-- The full blade goes into `target`: its soul is thrown out of its back and hangs there while the blade drinks from it.
-- Roots of shadow hold the body, smoke is torn out of its face, it darkens, and the strands beat faster and faster.
-- When the blade is torn free the soul is dragged back into the body. `seconds`: from the stab to the cut.
function Souls.drain(target: Model, handle: BasePart, id: string, scale: number, seconds: number)
	local style = WeaponStyles.DATA[id]
	local body = Souls.bodyOf(target)
	local middle = middleOf(body)
	if drained >= MOST then
		return
	end
	drained += 1
	local near = ViewAngle.first()
	local build = math.clamp(body:GetExtentsSize().Y / 5.5, 1, 3) -- a giant's soul is thrown as far as its own size asks
	local size = (if near then 0.6 else 1) * math.sqrt(build) -- before the eye everything is smaller
	local holder = handle:FindFirstAncestorOfClass("Model")
	local flat = (middle - (if holder then holder:GetPivot().Position else handle.Position)) * Vector3.new(1, 0, 1)
	local away = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
	local behind = CFrame.lookAlong(middle, away) * CFrame.Angles(rad(-90), 0, 0) -- up is the way of the blow

	local ghost = Instance.new("Model")
	ghost.Name = "SoulGhost"
	local rim = Instance.new("Highlight") -- one thin outline round the whole soul, seen past the body before it
	rim.FillColor, rim.OutlineColor = SoulKit.TEAL, SoulKit.GLOW
	rim.FillTransparency, rim.OutlineTransparency = 1, 1
	rim.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	rim.Parent = ghost
	ghost.Parent = Kit.folder()
	local shades = shadesOf(body, middle, build, SoulKit.TEAL, ghost)
	-- its biggest parts are dressed in smoke, so that it reads as a wisp and not as a second body
	local dressed = table.clone(shades)
	table.sort(dressed, function(a, b)
		return a.part.Size.Magnitude > b.part.Size.Magnitude
	end)
	local cloths: { { shade: Shade, unit: Kit.Unit } } = {}
	for i = 1, math.min(#dressed, if near then 2 else 4) do
		local shade = dressed[i]
		table.insert(cloths, {
			shade = shade,
			unit = Kit.stream(SoulKit.WISP, shade.frame, SoulKit.TEAL, 0.9 * size, amount(14, scale)),
		})
	end
	local function undress()
		for _, cloth in cloths do
			Kit.finish(cloth.unit)
		end
		table.clear(cloths)
	end
	local husk = Instance.new("Highlight") -- the body darkens while its soul is out
	husk.Adornee = body
	husk.FillColor, husk.OutlineColor = SoulKit.INK, SoulKit.GLOW
	husk.FillTransparency, husk.OutlineTransparency = 1, 1
	husk.DepthMode = Enum.HighlightDepthMode.Occluded
	husk.Parent = Kit.folder()

	local head = body:FindFirstChild("Head", true)
	local function face(): Vector3
		return if head and head:IsA("BasePart") then head.Position else middle + UP * 1.5
	end
	local thread = SoulKit.strands(3) -- from the body to its soul
	local drink = SoulKit.strands(if near then 3 else 5) -- from the soul into the blade
	local roots = SoulKit.roots(function()
		return middle
	end, Kit.ground(middle), 2)
	local shroud = Kit.stream(SoulKit.WISP, CFrame.new(middle), SoulKit.TEAL, 1.7 * size, amount(34, scale))
	local breath = Kit.stream(
		SoulKit.BREATH,
		CFrame.lookAlong(face(), -away + UP * 0.9) * CFrame.Angles(rad(-90), 0, 0),
		SoulKit.TEAL,
		0.8 * size,
		amount(16, scale)
	)

	-- the blow goes right through the body
	Strokes.stab(id, middle, away, 9, 1.8, 0.06, 0.34, 0)
	Kit.burst(SoulKit.STAR, CFrame.new(middle), SoulKit.GLOW, 1.1 * size, 1)
	Kit.burst(SoulKit.PUFF, CFrame.new(middle), SoulKit.DEEP, 0.7 * size, amount(4, scale))
	Kit.burst(SoulKit.INKBURST, behind, SoulKit.INK, size, amount(12, scale))
	Kit.burst(SoulKit.LINES, behind, SoulKit.GLOW, size, amount(12, scale))
	Kit.burst(SoulKit.ENERGY, CFrame.new(middle), SoulKit.TEAL, size, amount(4, scale))
	Kit.flash(middle, SoulKit.GLOW, 9)
	Feel.shake(0.35, middle, 40)

	-- up and over the shoulder: straight behind, the body would hide it from the one who fights
	local far, tall = (if near then 4 else 5.5) * math.min(build, 1.6), (if near then 1.2 else 3.6) * build
	local back = UP:Cross(away) -- turning about it leans the soul away from the blade
	local heart = middle
	local t, home, beat, sip = 0, false, 0, 0
	local step: RBXScriptConnection
	local function stop()
		step:Disconnect()
		drained -= 1
		undress()
		if not home then
			Kit.finish(shroud)
			Kit.finish(breath)
		end
		thread.drop()
		drink.drop()
		roots.drop()
		husk:Destroy()
		ghost:Destroy()
	end
	local function strike(at: Vector3, big: number)
		Kit.burst(SoulKit.STAR, CFrame.new(at), SoulKit.GLOW, 1.3 * big * size, 1)
		Kit.burst(SoulKit.PUFF, CFrame.new(at), SoulKit.DEEP, 0.9 * big * size, amount(6, scale))
		Kit.burst(SoulKit.LINES, behind.Rotation + at, SoulKit.GLOW, 1.3 * big * size, amount(18, scale))
		Kit.burst(SoulKit.INKBURST, behind.Rotation + at, SoulKit.INK, 1.3 * big * size, amount(14, scale))
		Kit.burst(SoulKit.ENERGY, CFrame.new(at), SoulKit.TEAL, 1.1 * big * size, amount(4, scale))
		Kit.flash(at, SoulKit.GLOW, 12 * big)
		ring(id, at, 7 * big, 0.45)
	end
	step = RunService.PreRender:Connect(function(dt)
		t += dt
		local k = t / seconds
		if not handle.Parent then
			stop()
			return
		end
		if body.Parent then
			middle = middleOf(body)
		end
		if k >= 1 then -- the last cut
			strike(middle, 1)
			Kit.burst(SoulKit.PUFF, CFrame.new(middle), SoulKit.TEAL, 1.2 * size, amount(8, scale))
			Feel.shake(0.4, middle, 40)
			stop()
			return
		end
		if k >= Souls.HOME and not home then -- the soul strikes its own body
			home = true
			undress()
			Kit.finish(shroud)
			Kit.finish(breath)
			strike(middle, 1.25)
			Strokes.burst(id, middle, CFrame.lookAlong(middle, away), if near then 3 else 5, 0.32, 0)
			Feel.shake(0.55, middle, 40)
			if holder then
				Cinema.lens(holder, 3, 0.05, 5)
			end
		end
		local drain = math.clamp((k - THROW) / (Souls.RIP - THROW), 0, 1) -- how much of it is drunk
		local center, lean = middle, CFrame.identity
		for i, shade in shades do
			if shade.source:IsDescendantOf(workspace) then
				shade.frame = shade.source.CFrame
			end
			-- the limbs come after the chest, out and back
			local out = thrown(k - 0.02 * shade.order)
			local held = math.clamp(out, 0, 1)
			local shiver = math.sin(t * 60 + i * 2) * (0.04 + 0.1 * drain) * held
			local turn = CFrame.fromAxisAngle(back, rad(32) * out)
			local spot = middle + away * far * out + UP * (tall * out + 0.25 * math.sin(t * 3) * held)
			spot += Vector3.new(shiver, 0, -shiver)
			if shade.order < 0.35 then
				center, lean = spot, turn
			end
			local grow = 1 + (if near then 0 else 0.15) * held
			if shade.mesh and shade.mesh.MeshType == Enum.MeshType.FileMesh then
				shade.mesh.Scale = shade.size * grow
			else
				shade.part.Size = shade.size * grow
			end
			local place = shade.frame - middle
			shade.part.CFrame = CFrame.new(spot) * turn * (place.Rotation + place.Position * grow)
			-- hardly there: the smoke round it is what one sees; below the chest it is all smoke
			local seen = math.min(t / 0.06, 1) * (1 - math.clamp((k - Souls.HOME) / 0.06, 0, 1))
			shade.part.Transparency = 1
				- seen * (0.3 / build) * (1 - math.clamp(-place.Position.Y / (1.2 * build), 0, 1))
		end
		local seen = math.min(t / 0.06, 1) * (1 - math.clamp((k - Souls.HOME) / 0.06, 0, 1))
		rim.OutlineTransparency = 1 - 0.45 * seen
		heart = center + lean.UpVector * 0.5
		if not home then
			shroud.attachment.WorldPosition = heart - lean.UpVector * (0.9 + 0.9 * math.sin(t * 23))
			breath.attachment.WorldPosition = face()
			for _, cloth in cloths do
				cloth.unit.attachment.WorldPosition = cloth.shade.part.Position
			end
		end

		local slack = math.clamp((k - Souls.RIP + 0.05) / 0.04, 0, 1) -- the strands go slack a moment before the rip
		local tight = if home then 0 else math.min(t / 0.25, 1) * (1 - 0.7 * slack)
		thread.step(middle, heart, 0.55 * tight * size, t)
		local mouth = on(handle.CFrame, style.reach, 0.12)
		drink.step(heart, mouth, (0.45 + 0.5 * drain) * tight * size, t)
		roots.step(dt, if k < 0.94 then 1 else 0, drain)
		beat += dt
		local pulse = math.max(1 - beat / 0.3, 0)
		husk.FillTransparency = 1 - 0.7 * drain * (1 - 0.6 * pulse)
		husk.OutlineTransparency = 1
			- math.min(t / 0.1, 1) * (0.35 + 0.65 * pulse) * (1 - math.clamp((k - 0.9) / 0.1, 0, 1))
		if home or k > Souls.RIP - 0.05 then
			return
		end
		if beat > 0.5 - 0.22 * drain then -- a heartbeat, quicker towards the end
			beat = 0
			Kit.burst(SoulKit.ENERGY, CFrame.new(middle), SoulKit.TEAL, (0.8 + 0.5 * drain) * size, amount(3, scale))
			Kit.burst(SoulKit.PUFF, CFrame.new(heart), SoulKit.DEEP, 0.5 * size, amount(3, scale))
			Kit.burst(SoulKit.SPECK, CFrame.new(heart), SoulKit.FLECK, size, amount(10, scale))
			Feel.shake(0.08 + 0.14 * drain, middle, 30)
		end
		sip += dt
		if sip > 0.17 then -- shreds of it are swallowed by the blade
			sip = 0
			local bow = back * (math.random() - 0.5) * 9 + UP * (1 + 2.5 * math.random())
			local share = 0.1 + 0.35 * math.random()
			SoulKit.wisp(
				SoulKit.TEAL,
				0.55 * size,
				0.42,
				bend(heart, function()
					return on(handle.CFrame, style.reach, share)
				end, bow),
				function(at)
					Kit.burst(SoulKit.SPECK, CFrame.new(at), SoulKit.GLOW, 0.6 * size, 3)
				end
			)
		end
	end)
end

return Souls
