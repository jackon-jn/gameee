--!strict
-- Headless spec for WeaponPowers (`lune run test`): every recipe-tree weapon has powers fit for its tier.
local WeaponPowers = require(script.Parent.WeaponPowers)
local WeaponStyles = require(script.Parent.WeaponStyles)

local BURSTS = {
	ring = true,
	wave = true,
	rain = true,
	chain = true,
	pull = true,
	cuts = true,
	line = true,
	hunt = true,
	fall = true,
	back = true,
}
local LONG = { wave = true, line = true, back = true }
local COUNTED = { rain = true, chain = true, hunt = true }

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
			assert((p.share or 0) > 0 and (p.share :: number) <= 1, `{id}: {p.name} share`)
			assert(not names[p.name] and #p.text > 0, `{id}: {p.name} is its own`)
			kinds[p.kind], names[p.name] = true, true
		end
		local b = powers.burst
		assert(BURSTS[b.kind] and b.every >= 5 and b.every <= 12, `{id}: a power every 5 to 12 hits`)
		assert(not names[b.name] and #b.text > 0, `{id}: {b.name} is its own`)
		names[b.name] = true
		assert((LONG[b.kind] == true) == (b.width ~= nil), `{id}: only a long power has a width`)
		assert((COUNTED[b.kind] == true) == (b.count ~= nil), `{id}: rain, chain and hunt count strikes`)
		assert(not (b.kind == "line" or b.kind == "fall") or b.land ~= nil, `{id}: says when it lands`)
		assert(WeaponPowers.burstDamage(id) > 0, `{id}: the power hurts`)
		local count, bursts = 0, 0
		for _ = 1, b.every * 3 do
			local off
			count, off = WeaponPowers.charge(id, count)
			bursts += if off then 1 else 0
		end
		assert(bursts == 3 and count == 0, `{id}: one power every {b.every} hits`)
	end
	local ideas = {}
	for id, idea in WeaponPowers.IDEA do
		assert(WeaponPowers.DATA[id] and not ideas[idea], `{id}: its idea is its own`)
		ideas[idea] = true
	end
	assert(WeaponPowers.DATA.doji.burst.every == 5, "the Oni-Cutter strikes every 5 hits")
	-- samjogo: crit x2, execute +50%; volva: marks stop at the limit
	assert(WeaponPowers.scale("samjogo", 0.9, 0, 1) == 1, "a plain hit")
	local factor, critical = WeaponPowers.scale("samjogo", 0.1, 0, 0.2)
	assert(factor == 3 and critical, "critical on a weak foe")
	assert(math.abs(WeaponPowers.scale("volva", 0, 99, 1) - 1.4) < 1e-9, "marks are capped")
	assert(WeaponPowers.passive("talos", "crit") == nil, "no passive it does not have")
end
