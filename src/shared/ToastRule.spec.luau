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

	-- five waiting toasts: each one alone on the screen, and the first at once
	local shownAt: { number } = {}
	local clock = 0
	while #shownAt < 5 do
		local up = 0
		for _, at in shownAt do
			up += if clock - at < 4.5 then 1 else 0
		end
		if ToastRule.nextMay(up) then
			assert(up == 0, "two at once")
			table.insert(shownAt, clock)
		end
		clock += 0.1
		assert(clock < 30, "a toast is stuck")
	end
	assert(shownAt[1] == 0, "the first one waits for nothing")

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

	-- goods gained: one toast that counts, whether it is up or waits
	local ore: ToastRule.Entry = { title = "Iron Ore", body = "a tip", count = 1, at = 0 }
	assert(ToastRule.head(ore) == "+1 Iron Ore" and ToastRule.head({ title = "Rain", at = 0 }) == "Rain", "the words")
	assert(ToastRule.gather(ore, { title = "Iron Ore", count = 2, at = 1 }), "the same goods")
	assert(ToastRule.head(ore) == "+3 Iron Ore" and ore.body == "a tip", "adds up and keeps its tip")
	assert(not ToastRule.gather(ore, { title = "Timber", count = 2, at = 1 }), "other goods")
	assert(not ToastRule.gather(ore, { title = "Iron Ore", at = 1 }), "words are no goods")
	assert(not ToastRule.gather(ore, { title = "Iron Ore", body = "new", count = 1, at = 1 }), "a tip is never lost")
	assert(ore.count == 3, "a refused toast changes nothing")
	for _ = 1, 2 do
		ToastRule.add(queue, { title = "gold", count = 35, at = 0 })
	end
	assert(#queue == 1 and queue[1].count == 70, "two equal finds that wait are not one")
	drain(1)

	-- how many stand in the room there is: a phone's talk box leaves one, a PC at least two
	assert(ToastRule.fit(0) == 1 and ToastRule.fit(54) == 1 and ToastRule.fit(115) == 1, "always one")
	assert(ToastRule.fit(116) == 2 and ToastRule.fit(177) == 2 and ToastRule.fit(178) == 3, "54 px each, 8 between")
	assert(ToastRule.fit(4000) == ToastRule.MAX, "never more than MAX")

	-- a count that goes up, born at 0 and due at 4.5
	assert(ToastRule.till(0, 4.5, 4, 0) == 8.5, "nobody waits: a full time again")
	assert(ToastRule.till(0, 4.5, 4, 1) == 5.5, "somebody waits: a glance at the new number")
	assert(ToastRule.till(0, 4.5, 1, 1) == 4.5, "a glance never makes it shorter")
	assert(ToastRule.till(0, 8.8, 8.7, 1) == 9, "endless ore gives the next toast its turn after twice the time")

	-- held, phone, up, waiting, lasts
	assert(not ToastRule.atOnce(true, false, 0, 0), "a held toast waits, an answer too")
	assert(ToastRule.atOnce(false, false, 3, 4), "on a PC an answer to a key press passes the queue")
	assert(not ToastRule.atOnce(false, false, 1, 4, 30), "news does not pass it")
	assert(not ToastRule.atOnce(false, false, 1, 0, 30), "nor does it stand beside a toast that is up")
	assert(ToastRule.atOnce(false, false, 0, 0, 30), "with nothing up and no queue there is nothing to wait for")
	assert(ToastRule.atOnce(false, true, 0, 0), "a phone shows one")
	assert(not ToastRule.atOnce(false, true, 1, 0) and not ToastRule.atOnce(false, true, 0, 1), "and one at a time")
end
