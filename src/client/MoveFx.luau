--!strict
-- Movement and sword effects on the local client: a half dome and speed lines on a dash, a thin ring and speed lines
-- under each jump, a dust ring on a hard landing, and a white crescent with a tip flash on each sword swing. Built on
-- FireballFx.Kit (its shapes are stepped by Kit.start, which Fireball.client runs). Swing effects ride with the root part.
-- Only the local player sees them.

local RunService = game:GetService("RunService")

local Kit = require(script.Parent.FireballFx.Kit)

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

local ARC_LIFE = 0.22 -- seconds a swept band of the crescent stays visible
-- Bands swept by the blade, as distances along it from the handle centre (in blade lengths past the tip for the echo
-- arcs) and the transparency of the newest edge: the bright sheet, then two faint echo arcs outside the tip.
local BANDS = {
	{ from = 0.05, to = 0.5, alpha = 0 },
	{ from = 0.5, to = 0.5, pad = 1, width = 0.15, alpha = 0.55 },
	{ from = 0.5, to = 0.5, pad = 1.6, width = 0.1, alpha = 0.75 },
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

-- The crescent as beams between blade samples kept in the root part's space, so it moves with the body instead of
-- staying behind in the world (a Trail would) when the swing is done on the run.
local function sweep(blade: Blade, root: BasePart, seconds: number)
	local samples: { Sample } = {}
	local started = os.clock()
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
					beam.Color = ColorSequence.new(Color3.new(1, 1, 1), WIND)
					beam.Parent = root
					last.beams[i] = beam
				end
			end
			table.insert(samples, sample)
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

local slashUntil: { [Blade]: number } = setmetatable({}, { __mode = "k" }) :: any

-- A small 4-point star at the blade tip for two frames, then a thin ring there; both ride with the root part.
local function tipFlash(root: BasePart, position: Vector3)
	local anchor = Instance.new("Attachment")
	anchor.Position = root.CFrame:PointToObjectSpace(position)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(2, 2)
	gui.LightInfluence = 0
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = Kit.T.impactStar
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
		to = Vector3.new(3, 0.04, 3),
		color = WIND,
		life = 0.25,
		alpha = { 0.1, 1 },
	})
end

-- Shows the crescent for `seconds`; the tip flashes `flashAt` seconds in. The finisher adds a wide ring around
-- the body and a bloom at the chest.
function MoveFx.slash(blade: Blade, root: BasePart, seconds: number, flashAt: number, finisher: boolean)
	local untilTime = os.clock() + seconds
	slashUntil[blade] = untilTime
	sweep(blade, root, seconds)
	task.delay(flashAt, function()
		if blade.handle.Parent and root.Parent and slashUntil[blade] == untilTime then
			tipFlash(root, blade.tip.WorldPosition)
			if finisher then
				Kit.shape("ring", {
					cframe = CFrame.identity,
					follow = root,
					from = Vector3.new(8, 0.1, 8),
					to = Vector3.new(16, 0.05, 16),
					color = WIND,
					life = 0.14,
					alpha = { 0.45, 1 },
				})
				Kit.flash(root.Position, WIND, 8)
			end
		end
	end)
end

return MoveFx
