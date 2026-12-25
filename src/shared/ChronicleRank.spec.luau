--!strict
-- Checks the story ranking: who gets points for what, the order of the rows and what a broken save turns into.
local Chronicle = require(script.Parent.Chronicle)
local Rank = require(script.Parent.ChronicleRank)

local function count(points: Rank.Points): number
	local n = 0
	for _ in points do
		n += 1
	end
	return n
end

return function()
	local fell: Chronicle.Data = {
		boss = "Thornmaw",
		place = "BarrowCamp",
		x = 0,
		z = 0,
		seconds = 90,
		last = 4,
		["credit:1"] = 0.75,
		["credit:2"] = 0.25,
		["credit:3"] = 0,
		["credit:-1"] = 1, -- a test client in Studio
	}
	local points = Rank.points("bossFell", fell)
	assert(points[1] == 25 and points[2] == 15, "a boss pays for the fight and for the share of the damage")
	assert(points[-1] == 30, "a test client's id is below 0")
	assert(points[3] == nil, "a helper without damage gets no points")
	assert(points[4] == nil, "the last blow alone gives no points")
	fell.forced = "yes"
	assert(Chronicle.problem("bossFell", fell) == nil, "the book takes the mark of an admin's boss")
	assert(count(Rank.points("bossFell", fell)) == 0, "a boss that an admin brought gives no points")

	for kind, n in Rank.DEEDS do
		assert(Chronicle.KINDS[kind], `{kind} is no kind of the book`)
		local got = Rank.points(kind, { who = 7, place = "hub", name = "Wren", title = "Wardens" })
		assert(got[7] == n and count(got) == 1, `{kind} pays the one who did it`)
	end
	for kind in Rank.HERE_ONLY do
		assert(Rank.DEEDS[kind], `{kind} pays nothing, so it needs no limit`)
	end
	for kind in Chronicle.KINDS do
		if not Rank.DEEDS[kind] and kind ~= "bossFell" then
			assert(count(Rank.points(kind, { who = 7, ["credit:7"] = 1 })) == 0, `{kind} must give no points`)
		end
	end

	local many: Rank.Points = {}
	for id = 1, 12 do
		many[id] = id
	end
	many[20] = 12
	local rows = Rank.top(many, { [12] = "Ada" })
	assert(#rows == Rank.ROWS, "a list has ten rows")
	assert(rows[1].id == 12 and rows[2].id == 20 and rows[3].id == 11, "the best first, equal points by id")
	assert(rows[1].name == "Ada" and rows[2].name == "Unknown", "a row carries the name")
	assert(#Rank.top({}, {}) == 0, "nobody yet")

	assert(Rank.total(nil) == 0, "a save from before the ranking starts at 0")
	assert(Rank.total(140) == 140, "a good save stays")
	assert(Rank.total(12.7) == 12, "the store takes whole numbers only")
	for _, broken in { -5, 0 / 0, math.huge, 1e300, "90", {} } :: { any } do
		assert(Rank.total(broken) == 0, `a broken total ({tostring(broken)}) starts at 0`)
	end

	assert(Rank.day(86399) == 0 and Rank.day(86400) == 1, "a day ends at 0:00 UTC")
end
