--!strict
-- Movement and sword effects on the local client: wind ring and streaks on a dash, a ring under each jump, a dust
-- ring on a hard landing, and a white blade trail on each sword swing. Built on FireballFx.Kit (its shapes are
-- stepped by Kit.start, which Fireball.client runs). Only the local player sees them.

local RunService = game:GetService("RunService")

local Kit = require(script.Parent.FireballFx.Kit)

local WIND = Color3.fromRGB(235, 245, 255)
local DUST = Color3.fromRGB(196, 182, 158)
local STREAKS = { Vector3.new(0, 1.6, 0.5), Vector3.new(-1.3, 0.2, 0.5), Vector3.new(1.3, 0.2, 0.5) }
local STREAK_TIME = 0.28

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

-- A ring blown back from the body along the dash, and wind streaks that follow the body for a moment.
function MoveFx.dash(root: BasePart, direction: Vector3, grounded: boolean)
	Kit.shape("ring", {
		cframe = Kit.facing(root.Position + direction * 1.5, direction),
		from = Vector3.new(3, 0.3, 3),
		to = Vector3.new(11, 0.1, 11),
		color = WIND,
		life = 0.3,
		alpha = { 0.2, 1 },
		drift = -direction * 12,
	})
	if grounded then
		groundRing(root, DUST, 2, 8, 0.4)
	end
	local parts = {}
	for _, offset in STREAKS do
		table.insert(parts, Kit.trail(root.CFrame:PointToWorldSpace(offset), WIND, 0.35, 0.22))
	end
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if os.clock() - started > STREAK_TIME or root.Parent == nil then
			connection:Disconnect()
			for _, part in parts do
				Kit.dropTrail(part)
			end
			return
		end
		for i, part in parts do
			part.Position = root.CFrame:PointToWorldSpace(STREAKS[i])
		end
	end)
end

-- A ring at the feet: dust for a jump off the ground, a wind ring in the air for the double jump.
function MoveFx.jump(root: BasePart, double: boolean)
	if double then
		Kit.shape("ring", {
			cframe = CFrame.new(root.Position - Vector3.new(0, 2.5, 0)),
			from = Vector3.new(2, 0.3, 2),
			to = Vector3.new(9, 0.1, 9),
			color = WIND,
			life = 0.35,
			alpha = { 0.15, 1 },
		})
	else
		groundRing(root, DUST, 2, 6, 0.3)
	end
end

function MoveFx.land(root: BasePart)
	groundRing(root, DUST, 3, 14, 0.5)
end

-- A white trail along the blade, shown while a swing plays. One per Tool; call with the Tool's Handle.
function MoveFx.bladeTrail(handle: BasePart): Trail
	local size = handle.Size
	local axis = if size.X >= size.Y and size.X >= size.Z
		then Vector3.xAxis
		elseif size.Y >= size.Z then Vector3.yAxis
		else Vector3.zAxis
	local length = math.max(size.X, size.Y, size.Z)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "TrailBase", "TrailTip"
	a0.Position, a1.Position = -axis * length * 0.45, axis * length * 0.45
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.16
	trail.MinLength = 0
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), WIND)
	trail.Enabled = false
	a0.Parent, a1.Parent, trail.Parent = handle, handle, handle
	return trail
end

local slashUntil: { [Trail]: number } = setmetatable({}, { __mode = "k" }) :: any

function MoveFx.slash(trail: Trail, seconds: number)
	local untilTime = os.clock() + seconds
	slashUntil[trail] = untilTime
	trail.Enabled = true
	task.delay(seconds, function()
		if slashUntil[trail] == untilTime then -- a newer swing keeps it on
			trail.Enabled = false
		end
	end)
end

return MoveFx
