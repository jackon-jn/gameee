--!strict
-- Run in Studio (`require(...Dialogue["Keys.spec"])()`): the headless runner only takes src/shared.
local Keys = require(script.Parent.Keys)

return function()
	local state = Keys.new()
	-- T while the line is being written finishes it, and neither the release nor a long hold does anything more
	assert(Keys.down(state, 0, true) == "finish", "a press while typing finishes the line")
	assert(Keys.tick(state, 5, true) == nil, "holding that press does not act")
	assert(Keys.up(state) == nil, "releasing that press does not pay")
	-- the next press acts on release
	assert(Keys.down(state, 10, false) == nil, "nothing happens on the way down")
	assert(Keys.tick(state, 10.1, true) == nil, "not held long enough")
	assert(Keys.up(state) == "press", "a short press acts")
	-- a long press is the hold action, once, and its release is not a press as well
	Keys.down(state, 20, false)
	assert(Keys.tick(state, 20 + Keys.HOLD, true) == "hold", "held long enough")
	assert(Keys.tick(state, 30, true) == nil, "only once")
	assert(Keys.up(state) == nil, "no press after a hold")
	-- with nothing to hold for, a long press is still a press
	Keys.down(state, 40, false)
	assert(Keys.tick(state, 49, false) == nil, "nothing to hold for")
	assert(Keys.up(state) == "press", "still a press")
	-- a release whose press was never seen (the key that opened the box) does nothing
	assert(Keys.up(Keys.new()) == nil, "no press was seen")
	-- the line ran out just before the press: that press was meant to skip it
	local late = Keys.new()
	late.ended = 50
	assert(Keys.down(late, 50.2, false) == "finish", "a press right after the last letter only finishes")
	assert(Keys.up(late) == nil, "and its release does not answer")
	Keys.down(late, 50 + Keys.GRACE, false)
	assert(Keys.up(late) == "press", "after the grace time a press answers")
end
