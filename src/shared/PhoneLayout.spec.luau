--!strict
-- Headless spec for PhoneLayout (`lune run test`).
local PhoneLayout = require(script.Parent.PhoneLayout)

-- screen, touch: the sheet's canvas is about 0.88 by 0.82 of what is under the 58 px top bar (client HeldPaper)
local SCREENS = {
	{ w = 667, h = 375, touch = true },
	{ w = 749, h = 388, touch = true },
	{ w = 844, h = 390, touch = true },
	{ w = 932, h = 430, touch = true },
	{ w = 872, h = 547, touch = false },
	{ w = 1280, h = 720, touch = false },
}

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
		for _, content in { 120, 330, 600 } do
			local height, middle = PhoneLayout.card(canvas.Y, content, if small then 0.5 else 0.45)
			local top = middle * canvas.Y - height / 2
			assert(top >= 0 and top + height <= canvas.Y, `card off the sheet at {at}`)
		end
		local short = PhoneLayout.legend(canvas, small, true, margin, foot, 50)
		assert(short.h == 50, "a folded legend is as tall as its row")
	end

	-- two markers 20 px apart: the nearer one wins, whichever button took the press
	local a, b = Vector2.new(100, 100), Vector2.new(120, 100)
	assert(PhoneLayout.pick(Vector2.new(104, 100), b, { a, b }) == 1, "nearest marker")
	assert(PhoneLayout.pick(Vector2.new(117, 100), a, { a, b }) == 2, "nearest marker, other side")
	assert(PhoneLayout.pick(Vector2.new(400, 100), a, { a, b }) == nil, "a press outside the button that took it")

	local function art(x: number, y: number): PhoneLayout.Rect
		return { x = x - 17, y = y - 17, w = 34, h = 34 }
	end
	local function name(x: number, y: number): PhoneLayout.Name
		return { x = x, y = y, icon = 34, width = 60, height = 20 }
	end
	assert(PhoneLayout.placeNames({ name(100, 100) }, { art(100, 100) })[1] == "below", "a free name hangs under")
	-- the second marker sits just under the first: the first name moves over its marker
	local sides = PhoneLayout.placeNames({ name(100, 100), name(100, 130) }, { art(100, 100), art(100, 130) })
	assert(sides[1] == "above" and sides[2] == "below", "names dodge the marker below")
	local boxed = PhoneLayout.placeNames({ name(100, 100) }, { art(100, 100), art(100, 130), art(100, 70) })
	assert(boxed[1] == "hidden", "a name with no room is left out")
end
