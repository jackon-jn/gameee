--!strict
-- What the server takes for a dash, and the rule of a dodge at the last moment: the body was in the blow's zone within the
-- last WINDOW seconds, is out of it as the blow lands, and dashed in between. The server system JustDodge watches the
-- bodies and asks here.
local MovementConfig = require(script.Parent.MovementConfig)

export type Sample = { at: number, position: Vector3, dashing: boolean }

-- run: what made the body as fast as a dash, nil while it is slower. pushed: until when a push may still be what does.
export type Body = { run: ("dash" | "push")?, pushed: number }

local JustDodge = {
	WINDOW = 0.3,
	STEP = 0.1, -- seconds between two samples
	-- A player's body moves on its own client. The server sees that this long after it happened, and the ping comes on top:
	-- 0.31 to 0.36 s in Studio, and a little room. Not measured on a live server yet.
	SEEN_AFTER = 0.4,
}

-- One frame of a body that moves at `speed` along the ground; true while it dashes. `held`: something carries or stuns it.
-- `push`: the speed of the fastest push on it. The server takes a push away before it sees any of its speed, so whatever
-- is fast until that must have arrived is the push, and stays it until the body is slow again. A push slower than a dash
-- can never look like one.
function JustDodge.follow(body: Body, now: number, speed: number, held: boolean, push: number, ping: number): boolean
	if push >= MovementConfig.DASH_SEEN then
		body.pushed = now + JustDodge.SEEN_AFTER + ping
	end
	if speed < MovementConfig.DASH_SEEN then
		body.run = nil
	elseif held or now <= body.pushed or body.run == "push" then
		body.run = "push"
	else
		body.run = "dash"
	end
	return body.run == "dash"
end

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
			dashed = dashed or (wasIn and sample.dashing)
		end
	end
	return dashed
end

return JustDodge
