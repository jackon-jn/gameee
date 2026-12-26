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

	-- the queue, raised at second 0 and later
	local queue: { ToastRule.Entry } = {}
	local function raise(title: string, at: number, lasts: number?, over: string?, body: string?)
		return ToastRule.add(queue, { title = title, body = body, lasts = lasts, at = at }, over)
	end
	local function drain(now: number): string
		local shown = {}
		while true do
			local entry = ToastRule.take(queue, now)
			if not entry then
				return table.concat(shown, ", ")
			end
			table.insert(shown, entry.title)
		end
	end
	raise("Beacon", 0, 10)
	raise("Star", 0, 30)
	raise("Chest", 0)
	raise("Boss", 80, 30)
	assert(drain(100) == "Chest, Boss", "old news goes, fresh news and the player's own message stay, in order")
	raise("Beacon", 0, 10)
	assert(drain(10) == "Beacon", "still fresh at its last second")
	raise("Beacon", 0, 10)
	assert(drain(100) == "" and #queue == 0, "nothing but old news")

	-- the same words wait once
	raise("Rain", 0, 30)
	raise("Herb", 0, nil, nil, "for Sage")
	raise("Herb", 0, nil, nil, "for Mint")
	raise("Herb", 1, nil, nil, "for Sage")
	raise("Rain", 40, 30)
	assert(#queue == 3, "the same title and body waits twice, or another body was taken for the same")
	assert(drain(50) == "Rain, Herb, Herb", "news told again is as fresh as its last telling")

	-- the fight warning: first in the queue, and always the last word when the player ends up off safe ground
	raise("Chest", 0)
	raise("Fights", 1, nil, "Safe")
	assert(drain(1) == "Fights, Chest", "the warning waits first")
	raise("Fights", 0, nil, "Safe")
	raise("Safe", 1)
	assert(#queue == 2 and queue[2].title == "Safe", "back on safe ground is told after the warning")
	raise("Fights", 2, nil, "Safe")
	assert(drain(2) == "Fights", "off, on and off again must not end with safe ground")

	-- held, phone, up, waiting, lasts
	assert(not ToastRule.atOnce(true, false, 0, 0), "a held toast waits, an answer too")
	assert(ToastRule.atOnce(false, false, 3, 4), "on a PC an answer to a key press passes the queue")
	assert(not ToastRule.atOnce(false, false, 1, 4, 30), "news does not pass it")
	assert(ToastRule.atOnce(false, false, 3, 0, 30), "with no queue there is nothing to wait for")
	assert(ToastRule.atOnce(false, true, 0, 0), "a phone shows one")
	assert(not ToastRule.atOnce(false, true, 1, 0) and not ToastRule.atOnce(false, true, 0, 1), "and one at a time")
end
