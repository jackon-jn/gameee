--!strict
-- Headless spec for SlashPath and WeaponStyles (`lune run test`).
local SlashPath = require(script.Parent.SlashPath)
local WeaponAnims = require(script.Parent.WeaponAnims)
local WeaponStyles = require(script.Parent.WeaponStyles)

return function()
	for name, set in WeaponAnims.SETS do
		for step, clip in set.combo do
			local path = SlashPath.read(clip, 4)
			assert(path, `{name} {step} has a path`)
			assert(path.to > path.from and path.radius > 1, `{name} {step}: a real swing`)
			assert(path.frame.Position.Magnitude < 6, `{name} {step}: starts at the body`)
			assert(path.thrust or path.sweep > 0, `{name} {step}: turns forward`)
		end
	end
	for _, life in { 0.4, 0.8 } do
		local before = 0
		for i = 0, 40 do
			local head, tail = SlashPath.ends(life * i / 40, 0.16, life)
			assert(head >= before and head <= 1 and tail <= head, "the head only moves on, the tail stays behind it")
			before = head
		end
		local head, tail = SlashPath.ends(life, 0.16, life)
		assert(head == 1 and tail == 1, "the slash closes to a point")
	end
	assert(#WeaponStyles.ORDER == 73, "six trees: 23, 10, 10, 10, 10 and 10 weapons")
	local names = {}
	for _, id in WeaponStyles.ORDER do
		local style = WeaponStyles.DATA[id]
		assert(#style.moves >= 3, `{id}: a combo`)
		assert(style.tier >= 1 and style.tier <= 10, `{id}: tier 1..10`)
		assert(not names[style.name], `{id}: unique name`)
		names[style.name] = true
	end
	assert(WeaponStyles.band(3) == 1 and WeaponStyles.band(4) == 2 and WeaponStyles.band(10) == 4, "bands")
end
