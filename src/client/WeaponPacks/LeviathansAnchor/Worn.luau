--!strict
-- What the Leviathan's Anchor does on the body of its owner: the chain round the forearm, water that runs off the blade,
-- the small beast that swims round it, the blade that leaves the hilt on its chain, and the first draw out of the sea.
local Players = game:GetService("Players")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Beast = require(script.Parent.Beast)
local Water = require(script.Parent.Water)

local Worn = {}

local RED = Color3.fromRGB(255, 74, 58)
local FOAM = Color3.fromRGB(214, 246, 244)
local COLD = Color3.fromRGB(150, 164, 172) -- the metal on the back: quiet
local POMMEL = Vector3.new(0, -2.95, 0)
local RING = Vector3.new(0, 0.55, 0) -- where the blade sits on the hilt: here the chain holds it
local LINK = 0.32 -- studs from link to link, as modelled
local HANG = 9 -- links between the pommel and the forearm
local COIL = 24 -- links round the forearm
local LONGEST = 44 -- links of the flying chain
local WAY = 5.4 -- radians a second of the small beast round the blade
local SMALL = 0.13

export type State = {
	root: BasePart,
	model: Model,
	scale: number,
	power: number,
	flush: number, -- a rush of water after a new charge, dies away
	hidden: number, -- first person: until this moment (os.clock) the weapon itself is not seen
	gone: number, -- until this moment the blade is not on the hilt
	token: number, -- of the last swing
	way: Vector3, -- where the blade moves, a unit vector
}

local states: { [Instance]: State } = setmetatable({}, { __mode = "k" }) :: any

function Worn.of(root: BasePart): State?
	return states[root]
end

local DRIP: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.11, 0.15, 0.06 },
	life = { 0.4, 0.75 },
	speed = { 0, 0.5 },
	spread = 30,
	accel = Vector3.new(0, -24, 0),
	stretch = 1.6,
	orient = Enum.ParticleOrientation.VelocityParallel,
	emission = 0.25,
	brightness = 1.5,
	shades = { 0.2, 0, -0.25 },
	alpha = { 0, 0, 0.3 },
}

-- Chain ----------------------------------------------------------------------------------------------------------------------------

local function link(model: Model): MeshPart?
	local from = model:FindFirstChild("Link")
	if not from or not from:IsA("MeshPart") then
		return nil
	end
	local one = from:Clone()
	for _, child in one:GetChildren() do
		if not child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
	one.CastShadow, one.LocalTransparencyModifier, one.Transparency = false, 0, 0
	return one
end

-- One link between two points; every second one is turned a quarter.
local function lay(part: MeshPart, a: Vector3, b: Vector3, i: number)
	local way = b - a
	if way.Magnitude < 1e-3 then
		return
	end
	part.CFrame = Kit.facing((a + b) / 2, way.Unit) * CFrame.Angles(0, (i % 2) * math.pi / 2, 0)
end

-- The turns round the forearm, welded to it.
local function coil(char: Model, model: Model, scale: number): { MeshPart }
	local list: { MeshPart } = {}
	local arm = char:FindFirstChild("Right Arm")
	if not arm or not arm:IsA("BasePart") then
		return list
	end
	local half = Vector2.new(arm.Size.X, arm.Size.Z) / 2
	local function spot(i: number): Vector3
		local a = i / 11 * 2 * math.pi
		local c, s = math.cos(a), math.sin(a)
		-- a square with round corners, just outside the arm
		local r = 1 / (math.abs(c) ^ 5 + math.abs(s) ^ 5) ^ 0.2
		return Vector3.new(c * r * (half.X + 0.07), arm.Size.Y * (-0.33 + 0.017 * i), s * r * (half.Y + 0.07))
	end
	for i = 1, COIL do
		local one = link(model)
		if not one then
			break
		end
		one.Name, one.Anchored, one.Massless = "Coil", false, true
		one.Size *= 1.1 * scale
		lay(one, spot(i), spot(i + 1), i)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = arm, one, one.CFrame
		weld.Parent = one
		one.Parent = model
		list[i] = one
	end
	return list
end

-- Held ------------------------------------------------------------------------------------------------------------------------------

function Worn.wear(char: Model, root: BasePart, scale: number, model: Model): SoulKit.Worn?
	local state: State = {
		root = root,
		model = model,
		scale = scale,
		power = 0,
		flush = 0,
		hidden = 0,
		gone = 0,
		token = 0,
		way = Vector3.yAxis,
	}
	states[root] = state

	local pieces: { MeshPart } = {}
	local skins: { [string]: SurfaceAppearance } = {}
	for _, one in model:GetChildren() do
		if one:IsA("MeshPart") then
			table.insert(pieces, one)
			local skin = one:FindFirstChildOfClass("SurfaceAppearance")
			if skin then
				skins[one.Name] = skin
			end
		end
	end
	local blade = model:FindFirstChild("Blade")
	local drip = Kit.emitter(DRIP, FOAM, 1)
	drip.Rate, drip.Enabled, drip.LightInfluence = 0, true, 0.4
	drip.Parent = blade or root
	local heart = Instance.new("Attachment")
	heart.Position = Vector3.new(0, 5.04, 0) * scale
	heart.Parent = root
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = RED, 6, 0, false
	light.Parent = heart

	-- the white shape every blade forms from: this one comes up on its chain instead, so the shape stays unseen
	model.ChildAdded:Connect(function(child)
		if child.Name == "Form" then
			child:SetAttribute("Veil", 1)
		end
	end)

	local arm = char:FindFirstChild("Right Arm")
	local coils = coil(char, model, scale)
	local hung: { MeshPart } = {}
	for i = 1, HANG do
		local one = link(model)
		if one then
			one.Name, one.Anchored = "Hung", true
			one.Size *= 1.1 * scale
			one.Parent = model
			hung[i] = one
		end
	end
	local points: { Vector3 }, before: { Vector3 } = {}, {}
	local long = LINK * 1.1 * scale

	local beast: Beast.Creature?
	local level, shown, t = 0, 0, 0
	local near: { [BasePart]: boolean } = {}
	return {
		step = function(dt, goal, power, _pose)
			t += dt
			level = if goal > level then math.min(level + dt / 0.35, goal) else math.max(level - dt / 0.4, goal)
			if power > state.power + 0.05 then
				state.flush = 1
			end
			state.power = power
			state.flush = math.max(state.flush - dt * 1.6, 0)
			shown += math.clamp(power - shown, -dt * 1.4, dt * 2.5)
			local first = ViewAngle.first() and char == Players.LocalPlayer.Character
			local eyes = if first and os.clock() < state.hidden then 0 else 1
			local off = os.clock() < state.gone

			local eye = workspace.CurrentCamera.CFrame.Position
			for _, part in pieces do
				local hide = eyes == 0 or off and (part.Name == "Blade" or part.Name == "Gem")
				if first then -- a wind-up carries it past the eyes: what comes too close is gone, never half see-through
					local at, half = part.CFrame:PointToObjectSpace(eye), part.Size / 2
					local away = (at - at:Max(-half):Min(half)).Magnitude
					local least = if part.Name == "Hilt" then 2.1 else 0.85 -- a grip that large would stand before the foe
					near[part] = away < (if near[part] then least + 0.3 else least)
					hide = hide or near[part] or part.Name == "Link" -- a lone link would float below the foe
				end
				if hide then
					part.LocalTransparencyModifier = 1
				end
			end
			if skins.Gem then
				skins.Gem.EmissiveStrength = 0.05 + level * (1 + 1.6 * shown + 1.5 * state.flush)
			end
			for name, skin in skins do
				skin.Color = COLD:Lerp(Color3.new(1, 1, 1), level)
				if name ~= "Gem" then
					skin.EmissiveStrength = 0.9 * level * Water.night()
				end
			end
			light.Brightness = if off then 0 else level * eyes * (0.1 + 0.25 * shown + 0.25 * state.flush)
			drip.Rate = if off then 0 else level * eyes * (7 + 16 * shown + 50 * state.flush)

			-- the chain: round the arm, and a loose piece from the pommel to it
			local cover = if first then 1 elseif arm and arm:IsA("BasePart") then arm.LocalTransparencyModifier else 0
			for _, one in coils do
				one.LocalTransparencyModifier = cover
			end
			if arm and arm:IsA("BasePart") and #hung == HANG then
				local from = root.CFrame * (POMMEL * scale)
				local to = arm.CFrame * Vector3.new(0, arm.Size.Y * -0.31, arm.Size.Z * 0.5 + 0.1)
				if #points == 0 or (points[1] - from).Magnitude > 7 then
					for i = 1, HANG + 1 do
						points[i] = from:Lerp(to, (i - 1) / HANG)
						before[i] = points[i]
					end
				end
				local small = math.min(dt, 1 / 30)
				for i = 2, HANG do
					local now = points[i]
					points[i] = now + (now - before[i]) * 0.94 - Vector3.yAxis * (60 * small * small)
					before[i] = now
				end
				points[1], points[HANG + 1] = from, to
				for _ = 1, 6 do
					for i = 1, HANG do
						local way = points[i + 1] - points[i]
						local extra = way * (0.5 * (1 - long / math.max(way.Magnitude, 1e-3)))
						if i > 1 then
							points[i] += extra
						end
						if i < HANG then
							points[i + 1] -= extra
						end
					end
				end
				for i, one in hung do
					lay(one, points[i], points[i + 1], i)
					one.LocalTransparencyModifier = if eyes == 0 then 1 else math.max(cover, 1 - level)
				end
			end

			-- the small beast: round the blade and up and down along it, clearer with every charge
			if not beast and level > 0.5 then
				beast = Beast.make(SMALL * scale)
			end
			if beast then
				local clock = t * (WAY + 1.5 * shown)
				local function spot(a: number): Vector3
					return Vector3.new(math.cos(a) * 2.5, 3.4 + 1.5 * math.sin(a * 0.23), math.sin(a) * 1.35) * scale
				end
				local frames, a = table.create(Beast.BONES), clock
				for i = 1, Beast.BONES do
					local at, ahead = spot(a), spot(a + 0.06)
					local out = Vector3.new(at.X, 0, at.Z * 2)
					frames[i] = root.CFrame * CFrame.lookAlong(at, ahead - at, out)
					a -= Beast.SPACING * SMALL * scale / ((ahead - at).Magnitude / 0.06)
				end
				local seen = if off or first then 0 else level * eyes * (0.45 + 0.45 * shown + 0.1 * state.flush)
				beast.lay(frames, 0.25 + 0.2 * math.sin(t * 2), seen)
			end
		end,
		drop = function()
			if states[root] == state then
				states[root] = nil
			end
			if beast then
				beast.drop()
				beast = nil
			end
			drip:Destroy()
			heart:Destroy()
		end,
	}
end

-- On the back the metal dims and the gem goes out.
function Worn.rest(model: Model): SoulKit.Worn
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
				local k = math.min(t / 0.8, 1)
				for skin, from in skins do
					skin.EmissiveStrength = from + (0.04 - from) * k
					skin.Color = Color3.new(1, 1, 1):Lerp(COLD, k)
				end
			end
		end,
		drop = function() end,
	}
end

-- The blade off the hilt -----------------------------------------------------------------------------------------------------------

-- Shows the blade away from the hilt, held by its chain, from `wait` on for `life` seconds. `where` says where the hand
-- of the weapon would be for the flying blade and how much it has grown, `hand` where the hilt is.
local function loose(
	state: State,
	wait: number,
	life: number,
	hand: () -> CFrame,
	where: (age: number) -> (CFrame, number?)
)
	local root, scale = state.root, state.scale
	for _, name in { "Blade", "Gem" } do
		local piece = state.model:FindFirstChild(name)
		if piece and piece:IsA("MeshPart") then
			local copy = piece:Clone()
			for _, child in copy:GetChildren() do
				if not child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			copy.Anchored, copy.CastShadow, copy.LocalTransparencyModifier, copy.Transparency = true, false, 0, 0
			local seat = root.CFrame:ToObjectSpace(piece.CFrame)
			local whole = copy.Size
			Water.run(copy, wait, life, function(part, age)
				local place, grown = where(age)
				local by = grown or 1
				part.Size = whole * by
				part.CFrame = place * CFrame.new(seat.Position * by) * seat.Rotation
			end)
		end
	end
	local size = 1.55 * scale
	for i = 1, LONGEST do
		local one = link(state.model)
		if not one then
			break
		end
		one.Anchored = true
		one.Size *= size
		Water.run(one, wait, life, function(part, age)
			local place, grown = where(age)
			local a, b = hand() * (RING * scale), place * (RING * scale * (grown or 1))
			local far = (b - a).Magnitude
			local links = math.clamp(math.ceil(far / (LINK * size)), 1, LONGEST)
			part.LocalTransparencyModifier = if i > links then 1 else 0
			if i > links then
				return
			end
			-- it sags a little and runs in a wave from the hand
			local function at(k: number): Vector3
				local bow = math.sin(k * math.pi)
				local wave = math.sin(k * 9 - age * 34) * 0.35 * bow * math.max(1 - age * 2.4, 0)
				return a:Lerp(b, k) + Vector3.new(0, wave - bow * far * 0.035, 0)
			end
			lay(part, at((i - 1) / links), at(i / links), i)
		end)
	end
end

-- The block through the own eyes: the pose of the body would show the hilt from below, so a copy is held in the lower
-- right with its relief to the eye. It is small and near, so that it stands before the wave. `going` gives how hard the
-- last blow still shakes it, and nil at the end.
local NEAR = 0.3
local BRACE = Vector3.new(3.7, -5.3, -6)
local LEAN = Vector3.new(-0.3, 0.72, -0.62).Unit

function Worn.brace(state: State, going: (age: number) -> number?)
	local root = state.root
	local face = Vector3.new(-0.22, 0.17, 0.96)
	local pose = CFrame.fromMatrix(BRACE * NEAR, LEAN:Cross(face).Unit, LEAN)
	for _, name in { "Hilt", "Blade", "Gem" } do
		local piece = state.model:FindFirstChild(name)
		if not piece or not piece:IsA("MeshPart") then
			continue
		end
		local copy = piece:Clone()
		for _, child in copy:GetChildren() do
			if not child:IsA("SurfaceAppearance") then
				child:Destroy()
			end
		end
		copy.Anchored, copy.CastShadow, copy.LocalTransparencyModifier, copy.Transparency = true, false, 0, 0
		copy.Size *= NEAR
		local seat = root.CFrame:ToObjectSpace(piece.CFrame)
		seat = CFrame.new(seat.Position * NEAR) * seat.Rotation
		local job: Water.Job
		job = Water.run(copy, 0, 600, function(part, age)
			local shock = going(age)
			if not shock then
				state.hidden = 0
				job.life = 0
				part.LocalTransparencyModifier = 1
				return
			end
			state.hidden = os.clock() + 0.1
			local low = 1 - Water.smooth(age / 0.14)
			part.CFrame = workspace.CurrentCamera.CFrame
				* CFrame.new(0.1 * shock, -1.1 * low - 0.12 * shock, 0.3 * shock)
				* pose
				* CFrame.Angles(0.16 * shock, 0, -0.22 * shock)
				* seat
		end)
	end
end

export type Cast = {
	from: number, -- seconds from now until the blade leaves the hilt
	land: number,
	pull: number, -- the haul begins
	back: number, -- it is on the hilt again
	aim: () -> CFrame, -- the owner's flat frame
	far: number, -- studs
	alive: () -> boolean,
	fly: (tip: () -> CFrame, way: Vector3) -> (), -- when it leaves; the tip with +Y up
	landed: (at: Vector3, way: Vector3) -> (),
	home: () -> (),
}

local GREAT = 0.75 -- how much the thrown anchor grows

-- The third blow: the blade flies out on its chain and is hauled back.
function Worn.cast(state: State, cast: Cast)
	local root, scale = state.root, state.scale
	task.delay(cast.from, function()
		if not root.Parent or not cast.alive() then
			return
		end
		local start, aim = root.CFrame, cast.aim()
		local way = aim.LookVector
		local far = cast.far
		local wall = Kit.ray(aim.Position, way * far)
		if wall then
			far = math.max(wall.Distance - 1, 3)
		end
		-- the hand of the weapon at the far end: the tip is `far` studs away. It grows on its way and comes down
		-- standing, like an anchor on the sea bed: so it towers over whoever it hits, and over the thrower's own head
		local great = 1 + GREAT * math.min(far / 20, 1)
		local down = (way * 0.5 - Vector3.yAxis).Unit
		local goal = aim.Position + way * far - down * 6.4 * scale * great - Vector3.yAxis * 2.4
		local flat = CFrame.fromMatrix(goal, way:Cross(Vector3.yAxis).Unit, down)
		local right = way:Cross(Vector3.yAxis).Unit
		local out, stay, home = cast.land - cast.from, cast.pull - cast.from, cast.back - cast.from
		local now, grown = start, 1
		local function where(age: number): (CFrame, number)
			if age < out then
				local k = age / out
				grown = 1 + (great - 1) * k
				now = start:Lerp(flat, 1 - (1 - k) ^ 1.6)
				-- out in a high arc past the shoulder: from behind the thrower's own head would hide a straight throw
				local arc = math.sin(math.pi * k) * math.min(far / 20, 1)
				now = CFrame.new(now.Position + Vector3.yAxis * (6.5 * arc) + right * (5 * arc))
					* start.Rotation:Lerp(flat.Rotation, math.min(k * 2.2, 1))
					* CFrame.Angles(0, 2 * math.pi * k, 0)
			elseif age < stay then
				now, grown = flat, great
			else
				local k = math.clamp((age - stay) / (home - stay), 0, 1)
				local pulled = k ^ 1.5
				grown = great + (1 - great) * pulled
				local bow = Vector3.yAxis * (math.sin(math.min(pulled, 1) * math.pi) * 4)
					+ right * (math.sin(pulled * math.pi) * 5.5)
				now = flat:Lerp(root.CFrame, pulled) + bow
			end
			return now, grown
		end
		state.gone = os.clock() + home
		loose(state, 0, home, function()
			local char = Players.LocalPlayer.Character
			if char and root:IsDescendantOf(char) and ViewAngle.first() then -- the hand is not seen: from below the picture
				return CFrame.new(workspace.CurrentCamera.CFrame * Vector3.new(2.4, -2.6, -3) - RING * scale)
			end
			return root.CFrame
		end, where)
		cast.fly(function()
			return CFrame.fromMatrix(
				now * Vector3.new(0, 5 * scale * grown, 0),
				way:Cross(Vector3.yAxis).Unit,
				Vector3.yAxis
			)
		end, way)
		task.delay(out, function()
			cast.landed(flat * Vector3.new(0, 5.4 * scale * great, 0), way)
		end)
		task.delay(home, function()
			if root.Parent and states[root] == state then
				state.flush = math.max(state.flush, 0.5)
				cast.home()
			end
		end)
	end)
end

-- The first draw -------------------------------------------------------------------------------------------------------------------

local FINALE = 1.12 -- the blade locks onto the hilt
local ARRIVED = FINALE + 0.24 -- first person: the finished weapon is in the hand
local FLOAT = CFrame.new(0.9, 0.1, -7.5) -- first person: it is put together here, before the eyes

-- The sea opens before the player. A chain runs down into it; two hauls, and the anchor comes up, turns over and locks
-- onto the hilt while the tail of the beast slaps the water behind it.
function Worn.forge(char: Model, state: State, close: boolean, slap: (at: Vector3) -> (), lock: (at: Vector3) -> ())
	local root, scale = state.root, state.scale
	local pivot = char:GetPivot()
	local flat = pivot.LookVector * Vector3.new(1, 0, 1)
	local ahead = if flat.Magnitude > 0.1 then flat.Unit else -Vector3.zAxis
	local far = if close then 8 else 5.5
	local floor = Kit.floor(pivot.Position + ahead * far) or Kit.floor(pivot.Position)
	if not floor then
		return
	end
	local side = ahead:Cross(Vector3.yAxis).Unit
	local started = os.clock()
	if close then
		state.hidden = started + ARRIVED
	end
	state.gone = math.max(state.gone, started + FINALE)

	local function seat(): CFrame -- the hand of the weapon
		if not close then
			return root.CFrame
		end
		local age = os.clock() - started
		local eye = workspace.CurrentCamera.CFrame
			* FLOAT
			* CFrame.Angles(0, 1.6 * (1 - Water.smooth(age / 1.1)), -0.3)
			* CFrame.new(-0.4, -2.4 - 2 * (1 - Water.smooth(age / 0.4)), 0)
		return eye:Lerp(root.CFrame, Water.smooth((age - FINALE) / (ARRIVED - FINALE)))
	end

	-- the sea at the feet
	local sea = Water.frame(floor, 0)
	Water.whirl(sea, 1.05, 0, 1.75, 5)
	Water.whirl(sea * CFrame.new(0, 0.1, 0), 0.62, 0.08, 1.5, 8)
	Water.throw({
		at = floor.position,
		way = Vector3.yAxis * 15,
		loose = 8,
		amount = 8,
		size = 1.1,
		life = 0.8,
		wait = 0.06,
		floor = floor.position.Y,
	})

	-- the hilt is there from the start: the real one fades in later
	local hilt = state.model:FindFirstChild("Hilt")
	if hilt and hilt:IsA("MeshPart") then
		local copy = hilt:Clone()
		for _, child in copy:GetChildren() do
			if not child:IsA("SurfaceAppearance") then
				child:Destroy()
			end
		end
		copy.Anchored, copy.CastShadow, copy.LocalTransparencyModifier, copy.Transparency = true, false, 0, 0
		local at, size = root.CFrame:ToObjectSpace(hilt.CFrame), hilt.Size
		Water.run(copy, 0, if close then ARRIVED else FINALE + 0.1, function(part, age)
			part.Size = size * math.min(0.3 + age / 0.16, 1)
			part.CFrame = seat() * at
		end)
	end

	-- the blade: hangs from the chain with its head down, then turns over
	local deep = floor.position - Vector3.yAxis * 1
	local hung = CFrame.fromMatrix(deep, side, -Vector3.yAxis)
	loose(state, 0.1, (if close then ARRIVED else FINALE + 0.1) - 0.1, seat, function(age)
		local now = age + 0.1
		local up = 3.4 * Water.smooth((now - 0.28) / 0.2) + 5.2 * Water.smooth((now - 0.58) / 0.2)
		local turn = Water.smooth((now - 0.78) / (FINALE - 0.78))
		local from = hung * CFrame.Angles(0, 0.5 * math.sin(now * 7) * (1 - turn), 0) + Vector3.yAxis * up * scale
		local to = seat()
		return from:Lerp(to, turn) + Vector3.yAxis * (math.sin(turn * math.pi) * 1.6)
	end)
	for n, at in { 0.36, 0.66 } do -- the two hauls
		Water.splash(sea, 0.55 + 0.25 * n, at, 0.55)
		Water.throw({
			at = floor.position + Vector3.yAxis,
			way = Vector3.yAxis * (17 + 6 * n),
			loose = 9,
			amount = 7 + 4 * n,
			size = 1,
			life = 0.9,
			wait = at,
			floor = floor.position.Y,
		})
	end

	-- the tail of the beast behind it
	local tail = floor.position + ahead * 6 + side * 1.5
	local ground = Kit.floor(tail)
	if ground then
		local base = CFrame.fromMatrix(ground.position, side, Vector3.yAxis)
		Water.whirl(Water.frame(ground, 1), 0.8, 0.42, 1.2, -5)
		Water.show("Fluke", 0.5, 0.95, function(part, age)
			local rise = Water.smooth(age / 0.32)
			local fall = math.clamp((age - 0.44) / 0.16, 0, 1) ^ 2
			local sink = Water.smooth((age - 0.62) / 0.33)
			local lean = 0.35 * math.sin(age * 9) * (1 - fall) - 1.35 * fall
			part.Transparency = 0.1
			Water.put(part, base * CFrame.new(0, -7.6 * (1 - rise) - 3 * sink, 0) * CFrame.Angles(-lean, 0, 0), 0.72)
		end)
		task.delay(1.1, function()
			slap(ground.position)
			Water.splash(Water.frame(ground, 0), 1.35, 0, 0.6)
		end)
	end

	task.delay(FINALE, function() -- it locks: columns left and right, water off the blade
		if not root.Parent then
			return
		end
		state.flush = 1.6
		local at = seat() * (Vector3.new(0, 3.5, 0) * scale)
		lock(at)
		for i = -1, 1, 2 do
			local spot = Kit.floor(pivot.Position + side * i * 4.6 + ahead * 3)
			if spot then
				Water.spout(Water.frame(spot, i), 0.62, 0.02, 0.12)
			end
		end
		Water.throw({
			at = at,
			way = ahead * 6 + Vector3.yAxis * 8,
			loose = if close then 6 else 13,
			amount = 14,
			size = if close then 0.6 else 1.1,
			life = 0.75,
		})
	end)
end

Worn.RED = RED
Worn.FOAM = FOAM

return Worn
