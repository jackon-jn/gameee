--!strict
-- Headless spec for Weapons (`lune run test`): every weapon's data is complete and the click-combo rule holds.
local WeaponStyles = require(script.Parent.WeaponStyles)
local Weapons = require(script.Parent.Weapons)

return function()
	local names = { Weapons.DEFAULT, table.unpack(WeaponStyles.ORDER) }
	for _, name in names do
		local w = Weapons.DATA[name]
		assert(w, `{name} has data`)
		assert(#w.damage == w.hits and #w.hitAt == w.hits, `{name}: one damage and hit time per hit`)
		assert(#w.hitstop == w.hits and #w.shake == w.hits, `{name}: one hitstop and shake per hit`)
		assert(#w.gaps == w.hits - 1, `{name}: one gap between each pair of hits`)
		for i, g in w.gaps do
			local last = 0
			for _, at in Weapons.strokes(w, i) do
				assert(at > last and at < g, `{name}: hit {i} lands before the next click is allowed`)
				last = at
			end
			assert(g < w.reset, `{name}: gap {i} shorter than the reset`)
		end
		assert(w.hitAt[w.hits] < w.endLag, `{name}: finisher lands before the end lag ends`)
		for i, s in w.hitstop do
			assert(s >= 0 and s <= 0.15, `{name}: hitstop {i} stays small`)
		end
		local sk = w.skill
		assert(sk or WeaponStyles.DATA[name], `{name}: has a skill, or powers instead`)
		if sk then
			assert(sk.cooldown > Weapons.skillTime(sk), `{name}: skill cooldown longer than the skill`)
			assert(sk.damage > 0 and sk.windup > 0, `{name}: skill has damage and a wind-up`)
		end
		local size, z = Weapons.box(w, 1)
		assert(size.Magnitude > 0 and z >= 0, `{name}: hit box in front`)
	end

	-- A weapon always beats the ones it is made from: damage a second goes up with every tier.
	local best = {}
	for _, id in WeaponStyles.ORDER do
		local w, total, time = Weapons.DATA[id], 0, 0
		for step = 1, w.hits do
			total += w.damage[step] * #Weapons.strokes(w, step)
			time += if step < w.hits then w.gaps[step] else w.endLag
		end
		local tier = WeaponStyles.DATA[id].tier
		assert(total / time > (best[tier - 3] or 0), `{id}: stronger than three tiers below ({total / time})`)
		best[tier] = math.max(best[tier] or 0, total / time)
	end

	local sword = Weapons.DATA.SoulSword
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

	-- A weapon full of souls strikes its last blow next, and the combo starts again after it.
	local filled = Weapons.newState()
	assert(Weapons.next(filled, sword, 0, 0, true) == sword.hits, "full: the last hit at once")
	assert(Weapons.next(filled, sword, sword.gaps[1], 0) == nil, "which takes its whole time")
	assert(Weapons.next(filled, sword, sword.endLag, 0) == 1, "then hit 1")

	-- Bare hands: the two blows alternate even after a long pause, and the skill holds the clicks until it is over.
	local fists = Weapons.DATA[Weapons.DEFAULT]
	assert(fists.bare, "the default weapon is the bare-hand style")
	local bare = Weapons.newState()
	assert(Weapons.next(bare, fists, 0, 0) == 1 and Weapons.next(bare, fists, 60, 0) == 2, "the second blow follows")
	assert(Weapons.next(bare, fists, 61, 0) == 1, "then the first again")
	Weapons.lock(bare, fists, 70)
	local over = 70 + Weapons.skillTime(fists.skill)
	assert(Weapons.next(bare, fists, over - 0.01, 0) == nil, "no punch during the skill")
	assert(Weapons.next(bare, fists, over + 0.01, 0) == 1, "the skill leads back to hit 1")

	-- Empty hands fight with the default style, a weapon Tool with its own; any other Tool does not fight.
	local function holding(tool: any): any
		return {
			FindFirstChildOfClass = function()
				return tool
			end,
		}
	end
	local function tool(weapon: string?): any
		return {
			GetAttribute = function()
				return weapon
			end,
		}
	end
	local empty, blade, other = holding(nil), tool("SoulSword"), tool(nil)
	local key, style = Weapons.held(empty)
	assert(key == empty and style == Weapons.DEFAULT, "empty hands: the character and the default style")
	key, style = Weapons.held(holding(blade))
	assert(key == blade and style == "SoulSword", "a weapon Tool: itself and its weapon")
	key, style = Weapons.held(holding(other))
	assert(key == nil and style == nil, "another Tool: nothing")

	-- Guard: three hits blocked, the fourth breaks it; a broken guard cannot block; rest brings it back.
	local guard = Weapons.newGuard()
	for i = 1, 3 do
		local kind, share = Weapons.takeHit(guard, true, i)
		assert(kind == "blockHit" and share < 1, `hit {i} is blocked`)
	end
	local kind, share = Weapons.takeHit(guard, true, 4)
	assert(kind == "guardBreak" and share == 1, "the fourth hit breaks the guard")
	assert(Weapons.takeHit(guard, true, 4.5) == "hurt", "no blocking with a broken guard")
	assert(guard.stunned == 4 + Weapons.GUARD.broken, "a hit never shortens the break")
	assert(Weapons.takeHit(guard, true, 20) == "blockHit" and guard.left == 75, "a rested guard is full again")
	assert(Weapons.takeHit(guard, false, 21) == "hurt" and guard.stunned > 21, "an open hit stuns")

	-- A weapon: raised just in time it parries for free, raised early it blocks, and tapping the key never parries.
	local parry = { name = "", through = 0.1, cost = 40, perfect = 0.3, push = 0 }
	guard = Weapons.newGuard()
	Weapons.raise(guard, 10)
	local first, none = Weapons.takeHit(guard, true, 10.2, parry)
	assert(first == "parry" and none == 0 and guard.left == 100, "in time: nothing lands, nothing is spent")
	local second, some = Weapons.takeHit(guard, true, 10.4, parry)
	assert(second == "blockHit" and some == 0.1 and guard.left == 60, "too early: the weapon's own numbers")
	Weapons.lower(guard, 11)
	Weapons.raise(guard, 11.2)
	assert(Weapons.takeHit(guard, true, 11.3, parry) == "blockHit", "raised again at once: no parry")
	Weapons.lower(guard, 12)
	assert(Weapons.takeHit(guard, false, 12, parry) == "hurt" and guard.stunned < 12, "an armed fighter keeps swinging")
end
