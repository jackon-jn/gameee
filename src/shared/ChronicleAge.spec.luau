--!strict
-- Headless spec for how old a queued Chronicler line may get (`lune run test`).
local ChronicleAge = require(script.Parent.ChronicleAge)

return function()
	local stale = ChronicleAge.stale
	assert(not stale("told", "Mira has found the Hollow Stag.", 60, nil), "a minute is still news")
	assert(stale("told", "Mira has found the Hollow Stag.", 61, nil), "older news is dropped")
	assert(not stale("chapter", "[Chapter written: One.]", 600, nil), "only the book's own lines age")
	assert(not stale("told", "Hollow Stag is coming.", 90, "The Hollow Stag"), "the standing event's warning stays")
	assert(stale("told", "The sun is back.", 90, "The Hollow Stag"), "other news goes old during an event too")
end
