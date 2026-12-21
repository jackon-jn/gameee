--!strict
-- Headless spec for the quest journal rules (`lune run test`).
local Journal = require(script.Parent.Journal)

local function same(a: { any }, b: { any }): boolean
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

return function()
	-- 1970-01-05 00:00 UTC is a Monday and starts week 1; the Sunday before it is still week 0.
	local monday = 4 * 86400
	assert(Journal.weekKey(monday) == 1, "monday starts week 1")
	assert(Journal.weekKey(monday - 1) == 0, "sunday 23:59:59 stays in the previous week")
	assert(Journal.weekKey(monday + 7 * 86400 - 1) == 1, "the week lasts seven days")
	assert(Journal.weekKey(monday + 7 * 86400) == 2, "next monday")
	assert(Journal.dayKey(86399) == 0 and Journal.dayKey(86400) == 1, "day keys")
	assert(Journal.nextDay(100) == 86400 and Journal.nextDay(86400) == 2 * 86400, "nextDay")
	assert(Journal.nextWeek(monday) == monday + 7 * 86400, "nextWeek from monday 00:00")
	assert(Journal.nextWeek(monday - 1) == monday, "nextWeek on sunday night")
	for _, t in { 0, 12345, 1766275200, 1766275200 + 5 * 86400 + 77 } do
		assert(Journal.weekKey(Journal.nextWeek(t)) == Journal.weekKey(t) + 1, "nextWeek opens the next key")
		assert(Journal.weekKey(Journal.nextWeek(t) - 1) == Journal.weekKey(t), "nextWeek - 1 is still this week")
		assert((Journal.nextWeek(t) // 86400 + 3) % 7 == 0, "weeks start on a monday")
	end

	-- pick: distinct, stable, bounded
	local a = Journal.pick(Journal.DAILY, Journal.DAILY_COUNT, 42, 20000)
	local b = Journal.pick(Journal.DAILY, Journal.DAILY_COUNT, 42, 20000)
	assert(#a == Journal.DAILY_COUNT and same(a, b), "same seed, same pick")
	assert(a[1] ~= a[2] and a[1] ~= a[3] and a[2] ~= a[3], "picks are distinct")
	assert(#Journal.pick(Journal.WEEKLY, Journal.WEEKLY_COUNT, 7, 3) == Journal.WEEKLY_COUNT, "weekly count")
	assert(#Journal.pick(Journal.DAILY, 99, 1, 1) == #Journal.DAILY, "never more than the pool")
	local differs = false
	for key = 1, 30 do
		if not same(Journal.pick(Journal.DAILY, 3, 42, key), a) then
			differs = true
		end
	end
	assert(differs, "the pick changes with the period")

	-- apply and canClaim
	assert(Journal.apply(1, 3, 1) == 2 and Journal.apply(2, 3, 5) == 3 and Journal.apply(3, 3, 1) == 3, "apply caps")
	assert(Journal.canClaim({ n = 3, claimed = false }, 3, 5, 5), "done and current")
	assert(not Journal.canClaim({ n = 2 }, 3, 5, 5), "goal not reached")
	assert(not Journal.canClaim({ n = 3, claimed = true }, 3, 5, 5), "already claimed")
	assert(not Journal.canClaim({ n = 3 }, 3, 4, 5), "old period")

	-- data
	local ids: { [string]: boolean } = {}
	local lists: { { any } } = { Journal.DAILY, Journal.WEEKLY, Journal.SIDE }
	for _, list in lists do
		for _, q in list do
			assert(Journal.KINDS[q.kind], `unknown kind {q.kind}`)
			assert(q.goal > 0, `goal of {q.id}`)
			assert(#q.title > 0 and q.title:len() <= 40, `title of {q.id}`)
		end
	end
	for _, q in Journal.SIDE do
		assert(not ids[q.id], `duplicate side id {q.id}`)
		ids[q.id] = true
		assert(q.gold == (if q.id == "golem" then 300 else 150), `gold of {q.id}`)
		assert(#q.giver > 0 and #q.text > 0, `words of {q.id}`)
	end
	assert(#Journal.DAILY >= Journal.DAILY_COUNT and #Journal.WEEKLY >= Journal.WEEKLY_COUNT, "pools big enough")
end
