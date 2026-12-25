--!strict
-- The look of the weapons of Shared.WeaponStyles: slashes and hits made of painted light (Sheets) with a few sparks.
-- Every blow of the combo has its own look (LOOKS): one main slash on the blade's real path and at most two more shapes;
-- only the heavy ones get the crossed cut, the ring and the wave. A slash is there at once, whole and bright for a
-- moment, and then tears into threads. The soul light of the sword (its drawing, its fill and its drain) is in Souls.
-- Cosmetic and local: Systems/Combat calls prepare when a styled weapon is in hand, swing at each attack, hit at each hit.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.FireballFx.Kit)
local Blocks = require(script.Blocks)
local SandBolt = require(script.SandBolt)
local Sandstorm = require(script.Sandstorm)
local SoulKit = require(script.SoulKit)
local Souls = require(script.Souls)
local Strokes = require(script.Strokes)

local WeaponFx = {}

local arc, stab, burst, amount = Strokes.arc, Strokes.stab, Strokes.burst, Strokes.amount
local EMBER = Strokes.EMBER
WeaponFx.prepare = Strokes.prepare
WeaponFx.block = Blocks
WeaponFx.bolt = SandBolt
WeaponFx.sand = Sandstorm
WeaponFx.ready = Strokes.ready -- the painted effects can be drawn (else the caller keeps its plain trails)

local rad = math.rad

type Tint = { glow: Color3, body: Color3, deep: Color3, ink: Color3 }
local SOUL: Tint = { glow = SoulKit.GLOW, body = SoulKit.TEAL, deep = SoulKit.DEEP, ink = SoulKit.INK }

-- The colours of a weapon's bursts and smoke: the soul sword has its own, the others take those of their style.
local function tintOf(id: string): Tint
	local style = WeaponStyles.DATA[id]
	if id == "SoulSword" then
		return SOUL
	end
	return { glow = style.glow, body = style.glow:Lerp(style.deep, 0.35), deep = style.deep, ink = style.deep }
end

type Look = {
	reach: number, -- slash radius over the blade tip's own
	width: number, -- its thickness over its radius
	sweep: number, -- degrees, at least
	life: number, -- seconds until its last thread is gone
	second: "wires" | "thin" | "cross" | nil, -- light threads outside it; a thin second line; a second cut across it
	fly: number?, -- studs per second it runs on ahead
	heavy: boolean?,
	mark: number, -- studs of the cut left on the enemy
}
-- By hit of the combo (docs/anims/soulsword.md)
local LOOKS: { Look } = {
	{ reach = 1.25, width = 0.3, sweep = 150, life = 0.42, mark = 6 }, -- rise: one clean crescent
	{ reach = 1.35, width = 0.24, sweep = 200, life = 0.46, second = "wires", mark = 7 }, -- turn: wide and thin
	{ reach = 1.3, width = 0.4, sweep = 165, life = 0.46, second = "thin", mark = 7 }, -- leap: a full moon from above
	{ reach = 1.4, width = 0.26, sweep = 175, life = 0.5, second = "wires", fly = 9, mark = 8 }, -- slide: runs on ahead
	{ reach = 1.45, width = 0.5, sweep = 175, life = 0.62, second = "cross", heavy = true, mark = 10 }, -- flip
	{ reach = 1.6, width = 0.46, sweep = 210, life = 0.68, second = "cross", fly = 14, heavy = true, mark = 11 }, -- drain
}

-- A ranged weapon only stirs the air: what it throws is the show
local CAST: Look = { reach = 1, width = 0.13, sweep = 110, life = 0.3, mark = 0 }

local cut: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any -- the way of the last swing, for hits
local paths: { [WeaponAnims.Clip]: { SlashPath.Path } } = {} -- a clip has one weapon

local function pathsOf(id: string, clip: WeaponAnims.Clip): { SlashPath.Path }
	local known = paths[clip]
	if known then
		return known
	end
	local list: { SlashPath.Path } = {}
	paths[clip] = list
	local set, reach = WeaponAnims.SETS[id], WeaponStyles.DATA[id].reach
	for _, stroke in SlashPath.strokes(clip) do
		local wrist = if stroke.side == 1 then set.wrist else set.leftWrist
		local path = SlashPath.read(clip, reach, stroke, wrist)
		if path then
			table.insert(list, path)
		end
	end
	return list
end

-- `frame` (a crescent's plane, its middle along X) turned as little as needed to be seen by the one who fights: its middle
-- lies at most AHEAD off the way they face, and the plane is not edge-on to the camera behind (`open`: 0 edge-on, 1 full).
local AHEAD = rad(8)
local VIEW = Vector3.new(0, -0.3, -0.95).Unit
local function shown(frame: CFrame, open: number): CFrame
	local ahead = frame:VectorToObjectSpace(Vector3.new(0, 0.15, -1))
	local off = math.atan2(ahead.Y, ahead.X)
	frame *= CFrame.Angles(0, 0, off - math.clamp(off, -AHEAD, AHEAD))
	local seen = frame.ZVector:Dot(VIEW)
	local axis = frame.ZVector:Cross(VIEW)
	if math.abs(seen) >= open or axis.Magnitude < 1e-3 then
		return frame
	end
	local turn = math.asin(open) - math.asin(math.abs(seen))
	return CFrame.fromAxisAngle(axis.Unit, if seen < 0 then -turn else turn) * frame
end

local function drawArc(root: BasePart, id: string, path: SlashPath.Path, look: Look, scale: number)
	local style, tint = WeaponStyles.DATA[id], tintOf(id)
	-- A slash that comes round behind the wielder passes the camera and fills the screen: none reaches that far, and
	-- an upright one (a somersault's middle is behind the back) opens ahead instead.
	local flat = math.abs(path.frame.ZVector.Y) > 0.75
	local radius = math.min(path.radius * look.reach, if flat then 9 else 8)
	local sweep = math.min(math.max(path.sweep + rad(35), rad(look.sweep)), rad(if flat then 230 else 180))
	-- its thickest part, two thirds along, is what meets the enemy: that part is aimed, not the middle
	local lead = CFrame.Angles(0, 0, sweep / 6)
	local aim = shown(path.frame * lead, if look.heavy then 0.72 else 0.5)
	-- an upright one that leans bulges out beside the enemy: moved sideways, so it crosses the way ahead
	aim += Vector3.new(-(aim.X + aim.XVector.X * radius) * 0.85, 0, 0)
	aim *= lead:Inverse()
	local head = math.clamp(path.to - path.from, 0.08, 0.14)
	local fly = if look.fly then root.CFrame.LookVector * look.fly else nil
	local function frame(): CFrame
		return root.CFrame * aim
	end
	arc(id, "slash", frame, {
		radius = radius,
		sweep = sweep,
		width = look.width,
		head = head,
		life = look.life,
		fly = fly,
	})
	if look.second == "wires" then
		arc(id, "wires", frame, {
			radius = radius * 1.12,
			sweep = sweep + rad(20),
			width = look.width * 1.1,
			head = head,
			life = look.life * 1.25,
			delay = 0.03,
			grow = 0.1,
			tilt = CFrame.Angles(rad(-5), rad(4), 0),
		})
	elseif look.second == "thin" then
		arc(id, "slash", frame, {
			radius = radius * 1.15,
			sweep = sweep * 0.8,
			width = 0.1,
			head = head,
			life = look.life,
			delay = 0.05,
			tilt = CFrame.Angles(rad(-9), rad(-5), rad(12)),
		})
	elseif look.second == "cross" then
		arc(id, "slash", frame, {
			radius = radius * 0.95,
			sweep = sweep * 0.9,
			width = look.width * 0.55,
			head = head,
			life = look.life,
			delay = 0.06,
			fly = fly,
			tilt = CFrame.Angles(rad(55), 0, 0),
		})
	end

	-- sparks thrown off the head while it moves
	local t, owed = 0, 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(dt: number)
		t += dt
		if t > head * 1.3 or not root.Parent then
			connection:Disconnect()
			return
		end
		owed += dt * (if look.heavy then 160 else 80) * scale
		local count = math.floor(owed)
		owed -= count
		if count > 0 then
			local angle = (SlashPath.ends(t, head, look.life) - 0.5) * sweep
			local place = frame() * CFrame.Angles(0, 0, angle) * CFrame.new(radius * 0.92, 0, 0)
			Kit.shoot(EMBER, place * CFrame.Angles(0, 0, rad(-25)), style.glow, count, 8, 40)
			-- the cut leaves black smoke with a little soul light in it, or a cloud of sand
			local inside = place * CFrame.new(-radius * 0.12, 0, 0)
			Kit.burst(SoulKit.WAKE, inside, tint.ink, if look.heavy then 1.5 else 1, 1)
			if math.random() < (if look.heavy then 0.6 else 0.35) then
				Kit.burst(SoulKit.WAKE, inside, tint.body, if look.heavy then 1.1 else 0.75, 1)
			end
		end
	end)
end

local function drawStab(root: BasePart, id: string, path: SlashPath.Path, look: Look, scale: number)
	local style = WeaponStyles.DATA[id]
	local frame = root.CFrame * path.frame
	local dir = frame.LookVector
	local head = math.clamp(path.to - path.from, 0.06, 0.1)
	local length = path.radius * 2.2
	stab(id, frame.Position, dir, length, 1.6, head, look.life * 0.6, 0)
	local tip = frame.Position + dir * length * 0.7
	Strokes.ring(id, CFrame.lookAlong(tip, dir), 2.6, 0.3, head * 0.6) -- the air breaks open round the point
	Kit.shoot(EMBER, CFrame.lookAlong(tip, dir) * CFrame.Angles(rad(-90), 0, 0), style.glow, amount(12, scale), 14, 50)
end

-- Hit `step` of the combo: draws each of its slashes or stabs when the blade starts to move.
function WeaponFx.swing(char: Model, id: string, step: number, clip: WeaponAnims.Clip, scale: number, speed: number)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (WeaponFx.ready(id) and root and root:IsA("BasePart")) then
		return
	end
	local ranged = WeaponStyles.DATA[id].ranged
	local look = if ranged then CAST else LOOKS[step] or LOOKS[1]
	for _, path in pathsOf(id, clip) do
		local swing = table.clone(path)
		swing.from /= speed
		swing.to /= speed
		task.delay(math.max(swing.from - 0.02, 0), function()
			if not char.Parent then
				return
			end
			local frame = root.CFrame * swing.frame
			cut[char] = if swing.thrust then frame.LookVector else frame.UpVector
			if swing.thrust and ranged then
				return
			elseif swing.thrust then
				drawStab(root, id, swing, look, scale)
			else
				drawArc(root, id, swing, look, scale)
			end
		end)
	end
end

-- The struck body goes one flat colour for a moment.
local function flash(target: Model, color: Color3, life: number)
	local body = Souls.bodyOf(target)
	local old = body:FindFirstChild("CutFlash")
	if old then
		old:Destroy()
	end
	local light = Instance.new("Highlight")
	light.Name = "CutFlash"
	light.FillColor, light.FillTransparency, light.OutlineTransparency = color, 0.35, 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee = body
	light.Parent = body
	TweenService:Create(light, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
	}):Play()
	Debris:AddItem(light, life)
end

-- Hit `step` met `target` at `at`: its body flashes, the cut stays on it in the direction of the swing with a star where
-- it went in, and sparks fly along it. A heavy one adds a ring and a wave over the ground. `drain`: the stab of the full
-- blade, whose own show is Souls.drain, so only the flash, the sparks, a star and a ring.
function WeaponFx.hit(
	attacker: Model,
	id: string,
	target: Model,
	at: Vector3,
	step: number,
	drain: boolean,
	scale: number
)
	local style = WeaponStyles.DATA[id]
	if not (style and WeaponFx.ready(id)) then
		return
	end
	local look, tint = LOOKS[step] or LOOKS[1], tintOf(id)
	local heavy = look.heavy and not drain
	local camera = workspace.CurrentCamera.CFrame
	-- what points into the screen is shown across the view instead
	local dir = cut[attacker] or camera.RightVector
	if math.abs(dir:Dot(camera.LookVector)) > 0.75 then
		dir = (camera.RightVector + camera.UpVector * 0.5).Unit
	end
	flash(target, style.glow, if heavy then 0.24 else 0.14)
	local along = CFrame.lookAlong(at, dir) * CFrame.Angles(rad(-90), 0, 0)
	Kit.burst(SoulKit.LINES, along, tint.glow, if heavy then 1.1 else 0.75, amount(if heavy then 14 else 7, scale))
	Kit.burst(
		SoulKit.ENERGY,
		CFrame.new(at),
		tint.body,
		if heavy then 1 else 0.65,
		amount(if heavy then 3 else 2, scale)
	)
	Kit.burst(SoulKit.INKBURST, along, tint.ink, if heavy then 0.9 else 0.5, amount(if heavy then 9 else 4, scale))
	if heavy then
		Kit.burst(SoulKit.PUFF, CFrame.new(at), tint.deep, 0.6, amount(3, scale))
		Kit.burst(SoulKit.STAR, CFrame.new(at), tint.glow, 0.8, 1)
	end
	Kit.burst(
		EMBER,
		CFrame.lookAlong(at, dir) * CFrame.Angles(rad(-90), 0, 0),
		style.glow,
		1,
		amount(if heavy then 22 else 10, scale)
	)
	local front = at + (camera.Position - at).Unit * 1.4
	if drain then -- the thrust itself points away from the one who fights, so the hole it makes has to tell
		-- both lean, so that they do not look like the cross and circle of a gunsight
		burst(id, front, nil, 5.5, 0.3, 0, camera.RightVector + camera.UpVector * 0.6)
		Strokes.ring(id, CFrame.lookAlong(front, camera.LookVector) * CFrame.Angles(rad(38), rad(30), 0), 4, 0.3, 0.03)
		return
	end
	local length = look.mark
	stab(id, front - dir * length / 2, dir, length, if heavy then 1.5 else 0.9, 0.05, if heavy then 0.42 else 0.28, 0)
	burst(id, at, nil, if heavy then 4 else 2.4, if heavy then 0.26 else 0.18, 0, dir)
	if heavy then
		local other = CFrame.fromAxisAngle(camera.LookVector, rad(65)):VectorToWorldSpace(dir)
		stab(id, front - other * length * 0.36, other, length * 0.72, 1, 0.05, 0.36, 0.04)
		local floor = Kit.floor(at)
		if floor then
			local low = floor.position + Vector3.new(0, 0.3, 0)
			Strokes.ring(id, CFrame.lookAlong(low, Vector3.yAxis, Vector3.zAxis), 9, 0.45, 0.02)
		end
		Kit.flash(at, style.glow, 8)
	end
end

WeaponFx.souls = Souls

return WeaponFx
