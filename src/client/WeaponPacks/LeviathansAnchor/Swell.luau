--!strict
-- A standing wave that curls over: one sheet of sea, rolled by its row of bones. It is the wall of the block and the
-- wave the beast comes out of.
local Water = require(script.Parent.Water)

local ROWS = 9
local STEP = 2 -- studs between two bones, as modelled
local REST = CFrame.Angles(0, math.pi, 0) -- an imported bone is turned half round

local Swell = {}

-- `move` gives, for the age: where it stands (looks where it falls), how far it is up 0..1, how far it is rolled over in
-- radians. nil ends it.
function Swell.show(
	scale: number,
	wait: number,
	life: number,
	move: (age: number, dt: number) -> (CFrame?, number, number),
	glass: number? -- how far it is seen through
): Water.Job?
	local part = if Water.room(1) then Water.piece("Wall") else nil
	if not part then
		return nil
	end
	local shape = Water.SHAPES.Wall
	part.Size = shape.size * scale
	local row: { Bone } = {}
	for i = 1, ROWS do
		local bone = Instance.new("Bone")
		bone.Name = string.format("Wall%02d", i - 1)
		bone.CFrame = CFrame.new((Vector3.new(0, (i - 1) * STEP, 0) - shape.middle) * scale) * REST
		bone.Parent = part
		row[i] = bone
	end
	local job: Water.Job
	job = Water.run(part, wait, life, function(_, age, dt)
		local place, up, roll = move(age, dt)
		if not place then
			job.life = 0
			return
		end
		local here = place * CFrame.new(shape.middle * scale)
		part.CFrame = here
		local veil = glass or 0.06
		if scale > 0.5 then -- the great wave makes room right before the camera
			local eye = here:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
			local past = (eye:Abs() - part.Size / 2):Max(Vector3.zero).Magnitude
			veil = math.max(veil, 0.94 - 0.94 * math.clamp((past - 2) / 6, 0, 1))
		end
		part.Transparency = if up < 0.04 then 1 else veil
		local at = Vector3.new(0, -0.5 * scale, 0)
		for i, bone in row do
			local turn = roll * ((i - 1) / (ROWS - 1)) ^ 1.5
			local way = CFrame.Angles(-turn, 0, 0)
			bone.Transform = (here * bone.CFrame):Inverse() * place * CFrame.new(at) * way * REST
			at += way.UpVector * (STEP * scale * math.max(up, 0.02))
		end
	end)
	return job
end

return Swell
