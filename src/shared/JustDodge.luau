--!strict
-- The rule of a dodge at the last moment: the body was in the blow's zone within the last WINDOW seconds, is out of it
-- as the blow lands, and moved at dash speed in between. The server system JustDodge takes the samples.
local MovementConfig = require(script.Parent.MovementConfig)

export type Sample = { at: number, position: Vector3, speed: number } -- speed: studs per second along the ground

local JustDodge = {
	WINDOW = 0.3,
	STEP = 0.1, -- seconds between two samples
}

-- `track`: one body's samples, oldest first. The last one must be of `now`, the moment the blow lands.
function JustDodge.dodged(track: { Sample }, now: number, inside: (Vector3) -> boolean): boolean
	local last = track[#track]
	if last == nil or last.at < now or inside(last.position) then
		return false
	end
	local wasIn, dashed = false, false
	for _, sample in track do
		if now - sample.at <= JustDodge.WINDOW then
			wasIn = wasIn or inside(sample.position)
			dashed = dashed or (wasIn and sample.speed >= MovementConfig.DASH_SEEN)
		end
	end
	return dashed
end

return JustDodge
