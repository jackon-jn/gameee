--!strict
-- A line the server's book wrote ("told") goes old while it waits its turn in the Chronicler's queue. A warning about
-- the event still standing does not: it names that event's boss.
local ChronicleAge = {}

ChronicleAge.TOLD_LIFE = 60 -- seconds

-- `boss`: the name of the boss of the event standing now, nil when none is.
function ChronicleAge.stale(id: string, text: string, age: number, boss: string?): boolean
	if id ~= "told" or age <= ChronicleAge.TOLD_LIFE then
		return false
	end
	return not (boss and string.find(text, (string.gsub(boss, "^The ", "")), 1, true))
end

return ChronicleAge
