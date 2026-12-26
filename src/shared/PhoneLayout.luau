--!strict
-- Pure layout maths for the held world map on small screens: how big a touch target is, which of two crowded markers a
-- finger meant, where the place names go, and the boxes of the legend and the marker card. All numbers are canvas px of
-- the sheet (client HeldPaper), which shows a little smaller than a screen px.
local PhoneLayout = {}

export type Rect = { x: number, y: number, w: number, h: number } -- top left and size

PhoneLayout.HIT = 48 -- a touch target on the sheet: 44 screen px even where the tilt shrinks the paper
PhoneLayout.SHORT = 360 -- a canvas lower than this is laid out as a phone's, whatever holds it
PhoneLayout.GAP = 4 -- px the legend and the card keep from the edges

local LEGEND_SHARE = 0.4 -- of the sheet's width, the most the open legend takes on a phone

function PhoneLayout.small(touch: boolean, canvasHeight: number): boolean
	return touch or canvasHeight < PhoneLayout.SHORT
end

function PhoneLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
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

export type Name = { x: number, y: number, icon: number, width: number, height: number } -- marker centre, its art, its name

-- Where each name goes, the first ones first: under its marker, else over it, else nowhere. A name never lies on another
-- marker's art (`blockers`) or on a name placed before it.
function PhoneLayout.placeNames(names: { Name }, blockers: { Rect }): { string }
	local taken = table.clone(blockers)
	local placed = {}
	for i, name in names do
		placed[i] = "hidden"
		for _, side in { "below", "above" } do
			local rect = {
				x = name.x - name.width / 2,
				y = if side == "below" then name.y + name.icon / 2 - 4 else name.y - name.icon / 2 + 4 - name.height,
				w = name.width,
				h = name.height,
			}
			local free = true
			for _, other in taken do
				-- its own art is what it hangs on
				local own = math.abs(other.x + other.w / 2 - name.x) < 1
					and math.abs(other.y + other.h / 2 - name.y) < 1
				if not own and PhoneLayout.overlaps(rect, other) then
					free = false
					break
				end
			end
			if free then
				placed[i] = side
				table.insert(taken, rect)
				break
			end
		end
	end
	return placed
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
	local height = math.min(content, canvas.Y - y - foot - PhoneLayout.GAP)
	return { x = x, y = y, w = width, h = height }, row
end

-- The marker card's height and the height (share of the sheet) of its middle, so that all of it stays on the sheet.
function PhoneLayout.card(canvasHeight: number, content: number, middle: number): (number, number)
	local height = math.min(content, canvasHeight - 2 * PhoneLayout.GAP)
	local half = height / 2 + PhoneLayout.GAP
	local at = math.clamp(middle * canvasHeight, half, canvasHeight - half)
	return height, at / canvasHeight
end

return PhoneLayout
