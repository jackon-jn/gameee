--!strict
-- Movement and sword effects on the local client: a half dome and speed lines on a dash, a thin ring and speed lines
-- under each jump, a dust ring on a hard landing, and on each sword swing a glowing crescent with a white core, tip sparks, a tip flash, and an
-- impact burst on every body the blade hits. Built on
-- FireballFx.Kit (its shapes are stepped by Kit.start, which Fireball.client runs). Swing effects ride with the root part.
-- Only the local player sees them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.FireballFx.Kit)
local SwordCombo = require(ReplicatedStorage.Shared.SwordCombo)

local WIND = Color3.fromRGB(235, 245, 255)
local DUST = Color3.fromRGB(196, 182, 158)
-- speed line start points in root space
local DASH_LINES = {
	Vector3.new(0, 1.8, 0.5),
	Vector3.new(-1.4, 0.6, 0.5),
	Vector3.new(1.4, 0.6, 0.5),
	Vector3.new(-0.8, -1.4, 0.5),
	Vector3.new(0.8, -1.4, 0.5),
}
local JUMP_LINES = {
	Vector3.new(-1.6, -1, 0.4),
	Vector3.new(1.6, -1, 0.4),
	Vector3.new(-0.6, -1.5, -1.3),
	Vector3.new(0.7, -1.5, 1.3),
}

local MoveFx = {}

local function groundRing(root: BasePart, color: Color3, from: number, to: number, life: number)
	Kit.shape("ring", {
		cframe = CFrame.new(Kit.ground(root.Position)),
		from = Vector3.new(from, 0.3, from),
		to = Vector3.new(to, 0.1, to),
		color = color,
		life = life,
		alpha = { 0.25, 1 },
	})
end

-- Trails that ride along with the body for `seconds`, leaving straight speed lines behind it.
local function speedLines(root: BasePart, offsets: { Vector3 }, width: number, life: number, seconds: number)
	local parts = {}
	for _, offset in offsets do
		table.insert(parts, Kit.trail(root.CFrame:PointToWorldSpace(offset), WIND, width, life))
	end
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if os.clock() - started > seconds or root.Parent == nil then
			connection:Disconnect()
			for _, part in parts do
				Kit.dropTrail(part)
			end
			return
		end
		for i, part in parts do
			part.Position = root.CFrame:PointToWorldSpace(offsets[i])
		end
	end)
end

-- A half dome opening toward the dash, a ring blown back from the body, and long speed lines parallel to travel.
function MoveFx.dash(root: BasePart, direction: Vector3, grounded: boolean)
	Kit.shape("dome", {
		cframe = Kit.facing(root.Position + direction * 2, direction),
		from = Vector3.new(2.5, 1.2, 2.5),
		to = Vector3.new(7, 3, 7),
		color = WIND,
		life = 0.3,
		alpha = { 0.55, 1 },
		drift = -direction * 6,
	})
	Kit.shape("ring", {
		cframe = Kit.facing(root.Position + direction * 1.5, direction),
		from = Vector3.new(3, 0.2, 3),
		to = Vector3.new(9, 0.05, 9),
		color = WIND,
		life = 0.25,
		alpha = { 0.2, 1 },
		drift = -direction * 12,
	})
	if grounded then
		groundRing(root, DUST, 2, 8, 0.4)
	end
	speedLines(root, DASH_LINES, 0.14, 0.3, 0.3)
end

-- A thin ring at the feet that grows fast and fades, with vertical speed lines left by the rise; dust off the ground.
function MoveFx.jump(root: BasePart, double: boolean)
	Kit.shape("ring", {
		cframe = CFrame.new(root.Position - Vector3.new(0, 2.8, 0)),
		from = Vector3.new(3, 0.15, 3),
		to = Vector3.new(9.5, 0.05, 9.5),
		color = WIND,
		life = 0.25,
		alpha = { 0.1, 1 },
	})
	speedLines(root, JUMP_LINES, 0.12, 0.27, 0.22)
	if not double then
		groundRing(root, DUST, 2, 6, 0.3)
	end
end

function MoveFx.land(root: BasePart)
	groundRing(root, DUST, 3, 14, 0.5)
end

export type Blade = { handle: BasePart, tip: Attachment, length: number }

local ARC_LIFE = 0.2 -- seconds a swept band of the crescent stays visible
local GOLD = Color3.fromRGB(255, 206, 112)
local ROYAL = Color3.fromRGB(72, 118, 255)
-- Bands swept by the blade, as distances along it from the handle centre (pad: studs past that, for the echo arcs),
-- the transparency of the newest edge and the colour: a wide soft glow, the sharp white core on top of it, then two
-- faint echo arcs outside the tip. glow = true takes the swing's glow colour.
type Band = { from: number, to: number, pad: number?, width: number?, alpha: number, glow: boolean?, z: number? }
local BANDS: { Band } = {
	{ from = -0.05, to = 0.5, pad = 0, width = 0.9, alpha = 0.35, glow = true, z = -1 },
	{ from = 0.1, to = 0.5, alpha = 0 },
	{ from = 0.5, to = 0.5, pad = 1, width = 0.15, alpha = 0.5, glow = true },
	{ from = 0.5, to = 0.5, pad = 1.6, width = 0.1, alpha = 0.7 },
}
-- gold sparks thrown off the blade tip as it cuts
local TIP_SPARKS: Kit.Spec = {
	texture = Kit.T.emberStreak,
	size = { 0.35, 0.25, 0 },
	life = { 0.15, 0.3 },
	speed = { 8, 18 },
	spread = 35,
	drag = 5,
	accel = Vector3.new(0, -18, 0),
	emission = 1,
	brightness = 5,
	shades = { 0.6, 0, -0.2 },
	orient = Enum.ParticleOrientation.VelocityParallel,
}
-- on a hit: a white-gold impact star, sparks blown out the far side, a soft dot bloom
local HIT_STAR: Kit.Spec = {
	texture = Kit.T.impactStar,
	size = { 1, 4.2, 4.6 },
	life = { 0.09, 0.13 },
	speed = { 0, 0 },
	rot = { 0, 360 },
	emission = 1,
	brightness = 10,
	shades = { 0.8, 0.3 },
	alpha = { 0, 0, 1 },
}
local HIT_SPARKS: Kit.Spec = {
	texture = Kit.T.emberStreak,
	size = { 0.5, 0.35, 0 },
	life = { 0.25, 0.45 },
	speed = { 28, 50 },
	spread = 60,
	drag = 5,
	accel = Vector3.new(0, -30, 0),
	emission = 1,
	brightness = 6,
	shades = { 0.6, 0, -0.3 },
	orient = Enum.ParticleOrientation.VelocityParallel,
}
local HIT_BLOOM: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 2, 3.5 },
	life = { 0.12, 0.16 },
	speed = { 0, 0 },
	emission = 1,
	brightness = 4,
	alpha = { 0.2, 1 },
}

-- One per Tool; call with the Tool's Handle (the blade runs along the handle's -Y, its longest axis).
function MoveFx.bladeTrail(handle: BasePart): Blade
	local length = math.max(handle.Size.X, handle.Size.Y, handle.Size.Z)
	local tip = Instance.new("Attachment")
	tip.Name = "SlashTip"
	tip.Position = -Vector3.yAxis * length * 0.5
	tip.Parent = handle
	return { handle = handle, tip = tip, length = length }
end

type Sample = { born: number, points: { Attachment }, beams: { Beam } }

local slashUntil: { [Blade]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastCut: { [Blade]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any -- tip motion over the last frame

-- The crescent as beams between blade samples kept in the root part's space, so it moves with the body instead of
-- staying behind in the world (a Trail would) when the swing is done on the run. Sparks leave the tip while it moves.
local function sweep(blade: Blade, root: BasePart, seconds: number, glow: Color3)
	local samples: { Sample } = {}
	local started = os.clock()
	local lastTip: Vector3? = nil
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		while samples[1] and now - samples[1].born > ARC_LIFE do
			local old = table.remove(samples, 1) :: Sample
			for _, beam in old.beams do
				beam:Destroy()
			end
			for _, point in old.points do
				point:Destroy()
			end
		end
		local handle = blade.handle
		if now - started < seconds and handle.Parent and root.Parent then
			local toRoot = root.CFrame:Inverse() * handle.CFrame
			local dir = -toRoot.UpVector
			local side = dir:Cross(Vector3.zAxis)
			side = if side.Magnitude > 0.1 then side.Unit else dir:Cross(Vector3.xAxis).Unit
			local sample: Sample = { born = now, points = {}, beams = {} }
			for i, band in BANDS do
				local a = blade.length * band.from + (band.pad or 0)
				local b = blade.length * band.to + (band.pad or 0) + (band.width or 0)
				local point = Instance.new("Attachment")
				point.CFrame = CFrame.fromMatrix(toRoot.Position + dir * (a + b) / 2, side, dir)
				point.Parent = root
				sample.points[i] = point
			end
			local last = samples[#samples]
			if last then
				for i, band in BANDS do
					local w = blade.length * (band.to - band.from) + (band.width or 0)
					local beam = Instance.new("Beam")
					beam.Attachment0, beam.Attachment1 = last.points[i], sample.points[i]
					beam.Width0, beam.Width1 = w, w
					beam.FaceCamera = false
					beam.Segments = 1
					beam.LightEmission = 1
					beam.LightInfluence = 0
					beam.Brightness = if band.glow then 2 else 1
					beam.ZOffset = band.z or 0
					beam.Color = if band.glow
						then ColorSequence.new(glow)
						else ColorSequence.new(Color3.new(1, 1, 1), WIND)
					beam.Parent = root
					last.beams[i] = beam
				end
			end
			table.insert(samples, sample)
			local tip = blade.tip.WorldPosition
			if lastTip then
				lastCut[blade] = tip - lastTip
			end
			if lastTip and (tip - lastTip).Magnitude > 0.4 then
				Kit.burst(TIP_SPARKS, Kit.facing(tip, tip - lastTip), glow, 1, 2)
			end
			lastTip = tip
		elseif samples[1] == nil then
			connection:Disconnect()
			return
		end
		-- each band fades from its head alpha to clear with age
		for k = 1, #samples - 1 do
			local older, newer = samples[k], samples[k + 1]
			for i, beam in older.beams do
				local head = BANDS[i].alpha
				local function fade(born: number): number
					return head + (1 - head) * math.clamp((now - born) / ARC_LIFE, 0, 1)
				end
				beam.Transparency = NumberSequence.new(fade(older.born), fade(newer.born))
			end
		end
	end)
end

-- A small 4-point star at the blade tip for two frames, then a thin ring there; both ride with the root part.
local function tipFlash(root: BasePart, position: Vector3, color: Color3)
	local anchor = Instance.new("Attachment")
	anchor.Position = root.CFrame:PointToObjectSpace(position)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(2.4, 2.4)
	gui.LightInfluence = 0
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = Kit.T.impactStar
	image.ImageColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6)
	image.Parent = gui
	gui.Adornee = anchor
	gui.Parent = anchor
	anchor.Parent = root
	task.delay(0.07, anchor.Destroy, anchor)
	local camera = workspace.CurrentCamera
	Kit.shape("ring", {
		cframe = root.CFrame:ToObjectSpace(Kit.facing(position, camera.CFrame.LookVector)),
		follow = root,
		from = Vector3.new(1, 0.08, 1),
		to = Vector3.new(3.5, 0.04, 3.5),
		color = color,
		life = 0.25,
		alpha = { 0.1, 1 },
	})
end

-- Every NPC body in the sword's hit box (the same box the server deals damage in), for the hit effects.
local function struck(root: BasePart, character: Model): { Model }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local found: { [Model]: boolean } = {}
	local list = {}
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * SwordCombo.REACH_OFFSET, SwordCombo.REACH, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if model and humanoid and humanoid.Health > 0 and not found[model] then
			if Players:GetPlayerFromCharacter(model) == nil then
				found[model] = true
				table.insert(list, model)
			end
		end
	end
	return list
end

-- Impact on one body: a star and bloom where the blade meets it, sparks blown on along the cut, a ring, a hit sound.
local function impact(model: Model, tip: Vector3, cut: Vector3, color: Color3, heavy: boolean)
	local centre = model:GetPivot().Position
	local toward = tip - centre
	local at = centre + (if toward.Magnitude > 0.1 then toward.Unit else Vector3.yAxis) * 0.8
	local scale = if heavy then 1.5 else 1
	Kit.burst(HIT_STAR, CFrame.new(at), color, scale, 1)
	Kit.burst(HIT_BLOOM, CFrame.new(at), color, scale, 1)
	Kit.burst(
		HIT_SPARKS,
		Kit.facing(at, if cut.Magnitude > 0.1 then cut else toward),
		color,
		scale,
		if heavy then 18 else 10
	)
	Kit.shape("ring", {
		cframe = Kit.facing(at, workspace.CurrentCamera.CFrame.LookVector),
		from = Vector3.new(1.5, 0.1, 1.5),
		to = Vector3.new(if heavy then 9 else 6, 0.05, if heavy then 9 else 6),
		color = color,
		life = 0.22,
		alpha = { 0.15, 1 },
	})
	Kit.flash(at, color, if heavy then 16 else 10)
	Kit.play("hit_heavy", at)
end

-- The finisher's landing: a royal-blue shock dome, a wide gold ground ring, cracks, a big flash and a boom.
local function finisherBurst(root: BasePart)
	local ahead = root.Position + root.CFrame.LookVector * 3
	Kit.shape("dome", {
		cframe = CFrame.new(Kit.ground(ahead)),
		from = Vector3.new(3, 2, 3),
		to = Vector3.new(14, 5, 14),
		color = ROYAL,
		life = 0.3,
		alpha = { 0.4, 1 },
	})
	Kit.shape("ring", {
		cframe = CFrame.new(Kit.ground(ahead)),
		from = Vector3.new(4, 0.3, 4),
		to = Vector3.new(22, 0.05, 22),
		color = GOLD,
		life = 0.4,
		alpha = { 0.1, 1 },
	})
	Kit.shape("ring", {
		cframe = CFrame.identity,
		follow = root,
		from = Vector3.new(8, 0.1, 8),
		to = Vector3.new(16, 0.05, 16),
		color = WIND,
		life = 0.16,
		alpha = { 0.4, 1 },
	})
	local floor = Kit.floor(ahead)
	if floor then
		Kit.mark(floor, Kit.T.crack, 9, 1.2, Color3.fromRGB(60, 52, 44), 0.2)
	end
	Kit.flash(root.Position, GOLD, 22)
	Kit.play("bass_boom", ahead)
end

-- One sword swing's effects. The crescent is drawn from `from` to `to` seconds after the swing starts (the strike, not
-- the wind-up); at `hitAt` the tip flashes and every body in the hit box gets an impact. The finisher is gold and
-- blue, bigger, and lands with a shock dome and cracks.
function MoveFx.slash(blade: Blade, root: BasePart, from: number, to: number, hitAt: number, finisher: boolean)
	local untilTime = os.clock() + to
	slashUntil[blade] = untilTime
	local glow = if finisher then GOLD else GOLD:Lerp(WIND, 0.45)
	local character = root.Parent
	Kit.play(if finisher then "whoosh_heavy" else "whoosh_light", blade.handle)
	task.delay(from, function()
		if blade.handle.Parent and root.Parent and slashUntil[blade] == untilTime then
			sweep(blade, root, to - from, glow)
		end
	end)
	task.delay(hitAt, function()
		if not (blade.handle.Parent and root.Parent and slashUntil[blade] == untilTime) then
			return
		end
		local tip = blade.tip.WorldPosition
		tipFlash(root, tip, glow)
		local cut = lastCut[blade] or Vector3.zero
		if character and character:IsA("Model") then
			for _, model in struck(root, character) do
				impact(model, tip, cut, glow, finisher)
			end
		end
		if finisher then
			finisherBurst(root)
		end
	end)
end

return MoveFx
