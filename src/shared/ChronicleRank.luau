--!strict
-- The story ranking (docs/MVP-SPEC.md, "The story ranking"): what a note in the server's book is worth to the people in
-- it, and the rows of a list. Pure; server Exploration/Story keeps the points.
local Chronicle = require(script.Parent.Chronicle)

export type Points = { [number]: number } -- UserId -> points
export type Row = { id: number, name: string, points: number }

local Rank = {}

Rank.ROWS = 10
Rank.DEEDS = { firstVisit = 3, travellerHome = 5, chapterDone = 25 } :: { [string]: number } -- for the note's `who`
Rank.FOUGHT = 10 -- for any share in a fallen boss, so a group is worth joining
Rank.DAMAGE = 20 -- times the share of the damage
-- A place is new once on every server, so changing servers would farm it: it counts on this server's list only.
Rank.HERE_ONLY = { firstVisit = true } :: { [string]: boolean }
Rank.WRITE_EVERY = 120 -- seconds between two writes of one player's total
Rank.BOARD_TURN = 20 -- seconds a tablet in the plaza shows one list before it turns to its other one
Rank.MAX = 1e9 -- a saved total above this is broken

-- Kinds that are not named here give nothing: crimes, debts, standing, fish and the hunt's own lines.
function Rank.points(kind: string, data: Chronicle.Data): Points
	local points: Points = {}
	local deed, who = Rank.DEEDS[kind], data.who
	if deed and type(who) == "number" then
		points[who] = deed
	elseif kind == "bossFell" and not data.forced then -- a boss that an admin brought can be brought again at once
		for name, share in data do
			local id = tonumber(string.match(name, "^credit:(%-?%d+)$"))
			if id and type(share) == "number" and share > 0 then
				points[id] = Rank.FOUGHT + math.round(Rank.DAMAGE * share)
			end
		end
	end
	return points
end

-- The best first; equal points keep one order, so the list doesn't jump.
function Rank.top(points: Points, names: { [number]: string }): { Row }
	local rows: { Row } = {}
	for id, n in points do
		table.insert(rows, { id = id, name = names[id] or "Unknown", points = n })
	end
	table.sort(rows, function(a, b)
		return if a.points ~= b.points then a.points > b.points else a.id < b.id
	end)
	while #rows > Rank.ROWS do
		table.remove(rows)
	end
	return rows
end

-- A saved total: a whole number the ordered store takes, 0 when it is missing or broken.
function Rank.total(saved: any): number
	return if type(saved) == "number" and saved >= 0 and saved <= Rank.MAX then math.floor(saved) else 0
end

-- The UTC day of an os.time().
function Rank.day(at: number): number
	return at // 86400
end

return Rank
