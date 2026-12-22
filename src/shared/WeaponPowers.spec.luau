--!strict
-- Headless spec for WeaponPowers (`lune run test`): every recipe-tree weapon has powers fit for its tier.
local WeaponPowers = require(script.Parent.WeaponPowers)
local WeaponStyles = require(script.Parent.WeaponStyles)

local BURSTS = { ring = true, wave = true, rain = true, chain = true, pull = true, cuts = true }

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
		assert((b.kind == "wave") == (b.width ~= nil), `{id}: only a wave has a width`)
		assert((b.kind == "rain" or b.kind == "chain") == (b.count ~= nil), `{id}: rain and chain count strikes`)
		assert(WeaponPowers.burstDamage(id) > 0, `{id}: the power hurts`)
		local count, bursts = 0, 0
		for _ = 1, b.every * 3 do
			local off
			count, off = WeaponPowers.charge(id, count)
			bursts += if off then 1 else 0
		end
		assert(bursts == 3 and count == 0, `{id}: one power every {b.every} hits`)
	end
	-- samjogo: crit x2, execute +50%; volva: marks stop at the limit
	assert(WeaponPowers.scale("samjogo", 0.9, 0, 1) == 1, "a plain hit")
	local factor, critical = WeaponPowers.scale("samjogo", 0.1, 0, 0.2)
	assert(factor == 3 and critical, "critical on a weak foe")
	assert(math.abs(WeaponPowers.scale("volva", 0, 99, 1) - 1.4) < 1e-9, "marks are capped")
	assert(WeaponPowers.passive("talos", "crit") == nil, "no passive it does not have")
end
