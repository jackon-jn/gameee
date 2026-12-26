--!strict
-- Contract: return a function that errors on failure.
local ToastRule = require(script.Parent.ToastRule)

return function()
	local attributes: { [string]: any } = {}
	local player = {
		GetAttribute = function(_, name: string): any
			return attributes[name]
		end,
	}

	-- a first join, step by step in its real order
	assert(ToastRule.held(player, false), "the title screen would cover it")
	attributes.IntroDone = true
	assert(ToastRule.held(player, false), "the title went before the save came: this may be a first arrival")
	attributes.IntroSeen, attributes.FirstArrival = false, true
	assert(
		ToastRule.held(player, false),
		"night, weather and omen come up here, before the camera shot and the narrator"
	)
	attributes.Cinematic = true
	assert(ToastRule.held(player, false), "the camera shot over the valley")
	attributes.Cinematic = nil
	assert(ToastRule.held(player, false), "the first steps, with no line yet")
	assert(not ToastRule.held(player, true), "the first line has come and gone")
	attributes.FirstArrival = nil
	assert(not ToastRule.held(player, false), "the arrival ended without a line: nothing waits for ever")

	-- somebody who has played before
	attributes.IntroSeen = true
	assert(not ToastRule.held(player, false), "no arrival, no wait")
	attributes.Cinematic = true
	assert(ToastRule.held(player, true), "a camera shot holds them for everybody")

	-- five waiting toasts: in order, and none pushes out one that still has its time
	for _, phone in { false, true } do
		local shownAt: { number } = {}
		local now = 0
		while #shownAt < 5 do
			local up = 0
			for _, at in shownAt do
				up += if now - at < 4.5 then 1 else 0
			end
			local last = shownAt[#shownAt] or -math.huge
			if ToastRule.nextMay(up, phone, now - last) then
				assert(up < (if phone then 1 else ToastRule.MAX), "it would push one out")
				assert(now - last >= ToastRule.NEXT, "two at once")
				table.insert(shownAt, now)
			end
			now += 0.1
			assert(now < 30, "a toast is stuck")
		end
		assert(shownAt[1] == 0, "the first one waits for nothing")
	end
end
