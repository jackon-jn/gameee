--!strict
-- Sword M1 combo rule, shared so the server (damage) and the client (animations) count hits the same way.
-- Clicks advance hits 1..HITS; a pause longer than RESET, or finishing the last hit, starts again at 1.

local SwordCombo = {
	HITS = 5,
	GAPS = { 0.55, 0.58, 0.4, 0.48 }, -- seconds from hit n to hit n+1 (the swing animations last this long)
	END_LAG = 0.6, -- wait after the last hit
	RESET = 1.0, -- no swing for this long: back to hit 1
	HIT_AT = { 0.11, 0.12, 0.09, 0.16, 0.27 }, -- seconds from swing start to the moment the blade lands, per hit
	DAMAGE = { 12, 12, 12, 15, 27 },
	REACH = Vector3.new(7, 6, 7), -- hit box size (studs)
	REACH_OFFSET = CFrame.new(0, 0, -4), -- hit box centre, in front of the root part
	FINISHER_PUSH = 45, -- studs/s the last hit throws the target back (plus a little up)
}

export type State = { step: number, at: number }

function SwordCombo.newState(): State
	return { step = 0, at = -math.huge }
end

-- Returns the next hit (1..HITS), or nil if it is too soon. `slack` shortens the wait (the server allows for
-- network jitter, so a click the client accepted is not refused).
function SwordCombo.next(state: State, now: number, slack: number): number?
	local since = now - state.at
	local wait = if state.step >= SwordCombo.HITS then SwordCombo.END_LAG else SwordCombo.GAPS[state.step] or 0
	if since < wait - slack then
		return nil
	end
	local step = if since > SwordCombo.RESET or state.step >= SwordCombo.HITS then 1 else state.step + 1
	state.step = step
	state.at = now
	return step
end

return SwordCombo
