--!strict
-- Movement and sword effects on the local client: a half dome and speed lines on a dash, a thin ring and speed lines
-- under each jump, a dust ring on a hard landing, and a white crescent with a tip flash on each sword swing. Built on
-- FireballFx.Kit (its shapes are stepped by Kit.start, which Fireball.client runs). Only the local player sees them.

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

export type Blade = { handle: BasePart, tip: Attachment, trails: { Trail } }

local function bladeTrailPart(
	handle: BasePart,
	axis: Vector3,
	from: number,
	to: number,
	life: number,
	alpha: number
): Trail
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = axis * from, axis * to
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = life
	trail.MinLength = 0
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.FaceCamera = false
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, alpha),
		NumberSequenceKeypoint.new(0.6, alpha + (1 - alpha) * 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new(1, 0.05) -- the crescent thins to a hairline at its tail
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), WIND)
	trail.Enabled = false
	a0.Parent, a1.Parent, trail.Parent = handle, handle, handle
	return trail
end

-- The swing crescent: a bright white sheet swept by the blade, plus two faint echo arcs outside the tip.
-- One per Tool; call with the Tool's Handle (the blade runs along the handle's -Y, its longest axis).
function MoveFx.bladeTrail(handle: BasePart): Blade
	local length = math.max(handle.Size.X, handle.Size.Y, handle.Size.Z)
	local axis = -Vector3.yAxis
	local tipAt = length * 0.5
	local tip = Instance.new("Attachment")
	tip.Name = "SlashTip"
	tip.Position = axis * tipAt
	tip.Parent = handle
	return {
		handle = handle,
		tip = tip,
		trails = {
			bladeTrailPart(handle, axis, length * 0.05, tipAt, 0.2, 0),
			bladeTrailPart(handle, axis, tipAt + 1, tipAt + 1.15, 0.24, 0.55),
			bladeTrailPart(handle, axis, tipAt + 1.6, tipAt + 1.7, 0.26, 0.75),
		},
	}
end

local slashUntil: { [Blade]: number } = setmetatable({}, { __mode = "k" }) :: any

-- A small 4-point star at the blade tip for two frames, then a thin ring there.
local function tipFlash(position: Vector3)
	local anchor = Instance.new("Attachment")
	anchor.Position = position -- Terrain sits at the origin, so this is the world position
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
	anchor.Parent = workspace.Terrain
	task.delay(0.07, anchor.Destroy, anchor)
	local camera = workspace.CurrentCamera
	Kit.shape("ring", {
		cframe = Kit.facing(position, camera.CFrame.LookVector),
		from = Vector3.new(1, 0.08, 1),
		to = Vector3.new(3, 0.04, 3),
		color = WIND,
		life = 0.25,
		alpha = { 0.1, 1 },
	})
end

-- Shows the crescent for `seconds`; the tip flashes `flashAt` seconds in. The finisher adds a wide ring around
-- the body and a bloom at the chest.
function MoveFx.slash(blade: Blade, seconds: number, flashAt: number, finisher: boolean)
	local untilTime = os.clock() + seconds
	slashUntil[blade] = untilTime
	for _, trail in blade.trails do
		trail.Enabled = true
	end
	task.delay(seconds, function()
		if slashUntil[blade] == untilTime then -- a newer swing keeps it on
			for _, trail in blade.trails do
				trail.Enabled = false
			end
		end
	end)
	task.delay(flashAt, function()
		if blade.handle.Parent and slashUntil[blade] == untilTime then
			tipFlash(blade.tip.WorldPosition)
			if finisher then
				local character = blade.handle.Parent.Parent
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					Kit.shape("ring", {
						cframe = CFrame.new(root.Position),
						from = Vector3.new(8, 0.1, 8),
						to = Vector3.new(16, 0.05, 16),
						color = WIND,
						life = 0.14,
						alpha = { 0.45, 1 },
					})
					Kit.flash(root.Position, WIND, 8)
				end
			end
		end
	end)
end

return MoveFx
