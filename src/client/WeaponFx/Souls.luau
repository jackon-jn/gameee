--!strict
-- The soul light of the soul sword: the soul drawn from the chest that becomes the sword, the souls it takes from those
-- it strikes, the soul torn out of them by a full blade, the huge blade that follows, and the way home when the sword is put away.
-- A soul is a point of light with a long soft tail; `fly` moves one, everything here is made of those.
-- The blade itself (forming, filling, growing) is moved by Systems/Combat/Look. Cosmetic and local.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Client = script.Parent.Parent
local Feel = require(Client.Feel)
local ViewAngle = require(Client.ViewAngle)
local Kit = require(Client.FireballFx.Kit)
local Cinema = require(script.Parent.Cinema)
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

local function chest(char: Model): Vector3
	local torso = char:FindFirstChild("Torso")
	return if torso and torso:IsA("BasePart")
		then torso.Position + torso.CFrame.LookVector * 0.5 + Vector3.new(0, 0.3, 0)
		else char:GetPivot().Position
end

local function around(size: number): Vector3
	return Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 2 * size
end

-- A place on the blade, `share` of the way from the guard to the point.
local function on(handle: CFrame, reach: number, share: number): Vector3
	return handle * Vector3.new(0, 0.7 + (reach - 0.7) * share, 0)
end

-- A ring of light running out over the ground under `at`.
local function ring(id: string, at: Vector3, radius: number, life: number)
	local frame = CFrame.lookAt(Kit.ground(at) + Vector3.new(0, 0.4, 0), at + UP * 100, Vector3.zAxis)
	for i = 0, 1 do
		Strokes.arc(id, if i == 0 then "body" else "strands", function()
			return frame
		end, {
			radius = radius * (0.8 + 0.15 * i),
			sweep = rad(340),
			width = 0.26,
			head = 0.16,
			life = life,
			delay = i * 0.04,
			tilt = CFrame.Angles(0, 0, math.pi * i),
			grow = 0.35,
		})
	end
end

-- The first drawing: the soul is pulled out of the chest, others rise out of the ground and circle the wielder, all of
-- them rush into the sword, and it is swept down.
function Souls.reveal(char: Model, id: string, handle: BasePart, scale: number)
	local style = WeaponStyles.DATA[id]
	local glow, soft = style.glow, style.deep:Lerp(style.glow, 0.55)
	local function alive(): boolean
		return char.Parent ~= nil and handle.Parent ~= nil
	end
	local function hand(): Vector3
		return handle.Position
	end
	ring(id, char:GetPivot().Position, 5, 0.8)
	local count = amount(9, scale)
	for i = 1, count do
		task.delay(0.1 + 0.3 * i / count, function()
			if not alive() then
				return
			end
			local start, far, tall = i / count * math.pi * 2, 5.5 + math.random() * 2.5, 1 + math.random() * 4.5
			local share = 0.15 + 0.8 * i / count
			local seconds = SWEEP_DOWN - 0.35 - 0.3 * i / count + 0.18 * math.random()
			fly(if i % 3 == 0 then soft else glow, 0.5 + 0.35 * math.random(), seconds, function(k)
				local turn = start + k * math.pi * 2.6
				local out = far * (1 - 0.25 * k)
				local circle = char:GetPivot().Position
					+ Vector3.new(math.cos(turn) * out, -3 + (tall + 1) * math.min(k * 2, 1), math.sin(turn) * out)
				local into = math.clamp((k - 0.72) / 0.28, 0, 1) ^ 2
				return circle:Lerp(on(handle.CFrame, style.reach, share), into)
			end, function(at)
				Kit.burst(MOTE, CFrame.new(at), glow, 0.8, 2)
			end)
		end)
	end
	task.delay(0.26, function() -- the hand closes on the heart
		if alive() then
			Kit.burst(MOTE, CFrame.new(chest(char)), glow, 1, amount(12, scale))
		end
	end)
	for i = 1, 4 do -- the soul comes out with it
		task.delay(0.42 + i * 0.07, function()
			if alive() then
				fly(glow, 0.8, 0.42, bend(chest(char), hand, around(1.2)))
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

-- Every later drawing: a few lights run from the chest into the blade.
function Souls.draw(char: Model, id: string, handle: BasePart, scale: number)
	local style = WeaponStyles.DATA[id]
	for i = 1, amount(4, scale) do
		fly(
			style.glow,
			0.45,
			0.2 + 0.03 * i,
			bend(chest(char), function()
				return on(handle.CFrame, style.reach, i / 4)
			end, around(1.4))
		)
	end
	Kit.burst(MOTE, CFrame.new(chest(char)), style.glow, 0.7, amount(6, scale))
end

-- The sword breaks into light that goes back into the chest.
function Souls.home(char: Model, id: string, seat: CFrame, scale: number)
	local style = WeaponStyles.DATA[id]
	local count = amount(7, scale)
	for i = 1, count do
		local share = 1 - (i - 1) / count -- the point goes first
		task.delay(0.035 * i, function()
			if not char.Parent then
				return
			end
			local from = on(char:GetPivot() * seat, style.reach, share)
			Kit.burst(MOTE, CFrame.new(from), style.glow, 0.6, 2)
			fly(
				style.glow,
				0.5,
				0.36,
				bend(from, function()
					return chest(char)
				end, around(1.3)),
				if i == count
					then function(at)
						Kit.burst(MOTE, CFrame.new(at), style.glow, 0.7, amount(8, scale))
					end
					else nil
			)
		end)
	end
end

-- A struck enemy's soul leaves its body and goes into the blade.
function Souls.take(id: string, from: Vector3, handle: BasePart, share: number)
	local style = WeaponStyles.DATA[id]
	local side = (from - handle.Position):Cross(UP)
	local bow = (if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis) * (math.random() - 0.5) * 6
	fly(
		style.glow,
		0.75,
		0.4,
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
	face: Decal?,
	size: Vector3,
	source: BasePart,
	frame: CFrame,
	order: number,
	grow: Vector3,
}

-- What the player sees of a target: creatures are drawn by the client, apart from the model that takes the damage.
local function bodyOf(target: Model): Model
	local link = target:FindFirstChild("ClientBody")
	local body = if link and link:IsA("ObjectValue") then link.Value else nil
	return if body and body:IsA("Model") and body.Parent then body else target
end

local function middleOf(body: Model): Vector3
	return if body:FindFirstChildOfClass("Humanoid") then body:GetPivot().Position else body:GetBoundingBox().Position
end

-- A see-through copy of a body, each part with how far it is from the chest (`order`, 0..1).
local function shadesOf(target: Model, middle: Vector3, color: Color3, into: Instance): { Shade }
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
		local face: Decal? = nil
		for _, child in part:GetChildren() do
			if child:IsA("SpecialMesh") then
				child.TextureId = ""
				mesh = child
			elseif child:IsA("Decal") and child.Name == "face" then
				face = child
				child.Color3, child.Transparency = Color3.new(1, 1, 1), 1
			else
				child:Destroy()
			end
		end
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
		part.Name = "Soul"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material, part.Color, part.Transparency = Enum.Material.SmoothPlastic, color, 1
		part.Parent = into
		table.insert(list, {
			part = part,
			mesh = mesh,
			face = face,
			size = if mesh and mesh.MeshType == Enum.MeshType.FileMesh then mesh.Scale else part.Size,
			source = source,
			frame = source.CFrame,
			order = math.min((source.Position - middle).Magnitude / 3.5, 1),
			grow = if source.Size.Y > 1.5 then Vector3.new(1.2, 1.5, 1.2) else Vector3.one * 1.3, -- limbs stretch
		})
	end
	return list
end

Souls.RIP = 0.57 -- share of the drain at which the blade is pulled back (Shared.StyleMoves, `drain`)
local MOST = 3 -- souls torn out at once
local drained = 0

-- The full blade is in `target`: a glowing copy of it is dragged out of the body along the blade, trembles there, and
-- when the blade is pulled back it tears free and goes into the blade part by part. `seconds`: from the stab to the cut.
function Souls.drain(target: Model, handle: BasePart, id: string, scale: number, seconds: number)
	local style = WeaponStyles.DATA[id]
	local body = bodyOf(target)
	local middle = middleOf(body)
	if drained >= MOST then
		return
	end
	drained += 1
	local near = ViewAngle.first() -- the soul stands right before the eyes: slimmer, lower and clearer there
	local ghost = Instance.new("Model")
	ghost.Name = "SoulGhost"
	local rim = Instance.new("Highlight") -- one clean outline round the whole soul
	rim.FillColor, rim.OutlineColor = style.glow, style.glow:Lerp(Color3.new(1, 1, 1), 0.6)
	rim.FillTransparency, rim.OutlineTransparency = 1, 1
	rim.DepthMode = if near then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
	rim.Parent = ghost
	ghost.Parent = Kit.folder()
	local shades = shadesOf(body, middle, style.glow, ghost)
	local function blade(): Vector3
		return on(handle.CFrame, style.reach, 0.6)
	end
	-- the stream from the body into the blade
	local anchor = Kit.part("SoulStream")
	anchor.Transparency = 1
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = anchor, anchor
	local stream = Instance.new("Beam")
	stream.Attachment0, stream.Attachment1, stream.FaceCamera = from, to, true
	stream.Texture, stream.TextureMode = Kit.T.ray, Enum.TextureMode.Static
	stream.TextureLength, stream.TextureSpeed = 3, 3
	stream.LightEmission, stream.LightInfluence, stream.Brightness = 0.6, 0, 2
	stream.Color = ColorSequence.new(style.glow, style.deep:Lerp(style.glow, 0.6))
	stream.Parent = anchor
	anchor.Parent = Kit.folder()
	local mist = Kit.stream(MIST, CFrame.new(middle), style.glow, if near then 0.5 else 0.9, amount(24, scale))

	local wider = if near then Vector3.new(1, 1, 1) else Vector3.new(1.2, 1, 1.2)
	local solid = if near then 0.4 else 0.55
	local t, torn, way = 0, false, Vector3.zero
	local step: RBXScriptConnection
	step = RunService.PreRender:Connect(function(dt)
		t += dt
		local k = t / seconds
		if k >= 1 or not handle.Parent then
			step:Disconnect()
			drained -= 1
			if not torn then
				Kit.finish(mist)
			end
			anchor:Destroy()
			ghost:Destroy()
			return
		end
		local goal = blade()
		if k < Souls.RIP then
			if body.Parent then
				middle = middleOf(body)
			end
			local flat = (handle.Position - middle) * Vector3.new(1, 0, 1)
			way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
		elseif not torn then
			torn = true
			Kit.finish(mist)
			Kit.burst(MOTE, CFrame.new(middle + way + UP * 2), style.glow, 1.2, amount(18, scale))
			Kit.flash(middle + way + UP * 2, style.glow, 10)
			for i = 1, amount(6, scale) do
				task.delay(seconds * 0.05 * i, function()
					if handle.Parent then
						fly(
							style.glow,
							0.8,
							seconds * 0.3,
							bend(middle + way + UP * 2 + around(1.2), blade, around(2)),
							function(at)
								Kit.burst(MOTE, CFrame.new(at), style.glow, 0.7, 3)
							end
						)
					end
				end)
			end
		end
		local out = 1 - (1 - math.min(k / Souls.RIP, 1)) ^ 2
		for i, shade in shades do
			if k < Souls.RIP and shade.source:IsDescendantOf(workspace) then
				shade.frame = shade.source.CFrame
			end
			local shiver = math.sin(t * 60 + i * 2) * 0.07 * out
			local spot = shade.frame.Position - middle
			-- the higher a part, the further it is pulled up: the feet stay in the body, the head is far above it
			local rise = math.clamp(1.6 + 0.55 * spot.Y, 0, 6) * (if near then 0.6 else 1)
			local at = middle + spot * Vector3.new(1, 1, 1):Lerp(wider, out) + way * out
			at += Vector3.new(shiver, rise * out, -shiver)
			local gone = math.clamp((k - Souls.RIP - 0.14 * shade.order) / 0.28, 0, 1) ^ 1.6
			local size = shade.size * Vector3.new(1, 1, 1):Lerp(if near then wider else shade.grow, out)
			size *= 1 - 0.97 * math.min(2.4 * gone ^ 0.6, 1) -- a torn part is a spark long before it reaches the blade
			if shade.mesh and shade.mesh.MeshType == Enum.MeshType.FileMesh then
				shade.mesh.Scale = size
			else
				shade.part.Size = size
			end
			shade.part.CFrame = CFrame.new(at:Lerp(goal, gone))
				* shade.frame.Rotation
				* CFrame.Angles(gone * 3, gone * 2, 0)
			-- it thins out towards the feet
			local seen = if gone >= 1 then 0 else math.min(t / 0.12, 1) * math.clamp(0.75 + 0.22 * spot.Y, 0.3, 1)
			shade.part.Transparency = 1 - solid * seen
			if shade.face then
				shade.face.Transparency = 1 - 0.8 * seen
			end
		end
		local seen = math.min(t / 0.12, 1) * math.clamp((1 - k) / 0.15, 0, 1)
		rim.FillTransparency, rim.OutlineTransparency = 1 - (if near then 0.15 else 0.35) * seen, 1 - seen
		if not torn then
			mist.attachment.WorldPosition = middle + way * out + UP * 1.5 * out
		end
		from.WorldPosition, to.WorldPosition = middle + way * out + UP * 2 * out, goal
		local wide = 1.6 * out * math.clamp((0.9 - k) / 0.2, 0, 1)
		stream.Width0, stream.Width1 = wide, wide * 0.4
	end)
end

-- The huge blade lands: the ground opens in a line of light ahead and the souls are let go.
function Souls.whole(char: Model, root: BasePart, id: string, scale: number)
	local style = WeaponStyles.DATA[id]
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
	local start = Kit.ground(root.Position + look * 2) + Vector3.new(0, 0.5, 0)
	local mid = start + look * 6
	Strokes.stab(id, start, look, 15, 2.6, 0.09, 0.6, 0)
	Strokes.burst(id, mid, CFrame.lookAt(mid, mid + UP), 6.5, 0.5, 0)
	ring(id, mid, 7, 0.6)
	local floor = Kit.floor(mid)
	if floor then
		Kit.crater(floor, 3.4, amount(9, scale), 1.6, true)
	end
	for i = 0, 4 do
		local at = CFrame.new(start + look * (2 + i * 2.4))
		Kit.burst(MIST, at, style.deep:Lerp(style.glow, 0.5), 1.1, 2)
		Kit.burst(MOTE, at, style.glow, 1.3, amount(7, scale))
	end
	for i = 1, amount(6, scale) do -- they rise and are gone
		local from = start + look * (1 + i * 1.9)
		local turn, tall = math.random() * math.pi * 2, 7 + math.random() * 4
		fly(style.glow, 0.7, 0.7 + math.random() * 0.3, function(k)
			local angle = turn + k * 5
			return from + Vector3.new(math.cos(angle) * 1.3 * k, tall * k ^ 0.7, math.sin(angle) * 1.3 * k)
		end)
	end
	Kit.flash(mid, style.glow, 16)
	Feel.shake(0.55, mid, 60)
	Cinema.lens(char, 0, 0, 7)
	Cinema.lines(char, style.glow, 0.3)
end

return Souls
