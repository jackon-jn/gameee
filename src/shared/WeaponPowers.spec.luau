--!strict
-- Headless spec for WeaponPowers (`lune run test`): every drawn weapon has powers fit for its tier.
local StormLift = require(script.Parent.StormLift)
local WeaponPowers = require(script.Parent.WeaponPowers)
local WeaponStyles = require(script.Parent.WeaponStyles)

return function()
	local names = {}
	for _, id in WeaponStyles.ORDER do
		local powers = assert(WeaponPowers.DATA[id], `{id}: has powers`)
		local tier = WeaponStyles.DATA[id].tier
		local want = if tier >= 9 then 3 elseif tier >= 5 then 2 else 1
		assert(#powers.passives == want, `{id}: {want} passives at tier {tier}`)
		local kinds = {}
		for _, p in powers.passives do
			assert(WeaponPowers.KINDS[p.kind] and not kinds[p.kind], `{id}: known passives, none twice`)
			assert(p.share > 0 and p.share <= 1, `{id}: {p.name} share`)
			assert(
				p.share <= 0.1 or (p.kind ~= "ramp" and p.kind ~= "haste"),
				`{id}: {p.name} adds up {WeaponPowers.MOST} times`
			)
			assert(not names[p.name] and #p.text > 0, `{id}: {p.name} is its own`)
			kinds[p.kind], names[p.name] = true, true
		end
		local b = powers.burst
		assert(not names[b.name] and #b.text > 0, `{id}: {b.name} is its own`)
		names[b.name] = true
		assert(b.every == #WeaponStyles.DATA[id].moves, `{id}: one full blow a combo`)
		assert(b.drain >= 0 and b.drain <= 1, `{id}: the stab heals a part of its damage`)
		assert(WeaponPowers.burstDamage(id) > 0, `{id}: the full blow hurts`)
		local storm = b.storm
		assert(not storm or (storm.radius > 0 and storm.radius <= 20), `{id}: a storm stays in one place`)
		assert(
			not storm or (storm.blast > StormLift.RING and storm.blast < storm.radius),
			`{id}: a small blast in the middle`
		)
		assert(not storm or (storm.delay > 0.35 and storm.delay <= 1.5), `{id}: a storm drags (0.35 s), then strikes`)
		assert(
			not storm or not storm.held or storm.held == "middle" or storm.held == "still",
			`{id}: held in a known way`
		)
		assert(
			not storm or storm.held or storm.delay >= StormLift.PULL + StormLift.RISE + StormLift.SLAM,
			`{id}: time to throw them up`
		)
		local beats: { number } = if storm and storm.beats then storm.beats else {}
		for i, beat in beats do
			local before = if i > 1 then beats[i - 1] else 0
			assert(beat > before and beat < (storm :: any).delay, `{id}: the beats of its storm in order`)
		end
		assert(WeaponPowers.full(id, b.every - 1) and not WeaponPowers.full(id, b.every - 2), `{id}: full in time`)
	end
	assert(not WeaponPowers.full("SoulSword", nil) and not WeaponPowers.full("Fists", 9), "nothing to fill")
	assert(WeaponPowers.scale("SoulSword", 1, 9) == 1, "a plain hit")
	assert(WeaponPowers.scale("SoulSword", 0.1, 0) == 1.5, "more on a weak foe")
end
