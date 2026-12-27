--!strict
-- Headless spec for BossCredit (`lune run test`).
local BossCredit = require(script.Parent.BossCredit)

local FLOOR = BossCredit.FLOOR

local function near(a: number?, b: number): boolean
	return a ~= nil and math.abs(a - b) < 1e-6
end

return function()
	assert(BossCredit.MIN_SHARE > 0 and BossCredit.MIN_SHARE <= 0.05, "a few hits earn it, one does not")
	assert(FLOOR > 0 and FLOOR < 1 and BossCredit.HELP_RANGE > 0, "numbers sane")

	-- nobody who did nothing is paid; the top fighter gets all of it, others FLOOR plus their part, a mere scratch nothing
	local l = BossCredit.new()
	assert(next(BossCredit.parts(l)) == nil, "no fight, no reward")
	BossCredit.hit(l, 1, 600, 400, 1000)
	BossCredit.hit(l, 2, 300, 100, 1000)
	BossCredit.hit(l, 3, 10, 90, 1000)
	local parts = BossCredit.parts(l)
	assert(near(parts[1], 1) and near(parts[2], FLOOR + (1 - FLOOR) * 0.5), "parts follow the damage")
	assert(parts[3] == nil and parts[4] == nil, "a scratch and a watcher earn nothing")

	-- a killing blow counts only for the health that was left, a kill in one blow for all of it
	BossCredit.hit(l, 3, 5000, 0, 1000)
	assert(near(l.dealt[3], 0.1) and l.left == 0, "overkill counts for nothing")
	l = BossCredit.new()
	BossCredit.hit(l, 1, 5000, 0, 1000)
	assert(near(l.dealt[1], 1), "one blow, all the credit")

	-- a boss that healed takes that much off everyone's part; healed up, it owes nobody
	l = BossCredit.new()
	BossCredit.hit(l, 1, 400, 600, 1000)
	BossCredit.hit(l, 2, 200, 400, 1000)
	BossCredit.hit(l, 3, 100, 600, 1000) -- 300 of the 600 healed before this hit
	assert(near(l.dealt[1], 0.2) and near(l.dealt[2], 0.1) and near(l.dealt[3], 0.1), "healed damage comes off alike")
	BossCredit.hit(l, 3, 100, 900, 1000)
	assert(near(l.dealt[1], 0) and near(l.dealt[2], 0) and near(l.dealt[3], 0.1), "healed up: only the new hit stands")
	assert(BossCredit.parts(l)[1] == nil, "who left it to heal is not paid")

	-- more MaxHealth with the same share left changes no part, and damage that counts for nobody costs nobody theirs
	l = BossCredit.new()
	BossCredit.hit(l, 1, 500, 500, 1000)
	BossCredit.hit(l, 2, 200, 800, 2000)
	assert(near(l.dealt[1], 0.5) and near(l.dealt[2], 0.1), "a rescale keeps the parts")
	BossCredit.hit(l, nil, 400, 400, 2000)
	assert(near(l.dealt[1], 0.5) and near(l.dealt[2], 0.1), "an uncounted hit changes nobody's part")
	assert(near(l.left, 0.2), "but the boss did lose the health")

	-- whoever mended a real fighter gets the floor, once, and never less than their own damage earns
	l = BossCredit.new()
	BossCredit.mended(l, 8, 1, 40) -- before the fighter's first hit
	BossCredit.hit(l, 1, 500, 500, 1000)
	BossCredit.hit(l, 2, 10, 490, 1000)
	BossCredit.mended(l, 5, 1, 40)
	BossCredit.mended(l, 5, 1, 40)
	BossCredit.mended(l, 6, 2, 40)
	BossCredit.mended(l, 7, 5, 40)
	BossCredit.mended(l, 1, 5, 40)
	BossCredit.mended(l, 9, 1, 0) -- a friend bandaging a whole body
	parts = BossCredit.parts(l)
	assert(parts[8] == nil, "mending somebody who is not in the fight yet earns nothing")
	assert(parts[9] == nil, "a bandage that heals nothing earns nothing")
	assert(near(parts[5], FLOOR), "mending a fighter earns the floor")
	assert(parts[6] == nil and parts[7] == nil, "mending a watcher or another helper earns nothing")
	assert(near(parts[1], 1), "a fighter who also mends keeps their own part")

	-- who did what the site asked for gets the floor too, and a fighter who did it keeps their own part
	l = BossCredit.new()
	BossCredit.hit(l, 1, 500, 500, 1000)
	BossCredit.tended(l, 5)
	BossCredit.tended(l, 5)
	BossCredit.tended(l, 1)
	parts = BossCredit.parts(l)
	assert(near(parts[5], FLOOR) and near(parts[1], 1), "tending the site earns the floor")

	-- a fire lit again before anybody has hurt the boss counts all the same
	l = BossCredit.new()
	BossCredit.tended(l, 5)
	BossCredit.hit(l, 1, 500, 500, 1000)
	BossCredit.hit(l, 1, 500, 0, 1000)
	assert(near(BossCredit.parts(l)[5], FLOOR), "the first hit on a whole boss forgets no help")

	-- a boss that went home and healed up owes last fight's helper nothing
	l = BossCredit.new()
	BossCredit.hit(l, 1, 500, 500, 1000)
	BossCredit.mended(l, 5, 1, 40)
	BossCredit.tended(l, 6)
	BossCredit.hit(l, 1, 100, 900, 1000)
	BossCredit.hit(l, 1, 900, 0, 1000)
	parts = BossCredit.parts(l)
	assert(
		near(parts[1], 1) and parts[5] == nil and parts[6] == nil,
		"help is forgotten with the fight it was given in"
	)

	-- for the book: parts of all damage done, of those who are paid; a helper is in it with nothing
	l = BossCredit.new()
	BossCredit.hit(l, 1, 600, 400, 1000)
	BossCredit.hit(l, nil, 200, 200, 1000)
	BossCredit.mended(l, 5, 1, 40)
	BossCredit.hit(l, 3, 10, 190, 1000)
	BossCredit.hit(l, 2, 190, 0, 1000)
	local shares = BossCredit.shares(l)
	assert(near(shares[1], 0.75) and near(shares[2], 0.2375), "shares follow the damage players did")
	assert(shares[5] == 0 and shares[3] == nil, "a helper has no share, a scratch is not named")
	assert(next(BossCredit.shares(BossCredit.new())) == nil, "nobody fought, nobody is named")

	-- the fight begins with the first hit on a whole boss, and again after it healed up
	l = BossCredit.new()
	l.since = -5
	BossCredit.hit(l, 1, 100, 900, 1000)
	assert(l.since >= 0, "the first hit begins it")
	l.since = -5
	BossCredit.hit(l, 1, 100, 800, 1000)
	assert(l.since == -5, "the next one does not")
	BossCredit.hit(l, 1, 100, 900, 1000)
	assert(l.since >= 0, "healed up, it begins anew")

	-- health lost between two hits (a stagger's bonus) goes to the first of them, or to nobody
	l = BossCredit.new()
	BossCredit.hit(l, 1, 100, 900, 1000)
	BossCredit.hit(l, 2, 100, 750, 1000)
	assert(near(l.dealt[1], 0.15) and near(l.dealt[2], 0.1), "a bonus counts for the hit that caused it")
	BossCredit.hit(l, nil, 100, 650, 1000)
	BossCredit.hit(l, 1, 100, 500, 1000)
	assert(near(l.dealt[1], 0.25) and near(l.dealt[2], 0.1), "a bonus on a hit that counts for nobody does too")

	-- health by fighters: 0.7 of the base for each after the first, up to eight, and a group is always quicker
	assert(BossCredit.scale(0) == 1 and BossCredit.scale(1) == 1, "one fighter meets its base health")
	assert(near(BossCredit.scale(2), 1.7) and near(BossCredit.scale(8), 5.9), "0.7 more for each")
	assert(BossCredit.scale(20) == BossCredit.scale(8), "eight at most")
	for n = 2, 8 do
		assert(BossCredit.scale(n) / n < BossCredit.scale(n - 1) / (n - 1), `{n} fighters are quicker than {n - 1}`)
	end

	-- one player's error costs nobody else their pay, and each is paid once
	local paid: { [string]: number } = {}
	local failed: { string } = {}
	BossCredit.each({ a = 1, b = 1, c = 1 }, function(who: string, part: number)
		if who == "b" then
			error("no bag")
		end
		paid[who] = (paid[who] or 0) + part
	end, function(who: string)
		table.insert(failed, who)
	end)
	assert(paid.a == 1 and paid.c == 1 and paid.b == nil, "the others are still paid, once")
	assert(#failed == 1 and failed[1] == "b", "the one who errored is reported")
end
