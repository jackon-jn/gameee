--!strict
-- Sword M1 combo rule, shared so the server (damage) and the client (animations) count hits the same way.
-- Clicks advance hits 1..HITS; a pause longer than RESET, or finishing the last hit, starts again at 1.

local SwordCombo = {
	HITS = 4,
	GAP = 0.38, -- seconds between swings
	END_LAG = 0.8, -- extra wait after the last hit
	RESET = 1.0, -- no swing for this long: back to hit 1
	HIT_DELAY = 0.15, -- swing start to the moment the blade lands
	DAMAGE = { 15, 15, 18, 30 },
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
	local wait = SwordCombo.GAP + (if state.step == SwordCombo.HITS then SwordCombo.END_LAG else 0)
	if since < wait - slack then
		return nil
	end
	local step = if since > SwordCombo.RESET or state.step >= SwordCombo.HITS then 1 else state.step + 1
	state.step = step
	state.at = now
	return step
end

return SwordCombo
