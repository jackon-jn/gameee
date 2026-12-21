--!strict
-- The one place that widens or narrows the camera's view angle on top of the normal one. Code that sets
-- camera.FieldOfView itself reads the normal angle from ViewAngle.base(), so it never keeps our extra degrees by mistake.
local ViewAngle = {}

local added = 0
local written: number? = nil -- what the last apply() left on the camera

-- The view angle without our extra degrees. If someone else wrote the angle since, theirs is the normal one.
function ViewAngle.base(): number
	local fov = workspace.CurrentCamera.FieldOfView
	if written and math.abs(fov - written) < 1e-3 then
		return fov - added
	end
	return fov
end

function ViewAngle.apply(degrees: number)
	if degrees == 0 and added == 0 then
		return
	end
	local camera = workspace.CurrentCamera
	local base = ViewAngle.base()
	camera.FieldOfView = base + degrees
	added, written = degrees, camera.FieldOfView
end

return ViewAngle
