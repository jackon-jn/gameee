--!strict
-- The Magma Heart while it is held: its lava veins heat with every hit, the stone plates move apart and beat like a
-- heart when it is full, and the same stone grows over the arm that carries it. `forge` is the show of the first draw.
local Players = game:GetService("Players")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Lava = require(script.Parent.Lava)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local HEART = Vector3.new(0.68, 3.35, 0) -- middle of the heart, in the space of the haft
local EDGE = { Vector3.new(1.95, 1.7, 0), Vector3.new(2.1, 2.9, 0), Vector3.new(1.75, 4.6, 0) }
local TIP = Vector3.new(1.35, 4.95, 0) -- the outer end of the edge
local BEAT = 1.5 -- beats a second when it is full

type Plate = { weld: Weld, skin: SurfaceAppearance?, rest: CFrame, out: Vector3 }
type Tile = { stone: MeshPart, hot: MeshPart, size: number }
type Rated = { emitter: ParticleEmitter, rate: number, cold: number } -- `cold`: share of the rate at no charge
export type State = {
	model: Model,
	power: number,
	kick: number, -- a jolt of the plates, dies away
	flush: number, -- a rush of heat, dies away
	busy: number, -- first person: until this moment (os.clock) a blow moves the axe
	hidden: number, -- first person: until this moment (os.clock) the axe itself is not seen
	token: number, -- of the last swing
	way: Vector3, -- where the head flies, a unit vector
}

local states: { [Instance]: State } = setmetatable({}, { __mode = "k" }) :: any

local Body = {}

function Body.of(root: BasePart): State?
	return states[root]
end

local EMBER: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0, 0.13, 0.08, 0 },
	life = { 0.5, 1.2 },
	speed = { 0.6, 2.4 },
	spread = 80,
	accel = Vector3.new(0, 3.5, 0),
	drag = 0.8,
	emission = 0.9,
	brightness = 3,
	shades = { 0.45, 0, -0.6 },
	alpha = { 0, 0, 0.2, 1 },
}
local DRIP: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.16, 0.2, 0.1 },
	life = { 0.45, 0.7 },
	speed = { 0, 0.4 },
	spread = 20,
	accel = Vector3.new(0, -22, 0),
	stretch = 1.1,
	orient = Enum.ParticleOrientation.VelocityParallel,
	emission = 0.7,
	brightness = 2.4,
	shades = { 0.4, 0, -0.5 },
	alpha = { 0, 0, 0.3 },
}

local GLOW = Color3.new(1, 0.4, 0.08)
local LIGHT = Color3.new(1, 0.56, 0.28) -- what it throws on the ground and on people
local DULL, BRIGHT = Color3.new(0.6, 0.15, 0.06), Color3.new(1, 0.66, 0.26) -- of the veins

-- Tiles of basalt on the arm: { normal x, normal z, to the side, height }
local ARM = {
	{ 1, 0, 0.15, -0.66 },
	{ 0, -1, -0.1, -0.5 },
	{ 0, 1, 0.12, -0.6 },
	{ 1, 0, -0.16, -0.3 },
	{ 0, -1, 0.15, -0.12 },
	{ 1, 0, 0.12, 0.06 },
	{ 0, 1, -0.1, -0.2 },
}

local function tile(name: string, arm: BasePart, at: CFrame, model: Model): MeshPart?
	local part = Lava.piece("Tile", name == "ScaleHot")
	if not part then
		return nil
	end
	part.Name = name
	part.Anchored = false
	part.Size = Vector3.one * 0.05
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = arm, part, at
	weld.Parent = part
	part.Parent = model
	return part
end

local function armTiles(char: Model, model: Model): { Tile }
	local arm = char:FindFirstChild("Right Arm")
	local list: { Tile } = {}
	if not arm or not arm:IsA("BasePart") then
		return list
	end
	for _, row in ARM do
		local normal = Vector3.new(row[1], 0, row[2])
		local side = Vector3.new(normal.Z, 0, -normal.X)
		local at = CFrame.fromMatrix(
			normal * (0.5 * (if row[1] ~= 0 then arm.Size.X else arm.Size.Z)) + side * row[3] + Vector3.yAxis * row[4],
			Vector3.yAxis,
			normal
		)
		local stone = tile("Scale", arm, at * CFrame.new(0, 0.03, 0), model)
		local hot = tile("ScaleHot", arm, at * CFrame.new(0, -0.03, 0), model)
		if stone and hot then
			table.insert(list, { stone = stone, hot = hot, size = 0 })
		end
	end
	return list
end

local function attachment(on: BasePart, at: Vector3): Attachment
	local one = Instance.new("Attachment")
	one.Position = at
	one.Parent = on
	return one
end

local function veil(root: BasePart, id: number, width: number, bulge: number, speed: number): Beam
	local from, to = attachment(root, Vector3.new(1.45, 1.2, 0)), attachment(root, Vector3.new(1.05, 5.15, 0))
	-- a beam leaves along the X axis of its ends: out over the edge and back
	from.CFrame = CFrame.fromMatrix(from.Position, Vector3.new(0.7, 0.7, 0).Unit, Vector3.new(-0.7, 0.7, 0).Unit)
	to.CFrame = CFrame.fromMatrix(to.Position, Vector3.new(-0.5, 0.86, 0).Unit, Vector3.new(0.86, 0.5, 0).Unit)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, to
	beam.CurveSize0, beam.CurveSize1 = bulge, bulge
	beam.Texture = `rbxassetid://{id}`
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, speed
	beam.Width0, beam.Width1 = width, width * 0.4
	beam.Segments = 14
	beam.FaceCamera = true
	beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.8, 0, 1.6
	beam.Color = ColorSequence.new(GLOW, Color3.new(0.8, 0.12, 0.03))
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = root
	return beam
end

-- First person: where the resting axe is held, seen from the camera. The head with its veins is in the lower right third,
-- beside a foe and not before it. Chosen for a view angle of 70 degrees and a wide window; `hold` fits it to others.
local HOLD =
	CFrame.fromMatrix(Vector3.new(7.18, -3.43, -4.18), Vector3.new(0.18, 0.967, 0.18), Vector3.new(-0.78, 0.25, -0.573))
local LOWEST =
	{ Vector3.new(0, -2.22, 0), Vector3.new(-0.9, 1.7, 0), Vector3.new(2.2, 1.7, 0), Vector3.new(0, 5.49, 0) }

local function hold(body: BasePart, t: number, stride: number, run: number): CFrame
	local camera = workspace.CurrentCamera
	local view = camera.ViewportSize
	local tall = math.tan(math.rad(camera.FieldOfView / 2)) / 0.7
	local broad = math.sqrt(math.min(view.X / math.max(view.Y, 1) / 2.21, 1))
	local spot = HOLD.Position * Vector3.new(tall * broad, tall, 1)
	spot += Vector3.new(
		0.12 * run * math.cos(stride),
		0.03 * math.sin(t * 1.6) - 0.1 * run * math.abs(math.sin(stride)),
		0
	)
	local at = camera.CFrame * CFrame.new(spot) * HOLD.Rotation
	-- looking down it must not dip into the ground
	local low = math.huge
	for _, point in LOWEST do
		low = math.min(low, (at * point).Y)
	end
	return at + Vector3.yAxis * math.max(body.Position.Y - 2.9 - low, 0)
end

-- Asleep on the back: the picture itself has orange veins, so the skin is darkened.
local COLD = Color3.new(0.42, 0.34, 0.36)

function Body.wear(char: Model, root: BasePart, scale: number, model: Model): SoulKit.Worn?
	local state: State = {
		model = model,
		power = 0,
		kick = 0,
		flush = 0,
		busy = 0,
		hidden = 0,
		token = 0,
		way = Vector3.yAxis,
	}
	states[root] = state

	local plates: { Plate } = {}
	local skins: { [string]: SurfaceAppearance } = {}
	for _, piece in model:GetChildren() do
		local weld, skin = piece:FindFirstChildOfClass("Weld"), piece:FindFirstChildOfClass("SurfaceAppearance")
		if skin then
			skins[piece.Name] = skin
		end
		if weld and string.sub(piece.Name, 1, 5) == "Plate" then
			local out = (weld.C0.Position - HEART) * Vector3.new(1, 1, 0.4)
			table.insert(plates, { weld = weld, skin = skin, rest = weld.C0, out = out.Unit })
		end
	end

	local heart = attachment(root, HEART)
	local list: { Rated } = {}
	local function emit(on: Attachment, spec: Kit.Spec, rate: number, cold: number)
		local emitter = Kit.emitter(spec, GLOW, 1)
		emitter.Rate, emitter.Enabled = 0, true
		emitter.Parent = on
		table.insert(list, { emitter = emitter, rate = rate * scale, cold = cold })
	end
	emit(heart, EMBER, 9, 0.4)
	for i, at in EDGE do
		local one = attachment(root, at)
		emit(one, EMBER, 10, 0.12)
		if i < 3 then
			emit(one, DRIP, 7, 0)
		end
	end
	local veils = {
		veil(root, 133860736415104, 1.1, 1.5, 0.7),
		veil(root, 108170985018134, 1.7, 1.9, 0.45),
	}
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = LIGHT, 7, 0, false
	light.Parent = heart
	local tiles: { Tile } = {}
	local level, heat, t = 0, 0, 0
	local calm, last = 1, root.CFrame * TIP
	local rest, stride = 0, 0 -- first person: 1 = in the resting hold
	local near: { [BasePart]: boolean } = {}
	local pieces: { MeshPart } = {}
	for _, one in model:GetChildren() do
		if one:IsA("MeshPart") then
			table.insert(pieces, one)
		end
	end
	return {
		step = function(dt, goal, power, pose)
			t += dt
			level = if goal > level then math.min(level + dt / 0.35, goal) else math.max(level - dt / 0.5, goal)
			if power > state.power + 0.05 then
				state.kick, state.flush = 1, 1
			end
			state.power = power
			heat += math.clamp(power - heat, -dt * 1.4, dt * 4)
			state.kick = math.max(state.kick - dt * 3.2, 0)
			state.flush = math.max(state.flush - dt * 1.8, 0)
			local full = math.clamp((heat - 0.85) / 0.15, 0, 1)
			local phase = (t * BEAT) % 1
			local beat = full * (math.exp(-((phase - 0.1) / 0.06) ^ 2) + 0.6 * math.exp(-((phase - 0.34) / 0.07) ^ 2))
			local first = ViewAngle.first()
			local eyes = if not first then 1 elseif os.clock() < state.hidden then 0 else 0.35 + 0.4 * rest
			local mine = first and char == Players.LocalPlayer.Character
			local idle = mine and goal > 0 and os.clock() >= state.busy and not char:GetAttribute("Blocking")
			rest = if not mine then 0 elseif idle then math.min(rest + dt / 0.28, 1) else math.max(rest - dt / 0.14, 0)
			local body, arm = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChild("Right Arm")
			local grip = arm and arm:FindFirstChild("RightGrip")
			if rest > 0 and pose and body and body:IsA("BasePart") and grip and grip:IsA("Weld") then
				local pace = (body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
				stride += dt * math.min(pace, 30) * 0.42
				-- the clip has already placed the axe for this frame: move it on from there
				local to = pose.at:Lerp(hold(body, t, stride, math.min(pace / 18, 1)), rest * rest * (3 - 2 * rest))
				grip.C0 *= pose.at:ToObjectSpace(to)
			end
			if first then
				-- a wind-up carries the axe past the eyes: what comes too close is gone, never half see-through
				local eye = workspace.CurrentCamera.CFrame.Position
				for _, part in pieces do
					local at, half = part.CFrame:PointToObjectSpace(eye), part.Size / 2
					local away = (at - at:Max(-half):Min(half)).Magnitude
					near[part] = away < (if near[part] then 1.15 else 0.85)
					if eyes == 0 or near[part] then
						part.LocalTransparencyModifier = 1
					end
				end
			end

			-- the glow round the edge is for a resting axe: in a fast one it would be a flat sheet
			local tip = root.CFrame * TIP
			local fast = (tip - last).Magnitude / math.max(dt, 1e-3) > 11
			last = tip
			calm = if fast then math.max(calm - dt / 0.08, 0) else math.min(calm + dt / 0.5, 1)

			local rush = state.flush * 0.35 + beat * 0.3
			for i = 1, 3 do
				local vein = skins["Vein" .. i]
				if vein then
					local hot = math.clamp(heat * 3.2 - (i - 1) * 0.9, 0, 1) * 0.85 + rush
					vein.EmissiveStrength = level * (0.15 + 3 * hot)
					vein.EmissiveTint = DULL:Lerp(BRIGHT, math.min(hot, 1))
				end
			end
			if skins.Heart then
				skins.Heart.EmissiveStrength = 0.04 + level * (1.76 + 1.6 * heat + 2.2 * rush)
			end
			for _, skin in skins do
				skin.Color = COLD:Lerp(Color3.new(1, 1, 1), level)
			end
			for _, plate in plates do
				if plate.skin then
					plate.skin.EmissiveStrength = level * (0.2 + 1.4 * heat + rush)
				end
				local kick = math.sin(state.kick * math.pi) * state.kick
				plate.weld.C0 = plate.rest + plate.out * level * (0.02 + 0.09 * heat + 0.13 * kick + 0.05 * beat)
			end

			for _, one in list do
				one.emitter.Rate = one.rate * level * eyes * (one.cold + (1 - one.cold) * heat) * (1 + 2 * state.flush)
			end
			for i, beam in veils do
				local clear = 1 - level * eyes * calm * (0.15 + 0.5 * heat + 0.3 * rush) / i
				beam.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.3, math.clamp(clear, 0, 1)),
					NumberSequenceKeypoint.new(1, 1),
				})
			end
			light.Brightness = level * (0.3 + 0.6 * heat + 0.8 * rush)

			-- the arm: two scales at first, all seven when it is full
			if #tiles == 0 and level > 0.5 then
				tiles = armTiles(char, model)
			end
			for i, one in tiles do
				local want = if i <= 2 + 5 * power + 0.01 then level * 0.42 else 0
				one.size += (want - one.size) * math.min(dt * 9, 1)
				local size = Vector3.new(0.97, 0.48, 0.81) * math.max(one.size, 0.01)
				one.stone.Size, one.hot.Size = size, size * Vector3.new(1.16, 0.8, 1.16)
				one.stone.Transparency = if one.size < 0.03 then 1 else 0
				one.hot.Transparency = one.stone.Transparency
				local hidden = (one.stone:FindFirstChildOfClass("Weld") :: Weld).Part0 :: BasePart
				one.stone.LocalTransparencyModifier = hidden.LocalTransparencyModifier
				one.hot.LocalTransparencyModifier = hidden.LocalTransparencyModifier
				Lava.heat(one.stone, 0.05)
				Lava.heat(one.hot, 0.45 + 0.4 * heat + 0.3 * rush)
			end
		end,
		drop = function()
			states[root] = nil
		end,
	}
end

-- On the back the lava sleeps: the veins go dark within a second.
function Body.rest(model: Model): SoulKit.Worn
	local skins: { [SurfaceAppearance]: number } = {}
	for _, one in model:GetDescendants() do
		if one:IsA("SurfaceAppearance") then
			skins[one] = one.EmissiveStrength
		end
	end
	local t = 0
	return {
		step = function(dt)
			if t < 0.8 then
				t += dt
				for skin, from in skins do
					local k = math.min(t / 0.8, 1)
					skin.EmissiveStrength = from + (0.04 - from) * k
					skin.Color = Color3.new(1, 1, 1):Lerp(COLD, k)
				end
			end
		end,
		drop = function() end,
	}
end

-- The first draw: the ground tears open round the player, columns and lava shoot up on both sides, and lumps of rock
-- circle the body and lock onto the haft one by one. Above the head they burst: inside is the axe.
local TEAR = 0.64 -- the haft leaves the ground
local OPEN = 0.95 -- the first lump bursts
local FINALE = 1.16
local ARRIVED = FINALE + 0.24 -- first person: the finished axe is in the hand
local FLOAT = CFrame.new(0.5, 0.1, -7) -- first person: the axe is built here, before the eyes, and then flies to the hand

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

function Body.forge(char: Model, root: BasePart, close: boolean)
	local state = states[root]
	local pivot = char:GetPivot()
	local floor = Kit.floor(pivot * Vector3.new(0, 0, -1.5))
	if not state or not floor then
		return
	end
	local ahead = pivot.LookVector -- the camera is behind: stones fly ahead
	local ground = floor.position.Y
	local started = os.clock()
	if close then
		state.hidden = started + ARRIVED -- until then only the copy before the eyes is seen
	end

	-- where a piece of the axe is now
	local function seat(piece: BasePart): CFrame
		if not close then
			return piece.CFrame
		end
		local age = os.clock() - started
		local eye = workspace.CurrentCamera.CFrame
			* FLOAT
			* CFrame.Angles(0, 2.4 * (1 - smooth(age / 1.1)), -0.35)
			* CFrame.new(-0.6, -2.2 - 1.5 * (1 - smooth(age / 0.5)), 0)
		return eye:Lerp(root.CFrame, smooth((age - FINALE) / (ARRIVED - FINALE)))
			* root.CFrame:ToObjectSpace(piece.CFrame)
	end
	-- the finished piece, shown before the axe itself has faded in; `grow`: it runs out of the hand along the haft
	local function shown(piece: MeshPart, from: number, grow: number?)
		local stone = piece:Clone()
		stone:ClearAllChildren()
		stone.Anchored, stone.CastShadow, stone.LocalTransparencyModifier, stone.Transparency = true, false, 0, 0
		local skin = piece:FindFirstChildOfClass("SurfaceAppearance")
		local own = if skin then skin:Clone() else nil
		if own then
			own.Parent = stone
		end
		local size = piece.Size
		Lava.run(stone, from, 1.5 - from, function(part, age)
			local k = if grow then 0.2 + 0.8 * math.min(age / grow, 1) else 1
			part.Size = Vector3.new(size.X, size.Y * k, size.Z)
			part.CFrame = seat(piece)
			if own then
				own.EmissiveStrength = 0.6 + 3 * math.max(1 - age / 0.6, 0)
			end
		end)
	end

	-- the ground: cracks run out, columns rise in a ring that is open toward the camera, lava spouts between them
	local frame = Lava.frame(floor, math.random() * 6.28)
	Lava.crack(frame, 0.85, 0.4, 3, 1, TEAR)
	Lava.rim({
		middle = floor.position,
		radius = 6.2,
		amount = 11,
		open = -ahead,
		big = 0.85,
		from = 0.1,
		every = 0.035,
		blast = FINALE,
		sink = 1.75,
	})
	local side = CFrame.lookAlong(floor.position, ahead)
	for n, wait in { 0.12, 0.26, 0.4, 0.54, 0.86, 1.0 } do
		local angle = math.rad(35 + 28 * ((n - 1) // 2)) * (if n % 2 == 0 then -1 else 1)
		local spot = Kit.floor((side * CFrame.Angles(0, angle, 0)) * Vector3.new(0, 2, -4.6))
		if spot then
			local lean = CFrame.Angles(0, 0, 0.16 * (if n % 2 == 0 then -1 else 1))
			local at = CFrame.lookAlong(spot.position, ahead) * lean
			Lava.gush(at, wait, 0.27, 0.42 + 0.05 * n, 0.75)
			task.delay(wait, function()
				Lava.splash(at, 0.5, 1)
				Kit.shoot(EMBER, at, GLOW, 10, 10, 26)
			end)
		end
	end

	local n = 0
	for _, piece in state.model:GetChildren() do
		if not piece:IsA("MeshPart") or string.sub(piece.Name, 1, 5) == "Scale" then
			continue
		end
		if piece.Name == "Haft" then
			shown(piece, 0, 0.2)
			continue
		end
		n += 1
		local open = OPEN + 0.016 * n
		shown(piece, open)
		-- its lump of lava: out of the ground, round the body, onto the haft, and open when the piece is ready
		local size = math.clamp(piece.Size.Magnitude * 0.62, 0.9, 2)
		local turn, stuck, burst = Lava.turned(), false, false
		local from, lock = 0.04 + 0.022 * n, 0.42 + 0.036 * n
		local start, spin = n * 2.4, if n % 2 == 0 then 1 else -1
		Lava.show(if n % 2 == 0 then "RockA" else "RockB", from, open - from + 0.12, function(part, age)
			local now = age + from
			local rise, fly = smooth((now - from) / 0.28), math.clamp((now - lock) / 0.17, 0, 1)
			local gone = math.clamp((now - open) / 0.12, 0, 1)
			-- the ring: before the eyes in first person, else round the body
			local ring = if close then workspace.CurrentCamera.CFrame * CFrame.new(0, 0.2, -7.5) else char:GetPivot()
			local angle, wide = start + spin * age * 6.5, if close then 3.6 else 3.3
			local at = ring
				* Vector3.new(
					math.cos(angle) * wide,
					if close then math.sin(angle) * 1.9 else -0.8 + (n % 4) * 1.1,
					if close then 0 else math.sin(angle) * wide
				)
			at = Vector3.new(at.X, ground - 0.5 + (at.Y - ground + 0.5) * rise, at.Z)
			local place = seat(piece)
			at = at:Lerp(place.Position, fly * fly)
			Lava.put(part, CFrame.new(at) * place.Rotation * turn, size * (0.5 + 0.5 * rise) * (1 - gone))
			Lava.heat(part, 0.95 - 0.35 * fly + 0.4 * gone)
			if fly == 1 and not stuck then
				stuck = true
				state.kick = 0.6
				Kit.shoot(EMBER, CFrame.new(at), GLOW, 7, 5, 13)
			end
			if gone > 0 and not burst then
				burst = true
				Lava.throw({
					at = at,
					way = (at - seat(root) * HEART) * 6 + ahead * 5 + Vector3.yAxis * 8,
					loose = if close then 3 else 8,
					amount = 2,
					size = if close then 0.3 else 0.55,
					heat = 0.8,
					life = 0.8,
				})
			end
		end)
	end

	task.delay(TEAR, function() -- the haft comes out
		Lava.throw({
			at = floor.position,
			way = ahead * 14 + Vector3.yAxis * 24,
			loose = 9,
			amount = 12,
			size = 0.65,
			heat = 0.9,
			life = 1.3,
			floor = ground,
		})
	end)
	task.delay(FINALE, function() -- open: one hard flash, the ring of spouts and a crown of sparks
		if not root.Parent then
			return
		end
		local at = seat(root) * CFrame.new(HEART)
		state.flush, state.kick = 1.6, 1
		Kit.flash(at.Position, LIGHT, 13)
		for i = -2, 2 do
			local spot = Kit.floor((side * CFrame.Angles(0, i * 0.75, 0)) * Vector3.new(0, 2, -6.6))
			if spot then
				Lava.gush(CFrame.new(spot.position), 0.03 * math.abs(i), 0.34, 0.85 - 0.1 * math.abs(i), 0.95)
			end
		end
		Lava.throw({
			at = at.Position,
			way = ahead * 8 + Vector3.new(0, 9, 0),
			loose = if close then 6 else 14,
			amount = 14,
			size = 0.5,
			heat = 0.95,
			life = 0.7,
			names = Lava.FLAKES,
		})
	end)
end

Body.EMBER = EMBER
Body.GLOW = GLOW
Body.LIGHT = LIGHT
Body.HEART = HEART

return Body
