--!strict
-- Headless spec for Weapons (`lune run test`): every weapon's data is complete and the click-combo rule holds.
local Weapons = require(script.Parent.Weapons)

return function()
	for _, name in Weapons.ORDER do
		local w = Weapons.DATA[name]
		assert(w, `{name} has data`)
		assert(#w.damage == w.hits and #w.hitAt == w.hits, `{name}: one damage and hit time per hit`)
		assert(#w.hitstop == w.hits and #w.shake == w.hits, `{name}: one hitstop and shake per hit`)
		assert(#w.gaps == w.hits - 1, `{name}: one gap between each pair of hits`)
		for i, g in w.gaps do
			assert(w.hitAt[i] < g, `{name}: hit {i} lands before the next click is allowed`)
			assert(g < w.reset, `{name}: gap {i} shorter than the reset`)
		end
		assert(w.hitAt[w.hits] < w.endLag, `{name}: finisher lands before the end lag ends`)
		for i, s in w.hitstop do
			assert(s >= 0 and s <= 0.15, `{name}: hitstop {i} stays small`)
		end
		local sk = w.skill
		assert(sk.cooldown > Weapons.skillTime(sk), `{name}: skill cooldown longer than the skill`)
		assert(sk.damage > 0 and sk.windup > 0, `{name}: skill has damage and a wind-up`)
		local size, z = Weapons.box(w, 1)
		assert(size.Magnitude > 0 and z >= 0, `{name}: hit box in front`)
	end

	local sword = Weapons.DATA.Sword
	-- Clicking exactly on each gap walks 1..hits, then the end lag, then starts again at 1.
	local state = Weapons.newState()
	local now = 0
	assert(Weapons.next(state, sword, now, 0) == 1, "first click is hit 1")
	for hit = 2, sword.hits do
		assert(Weapons.next(state, sword, now + sword.gaps[hit - 1] - 0.01, 0) == nil, `hit {hit} too early`)
		now += sword.gaps[hit - 1] + 1e-9 -- float sums drift
		assert(Weapons.next(state, sword, now, 0) == hit, `hit {hit} on time`)
	end
	assert(Weapons.next(state, sword, now + sword.endLag - 0.01, 0) == nil, "end lag blocks")
	assert(Weapons.next(state, sword, now + sword.endLag, 0) == 1, "after the end lag the combo restarts")

	-- A pause longer than reset mid-combo goes back to hit 1.
	local paused = Weapons.newState()
	Weapons.next(paused, sword, 0, 0)
	assert(Weapons.next(paused, sword, sword.reset + 0.01, 0) == 1, "pause resets to hit 1")

	-- Slack lets the server accept a click slightly early.
	local slack = Weapons.newState()
	Weapons.next(slack, sword, 0, 0)
	assert(Weapons.next(slack, sword, sword.gaps[1] - 0.05, 0.1) == 2, "slack accepts an early click")
end
