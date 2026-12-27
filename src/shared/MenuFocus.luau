--!strict
-- Which button a gamepad stands on after a list is drawn again (client MenuKeys.refill): the same word in the same
-- place, so selling the third fish leaves the player on the new third one.
local MenuFocus = {}

-- `was` and `now`: the words on the buttons that could be pressed before and after, in reading order; `at`: the one that
-- was selected. Falls back to the last button with that word, then to the nearest place. nil: nothing left to press.
function MenuFocus.again(was: { string }, at: number, now: { string }): number?
	local word, nth = was[at], 0
	for i = 1, at do
		nth += if was[i] == word then 1 else 0
	end
	local last: number? = nil
	for i, other in now do
		if other == word then
			last = i
			nth -= 1
			if nth == 0 then
				break
			end
		end
	end
	return last or (if #now > 0 then math.min(at, #now) else nil)
end

return MenuFocus
