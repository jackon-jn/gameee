--!strict
-- Checks the Mana rules: full at first, refills by itself, never spends what is not there.
local Mana = require(script.Parent.Mana)

local NOW = 1_766_600_000.123 -- the size of a real server time

return function()
	assert(Mana.left(nil, NOW) == Mana.MAX, "never spent = full")
	assert(Mana.left(NOW - 50, NOW) == Mana.MAX, "full long ago is still only full")

	local after = Mana.spend(nil, NOW, 30) :: number
	assert(math.abs(Mana.left(after, NOW) - (Mana.MAX - 30)) < 0.01, "spending takes the cost")
	assert(math.abs(Mana.left(after, NOW + 2) - (Mana.MAX - 30 + 2 * Mana.REGEN)) < 0.01, "it refills with time")
	assert(Mana.left(after, NOW + 30 / Mana.REGEN + 0.01) == Mana.MAX, "and is full again")

	-- idle time is not saved up: a long wait at full buys nothing
	assert(math.abs(Mana.left(Mana.spend(NOW - 500, NOW, 30), NOW) - (Mana.MAX - 30)) < 0.01, "no mana above full")

	-- five skills of a fifth each in the same frame empty the bar exactly, a sixth is refused
	local fullAt: number? = nil
	for i = 1, 5 do
		fullAt = Mana.spend(fullAt, NOW, Mana.MAX / 5)
		assert(fullAt, `skill {i} of 5 must be paid for`)
	end
	assert(Mana.left(fullAt, NOW) < 0.01, "empty")
	assert(Mana.spend(fullAt, NOW, 1) == nil, "nothing left to spend")
	assert(Mana.spend(fullAt, NOW, 0) ~= nil, "a free skill always works")

	for _, bad in { -10, 0 / 0, math.huge, Mana.MAX + 1 } do
		assert(Mana.spend(nil, NOW, bad) == nil, `a cost of {bad} must be refused`)
	end
end
