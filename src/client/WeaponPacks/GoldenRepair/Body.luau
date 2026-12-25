--!strict
-- The Golden Repair while it is held: gold light runs slowly through its mended seams, crumbs of porcelain float beside
-- the edge, and a ring of the same gold turns round the forearm that carries it. `send` lets one shard leave the head and
-- come home; `forge` is the show of the first draw.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Shards = require(script.Parent.Shards)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)
local Wave = require(script.Parent.Wave)

local RING = Vector3.new(0.1, 3.45, 0) -- where the haft enters the head, in the space of the haft: the gold starts here
local EDGE = { Vector3.new(1.95, 1.9, 0), Vector3.new(2.25, 3.4, 0), Vector3.new(2, 4.7, 0) }
local LIGHT = Color3.fromRGB(255, 214, 140) -- what the gold throws on the ground and on people
local PALE = Color3.fromRGB(255, 232, 178)

type Shard = {
	part: MeshPart,
	weld: Weld,
	skin: SurfaceAppearance?,
	rest: CFrame,
	far: number, -- studs from the ring
	from: number, -- it is out of the head between these two moments (os.clock)
	to: number,
	flush: number, -- a rush of light after it has set, dies away
}
export type State = {
	model: Model,
	root: BasePart,
	shards: { Shard }, -- from the ring to the edge
	power: number,
	flush: number, -- a rush of light in all seams, dies away
	busy: number, -- first person: until this moment (os.clock) a blow moves the axe
	hidden: number, -- first person: until this moment (os.clock) the axe itself is not seen
	bare: number, -- until this moment (os.clock) even the gold of the head is not seen
	token: number, -- of the last swing
	speed: number, -- of the last swing, 1 = as the clip was made
	way: Vector3, -- where the head flies, a unit vector
	vase: { at: Vector3, to: number }?, -- the great vase that holds the shards, and until when (os.clock)
}

local states: { [Instance]: State } = setmetatable({}, { __mode = "k" }) :: any

local Body = {}

function Body.of(root: BasePart): State?
	return states[root]
end

local GOLD: Kit.Spec = { -- fine dots of gold that drift up
	texture = Kit.T.dot,
	size = { 0, 0.13, 0.09, 0 },
	life = { 0.6, 1.3 },
	speed = { 0.4, 1.8 },
	spread = 80,
	accel = Vector3.new(0, 1.6, 0),
	drag = 1.2,
	emission = 0.75,
	brightness = 2.2,
	shades = { 0.35, 0, -0.25 },
	alpha = { 0, 0, 0.2, 1 },
}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function attachment(on: BasePart, at: Vector3): Attachment
	local one = Instance.new("Attachment")
	one.Position = at
	one.Parent = on
	return one
end

-- A copy of a worn piece that moves by itself, with a skin of its own.
local function copy(piece: MeshPart, strength: number): (MeshPart, SurfaceAppearance?)
	local part = piece:Clone()
	part:ClearAllChildren()
	part.Anchored, part.CastShadow, part.LocalTransparencyModifier, part.Transparency = true, false, 0, 0
	local skin = piece:FindFirstChildOfClass("SurfaceAppearance")
	local own = if skin then skin:Clone() else nil
	if own then
		own.EmissiveStrength = strength
		own.Parent = part
	end
	return part, own
end

export type Path = (k: number, age: number, seat: CFrame) -> (CFrame, number) -- where it is and how large

-- Lets a shard leave the head after `wait` seconds and come home after `life` more; `path` moves it for k from 0 to 1.
-- From k = `back` on it draws a thread of gold behind it. False while the shard is already away.
function Body.send(state: State, shard: Shard, wait: number, life: number, back: number, path: Path): boolean
	local now = os.clock()
	if shard.to > now or not Shards.room(8) then
		return false
	end
	shard.from, shard.to = now + wait, now + wait + life
	local part, skin = copy(shard.part, 0.4)
	local size = shard.part.Size
	local thread: Part? = nil
	Shards.run(part, wait, life, function(_, age)
		local k = math.min(age / life, 1)
		local at, scale = path(k, age, shard.part.CFrame)
		local vase = state.vase
		if vase and vase.to > os.clock() then -- the vase takes it: it will come home with the plates
			scale = 0
			shard.to = math.max(shard.to, vase.to)
		end
		part.Size = size * math.max(scale, 0.01)
		part.CFrame = at
		local eye = workspace.CurrentCamera.CFrame.Position
		part.LocalTransparencyModifier = if scale == 0 or (at.Position - eye).Magnitude < 1.7 then 1 else 0
		if skin then
			skin.EmissiveStrength = if k > back then 1.6 else 0.4
		end
		if k > back and not thread and scale > 0 then
			local trail = Kit.trail(at.Position, Shards.GOLD, 0.34 * math.min(size.Magnitude, 1.6), 0.16)
			thread = trail
			task.delay(life - age, Kit.dropTrail, trail)
		elseif thread then
			thread.CFrame = at
		end
	end)
	task.delay(wait + life, function()
		if shard.to <= os.clock() + 0.02 then
			shard.flush = 1
		end
	end)
	return true
end

-- First person: where the resting axe is held, seen from the camera. The head is in the lower right third, beside a foe
-- and not before it. Chosen for a view angle of 70 degrees and a wide window; `hold` fits it to others.
local HOLD =
	CFrame.fromMatrix(Vector3.new(7.18, -3.43, -4.18), Vector3.new(0.18, 0.967, 0.18), Vector3.new(-0.78, 0.25, -0.573))
local LOWEST =
	{ Vector3.new(0, -2.48, 0), Vector3.new(-1.2, 1.7, 0), Vector3.new(2.3, 1.7, 0), Vector3.new(0, 5.74, 0) }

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

-- A small loose piece that is worn: welded to `on`, not anchored.
local function worn(name: string, on: BasePart, model: Model): (MeshPart?, Weld?)
	local part = Shards.piece(name)
	if not part then
		return nil, nil
	end
	part.Name, part.Anchored = "Loose", false
	part.Size = Vector3.one * 0.05
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = on, part
	weld.Parent = part
	part.Parent = model
	return part, weld
end

local function dark(): number -- 0 by day, 1 at night
	local clock = Lighting.ClockTime
	return if clock < 6 or clock > 18.2 then 1 else 0.25
end

function Body.wear(char: Model, root: BasePart, scale: number, model: Model): SoulKit.Worn?
	local shards: { Shard } = {}
	local pieces: { MeshPart } = {}
	local seam: SurfaceAppearance? = nil
	local gold: MeshPart? = nil
	for _, piece in model:GetChildren() do
		if not piece:IsA("MeshPart") then
			continue
		end
		table.insert(pieces, piece)
		local weld, skin = piece:FindFirstChildOfClass("Weld"), piece:FindFirstChildOfClass("SurfaceAppearance")
		if piece.Name == "Seam" then
			seam, gold = skin, piece
		elseif weld and string.sub(piece.Name, 1, 5) == "Shard" then
			table.insert(shards, {
				part = piece,
				weld = weld,
				skin = skin,
				rest = weld.C0,
				far = (weld.C0.Position - RING).Magnitude,
				from = 0,
				to = 0,
				flush = 0,
			})
		end
	end
	table.sort(shards, function(a, b)
		return a.far < b.far
	end)
	local state: State = {
		model = model,
		root = root,
		shards = shards,
		power = 0,
		flush = 0,
		busy = 0,
		hidden = 0,
		bare = 0,
		token = 0,
		speed = 1,
		way = Vector3.yAxis,
		vase = nil,
	}
	states[root] = state

	local list: { { emitter: ParticleEmitter, rate: number } } = {}
	for _, at in EDGE do
		local emitter = Kit.emitter(GOLD, Shards.GOLD, 1)
		emitter.Rate, emitter.Enabled = 0, true
		emitter.Parent = attachment(root, at)
		table.insert(list, { emitter = emitter, rate = 4 * scale })
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = LIGHT, 8, 0, false
	light.Parent = attachment(root, Vector3.new(0.9, 3.5, 0))

	local crumbs: { { part: MeshPart, weld: Weld, size: number } } = {}
	local cuffs: { { part: MeshPart, weld: Weld } } = {}
	local arm = char:FindFirstChild("Right Arm")
	local level, t, heat = 0, 0, 0
	local calm, last = 1, root.CFrame * EDGE[2]
	local rest, stride = 0, 0 -- first person: 1 = in the resting hold
	local near: { [BasePart]: boolean } = {}
	return {
		step = function(dt, goal, power, pose)
			t += dt
			level = if goal > level then math.min(level + dt / 0.35, goal) else math.max(level - dt / 0.5, goal)
			if power > state.power + 0.05 then
				state.flush = math.max(state.flush, 0.6)
			end
			state.power = power
			heat += math.clamp(power - heat, -dt * 1.4, dt * 4)
			state.flush = math.max(state.flush - dt * 1.9, 0)
			local now = os.clock()
			local first = ViewAngle.first()
			local mine = first and char == Players.LocalPlayer.Character
			local hidden = mine and now < state.hidden
			local idle = mine and goal > 0 and now >= state.busy and not char:GetAttribute("Blocking")
			rest = if not mine then 0 elseif idle then math.min(rest + dt / 0.28, 1) else math.max(rest - dt / 0.14, 0)
			local body = char:FindFirstChild("HumanoidRootPart")
			local grip = arm and arm:FindFirstChild("RightGrip")
			if rest > 0 and pose and body and body:IsA("BasePart") and grip and grip:IsA("Weld") then
				local pace = (body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
				stride += dt * math.min(pace, 30) * 0.42
				-- the clip has already placed the axe for this frame: move it on from there
				local to = pose.at:Lerp(hold(body, t, stride, math.min(pace / 18, 1)), smooth(rest))
				grip.C0 *= pose.at:ToObjectSpace(to)
			end
			if first then
				-- a wind-up carries the axe past the eyes: what comes too close is gone, never half see-through
				local eye = workspace.CurrentCamera.CFrame.Position
				for _, part in pieces do
					local at, half = part.CFrame:PointToObjectSpace(eye), part.Size / 2
					local away = (at - at:Max(-half):Min(half)).Magnitude
					near[part] = away < (if near[part] then 1.15 else 0.85)
					if hidden or near[part] then
						part.LocalTransparencyModifier = 1
					end
				end
			end
			if gold and now < state.bare then
				gold.LocalTransparencyModifier = 1
			end

			-- one slow line of light goes from the ring to the edge again and again; a hit runs through all of it
			local line = (t * (1.1 + 0.9 * heat)) % 4.2
			local out = 0
			for _, shard in shards do
				if now >= shard.from and now < shard.to then
					shard.part.LocalTransparencyModifier = 1
					out += 1
				end
				shard.flush = math.max(shard.flush - dt * 3.2, 0)
				local lit = math.exp(-((shard.far - line) / 0.5) ^ 2)
				if shard.skin then
					shard.skin.EmissiveStrength = level
						* (0.3 + 0.5 * heat + (0.9 + 0.8 * heat) * lit + 1.6 * state.flush + 1.8 * shard.flush)
				end
			end
			local open = out / math.max(#shards, 1) -- the bare gold shines while the porcelain is away
			if seam then
				seam.EmissiveStrength = level * (0.4 + 0.5 * heat + 1.5 * open + 1.4 * state.flush)
			end

			local tip = root.CFrame * EDGE[2]
			local fast = (tip - last).Magnitude / math.max(dt, 1e-3) > 11
			last = tip
			calm = if fast then math.max(calm - dt / 0.08, 0) else math.min(calm + dt / 0.5, 1)
			for _, one in list do
				one.emitter.Rate = if hidden then 0 else one.rate * level * (0.5 + heat + 3 * state.flush)
			end
			light.Brightness = if hidden then 0 else level * dark() * (0.5 + 0.5 * heat + open + state.flush)

			if #crumbs == 0 and level > 0.5 then
				for i = 1, 3 do
					local part, weld = worn("Crumb" .. i, root, model)
					if part and weld then
						table.insert(crumbs, { part = part, weld = weld, size = 0.34 - 0.05 * i })
					end
				end
				if arm and arm:IsA("BasePart") then
					for _, side in { "F", "B" } do
						local part, weld = worn("Seam3" .. side, arm, model)
						if part and weld then
							table.insert(cuffs, { part = part, weld = weld })
						end
					end
				end
			end
			-- the crumbs belong to a resting axe: in a fast one they would be left behind
			for i, one in crumbs do
				local size = one.size * level * calm
				Shards.put(one.part, CFrame.identity, math.max(size, 0.01))
				local spot =
					Vector3.new(2.75 + 0.12 * math.sin(t * 1.3 + i * 2), 1.4 + 1.35 * i, 0.25 * math.sin(t + i * 2.4))
				one.weld.C0 = CFrame.new(spot) * CFrame.Angles(t * 0.5 + i, t * 0.7, i)
				one.part.LocalTransparencyModifier = if size < 0.03 or hidden then 1 else 0
			end
			for _, one in cuffs do
				local size = 0.4 * (0.6 + 0.4 * level) * (1 + 0.12 * state.flush)
				local frame = CFrame.new(0, -0.5, 0) * CFrame.Angles(0.12, t * 0.5, 0.1)
				Shards.put(one.part, frame * CFrame.new(-Vector3.yAxis * 3 * size), size)
				one.weld.C0 = one.part.CFrame
				one.part.LocalTransparencyModifier = if level < 0.05 or mine
					then 1
					else (arm :: BasePart).LocalTransparencyModifier
				Shards.glow(one.part, level * (0.5 + 0.6 * heat + 1.2 * state.flush))
			end
		end,
		drop = function()
			states[root] = nil
		end,
	}
end

-- On the back the gold is only metal: its light goes out within a second.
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
					skin.EmissiveStrength = from + (0.04 - from) * math.min(t / 0.8, 1)
				end
			end
		end,
		drop = function() end,
	}
end

-- The first draw: a plain white axe is thrown down before its owner and breaks. Three streams of gold rise round the
-- body, the bare lattice of the head grows out of the haft, and the shards rise into it from the ring to the edge.
local THROWN = 0.34 -- the head hits the ground
local GROWS = 0.62 -- the lattice starts
local SETS = 0.86 -- the first shard sits; the others follow
local FINALE = 1.35
Body.THROWN, Body.FINALE = THROWN, FINALE
local FLOAT = CFrame.new(0.4, 0.1, -7) -- first person: the axe is mended here, before the eyes, then flies to the hand

function Body.forge(char: Model, root: BasePart, close: boolean)
	local state = states[root]
	local floor = Kit.floor(char:GetPivot() * Vector3.new(0, 0, -3))
	if not state or not floor then
		return
	end
	local ahead = char:GetPivot().LookVector
	local ground = floor.position
	local started = os.clock()
	state.hidden = started + FINALE + 0.12
	state.bare = started + GROWS + 0.24

	-- where a piece of the axe is now
	local function seat(piece: BasePart): CFrame
		if not close then
			return piece.CFrame
		end
		local age = os.clock() - started
		local fall = math.clamp((age - 0.12) / (THROWN - 0.12), 0, 1) ^ 2
		local back = smooth((age - 0.5) / 0.3)
		local eye = workspace.CurrentCamera.CFrame
			* FLOAT
			* CFrame.new(0, -3.4 * fall * (1 - back), 0)
			* CFrame.Angles(0, 0.5 * (1 - smooth(age / 1.2)), -0.35 - 1.1 * fall * (1 - back))
			* CFrame.new(-0.6, -2.4, 0)
		return eye:Lerp(root.CFrame, smooth((age - FINALE + 0.1) / 0.22)) * root.CFrame:ToObjectSpace(piece.CFrame)
	end

	local gold: MeshPart? = nil
	for _, piece in state.model:GetChildren() do
		if not piece:IsA("MeshPart") then
			continue
		end
		if piece.Name == "Haft" and close then
			local haft = copy(piece, 0.1)
			Shards.run(haft, 0, FINALE + 0.12, function(part)
				part.CFrame = seat(piece)
			end)
		elseif piece.Name == "Seam" then
			gold = piece
		end
	end
	if gold then
		-- the lattice runs out of the ring
		local piece = gold :: MeshPart
		local part, skin = copy(piece, 3)
		local size = piece.Size
		Shards.run(part, GROWS, (if close then FINALE + 0.12 else GROWS + 0.24) - GROWS, function(_, age)
			local k = smooth(age / 0.24)
			local at = seat(piece)
			local origin = at * piece.CFrame:ToObjectSpace(root.CFrame)
			part.Size = size * Vector3.new(k, k, math.max(k, 0.2))
			part.CFrame = at.Rotation + (origin * RING):Lerp(at.Position, k)
			if skin then
				skin.EmissiveStrength = 3 - 1.6 * smooth(age / 0.5)
			end
		end)
	end

	local n = #state.shards
	for i, shard in state.shards do
		local piece = shard.part
		shard.from, shard.to = started, if close then started + FINALE + 0.12 else started + SETS + 0.036 * i
		local part, skin = copy(piece, 0)
		local size = piece.Size
		local angle = (i / n - 0.5) * 4.4 + (i % 2) * 0.3
		local far = if close then 3.4 + (i % 3) * 0.7 else 2.6 + (i % 3) * 1.1
		local spot = ground
			+ CFrame.lookAlong(Vector3.zero, ahead)
					:VectorToWorldSpace(Vector3.new(math.sin(angle), 0, -math.cos(angle)))
				* far
		local under = Kit.floor(spot + Vector3.yAxis * 2)
		spot = if under then under.position + Vector3.yAxis * 0.16 else spot
		-- flat on the ground, the painted side up
		local lie = CFrame.new(spot) * CFrame.Angles(0, i * 2.1, 0) * CFrame.Angles(math.pi / 2, 0, 0)
		local sets = SETS + 0.036 * i
		local lift = 0.42 + 0.03 * i
		local broke: CFrame? = nil
		Shards.run(part, 0, FINALE + 0.12, function(_, age)
			local place = seat(piece)
			part.Size = size * math.min(0.3 + age / 0.12, 1)
			if age < THROWN then
				part.CFrame = place
				return
			end
			local from = broke or place
			broke = from
			local fly = math.clamp((age - THROWN) / 0.2, 0, 1)
			local at = from:Lerp(lie, 1 - (1 - fly) ^ 2) + Vector3.yAxis * (1.7 * math.sin(fly * math.pi))
			local up = smooth((age - lift) / (sets - lift))
			if up > 0 then
				-- it rises on the gold, half round the owner, and drops into its place
				local wide = lie.Position:Lerp(place.Position, up)
				local bow = ahead:Cross(Vector3.yAxis) * (if i % 2 == 0 then 1 else -1)
				at = CFrame.new(wide + (bow * 1.5 + Vector3.yAxis * 0.8) * math.sin(up * math.pi))
					* at.Rotation:Lerp(place.Rotation, up)
			end
			part.CFrame = if age >= sets then place else at
			if skin then
				skin.EmissiveStrength = if age < lift
					then 0
					else 0.5 + 2.6 * math.max(1 - math.abs(age - sets) / 0.16, 0)
			end
			local eye = workspace.CurrentCamera.CFrame.Position
			part.LocalTransparencyModifier = if (part.Position - eye).Magnitude < 2.2
					or (not close and age >= sets)
				then 1
				else 0
		end)
	end

	task.delay(THROWN, function()
		Shards.throw({
			at = ground + Vector3.yAxis * 0.4,
			way = Vector3.new(0, 15, 0) + ahead * 3,
			loose = if close then 6 else 11,
			amount = 16,
			size = 0.5,
			life = 1.1,
			floor = ground.Y,
		})
	end)
	-- the streams: out of the ground between the shards, round the body and into the ring
	for i = 1, 3 do
		local start = i * 2.09 + 0.5
		Wave.stream(0.36 + 0.05 * i, 0.72, 2.2, function(u, age)
			local k = math.clamp(age / 0.55, 0, 1.6) - 0.55 * (1 - u)
			local thick = 0.2
				* math.sin(math.clamp(u, 0.02, 0.98) * math.pi) ^ 0.7
				* math.clamp((0.72 - age) / 0.15, 0, 1)
			k = math.clamp(k, 0, 1)
			local angle = start + 4.4 * k
			local ring = if close
				then workspace.CurrentCamera.CFrame * CFrame.new(0, -3.2, -7)
				else CFrame.new(char:GetPivot().Position - Vector3.yAxis * 3)
			local wide = 2.6 * (1 - 0.35 * k)
			local at = ring
				* Vector3.new(math.cos(angle) * wide, 5 * k ^ 1.3, math.sin(angle) * wide * (if close then 0.4 else 1))
			local home = seat((gold or root) :: BasePart).Position
			return at:Lerp(home, smooth((k - 0.7) / 0.3)), if k <= 0 then 0 else thick
		end)
	end
	task.delay(FINALE, function() -- whole: one line of light through all seams
		if root.Parent then
			state.flush = 1.5
			local at = seat((gold or root) :: BasePart)
			Kit.flash(at.Position, LIGHT, 11)
			Kit.burst(GOLD, at, Shards.GOLD, if close then 1 else 1.7, 26)
		end
	end)
end

Body.GOLD, Body.LIGHT, Body.PALE, Body.RING = GOLD, LIGHT, PALE, RING
Body.smooth = smooth

return Body
