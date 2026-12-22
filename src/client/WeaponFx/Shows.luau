--!strict
-- The powers of the remade weapons, one show each and no two alike (Shared.WeaponPowers.IDEA). By weapon and by kind of
-- Combat.Cast: "Burst" (a = where the wielder stands, b = where they look), "Bolt" (a = where it lands) and "Link" (from
-- a to b). The Oni-Cutter's is in Powers and Spirits. Cosmetic and local; times match Server.Systems.Combat.Powers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Feel = require(script.Parent.Parent.Feel)
local Spirits = require(script.Parent.Spirits)
local Strokes = require(script.Parent.Strokes)

local Shows = {}

type Show = (string, Vector3, Vector3, number) -> ()
Shows.OF = {} :: { [string]: { [string]: Show } }

local arc, stab, burst, amount = Strokes.arc, Strokes.stab, Strokes.burst, Strokes.amount
local rad = math.rad

local STEEL_SPARK: Kit.Spec = { -- thrown off an edge, falling as they cool
	texture = Kit.T.emberStreak,
	size = { 0.7, 0.45, 0 },
	life = { 0.25, 0.6 },
	speed = { 14, 40 },
	spread = 38,
	drag = 2,
	accel = Vector3.new(0, -60, 0),
	emission = 1,
	brightness = 4,
	shades = { 0.8, 0.2, -0.3 },
	orient = Enum.ParticleOrientation.VelocityParallel,
}
local DUST: Kit.Spec = {
	texture = Kit.T.smoke,
	size = { 1.2, 3.2, 4 },
	life = { 0.4, 0.8 },
	speed = { 4, 12 },
	spread = 70,
	drag = 4,
	rot = { 0, 360 },
	rotSpeed = { -40, 40 },
	emission = 0,
	brightness = 1,
	alpha = { 0.55, 0.8, 1 },
}
local GLINT: Kit.Spec = { -- the light on a blade the moment it leaves the sheath
	texture = Kit.T.impactStar,
	size = { 0.5, 3.4, 0 },
	life = { 0.16, 0.2 },
	speed = { 0, 0 },
	emission = 1,
	brightness = 4,
	shades = { 0.8, 0.3 },
	zOffset = 1.5,
}
local HUNTER: Kit.Spec = { -- the lantern's flame, let out
	texture = Kit.T.flameLoop,
	size = { 2.1, 2.6, 0.6 },
	life = { 0.18, 0.34 },
	speed = { 0, 3 },
	spread = 40,
	accel = Vector3.new(0, 9, 0),
	rot = { -25, 25 },
	emission = 0.55,
	brightness = 2.4,
	shades = { 0.4, 0, -0.5 },
	alpha = { 0.3, 0.1, 1 },
	flipbook = false,
}
local MOTE: Kit.Spec = { -- dust standing in a beam of sun
	texture = Kit.T.dot,
	size = { 0, 0.4, 0.3, 0 },
	life = { 0.6, 1.3 },
	speed = { 4, 16 },
	spread = 12,
	drag = 1,
	emission = 1,
	brightness = 4,
}
local INK: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.3, 0.2, 0 },
	life = { 0.25, 0.5 },
	speed = { 1, 7 },
	spread = 180,
	drag = 3,
	emission = 0.9,
	brightness = 3,
}
local DUST_COLOR = Color3.new(0.72, 0.66, 0.56)

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Calls `step` with 0..1 every frame for `time` seconds, then `done`.
local function run(time: number, step: (number) -> (), done: () -> ())
	local t = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		t += dt
		step(math.min(t / time, 1))
		if t >= time then
			connection:Disconnect()
			done()
		end
	end)
end

-- Copper Sword: one honest chop from overhead into the ground. Weight, a few sparks, dust; no light show.
Shows.OF.dyrnwyn = {
	Burst = function(id, a, look, scale)
		local style = WeaponStyles.DATA[id]
		local side = look:Cross(Vector3.yAxis).Unit
		-- upright, a little turned, so it is not edge-on to the camera behind the wielder
		local frame = CFrame.fromMatrix(a + look * 2.5, Vector3.yAxis, look, -look:Cross(Vector3.yAxis))
			* CFrame.Angles(rad(24), 0, rad(-20))
		for i = 0, 1 do
			arc(id, "body", function()
				return frame
			end, {
				radius = 7.5 - i * 1.2,
				sweep = rad(150),
				width = 0.42,
				head = 0.1,
				life = 0.42,
				delay = i * 0.03,
				grow = 0.08,
			})
		end
		task.delay(0.1, function()
			local foot = Kit.ground(a + look * 7)
			local up = CFrame.lookAt(foot, foot + side) -- particles leave along the up side
			Kit.burst(STEEL_SPARK, up, style.glow, 1, amount(12, scale))
			Kit.burst(DUST, up, DUST_COLOR, 1, amount(7, scale))
			local floor = Kit.floor(foot)
			if floor then
				Kit.mark(floor, Kit.T.crack, 8, 1.2)
				Kit.fling(floor, amount(4, scale), 20, 0.6)
			end
			Feel.shake(0.3, foot, 40)
		end)
	end,
}

-- Steel Katana: a glint at the hip, one thin line straight through everything ahead, stillness, and then it opens.
Shows.OF.yuki = {
	Burst = function(id, a, look, scale)
		local style = WeaponStyles.DATA[id]
		local power = WeaponPowers.DATA[id].burst
		local land = power.land or 0
		local side = look:Cross(Vector3.yAxis).Unit
		local hip = a - side * 1.1 + look * 0.8
		Kit.burst(GLINT, CFrame.new(hip), style.glow, 1, 1)
		-- from low on one side to high on the other: seen from behind it is a line, not a dot
		local from = a + look * 2 - side * 3 - Vector3.new(0, 1.6, 0)
		local way = (look * power.radius + side * 6 + Vector3.new(0, 3.4, 0)).Unit
		stab(id, from, way, power.radius + 3, 0.45, 0.05, land + 0.12, 0.06)
		task.delay(land, function()
			stab(id, from, way, power.radius + 3, 2.6, 0.04, 0.32, 0)
			for i = 1, 4 do
				local at = from + way * (power.radius * i / 4.4)
				Kit.burst(STEEL_SPARK, CFrame.new(at), style.glow, 0.9, amount(6, scale))
			end
			Kit.flash(from + way * power.radius * 0.5, style.glow, 16)
			Feel.shake(0.22, a, 40)
		end)
	end,
}

-- Lantern Staff: the flame climbs out of the lantern and goes looking by itself. Each Link is its way to one foe.
Shows.OF.vasilisa = {
	Burst = function(id, a, look, scale)
		local style = WeaponStyles.DATA[id]
		Kit.burst(HUNTER, CFrame.new(a + look * 2 + Vector3.yAxis * 2), style.glow, 1.1, amount(8, scale))
		Kit.flash(a, style.glow, 14)
	end,
	Link = function(id, a, b, scale)
		local style = WeaponStyles.DATA[id]
		local time = WeaponPowers.HUNT_TIME
		local way = b - a
		local ahead = if way.Magnitude > 1 then way.Unit else workspace.CurrentCamera.CFrame.RightVector
		local side = ahead:Cross(Vector3.yAxis)
		side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
		if math.random() < 0.5 then
			side = -side
		end
		-- it swings wide and comes down on its prey; from the same foe it circles up and falls again
		local bend = math.max(way.Magnitude * 0.45, 7)
		local p1 = a + side * bend + Vector3.yAxis * bend * 0.6
		local p2 = b + side * bend * 0.5 + Vector3.yAxis * bend * 0.9
		local flame = Kit.stream(HUNTER, CFrame.new(a), style.glow, 1, 70 * scale)
		local tail = Kit.trail(a, style.glow, 2.2, 0.28)
		run(time, function(k)
			local u = 1 - k
			local at = a * u ^ 3 + p1 * (3 * u * u * k) + p2 * (3 * u * k * k) + b * k ^ 3
			flame.attachment.WorldCFrame = CFrame.new(at)
			tail.Position = at
		end, function()
			Kit.finish(flame)
			Kit.dropTrail(tail)
			burst(id, b, nil, 3.4, 0.36, 0)
			Kit.burst(HUNTER, CFrame.new(b), style.glow, 1.2, amount(6, scale))
			Kit.burst(Strokes.EMBER, CFrame.new(b), style.glow, 1, amount(10, scale))
			Kit.flash(b, style.glow, 12)
		end)
	end,
}

local TALL = 70 -- studs of sky the column of noon comes down from

local function lightBeam(foot: Part, width: number, color: Color3, turn: number): Beam
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Position, high.Position = Vector3.new(0, -0.5, 0), Vector3.new(0, TALL, 0)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = low, high
	beam.FaceCamera = true
	beam.Texture = Kit.T.ray
	beam.TextureMode = Enum.TextureMode.Static
	beam.TextureLength = 34
	beam.TextureSpeed = -turn
	beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.8, 0, 2.2
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.35, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Width0, beam.Width1 = 0, 0
	beam:SetAttribute("Wide", width)
	low.Parent, high.Parent, beam.Parent = foot, foot, foot
	return beam
end

-- Midday Scythe: a thread of light finds the foe, then all of noon falls down it.
Shows.OF.noon = {
	Bolt = function(id, a, _, scale)
		local style = WeaponStyles.DATA[id]
		local power = WeaponPowers.DATA[id].burst
		local land = power.land or 0
		local ground = Kit.ground(a)
		local foot = Kit.part("Noon")
		foot.Position = ground
		local beams = {
			lightBeam(foot, power.radius * 1.9, style.glow, 1.6),
			lightBeam(foot, power.radius * 1.15, style.glow:Lerp(Color3.new(1, 1, 1), 0.35), 2.4),
			lightBeam(foot, power.radius * 0.55, Color3.new(1, 0.97, 0.86), 3),
		}
		local hold, close = 0.3, 0.4
		local total = land + hold + close
		run(total, function(k)
			local t = k * total
			local wide = if t < land
				then 0.05 * smooth(t / 0.15)
				elseif t < land + hold then 0.05 + 0.95 * (1 - (1 - math.min((t - land) / 0.09, 1)) ^ 2)
				else (1 - smooth((t - land - hold) / close)) ^ 1.5
			for _, beam in beams do
				local width = (beam:GetAttribute("Wide") :: number) * wide
				beam.Width0, beam.Width1 = width, width * 0.8
			end
		end, function()
			foot:Destroy()
		end)
		task.delay(land, function()
			local up = CFrame.new(ground)
			for i = 0, 1 do -- the light runs out over the ground
				local frame =
					CFrame.fromMatrix(ground + Vector3.yAxis * 0.5, Vector3.xAxis, -Vector3.zAxis, Vector3.yAxis)
				arc(id, "body", function()
					return frame
				end, {
					radius = math.min(power.radius * 0.9, 6.5),
					sweep = rad(235),
					width = 0.28,
					head = 0.12,
					life = 0.6,
					delay = 0,
					tilt = CFrame.Angles(0, 0, math.pi * i),
					grow = 0.35,
				})
			end
			for i = 1, 5 do
				local turn = i * math.pi * 0.4
				local spot = up
					* CFrame.new(math.cos(turn) * power.radius * 0.5, 0, math.sin(turn) * power.radius * 0.5)
				Kit.burst(MOTE, spot, style.glow, 1.2, amount(9, scale))
			end
			local floor = Kit.floor(ground)
			if floor then
				Kit.mark(floor, Kit.T.scorch, power.radius * 1.7, 1.6)
			end
			Kit.flash(ground + Vector3.yAxis * 3, style.glow, 24)
			Feel.shake(0.45, ground, 60)
		end)
	end,
}

local PAGES = 7

-- Bai Ze Codex: real pages leave the book, spin out as blades in a fan, turn, and come home.
Shows.OF.baize = {
	Burst = function(id, a, look, scale)
		local style = WeaponStyles.DATA[id]
		local power = WeaponPowers.DATA[id].burst
		local time = WeaponPowers.BACK_TIME
		local side = look:Cross(Vector3.yAxis).Unit
		local from = a + look * 1.8 + Vector3.yAxis * 0.4
		for i = 1, PAGES do
			local fan = (i - (PAGES + 1) / 2) / ((PAGES - 1) / 2) -- -1..1
			local far = a
				+ look * power.radius * (1 - 0.16 * fan * fan)
				+ side * fan * (power.width or 8) * 0.55
				+ Vector3.yAxis * (0.3 + (i % 3) * 0.7)
			local page = Spirits.copy(id, 2.2)
			local tail = Kit.trail(from, style.glow, 2, 0.26)
			local spin = math.random() * math.pi * 2
			local turned = false
			run(time * 2, function(k)
				local out = 1 - math.abs(2 * k - 1)
				local reach = 1 - (1 - out) ^ 1.6 -- fast off the book, slow where it turns
				-- out on one side of its lane and home on the other
				local bow = side * math.sin(k * math.pi * 2) * 1.6
				local at = from:Lerp(far, reach) + bow
				tail.Position = at
				if page then
					page:PivotTo(
						CFrame.lookAt(at, at + look)
							* CFrame.Angles(rad(78), 0, spin + k * math.pi * 9)
							* CFrame.Angles(rad(12 * fan), 0, 0)
					)
				end
				if k > 0.5 and not turned then
					turned = true
					Kit.burst(INK, CFrame.new(at), style.glow, 1, amount(5, scale))
				end
			end, function()
				Kit.dropTrail(tail)
				if page then
					page:Destroy()
				end
			end)
		end
		Kit.burst(INK, CFrame.new(from), style.glow, 1.2, amount(16, scale))
		task.delay(time * 2, function()
			Kit.burst(INK, CFrame.new(from), style.glow, 1, amount(10, scale))
			Kit.flash(from, style.glow, 10)
		end)
	end,
}

return Shows
