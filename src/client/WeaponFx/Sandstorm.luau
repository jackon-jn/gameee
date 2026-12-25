--!strict
-- The big moments of the Sun Spear: the desert that rises round its owner and becomes the staff (`reveal`, `draw`), and
-- the Sandstorm, a tower of torn sand that drags everyone in before a giant spear falls into its eye (`storm`).
-- The tower is a stack of funnels of thin turns, each turning at its own speed, with torn strips flying round them.
-- Cosmetic and local: who is dragged and hurt is worked out by the server (Systems/Combat).
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
local COPPER = Color3.fromRGB(176, 104, 42)
local COLORS = { DARK, COPPER, SAND, COPPER, CORE, DARK, SAND } -- by layer of the tower, from the floor up
local PLANTED = 1.42 -- seconds into the first drawing at which the staff is planted (StyleClips, `summon`)
local FORMED = 0.62 -- and at which it starts to form in the hand
local LAYERS = 8
local TALL = 18 -- studs, the tower
local SPEAR = 7 -- times the size of the blade halves on the staff
local HANG = 24 -- studs above the floor where the giant spear forms
local FALL = 0.13 -- seconds it falls
local STAND = 0.4 -- seconds it stands in the ground before it is sand again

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
local HAZE: Kit.Spec = table.clone(SoulKit.PUFF) -- the brown air inside a storm
HAZE.emission, HAZE.brightness, HAZE.alpha = 0.15, 1.2, { 1, 0.35, 0.5, 1 }
HAZE.size, HAZE.life = { 1.6, 3, 3.6 }, { 0.5, 0.9 }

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

local function tilted(position: Vector3, most: number): CFrame
	local lean = math.rad(most)
	return CFrame.new(position)
		* CFrame.Angles((math.random() - 0.5) * 2 * lean, math.random() * 6.28, (math.random() - 0.5) * 2 * lean)
end

-- Something that turns: `from` and `wide` studs across, `low` and `tall` studs high.
local function turning(kind: string, frame: CFrame, from: Vector3, to: Vector3, color: Color3, life: number, more: any?)
	local options: any = {
		cframe = frame,
		from = from,
		to = to,
		color = color,
		life = life,
		alpha = { 0.6, 0.1, 0.25, 1 },
		material = if color == DARK or color == COPPER then Enum.Material.SmoothPlastic else Enum.Material.Neon,
		spin = -700,
	}
	for key, value in more or {} do
		options[key] = value
	end
	Kit.shape(kind, options)
end

-- One flat whirl of torn strips, `wide` studs across at the end.
local function whirl(frame: CFrame, from: number, wide: number, color: Color3, life: number, more: any?)
	local flat = Vector3.new(1, 0.16, 1)
	turning("whirl", frame, flat * from, flat * wide, color, life, more)
end

-- One funnel of thin turns, wide at the top, `tall` studs high.
local function twist(frame: CFrame, from: number, wide: number, tall: number, color: Color3, life: number, more: any?)
	local low, high = Vector3.new(from, tall, from), Vector3.new(wide, tall, wide)
	turning("twist", frame, low, high, color, life, more)
end

-- The sand and dust inside a funnel, so that it reads as a storm and not as a coil: they climb round `foot()` for
-- `seconds`, `low` studs out at the floor and `wide` studs out at `tall`.
local function fill(foot: () -> Vector3?, seconds: number, tall: number, low: number, wide: number, scale: number)
	local start = foot() or Vector3.zero
	local up = Kit.stream(STREAK, CFrame.new(start), SAND, scale * 0.75, 160)
	local haze = Kit.stream(HAZE, CFrame.new(start), COPPER, scale, 70)
	run(seconds, function(k)
		local at = foot()
		if not at then
			return
		end
		local turn = -k * seconds * 42
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local high = (k * seconds * 6) % 1
		local spot = at + out * (low + (wide - low) * high) + Vector3.new(0, 0.5 + tall * high, 0)
		up.attachment.WorldCFrame = Kit.facing(spot, Vector3.new(out.Z, 0.7, -out.X))
		haze.attachment.WorldCFrame =
			CFrame.new(at - out * (low + (wide - low) * high) * 0.6 + Vector3.new(0, 0.6 + tall * high, 0))
	end, function()
		Kit.finish(up)
		Kit.finish(haze)
	end)
end

-- Dust that runs outward over the floor from `at`.
local function rush(at: Vector3, amount: number, radius: number, scale: number, fast: number)
	for i = 1, amount do
		local out = CFrame.new(at) * CFrame.Angles(0, i / amount * math.pi * 2, 0) * CFrame.new(0, 0.6, -radius)
		local way = out.LookVector + Vector3.new(0, 0.18, 0)
		Kit.shoot(SoulKit.PUFF, Kit.facing(out.Position, way), SAND, 2, fast * 0.6, fast)
		Kit.burst(STREAK, Kit.facing(out.Position, way), if i % 2 == 0 then SAND else CORE, scale, 4)
	end
end

-- Streams of sand that spiral up from the floor round `root` and end in the head of the staff.
local function gather(root: BasePart, handle: BasePart, amount: number, seconds: number, far: number)
	for i = 1, amount do
		local start, tall = i / amount * math.pi * 2, 1.5 + math.random() * 3.5
		local color = if i % 4 == 0 then CORE elseif i % 2 == 0 then SAND else DARK
		local part = Kit.trail(root.Position, color, 0.14 + math.random() * 0.22, 0.24)
		local line = part:FindFirstChildOfClass("Trail")
		if line and color == DARK then
			line.LightEmission, line.Brightness = 0, 1
		end
		run(seconds * (0.8 + 0.4 * math.random()), function(k)
			if not (root.Parent and handle.Parent) then
				return
			end
			local turn, out = start - k * math.pi * 2.6, far * (1 - 0.45 * k)
			local round = root.Position
				+ Vector3.new(math.cos(turn) * out, -2.8 + tall * k ^ 0.7 + 1.2 * k, math.sin(turn) * out)
			local into = math.clamp((k - 0.55) / 0.45, 0, 1) ^ 2
			part.Position = round:Lerp(handle.CFrame * SandBolt.HEAD, into)
		end, function()
			Kit.burst(SandBolt.GRAIN, CFrame.new(part.Position), CORE, 1.2, 3)
			Kit.dropTrail(part)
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
	local feet = CFrame.new(0, -2.7, 0)
	whirl(feet, 2, 15, DARK, 1.35, { ride = root, spin = -420 })
	whirl(feet + Vector3.new(0, 0.25, 0), 1, 11, SAND, 1.3, { ride = root, spin = -760 })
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
	fill(function()
		return if alive() then root.Position - Vector3.new(0, 2.8, 0) else nil
	end, FORMED + 0.1, 7, 6, 1.5, 1.1)
	task.delay(FORMED, function()
		if alive() then
			fill(function()
				return if alive() then handle.CFrame * SandBolt.HEAD else nil
			end, PLANTED - FORMED, 6.5, 0.6, 4, 0.8)
		end
	end)
	-- the whirlwind stands round the owner, wide at the floor, and narrows upward to the hand
	for i = 1, 9 do
		task.delay(0.04 * i, function()
			if alive() then
				local k = (i - 1) / 8
				local wide = 13.5 - 7 * k
				local frame = tilted(Vector3.new(0, -2.4 + 7 * k, 0), 9)
				local more = { ride = root, spin = -(560 + 60 * i), alpha = { 1, 0, 0.1, 1 } }
				more.drift = Vector3.new(0, 2, 0)
				twist(
					frame * CFrame.Angles(math.pi, 0, 0),
					wide,
					wide * 0.7,
					1.7,
					COLORS[(i - 1) % #COLORS + 1],
					0.62,
					more
				)
				if i % 2 == 0 then
					whirl(frame, wide * 1.5, wide * 1.1, if i % 4 == 0 then CORE else SAND, 0.6, more)
				end
			end
		end)
	end
	-- then it stands on the raised staff, a funnel open to the sky, and comes down with it
	for i = 1, 8 do
		task.delay(FORMED + 0.03 * i, function()
			if alive() then
				local k = (i - 1) / 7
				local wide = 1.6 + 8.5 * k ^ 1.3
				local left = PLANTED - FORMED - 0.03 * i + 0.04
				local frame = tilted(Vector3.new(0, 0.8 + 6 * k, 0), 12)
				local more = { ride = tip, spin = -(1200 - 80 * i), alpha = { 0.4, 0, 0, 0.2 } }
				twist(frame, wide * 0.3, wide, 1.7, COLORS[(i - 1) % #COLORS + 1], left, more)
				if i % 2 == 0 then
					whirl(frame, wide * 0.8, wide * 1.7, if i % 4 == 0 then CORE else SAND, left, more)
				end
			end
		end)
	end
	-- it runs down the staff while the staff appears
	for i = 0, 5 do
		task.delay(FORMED + 0.08 * i, function()
			if alive() then
				local at = handle.CFrame * Vector3.new(0, 4.4 - i * 1.5, 0)
				Kit.burst(SandBolt.SPRAY, CFrame.new(at), if i % 2 == 0 then CORE else SAND, 0.7, 9)
				whirl(CFrame.new(at) * handle.CFrame.Rotation, 3.2, 1.2, SAND, 0.3, { spin = -1200 })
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
		twist(CFrame.new(at + Vector3.new(0, 1.6, 0)), 5, 21, 3.4, COPPER, 0.42, { spin = -420, alpha = { 0, 0.1, 1 } })
		Kit.burst(SoulKit.STAR, CFrame.new(head), CORE, 1.1, 1)
		Kit.flash(head, glow, 18)
		whirl(CFrame.new(at + Vector3.new(0, 0.5, 0)), 4, 24, SAND, 0.55, { spin = -300 })
		whirl(CFrame.new(at + Vector3.new(0, 0.9, 0)), 3, 17, CORE, 0.38, { spin = -380 })
		whirl(CFrame.new(at + Vector3.new(0, 0.3, 0)), 5, 28, DARK, 0.8, { spin = -160 })
		rush(at, 10, 2.5, 1.1, 34)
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

-- Every later drawing: one gust that hands it over.
function Sandstorm.draw(char: Model, handle: BasePart)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	whirl(CFrame.new(0, -2.4, 0), 3, 11, SAND, 0.42, { ride = root })
	whirl(tilted(Vector3.new(0, -0.6, 0), 12), 8, 5, COPPER, 0.4, { ride = root, spin = -900 })
	for i = 1, 4 do -- torn strips that climb round the body
		whirl(
			tilted(Vector3.new(0, i - 1.6, 0), 14),
			7 - i,
			9 - i,
			if i % 2 == 0 then CORE else SAND,
			0.26 + 0.05 * i,
			{
				ride = root,
				spin = -900 - 80 * i,
				drift = Vector3.new(0, 5, 0),
			}
		)
	end
	gather(root, handle, 6, 0.32, 4)
	Kit.play("sand_gust", root, { volume = 0.5, pitch = 1.2 })
	task.delay(0.3, function()
		if handle.Parent then
			Kit.burst(SoulKit.STAR, CFrame.new(handle.CFrame * SandBolt.HEAD), CORE, 0.45, 1)
			Kit.burst(SandBolt.GRAIN, CFrame.new(handle.CFrame * SandBolt.HEAD), CORE, 1.4, 14)
		end
	end)
end

-- The tower at `at` for `seconds`, `radius` studs of floor round it.
local function tower(at: Vector3, radius: number, seconds: number)
	for i = 1, LAYERS do
		local k = (i - 1) / (LAYERS - 1)
		local late = 0.03 * i
		task.delay(late, function()
			local wide = 7.5 + 13 * k ^ 1.4
			local color = COLORS[(i - 1) % #COLORS + 1]
			local frame = tilted(at + Vector3.new(0, 1.5 + TALL * k, 0), 7)
			local left = seconds - late
			local fast = -(1000 - 450 * k)
			twist(frame, wide * 0.35, wide, 4.2, color, left, { spin = fast, alpha = { 0.3, 0, 0, 0.1 } })
			if i % 2 == 0 then
				whirl(frame, wide * 0.8, wide * 1.6, if i % 4 == 0 then CORE else COPPER, left, { spin = fast * 0.7 })
			end
		end)
	end
	-- the floor is drawn in
	whirl(CFrame.new(at + Vector3.new(0, 0.3, 0)), radius * 2.3, radius * 1.1, DARK, seconds, { spin = -420 })
	whirl(CFrame.new(at + Vector3.new(0, 0.6, 0)), radius * 2, radius * 0.8, SAND, seconds * 0.9, { spin = -640 })
	fill(function()
		return at
	end, seconds, TALL, 3, 8, 1.8)
end

-- The storm of a full hourglass at `at`, where its shot ended; the giant spear strikes when `delay` is over.
function Sandstorm.storm(char: Model, id: string, at: Vector3)
	local power = WeaponPowers.DATA[id].burst.storm
	if not power then
		return
	end
	local glow, delay, radius = WeaponStyles.DATA[id].glow, power.delay, power.radius
	local floor = Kit.floor(at)
	local ground = if floor then floor.position else at - Vector3.new(0, 3, 0)
	tower(ground, radius, delay)
	if floor then
		Kit.fling(floor, 10, 42, 0.5)
	end
	Feel.shake(0.25, ground, 60)
	Kit.play("sand_gust", ground, { volume = 0.3 }) -- under the strike, which is the loudest of all
	Kit.play("sand_hiss", ground, { volume = 0.25 })
	task.delay(delay - 0.6, Kit.play, "sand_rise", ground)

	-- the spear forms above, waits, and falls
	local down = -Vector3.yAxis
	local model, core, grow = SandBolt.spear(id, Kit.facing(ground + Vector3.new(0, HANG, 0), down))
	local wind = Kit.loop("sand_wind", core)
	local rest = ground + Vector3.new(0, 1.6 * SPEAR * 0.55, 0)
	local streak: Part? = nil
	run(delay, function(k)
		local t = k * delay
		local fall = math.clamp((t - (delay - FALL)) / FALL, 0, 1) ^ 1.5
		local high = ground + Vector3.new(0, HANG + 2 * math.min(t / 0.5, 1), 0)
		grow(SPEAR * math.clamp((t - 0.12) / 0.3, 0.02, 1))
		core.CFrame = Kit.facing(high:Lerp(rest, fall), down) * CFrame.Angles(0, 9 * (1 - k) ^ 2, 0)
		if fall > 0 and not streak then
			streak = Kit.trail(core.Position, glow, 5, 0.22)
		end
		if streak then
			streak.Position = core.Position
		end
	end, function()
		if streak then
			Kit.dropTrail(streak)
		end
		-- the strike: the tower is torn open and thrown over the floor
		wind:stop(0.25)
		Kit.play("sand_strike", ground, { volume = 1.7 })
		Kit.play("soul_thump", ground, { volume = 1.4 })
		Kit.play("sand_hit", ground)
		task.delay(0.08, Kit.play, "sand_rumble", ground)
		for i, color in { SAND, COPPER } do
			local wide = radius * (1.6 + 0.8 * i)
			local high = CFrame.new(ground + Vector3.new(0, 2.2 * i, 0))
			twist(high, 9, wide, 7 - i, color, 0.28 + 0.1 * i, { spin = -500, alpha = { 0, 0.1, 1 } })
		end
		Kit.burst(SoulKit.STAR, CFrame.new(ground + Vector3.new(0, 3, 0)), CORE, 2.4, 1)
		Kit.flash(ground + Vector3.new(0, 4, 0), glow, 24)
		for i, color in { CORE, SAND, COPPER, DARK } do
			local lift = Vector3.new(0, 0.4 + 1.1 * (i - 1), 0)
			whirl(
				tilted(ground + lift, 5),
				5,
				radius * (1.7 + 0.35 * i),
				color,
				0.26 + 0.13 * i,
				{ spin = -260, alpha = { 0, 0.15, 1 } }
			)
		end
		Kit.shape("ring", {
			cframe = CFrame.new(ground + Vector3.new(0, 0.3, 0)),
			from = Vector3.new(3, 2.4, 3),
			to = Vector3.new(radius * 2.2, 0.4, radius * 2.2),
			color = glow,
			life = 0.3,
			alpha = { 0.1, 1 },
		})
		rush(ground, 14, 3, 1.7, 52)
		Kit.shoot(SoulKit.LINES, CFrame.new(ground + Vector3.new(0, 1, 0)), glow, 34, 34, 80)
		Kit.burst(SandBolt.SPRAY, CFrame.new(ground), SAND, 2.4, 70) -- a crown of sand
		Kit.burst(SoulKit.INKBURST, CFrame.new(ground + Vector3.new(0, 1, 0)), DARK, 1.2, 7)
		if floor then
			Kit.crater(floor, radius * 0.55, 11, 1.3, false)
			Kit.fling(floor, 18, 46, 0.7)
		end
		Feel.shake(0.7, ground, 80)
		Cinema.lens(char, 3, 0.05, 6)
		-- it stands there, then it is sand
		task.delay(STAND, function()
			for i = 0, 6 do
				local spot = core.CFrame * Vector3.new(0, (i / 6 - 0.5) * 1.9 * SPEAR, 0)
				Kit.burst(SandBolt.GRAIN, CFrame.new(spot), if i % 2 == 0 then CORE else SAND, 2.4, 14)
			end
			model:Destroy()
		end)
		whirl(CFrame.new(ground + Vector3.new(0, 0.3, 0)), radius, radius * 1.5, SAND, 1.5, {
			spin = -120,
			alpha = { 1, 0.45, 0.7, 1 },
		})
	end)
end

return Sandstorm
