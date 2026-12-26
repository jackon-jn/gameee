--!strict
-- The big moments of the Sun Spear: the desert that rises round its owner and becomes the staff (`reveal`, `draw`), and
-- the Sandstorm, a tornado that throws everyone it caught into the sky before the staff itself, as tall as a house,
-- falls on them and nails them to the ground (`storm`).
-- A tornado is a cloud of sand and dust that turns as one body (`funnel`), with grains torn along round it: no strips.
-- Cosmetic and local: who is dragged and hurt is worked out by the server (Systems/Combat).
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Eco = require(ReplicatedStorage.Shared.Ecosystem)
local StormLift = require(ReplicatedStorage.Shared.StormLift)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Client = script.Parent.Parent
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local Cinema = require(script.Parent.Cinema)
local SandBolt = require(script.Parent.SandBolt)
local SoulKit = require(script.Parent.SoulKit)

local Sandstorm = {}

local CORE, SAND, DARK = SandBolt.CORE, SandBolt.SAND, SandBolt.DARK
local PALE, TAN, EARTH = Color3.fromRGB(250, 220, 168), Color3.fromRGB(226, 180, 120), Color3.fromRGB(172, 122, 74)
local PLANTED = 1.42 -- seconds into the first drawing at which the staff is planted (StyleClips, `summon`)
local FORMED = 0.62 -- and at which it starts to form in the hand
local TALL = 13 -- studs, the tornado
local LEVELS = 8 -- rings of dust in a tornado, one above the other
local SPEAR = 2.8 -- times the size of the staff
local HANG = 22.5 -- studs above the floor where the head of the giant staff forms
local FALL = 0.17 -- seconds it falls; for the last of them (StormLift.SLAM) it has the caught one on its point
local STAND = 0.55 -- seconds it stands in the ground before it is sand again

local STREAK: Kit.Spec = { -- sand that is torn along by the wind, drawn out by its speed
	texture = Kit.T.dot,
	size = { 0.3, 0.22, 0.05 },
	life = { 0.35, 0.8 },
	speed = { 10, 26 },
	spread = 24,
	drag = 1.5,
	emission = 0.35,
	brightness = 1.7,
	shades = { 0.25, 0, -0.3 },
	alpha = { 0.1, 0, 0.3, 1 },
}
local DUST: Kit.Spec = { -- a lump of the cloud a tornado is made of; it turns with the cloud
	texture = "rbxassetid://528256032",
	flipbook = false,
	size = { 0.8, 1, 1.15 },
	life = { 0.35, 0.7 },
	speed = { 0.2, 0.8 },
	spread = 30,
	rot = { -16, 8 }, -- lying: drawn out along the wind by SMEAR
	emission = 0,
	brightness = 1.5,
	shades = { 0.08, 0, -0.2 },
	alpha = { 1, 0.15, 0.25, 1 },
	locked = true,
}
local SMEAR = -0.7 -- squash of the lumps, wider than high
local STREAM: Kit.Spec = table.clone(DUST) -- dust that is left hanging where a stream of sand went
STREAM.locked, STREAM.life, STREAM.size, STREAM.rot = false, { 0.18, 0.34 }, { 0.5, 0.9, 1.2 }, { 0, 360 }
local HAZE: Kit.Spec = table.clone(STREAM) -- the same dust in big soft clouds: torn off a storm, or rolling over the floor
HAZE.size, HAZE.life, HAZE.alpha, HAZE.drag = { 1.2, 2.6, 3.4 }, { 0.45, 0.9 }, { 0.6, 0.3, 0.5, 1 }, 2
local BIT: Kit.Spec = { -- a grain that turns with the cloud
	texture = Kit.T.dot,
	size = { 0.13, 0.16 },
	life = { 0.3, 0.5 },
	speed = { 0.5, 1 },
	emission = 0,
	brightness = 1.2,
	shades = { 0, 0 },
	alpha = { 0, 0, 1 },
	locked = true,
	zOffset = 1,
}

local function hear(wait: number, root: BasePart, role: string, volume: number)
	task.delay(wait, function()
		if root.Parent then
			Kit.play(role, root, { volume = volume })
		end
	end)
end

-- Moves things for `seconds`: `step(share, dt)` each frame, then `done`.
local function run(seconds: number, step: (k: number, dt: number) -> (), done: (() -> ())?)
	local born = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt)
		local k = math.min((os.clock() - born) / seconds, 1)
		step(k, dt)
		if k >= 1 then
			link:Disconnect()
			if done then
				done()
			end
		end
	end)
end

-- A tornado of sand on `foot()` for `seconds`: `low` studs wide (radius) at the floor, `wide` at `tall`. Each ring of it
-- is a spinning part that the lumps of dust turn with; `scale` is the size of the lumps and grains.
local function funnel(foot: () -> Vector3?, seconds: number, tall: number, low: number, wide: number, scale: number)
	local start = foot()
	if not start then
		return
	end
	local rings: { { part: Part, k: number, turn: number, clouds: { ParticleEmitter } } } = {}
	for i = 1, LEVELS do
		local k = (i - 0.5) / LEVELS
		local radius = low + (wide - low) * k ^ 1.4
		local part = Kit.part("Sandstorm")
		part.Size = Vector3.new(radius * 2, tall / LEVELS * 1.5, radius * 2)
		part.CFrame = CFrame.new(start + Vector3.new(0, tall * k, 0))
		local lump = (radius * 0.55 + tall / LEVELS * 0.6) * scale
		local clouds = {}
		for j, color in { TAN, PALE, EARTH, EARTH } do
			local cloud = if j == 4 then Kit.emitter(BIT, color, 1) else Kit.emitter(DUST, color, lump)
			cloud.Shape = Enum.ParticleEmitterShape.Cylinder
			cloud.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
			cloud.ShapeStyle = if j == 1
				then Enum.ParticleEmitterShapeStyle.Volume
				else Enum.ParticleEmitterShapeStyle.Surface
			cloud.LightInfluence = 0.4
			cloud.Rate = ({ 34, 40, 24, 60 })[j]
			if j < 4 then
				cloud.Squash = NumberSequence.new(SMEAR)
			end
			cloud.Enabled = true
			cloud.Parent = part
			cloud:Emit(8)
			table.insert(clouds, cloud)
		end
		table.insert(rings, { part = part, k = k, turn = math.random() * 6.28, clouds = clouds })
	end
	local grains = Kit.stream(STREAK, CFrame.new(start), SAND, scale * 0.6, 200)
	local loose = Kit.stream(HAZE, CFrame.new(start), TAN, scale * 0.8, 24) -- puffs that break away at the foot
	local rest = DUST.life[2]
	local born = os.clock()
	local blowing = true
	run(seconds + rest, function(_, dt)
		local t = os.clock() - born
		local at = foot() or start
		start = at
		for _, ring in rings do
			ring.turn -= dt * (13 - 6 * ring.k)
			local sway = Vector3.new(math.sin(t * 5 + ring.k * 4), 0, math.cos(t * 4 + ring.k * 5))
				* wide
				* 0.16
				* ring.k
			ring.part.CFrame = CFrame.new(at + sway + Vector3.new(0, tall * ring.k, 0)) * CFrame.Angles(0, ring.turn, 0)
		end
		if not blowing then
			return
		elseif t >= seconds then
			blowing = false
			Kit.finish(grains)
			Kit.finish(loose)
			for _, ring in rings do
				for _, cloud in ring.clouds do
					cloud.Enabled = false
				end
			end
			return
		end
		local turn = -t * 42
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local high = (t * 6) % 1
		local spot = at + out * (low + (wide - low) * high) * 1.15 + Vector3.new(0, 0.5 + tall * high, 0)
		grains.attachment.WorldCFrame = Kit.facing(spot, Vector3.new(out.Z, 0.7, -out.X))
		loose.attachment.WorldCFrame = CFrame.new(at - out * (low + 1.5) + Vector3.new(0, 0.7, 0))
	end, function()
		for _, ring in rings do
			ring.part:Destroy()
		end
	end)
end

-- Dust that runs outward over the floor from `at`, or inward if `fast` is below 0.
local function rush(at: Vector3, amount: number, radius: number, scale: number, fast: number)
	for i = 1, amount do
		local out = CFrame.new(at) * CFrame.Angles(0, i / amount * math.pi * 2, 0) * CFrame.new(0, 0.6, -radius)
		local way = out.LookVector * math.sign(fast) + Vector3.new(0, 0.18, 0)
		Kit.shoot(
			HAZE,
			Kit.facing(out.Position, way),
			if i % 2 == 0 then PALE else TAN,
			2,
			math.abs(fast) * 0.6,
			math.abs(fast)
		)
		Kit.burst(STREAK, Kit.facing(out.Position, way), if i % 2 == 0 then SAND else CORE, scale, 4)
	end
end

-- Streams of dust that spiral up from the floor round `root` and end in the head of the staff.
local function gather(root: BasePart, handle: BasePart, amount: number, seconds: number, far: number)
	for i = 1, amount do
		local start, tall = i / amount * math.pi * 2, 1.5 + math.random() * 3.5
		local color = ({ PALE, TAN, EARTH })[i % 3 + 1]
		local dust = Kit.stream(STREAM, CFrame.new(root.Position), color, 0.7 + math.random() * 0.4, 70)
		local bits = Kit.stream(SandBolt.GRAIN, CFrame.new(root.Position), SAND, 0.9, 30)
		run(seconds * (0.8 + 0.4 * math.random()), function(k)
			if not (root.Parent and handle.Parent) then
				return
			end
			local turn, out = start - k * math.pi * 2.6, far * (1 - 0.45 * k)
			local round = root.Position
				+ Vector3.new(math.cos(turn) * out, -2.8 + tall * k ^ 0.7 + 1.2 * k, math.sin(turn) * out)
			local into = math.clamp((k - 0.55) / 0.45, 0, 1) ^ 2
			local at = CFrame.new(round:Lerp(handle.CFrame * SandBolt.HEAD, into))
			dust.attachment.WorldCFrame, bits.attachment.WorldCFrame = at, at
		end, function()
			Kit.finish(dust)
			Kit.finish(bits)
		end)
	end
end

-- The first drawing: the floor turns to sand, a whirlwind closes round the owner, its streams run into the raised hand
-- and stand there as a staff; when it is planted the storm is thrown outward.
function Sandstorm.reveal(char: Model, id: string, handle: BasePart)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local glow = WeaponStyles.DATA[id].glow
	local function alive(): boolean
		return root.Parent ~= nil and handle.Parent ~= nil
	end
	gather(root, handle, 14, 0.95, 6.5)
	-- the point the sand runs into: the head of the staff, wherever the hand carries it
	local tip = Kit.part("SandTip")
	tip.Position = root.Position
	local wind = Kit.loop("sand_wind", tip, { volume = 0.7 })
	run(PLANTED, function()
		if alive() then
			tip.Position = handle.CFrame * SandBolt.HEAD
		end
	end, function()
		wind:stop(0.3)
		Debris:AddItem(tip, 0.4)
	end)
	Kit.play("sand_gust", root, { volume = 0.7 })
	hear(0.3, root, "sand_hiss", 0.8)
	hear(FORMED - 0.24, root, "sand_whoosh", 0.5)
	hear(PLANTED - 0.6, root, "sand_rise", 0.7)
	-- a low whirl of sand round the legs: the owner stays in view
	funnel(function()
		return if alive() then root.Position - Vector3.new(0, 2.8, 0) else nil
	end, FORMED, 2.6, 4.2, 5, 0.42)
	-- then it stands on the raised staff, open to the sky, and comes down with it
	task.delay(FORMED - 0.1, function()
		if alive() then
			funnel(function()
				return if alive() then handle.CFrame * SandBolt.HEAD else nil
			end, PLANTED - FORMED, 7, 0.4, 4.2, 0.75)
		end
	end)
	-- it runs down the staff while the staff appears
	for i = 0, 5 do
		task.delay(FORMED + 0.08 * i, function()
			if alive() then
				local at = handle.CFrame * Vector3.new(0, 4.4 - i * 1.5, 0)
				Kit.burst(SandBolt.SPRAY, CFrame.new(at), if i % 2 == 0 then CORE else SAND, 0.7, 9)
			end
		end)
	end
	task.delay(PLANTED - 0.3, function()
		if alive() then
			Kit.burst(SoulKit.STAR, CFrame.new(handle.CFrame * SandBolt.HEAD), CORE, 0.55, 1) -- the sun wakes
		end
	end)
	task.delay(PLANTED, function()
		if not alive() then
			return
		end
		local at = Kit.ground(root.Position)
		local head = handle.CFrame * SandBolt.HEAD
		Kit.play("sand_strike", at, { volume = 0.5 })
		Kit.play("soul_thump", at, { volume = 0.45 })
		Kit.play("sand_hiss", at, { volume = 0.6 })
		hear(0.08, root, "sand_rumble", 0.6)
		Kit.burst(SoulKit.STAR, CFrame.new(head), CORE, 1.1, 1)
		Kit.flash(head, glow, 18)
		rush(at, 14, 2.5, 1.1, 38)
		Kit.burst(SandBolt.SPRAY, CFrame.new(at), SAND, 1.5, 36)
		Kit.shoot(SoulKit.LINES, CFrame.new(head), glow, 16, 16, 40)
		local floor = Kit.floor(root.Position)
		if floor then
			Kit.crater(floor, 5, 8, 0.8, false)
			Kit.fling(floor, 12, 30, 0.45)
		end
		Cinema.lens(char, 2, 0.06, 5)
		Feel.shake(0.4, at, 40)
	end)
end

-- Every later drawing: one low gust that hands it over; the owner stays in view.
function Sandstorm.draw(char: Model, handle: BasePart)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	funnel(function()
		return if root.Parent then root.Position - Vector3.new(0, 2.8, 0) else nil
	end, 0.3, 1.6, 2.8, 4, 0.35)
	gather(root, handle, 6, 0.32, 4)
	Kit.play("sand_gust", root, { volume = 0.5, pitch = 1.2 })
	task.delay(0.3, function()
		if handle.Parent then
			Kit.burst(SoulKit.STAR, CFrame.new(handle.CFrame * SandBolt.HEAD), CORE, 0.45, 1)
			Kit.burst(SandBolt.GRAIN, CFrame.new(handle.CFrame * SandBolt.HEAD), CORE, 1.4, 14)
		end
	end)
end

-- Carries a caught `target` whose body no physics moves (a practice dummy, a creature that a script moves), on this
-- client alone; everyone else is thrown by the server, by the same times (Systems/Combat).
local function carry(target: Model, spot: Vector3, high: number, delay: number, held: string?)
	local root = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
	if
		not (root and root:IsA("BasePart") and root.Anchored)
		or StormLift.heavy(target)
		or target:GetAttribute("Carried")
	then
		return
	end
	target:SetAttribute("Carried", true)
	local creature = target:HasTag(Eco.TAGS.creature)
	local half = root.Size.Y / 2
	local from = root.CFrame
	local pivot = from:ToObjectSpace(target:GetPivot()) -- the parts of a dummy are not joined: the whole model moves
	local rest = if creature then half else 3 -- from the floor to the middle of the body
	local lying = if creature then math.max(root.Size.Z / 2, 1.1) else 1.1 -- and when it is on its back
	local whole = delay + StormLift.DOWN + StormLift.UP
	-- it flies through the same middle as the players: solid, it would knock them out of the storm
	local solid: { BasePart } = {}
	for _, part in target:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			part.CanCollide = false
			table.insert(solid, part)
		end
	end
	run(whole, function(k)
		if not root.Parent then
			return
		end
		local t = k * whole
		local pull, up, flat = StormLift.pose(t, delay, held)
		-- a dummy goes home as it stands up; a creature stays where the server has put it
		local there = if t > delay and not creature then flat else pull
		if held and t > delay and not creature then
			there = 1 - math.min((t - delay) / StormLift.UP, 1)
		end
		local place = from.Position:Lerp(spot + Vector3.new(0, rest, 0), there)
		local floor = Vector3.new(0, (lying - rest) * flat, 0)
		local spin = math.max(t - StormLift.PULL, 0) * -11 * (if held or t > delay then 0 else 1)
		local frame = CFrame.new(place + floor + Vector3.new(0, (high - rest) * up, 0))
			* CFrame.Angles(0, spin, 0)
			* from.Rotation
			* CFrame.Angles(flat * math.pi / 2, 0, 0)
		if creature then
			target:SetAttribute("Lifted", frame * CFrame.new(0, -half, 0)) -- read by Systems/Ecosystem
		else
			target:PivotTo(frame * pivot)
		end
	end, function()
		target:SetAttribute("Carried", nil)
		target:SetAttribute("Lifted", nil)
		if root.Parent and not creature then
			target:PivotTo(from * pivot)
		end
		for _, part in solid do
			part.CanCollide = true
		end
	end)
end

-- The same for all of `caught` (in the order of StormLift) in the summon of a weapon pack at `at`; returns the ground
-- there. Those held "still" stand where they are.
function Sandstorm.carryAll(at: Vector3, caught: { Model }, rules: WeaponPowers.Storm): Vector3
	local ground, high = StormLift.room(at, caught)
	if rules.held ~= "still" then
		for i, target in caught do
			carry(target, ground + StormLift.spot(i, #caught), high, rules.delay, rules.held)
		end
	end
	return ground
end

-- The storm of a full hourglass at `at`, where its shot ended: it throws `caught` (in the order of StormLift) into the
-- sky, and the giant staff nails them to the ground when `delay` is over.
function Sandstorm.storm(char: Model, id: string, at: Vector3, caught: { Model })
	local power = WeaponPowers.DATA[id].burst.storm
	if not power then
		return
	end
	local glow, delay, radius = WeaponStyles.DATA[id].glow, power.delay, power.radius
	local floor = Kit.floor(at)
	local ground, high = StormLift.room(at, caught)
	local big = 0 -- studs by which the middle of the tallest caught creature is higher than that of a person
	for _, target in caught do
		local root = target.PrimaryPart
		if root and target:HasTag(Eco.TAGS.creature) and high >= StormLift.HIGH and not StormLift.heavy(target) then
			big = math.clamp(root.Size.Y / 2 - 3, big, 12)
		end
	end
	high += big
	local grown = 1 + big / TALL
	local spear, hang = SPEAR * (1 + big / 16), HANG + big * 1.6
	for i, target in caught do
		carry(target, ground + StormLift.spot(i, #caught), high, delay)
	end
	funnel(function()
		return ground
	end, delay - 0.3, TALL * grown, 0.9 * grown, 4.2 * grown, 0.9) -- thin enough at the strike to see who is nailed down
	rush(ground, 10, radius * 0.9, 1, -26) -- the floor is drawn in
	if floor then
		Kit.fling(floor, 10, 42, 0.5)
	end
	Feel.shake(0.25, ground, 60)
	Kit.play("sand_gust", ground, { volume = 0.3 }) -- under the strike, which is the loudest of all
	Kit.play("sand_hiss", ground, { volume = 0.25 })
	task.delay(delay - 0.6, Kit.play, "sand_rise", ground)
	task.delay(StormLift.PULL, function() -- the throw
		Kit.play("sand_whoosh", ground, { volume = 0.9, pitch = 0.8 })
		Kit.burst(SandBolt.SPRAY, CFrame.new(ground), SAND, 2, 40)
		rush(ground, 8, 2, 1, 24)
		Feel.shake(0.3, ground, 60)
	end)

	-- once they hang in the middle the staff forms above, waits, and falls with the caught one on its point
	local down = -Vector3.yAxis
	local model, core, grow = SandBolt.spear(id, Kit.facing(ground + Vector3.new(0, hang, 0), down), true)
	local wind = Kit.loop("sand_wind", core)
	local point = 1.6 * spear * 0.55 -- the blades are in the ground by then
	local streak: Part? = nil
	run(delay, function(k)
		local t = k * delay
		local fall = math.clamp((t - (delay - FALL)) / (FALL - StormLift.SLAM), 0, 1)
		local _, up = StormLift.pose(t, delay)
		local top = hang + 2 * math.min(t / 0.6, 1)
		grow(spear * math.clamp((t - StormLift.STAFF) / 0.3, 0.02, 1))
		core.CFrame = Kit.facing(ground + Vector3.new(0, top + (high * up + point - top) * fall, 0), down)
			* CFrame.Angles(0, 9 * (1 - k) ^ 2, 0)
		if fall > 0 and not streak then
			streak = Kit.trail(core.Position, glow, 5, 0.22)
			wind:stop(0.12) -- a breath of quiet makes the strike bigger
		end
		if streak then
			streak.Position = core.Position
		end
	end, function()
		if streak then
			Kit.dropTrail(streak)
		end
		-- the strike: the tornado is torn open and thrown over the floor
		wind:stop(0.25)
		Kit.play("sand_strike", ground, { volume = 1.3 })
		Kit.play("soul_thump", ground, { volume = 1.1 })
		Kit.play("sand_hit", ground, { volume = 0.6 })
		task.delay(0.08, Kit.play, "sand_rumble", ground)
		Kit.burst(SoulKit.STAR, CFrame.new(ground + Vector3.new(0, 3, 0)), CORE, 1.4, 1)
		Kit.flash(ground + Vector3.new(0, 4, 0), glow, 24)
		Kit.shape("ring", {
			cframe = CFrame.new(ground + Vector3.new(0, 0.3, 0)),
			from = Vector3.new(3, 2.4, 3),
			to = Vector3.new(power.blast * 2.4, 0.4, power.blast * 2.4),
			color = glow,
			life = 0.3,
			alpha = { 0.1, 1 },
		})
		rush(ground, 20, 3, 1.7, 56)
		Kit.shoot(SoulKit.LINES, CFrame.new(ground + Vector3.new(0, 1, 0)), glow, 34, 34, 80)
		Kit.burst(SandBolt.SPRAY, CFrame.new(ground), SAND, 2.4, 70) -- a crown of sand
		Kit.burst(SoulKit.INKBURST, CFrame.new(ground + Vector3.new(0, 1, 0)), DARK, 1.2, 7)
		if floor then
			Kit.crater(floor, power.blast * 0.95, 11, 1.3, false)
			Kit.fling(floor, 18, 46, 0.7)
		end
		Feel.shake(0.7, ground, 80)
		Cinema.lens(char, 3, 0.05, 6)
		-- it stands there, then it is sand
		task.delay(STAND, function()
			for i = 0, 10 do -- up the whole staff
				local spot = core.CFrame * (Vector3.new(0, 1.5 - i, 0) * spear)
				Kit.burst(SandBolt.GRAIN, CFrame.new(spot), if i % 2 == 0 then CORE else SAND, 2.4, 12)
				Kit.burst(HAZE, CFrame.new(spot), SAND, 0.9, 2)
			end
			model:Destroy()
		end)
	end)
end

return Sandstorm
