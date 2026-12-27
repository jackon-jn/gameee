--!strict
-- Headless spec for PhoneLayout (`lune run test`).
local HubLayout = require(script.Parent.HubLayout)
local PhoneLayout = require(script.Parent.PhoneLayout)
local WorldLayout = require(script.Parent.WorldLayout)

-- screen, touch: the sheet's canvas is about 0.88 by 0.82 of what is under the 58 px top bar (client HeldPaper)
local SCREENS = {
	{ w = 667, h = 375, touch = true },
	{ w = 749, h = 388, touch = true },
	{ w = 844, h = 390, touch = true },
	{ w = 932, h = 430, touch = true },
	{ w = 872, h = 547, touch = false },
	{ w = 1280, h = 720, touch = false },
}
local OPENS = 0.16 -- px per stud the map opens at on a phone (client WorldMap REALM_ZOOM)

local function clash(a: PhoneLayout.Rect, b: PhoneLayout.Rect): number
	local w = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
	local h = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
	return if w > 0 and h > 0 then w * h else 0
end

local function square(x: number, y: number, size: number): PhoneLayout.Rect
	return { x = x - size / 2, y = y - size / 2, w = size, h = size }
end

-- where a placed name's letters lie: its label has 2 px of air over and under them
local function letters(name: PhoneLayout.Name): PhoneLayout.Rect
	return { x = name.x + name.dx - name.w / 2, y = name.y + name.dy - name.h / 2 + 2, w = name.w, h = name.h - 4 }
end

local function nameAt(x: number, y: number, w: number): PhoneLayout.Name
	local name = PhoneLayout.name(PhoneLayout.ART.shop, 20)
	name.x, name.y, name.w = x, y, w
	return name
end

local function testCard()
	local rows = PhoneLayout.CARD
	local touched = { rows.phone.head, rows.phone.seal, rows.phone.choice, rows.phone.note, rows.phone.button }
	for i, height in touched do
		assert(height >= PhoneLayout.HIT, `touch row {i} of a phone's card is under a finger's size`)
	end
	for _, screen in SCREENS do
		local at = `{screen.w}x{screen.h}`
		local canvas = math.floor((screen.h - 58) * if screen.h < 558 then 0.82 else 0.74)
		local row = if screen.touch then rows.phone else rows.wide
		-- a pin's card (Track, Remove) and a waystone's (Fast Travel over Track)
		local pin = row.sub + 2 * row.choice + row.note + 3 * row.gap
		local stone = row.sub + row.chip + row.about + 2 * row.gap
		for _, card in { { body = pin, foot = row.button }, { body = stone, foot = 2 * row.button + row.gap } } do
			local height, middle, room =
				PhoneLayout.card(canvas, card.body, card.foot, row, if screen.touch then 0.5 else 0.45)
			local top = middle * canvas - height / 2
			assert(top >= 0 and top + height <= canvas, `card off the sheet at {at}`)
			local ends = row.pad + row.head + row.gap + room + row.gap + card.foot + row.pad
			assert(math.abs(ends - height) < 1e-6, `the card's buttons do not end at its foot at {at}`)
			assert(room >= row.sub + row.gap + row.choice, `the card's rows are out of sight at {at}`)
			assert(screen.touch or room == card.body, `a PC's card scrolls at {at}`)
		end
	end
end

-- The real map round the hub at the scale it opens with on a phone, the player on a spawn pad or in the middle.
local function testNames()
	local art = PhoneLayout.ART
	for _, you in { Vector2.zero, Vector2.new(0, 60), Vector2.new(52, -30), Vector2.new(-52, 30) } do
		local marks: { PhoneLayout.Rect } = { square(you.X * OPENS, you.Y * OPENS, art.you) }
		local what = { "You" }
		for _, stone in WorldLayout.WAYSTONES do
			if stone.layer == "Overworld" then
				table.insert(marks, square(stone.at.X * OPENS, stone.at.Y * OPENS, art.way))
				table.insert(what, stone.id)
			end
		end
		for key, at in WorldLayout.POI :: { [string]: Vector2 } do
			local near = false
			for _, stone in WorldLayout.WAYSTONES do
				near = near or (stone.layer == "Overworld" and (stone.at - at).Magnitude < 80)
			end
			if not near then -- the map leaves out a landmark on a waystone's spot
				table.insert(marks, square(at.X * OPENS, at.Y * OPENS, art.site))
				table.insert(what, key)
			end
		end
		table.insert(marks, { x = -58, y = -60, w = 116, h = 25 }) -- the hub's own name, above "You"
		table.insert(what, "the hub's name")
		-- the shops in the map's order, their names' widths as measured in Studio
		local names = {
			nameAt(HubLayout.FORGE.X * OPENS, HubLayout.FORGE.Y * OPENS, 36),
			nameAt(HubLayout.FISH_STALL.X * OPENS, HubLayout.FISH_STALL.Y * OPENS, 84),
			nameAt(HubLayout.BUILDINGS.PotionShop.c.X * OPENS, HubLayout.BUILDINGS.PotionShop.c.Y * OPENS, 40),
			nameAt(HubLayout.BUILDINGS.GuildHall.c.X * OPENS, HubLayout.BUILDINGS.GuildHall.c.Y * OPENS, 84),
		}
		PhoneLayout.placeNames(names, marks, #marks)
		for i, name in names do
			local box = letters(name)
			for m, mark in marks do
				assert(clash(box, mark) == 0, `shop name {i} covers {what[m]} with the player at {you}`)
			end
			for j, other in names do
				local over = if j == i
					then 0
					else clash(box, square(other.x, other.y, other.art)) + clash(box, letters(other))
				assert(over == 0, `shop name {i} covers shop {j} with the player at {you}`)
			end
		end
	end

	local free = nameAt(100, 100, 60)
	PhoneLayout.placeNames({ free }, {}, 0)
	assert(free.dx == 0 and free.dy == 23, "a free name hangs under its mark")
	-- walled in all round it still shows, where it covers least
	local boxed = nameAt(100, 100, 60)
	local walls =
		{ { x = 0, y = 0, w = 200, h = 95 }, { x = 0, y = 95, w = 90, h = 105 }, { x = 90, y = 112, w = 110, h = 88 } }
	PhoneLayout.placeNames({ boxed }, walls, #walls)
	assert(boxed.dx == 49 and boxed.dy == 0, "a name with no free side stands where it covers least")
	PhoneLayout.placeNames({ boxed }, walls, 0)
	assert(boxed.dx == 49, "a name stays where it is while nothing is in its way")
end

return function()
	local hit = PhoneLayout.HIT
	assert(hit * 0.93 >= 44, "a target stays 44 px on the tilted sheet")

	for _, screen in SCREENS do
		local touch = screen.touch
		local at = `{screen.w}x{screen.h}`
		local canvas = Vector2.new(math.floor(screen.w * 0.88), math.floor((screen.h - 58) * 0.82))
		local small = PhoneLayout.small(touch, canvas.Y)
		local margin, foot = if small then 28 else 40, if small then 42 else 56
		for _, folded in { true, false } do
			local box, row = PhoneLayout.legend(canvas, small, folded, margin, foot, 2000)
			assert(box.x >= 0 and box.y >= 0 and box.x + box.w <= canvas.X, `legend off the sheet at {at}`)
			assert(box.y + box.h <= canvas.Y - foot, `legend over the foot at {at}`)
			assert(not touch or (row >= hit and box.h >= row), `legend rows too small at {at}`)
			assert(not small or box.w <= canvas.X * 0.4, `legend too wide at {at}`)
		end
		local short = PhoneLayout.legend(canvas, small, true, margin, foot, 50)
		assert(short.h == 50, "a folded legend is as tall as its row")
	end

	-- two markers 20 px apart: the nearer one wins, whichever button took the press
	local a, b = Vector2.new(100, 100), Vector2.new(120, 100)
	assert(PhoneLayout.pick(Vector2.new(104, 100), b, { a, b }) == 1, "nearest marker")
	assert(PhoneLayout.pick(Vector2.new(117, 100), a, { a, b }) == 2, "nearest marker, other side")
	assert(PhoneLayout.pick(Vector2.new(400, 100), a, { a, b }) == nil, "a press outside the button that took it")

	testCard()
	testNames()
end
