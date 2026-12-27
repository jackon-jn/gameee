--!strict
-- Pure layout maths for the held world map on small screens: how big a touch target is, which of two crowded markers a
-- finger meant, where the shops' names go, and the boxes of the legend and the marker card. All numbers are canvas px of
-- the sheet (client HeldPaper), which shows a little smaller than a screen px.
local PhoneLayout = {}

export type Rect = { x: number, y: number, w: number, h: number } -- top left and size

PhoneLayout.HIT = 48 -- a touch target on the sheet: 44 screen px even where the tilt shrinks the paper

-- px across the art of each kind of mark (its button is larger on a phone)
PhoneLayout.ART = { site = 44, hall = 34, shop = 34, way = 46, cross = 30, pin = 40, you = 64 }

-- The marker card: its padding, the gap between rows and the rows' heights. A phone's buttons are touch targets.
export type Card = {
	pad: number,
	gap: number,
	head: number,
	seal: number,
	sub: number,
	chip: number,
	about: number,
	choice: number,
	note: number,
	button: number,
}
PhoneLayout.CARD = {
	phone = {
		pad = 9,
		gap = 5,
		head = 48,
		seal = 48,
		sub = 18,
		chip = 22,
		about = 36,
		choice = 48,
		note = 48,
		button = 48,
	},
	wide = {
		pad = 14,
		gap = 8,
		head = 30,
		seal = 44,
		sub = 18,
		chip = 22,
		about = 36,
		choice = 44,
		note = 34,
		button = 40,
	},
}

local SHORT = 360 -- a canvas lower than this is laid out as a phone's, whatever holds it
local GAP = 4 -- px the legend and the card keep from the edges
local LEGEND_SHARE = 0.4 -- of the sheet's width, the most the open legend takes on a phone
-- Where a name can stand, first choice first: under its mark, over it, beside it, then under or over it and set off to
-- one side, so that it begins at the mark's edge.
local SIDES = {
	Vector2.new(0, 1),
	Vector2.new(0, -1),
	Vector2.new(-1, 0),
	Vector2.new(1, 0),
	Vector2.new(1, 1),
	Vector2.new(-1, 1),
	Vector2.new(1, -1),
	Vector2.new(-1, -1),
}
local TUCK = 4 -- px a name over or under its mark reaches into the mark's square, which is empty along its edge
local BESIDE = 2 -- px between a mark and a name at its left or right
local AIR = 2 -- px over and under the letters inside a name's label
local KEEP = 0.8 -- a name moves only to a side that covers this much less, so that it does not flicker between two

function PhoneLayout.small(touch: boolean, canvasHeight: number): boolean
	return touch or canvasHeight < SHORT
end

-- Which marker a press at `at` means: of the centres whose `HIT` box holds it, the nearest. nil when `own`, the marker
-- that took the press, does not hold it (a gamepad press, or a caller in another coordinate space).
function PhoneLayout.pick(at: Vector2, own: Vector2, centres: { Vector2 }): number?
	local half = PhoneLayout.HIT / 2
	local function holds(centre: Vector2): boolean
		return math.abs(at.X - centre.X) <= half and math.abs(at.Y - centre.Y) <= half
	end
	if not holds(own) then
		return nil
	end
	local best: number? = nil
	local nearest = math.huge
	for i, centre in centres do
		local away = (at - centre).Magnitude
		if holds(centre) and away < nearest then
			best, nearest = i, away
		end
	end
	return best
end

-- A name and the mark it belongs to: the middle of the mark, px across its art, the size of the name's label. placeNames
-- sets `side`, where the name stands, and `dx`, `dy`, the way from the middle of the mark to the middle of the name.
export type Name = { x: number, y: number, art: number, w: number, h: number, side: Vector2, dx: number, dy: number }

function PhoneLayout.name(art: number, h: number): Name
	return { x = 0, y = 0, art = art, w = 0, h = h, side = SIDES[1], dx = 0, dy = 0 }
end

local function offset(name: Name, side: Vector2): (number, number)
	if side.Y == 0 then
		return side.X * (name.art / 2 + BESIDE + name.w / 2), 0
	end
	return side.X * math.max(0, name.w - name.art) / 2, side.Y * (name.art / 2 - TUCK + name.h / 2)
end

-- px² two boxes share
local function shared(
	ax: number,
	ay: number,
	aw: number,
	ah: number,
	bx: number,
	by: number,
	bw: number,
	bh: number
): number
	local w = math.min(ax + aw, bx + bw) - math.max(ax, bx)
	local h = math.min(ay + ah, by + bh) - math.max(ay, by)
	return if w > 0 and h > 0 then w * h else 0
end

-- Puts each name where it covers nothing, else where it covers least: other marks (the first `count` of `blockers`), the
-- art of the other names' marks and the names placed before it. No name is ever left out. Runs every frame while the map
-- is open, so it writes into `names` and makes no table.
function PhoneLayout.placeNames(names: { Name }, blockers: { Rect }, count: number)
	for i, name in names do
		local least = math.huge
		local was = name.side
		for s = 1, #SIDES + 1 do -- the side it has, then all of them
			local side = if s == 1 then was else SIDES[s - 1]
			local dx, dy = offset(name, side)
			local w, h = name.w, name.h - 2 * AIR
			local x, y = name.x + dx - w / 2, name.y + dy - h / 2
			local covered = 0
			for b = 1, count do
				local other = blockers[b]
				covered += shared(x, y, w, h, other.x, other.y, other.w, other.h)
			end
			for j, other in names do
				if j ~= i then
					local half = other.art / 2
					covered += shared(x, y, w, h, other.x - half, other.y - half, other.art, other.art)
				end
				if j < i then
					local ox, oy = other.x + other.dx - other.w / 2, other.y + other.dy - other.h / 2 + AIR
					covered += shared(x, y, w, h, ox, oy, other.w, other.h - 2 * AIR)
				end
			end
			if covered < least * KEEP then
				least = covered
				name.side, name.dx, name.dy = side, dx, dy
			end
			if covered == 0 then
				break
			end
		end
	end
end

-- The legend's box on a sheet of this size with `content` px of rows. A phone's opens as a narrow column that scrolls.
function PhoneLayout.legend(
	canvas: Vector2,
	small: boolean,
	folded: boolean,
	margin: number,
	foot: number,
	content: number
): (Rect, number)
	local x, y, width, row
	if small then
		x, y, row = if folded then 38 else 88, 36, PhoneLayout.HIT -- opens beside the thumbstick
		width = math.min(if folded then 150 else 220, math.floor(canvas.X * LEGEND_SHARE))
	else
		x, y, row = margin + 12, margin + 12, 28
		width = 300
	end
	local height = math.min(content, canvas.Y - y - foot - GAP)
	return { x = x, y = y, w = width, h = height }, row
end

-- The marker card, so that all of it stays on the sheet: its height, the height of its middle (share of the sheet), and
-- the px left for its `body` of rows between the title and the `foot` of buttons. On a low sheet the body scrolls; the
-- title and the foot are never cut.
function PhoneLayout.card(
	canvasHeight: number,
	body: number,
	foot: number,
	rows: Card,
	middle: number
): (number, number, number)
	local rest = rows.head + foot + 2 * rows.gap + 2 * rows.pad
	local height = math.min(body + rest, canvasHeight - 2 * GAP)
	local half = height / 2 + GAP
	local at = math.clamp(middle * canvasHeight, half, canvasHeight - half)
	return height, at / canvasHeight, height - rest
end

return PhoneLayout
