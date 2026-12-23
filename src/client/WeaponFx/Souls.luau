--!strict
-- The souls of the soul sword: the lost ones that gather in the hand and become the sword, those that circle it, those it
-- takes from whom it strikes, the soul a full blade throws out of a body and pulls back in, and the huge blade after it.
-- `haunt` flies a lost soul (the model WeaponModels/Soul), `fly` a smaller one: a point of light with a long soft tail.
-- The blade itself (forming, filling, growing) is moved by Systems/Combat/Look. Cosmetic and local.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Client = script.Parent.Parent
local Feel = require(Client.Feel)
local ViewAngle = require(Client.ViewAngle)
local Kit = require(Client.FireballFx.Kit)
local WeaponModels = require(Client.WeaponModels)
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

-- A place on the blade, `share` of the way from the guard to the point.
local function on(handle: CFrame, reach: number, share: number): Vector3
	return handle * Vector3.new(0, 0.7 + (reach - 0.7) * share, 0)
end

-- A lost soul whose head goes where it is told; chest and rags are dragged along like links of a chain.
type Wraith = {
	model: Model,
	links: { { part: BasePart, size: Vector3, gap: number, frame: CFrame? } },
}
local GAPS = { head = 0, chest = 0.75, tail = 1.25 } -- studs behind the link before it, for a soul of size 1

local function wraith(parent: Instance): Wraith?
	local model = WeaponModels.loose("Soul", parent)
	if not model then
		return nil
	end
	local links = {}
	for _, name in { "head", "chest", "tail" } do
		local part = model:FindFirstChild(name) :: BasePart
		table.insert(links, { part = part, size = part.Size, gap = GAPS[name], frame = nil :: CFrame? })
	end
	return { model = model, links = links }
end

local function drift(soul: Wraith, at: Vector3, size: number, seen: number)
	local ahead = at
	for i, link in soul.links do
		local last = link.frame or CFrame.new(at - UP * i) -- the first time it hangs down
		local spot = if i == 1 then at else last.Position
		if i > 1 then
			local back = last.Position - ahead
			spot = ahead + (if back.Magnitude > 1e-3 then back.Unit else -UP) * link.gap * size
		end
		-- the head looks where it goes, the others at the one before them; it stays upright where it can
		local way = if i == 1 then at - last.Position else ahead - spot
		local up = last.UpVector:Lerp(UP, 0.12)
		if way.Magnitude < 0.02 or math.abs(way.Unit:Dot(up.Unit)) > 0.98 then
			way = last.LookVector
		elseif i == 1 then
			way = last.LookVector:Lerp(way.Unit, 0.35)
		end
		local frame = CFrame.lookAlong(spot, way, up)
		link.frame = frame
		link.part.Size = link.size * size
		link.part.CFrame = frame
		link.part.Transparency = 1 - seen
		ahead = spot
	end
end

-- One lost soul along `path`, as `fly`; it shrinks into the place where it ends.
local function haunt(color: Color3, size: number, seconds: number, path: (number) -> Vector3, done: ((Vector3) -> ())?)
	local soul = wraith(Kit.folder())
	if not soul then
		fly(color, size, seconds, path, done)
		return
	end
	local tail = Kit.trail(path(0), color, size * 0.7, 0.3)
	local t = 0
	local step: RBXScriptConnection
	step = RunService.PreRender:Connect(function(dt)
		t += dt
		local k = math.min(t / seconds, 1)
		local at = path(k)
		tail.Position = at
		drift(soul, at, size * (1 - 0.8 * math.clamp((k - 0.7) / 0.3, 0, 1)), 0.6 * math.min(t / 0.12, 1))
		if k >= 1 then
			step:Disconnect()
			soul.model:Destroy()
			Kit.dropTrail(tail)
			if done then
				done(at)
			end
		end
	end)
end

-- The two small souls that never leave the blade: they wind round it and stream behind it when it is swung.
function Souls.circle(handle: BasePart, id: string, parent: Instance): (number, number) -> ()
	local reach = WeaponStyles.DATA[id].reach
	local pair: { { soul: Wraith, at: Vector3?, phase: number } } = {}
	for i = 0, 1 do
		local soul = wraith(parent)
		if soul then
			table.insert(pair, { soul = soul, at = nil :: Vector3?, phase = i * math.pi })
		end
	end
	local t = 0
	return function(dt: number, seen: number)
		t += dt
		for i, one in pair do
			local turn = t * 2.4 + one.phase
			local goal = handle.CFrame
				* Vector3.new(
					math.cos(turn) * 0.85,
					0.7 + (reach - 0.7) * (0.55 + 0.35 * math.sin(t * 0.9 + i * 2)),
					math.sin(turn) * 0.85
				)
			local last = one.at or goal
			-- a teleport is not a swing
			local at = if (goal - last).Magnitude > 12 then goal else last:Lerp(goal, 1 - math.exp(-14 * dt))
			one.at = at
			drift(one.soul, at, 0.3, 0.5 * seen)
		end
	end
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
				haunt(color, size, seconds, path, land)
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
	haunt(
		style.glow,
		0.62,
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
	face: Decal?,
	size: Vector3,
	source: BasePart,
	frame: CFrame,
	order: number,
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
		})
	end
	return list
end

-- Shares of the time from the stab to the cut (Shared.StyleMoves, `drain`): the blade starts to come out, and the soul is
-- back in its body, which is when the second blow lands.
Souls.RIP, Souls.HOME = 0.5, 0.604
local MOST = 3 -- souls thrown out at once
local drained = 0

-- How far out a soul is (0..1, a little more when it is thrown).
local function thrown(k: number): number
	if k <= 0 then
		return 0
	elseif k < Souls.RIP then
		local a = math.min(k / 0.17, 1) - 1
		return 1 + 2.7 * a ^ 3 + 1.7 * a ^ 2
	end
	return 1 - math.min((k - Souls.RIP) / (Souls.HOME - Souls.RIP), 1) ^ 2
end

-- The full blade goes into `target`: a glowing copy of it is thrown out of its back, hangs there on a thread of light,
-- and when the blade is torn free it is dragged back into the body. `seconds`: from the stab to the cut.
function Souls.drain(target: Model, handle: BasePart, id: string, scale: number, seconds: number)
	local style = WeaponStyles.DATA[id]
	local body = bodyOf(target)
	local middle = middleOf(body)
	if drained >= MOST then
		return
	end
	drained += 1
	local near = ViewAngle.first()
	local holder = handle:FindFirstAncestorOfClass("Model")
	local flat = (middle - (if holder then holder:GetPivot().Position else handle.Position)) * Vector3.new(1, 0, 1)
	local away = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
	local ghost = Instance.new("Model")
	ghost.Name = "SoulGhost"
	local rim = Instance.new("Highlight") -- one clean outline round the whole soul, seen past the body before it
	rim.FillColor, rim.OutlineColor = style.glow, style.glow:Lerp(Color3.new(1, 1, 1), 0.6)
	rim.FillTransparency, rim.OutlineTransparency = 1, 1
	rim.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	rim.Parent = ghost
	ghost.Parent = Kit.folder()
	local shades = shadesOf(body, middle, style.glow, ghost)
	-- the thread between the body and its soul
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
	-- the blow goes right through the body
	local behind = CFrame.lookAlong(middle, away) * CFrame.Angles(rad(-90), 0, 0)
	Strokes.stab(id, middle, away, 8, 1.5, 0.06, 0.3, 0)
	Kit.burst(MIST, behind, style.glow, 1, amount(8, scale))
	Kit.burst(MOTE, behind, style.glow, 1.2, amount(16, scale))
	Strokes.burst(id, middle + away * 1.5, CFrame.lookAlong(middle, away), if near then 2.5 else 4, 0.28, 0)
	Kit.flash(middle + away, style.glow, 14)
	Feel.shake(0.25, middle, 40)
	local mist = Kit.stream(MIST, CFrame.new(middle), style.glow, if near then 0.5 else 0.8, amount(18, scale))

	-- up and over the shoulder: straight behind, the body would hide it from the one who fights
	local far, tall = if near then 4.5 else 7, if near then 1.2 else 3.4
	local back = UP:Cross(away) -- turning about it leans the soul away from the blade
	local t, home = 0, false
	local step: RBXScriptConnection
	step = RunService.PreRender:Connect(function(dt)
		t += dt
		local k = t / seconds
		if k >= 1 or not handle.Parent then
			step:Disconnect()
			drained -= 1
			if not home then
				Kit.finish(mist)
			end
			anchor:Destroy()
			ghost:Destroy()
			return
		end
		if body.Parent then
			middle = middleOf(body)
		end
		if k >= Souls.HOME and not home then -- it strikes its own body
			home = true
			Kit.finish(mist)
			Kit.flash(middle, style.glow, 14)
			Kit.burst(MOTE, CFrame.new(middle), style.glow, 1.4, amount(24, scale))
			Strokes.burst(id, middle, CFrame.lookAlong(middle, away), if near then 3 else 4.5, 0.32, 0)
			ring(id, middle, 5, 0.45)
		end
		local center, lean = middle, CFrame.identity
		for i, shade in shades do
			if shade.source:IsDescendantOf(workspace) then
				shade.frame = shade.source.CFrame
			end
			-- the limbs come after the chest, out and back
			local out = thrown(k - 0.035 * shade.order)
			local held = math.clamp(out, 0, 1)
			local pull = 1 + 0.12 * math.clamp((k - 0.17) / (Souls.RIP - 0.17), 0, 1) -- it strains against the thread
			local shiver = math.sin(t * 60 + i * 2) * 0.06 * held
			local turn = CFrame.fromAxisAngle(back, rad(38) * out)
			local spot = middle + away * far * out * pull + UP * tall * out + Vector3.new(shiver, 0, -shiver)
			if shade.order < 0.35 then
				center, lean = spot, turn
			end
			local grow = 1 + (if near then 0 else 0.45) * held
			if shade.mesh and shade.mesh.MeshType == Enum.MeshType.FileMesh then
				shade.mesh.Scale = shade.size * grow
			else
				shade.part.Size = shade.size * grow
			end
			local place = shade.frame - middle
			shade.part.CFrame = CFrame.new(spot) * turn * (place.Rotation + place.Position * grow)
			local seen = math.min(t / 0.06, 1) * (1 - math.clamp((k - Souls.HOME) / 0.2, 0, 1))
			shade.part.Transparency = 1 - 0.65 * seen
			if shade.face then
				shade.face.Transparency = 1 - 0.8 * seen
			end
		end
		local seen = math.min(t / 0.06, 1) * (1 - math.clamp((k - Souls.HOME) / 0.25, 0, 1))
		rim.FillTransparency, rim.OutlineTransparency = 1 - 0.3 * seen, 1 - seen
		local heart = center + lean.UpVector * 0.4
		if not home then
			mist.attachment.WorldPosition = heart
		end
		from.WorldPosition, to.WorldPosition = middle, heart
		local wide = if home then 0 else 1.5 * math.clamp((heart - middle).Magnitude / 3, 0, 1)
		stream.Width0, stream.Width1 = wide * 0.5, wide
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
