--!strict
-- What a press of T (or of the banner on a phone) does in the dialogue box. A press that starts while the line is still
-- being written only finishes the line, so nobody pays a fine by accident. Otherwise a short press acts on release and a
-- long one, where there is something to hold for, acts after HOLD seconds.
local Keys = {}

Keys.HOLD = 0.5

export type State = { since: number? } -- when the press that may still act began

function Keys.new(): State
	return { since = nil }
end

function Keys.down(state: State, now: number, typing: boolean): "finish"?
	state.since = if typing then nil else now
	return if typing then "finish" else nil
end

function Keys.up(state: State): "press"?
	local since = state.since
	state.since = nil
	return if since then "press" else nil
end

function Keys.tick(state: State, now: number, holds: boolean): "hold"?
	local since = state.since
	if holds and since and now - since >= Keys.HOLD then
		state.since = nil
		return "hold"
	end
	return nil
end

return Keys
