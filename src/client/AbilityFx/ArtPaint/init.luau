--!strict
-- Paints and keeps the pictures of Art: each is drawn in code the first time it is asked for, then shared by every part
-- that shows it. A fixed set of EditableImages is reused, so memory never grows.
local AssetService = game:GetService("AssetService")

local Beasts = require(script.Parent.Parent.WeaponFx.Beasts)
local Canvas = require(script.Canvas)
local Circles = require(script.Circles)
local Figures = require(script.Figures)
local Marks = require(script.Marks)

local ArtPaint = {}

type Slot = { image: EditableImage, size: number, name: string?, used: number }

-- A picture may be painted over this many seconds after the last call for it.
ArtPaint.KEEP = 40

local BIG, SMALL = 512, 256
local MOST = { [BIG] = 14, [SMALL] = 40 } -- pictures of each size: about 24 MB when all are in use
local BUDGET = 0.002 -- seconds of painting in one frame

local slots: { Slot } = {}
local busy = false
local refused = false

ArtPaint.NAMES = {} :: { string }
local drawings: { [string]: { draw: (Canvas.Canvas) -> (), size: number, glow: number } } = {}
local function add(name: string, draw: (Canvas.Canvas) -> (), size: number, glow: number)
	drawings[name] = { draw = draw, size = size, glow = glow }
	table.insert(ArtPaint.NAMES, name)
end
for name, draw in Circles do
	add("circle" .. name:sub(1, 1):upper() .. name:sub(2), draw, BIG, 0.4)
end
for name, draw in Marks do
	local big = name:find("^mark") or name:find("^slash") or name:find("^impact") or name == "stabStreak"
	add(name, draw, if big then BIG else SMALL, 0.3)
end
for name, draw in Figures do
	add(name, draw, SMALL, 0.35)
end
-- Pictures the weapons already have, taken over as they are.
local BEASTS: { [string]: Beasts.Beast } = {
	figureBat = "bat",
	figureBird = "bird",
	figureBoat = "boat",
	figureDrum = "drum",
	figureGate = "gate",
	figureGiant = "giant",
	figureHelm = "helm",
	figureLionFace = "lion",
	figureMoth = "moth",
	figureSerpent = "serpent",
	figureSun = "sun",
	figureTree = "tree",
	figureWeb = "web",
}
for name in BEASTS do
	table.insert(ArtPaint.NAMES, name)
end
table.sort(ArtPaint.NAMES)

local function find(name: string): Slot?
	for _, slot in slots do
		if slot.name == name then
			slot.used = os.clock()
			return slot
		end
	end
	return nil
end

-- A picture nobody asked for lately, or a new one while there is room.
local function free(size: number): Slot?
	local count, oldest = 0, nil :: Slot?
	for _, slot in slots do
		if slot.size == size then
			count += 1
			if not oldest or slot.used < oldest.used then
				oldest = slot
			end
		end
	end
	if count < MOST[size] then
		local ok, image = pcall(function()
			return AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
		end)
		if ok and image then
			local slot: Slot = { image = image, size = size, name = nil, used = 0 }
			table.insert(slots, slot)
			return slot
		end
		refused = count == 0 -- images are switched off for this experience, or there is no memory for them
	end
	return if oldest and os.clock() - oldest.used > ArtPaint.KEEP then oldest else nil
end

-- A weapon picture in our size and greys.
local function beastPixels(beast: Beasts.Beast, rest: () -> ()): buffer
	local painting = Beasts.paint(beast)
	local wide = Beasts.SIZE
	local out = buffer.create(SMALL * SMALL * 4)
	local step = wide / SMALL
	for y = 0, SMALL - 1 do
		local v = (y + 0.5) * step - 0.5
		local row, fy = math.floor(v), v % 1
		for x = 0, SMALL - 1 do
			local u = (x + 0.5) * step - 0.5
			local fx = u % 1
			local at = row * wide + math.floor(u)
			local alpha, tone = 0, 0
			for corner = 0, 3 do
				local right, down = corner % 2, corner // 2
				local spot = at + right + down * wide
				local share = (if right == 1 then fx else 1 - fx) * (if down == 1 then fy else 1 - fy)
				local a = buffer.readu8(painting.alpha, spot) * share
				alpha += a
				tone += a * (1 - buffer.readu8(painting.heat, spot) / 255 * 0.6)
			end
			local grey = if alpha > 0 then math.floor(tone / alpha * 255 + 0.5) else 255
			buffer.writeu32(out, (y * SMALL + x) * 4, bit32.bor(math.floor(alpha + 0.5) * 0x1000000, grey * 0x10101))
		end
		rest()
	end
	return out
end

local function paint(name: string): EditableImage?
	local work = drawings[name]
	local slot = free(if work then work.size else SMALL)
	if not slot then
		return nil
	end
	slot.name, slot.used = nil, os.clock()
	local started = os.clock()
	local function rest()
		if os.clock() - started > BUDGET then
			task.wait()
			started = os.clock()
		end
	end
	local pixels: buffer
	if work then
		local canvas = Canvas.new(work.size, rest)
		work.draw(canvas)
		pixels = canvas:pixels(work.glow, 0.009)
	else
		pixels = beastPixels(BEASTS[name], rest)
	end
	slot.image:WritePixelsBuffer(Vector2.zero, slot.image.Size, pixels)
	slot.name, slot.used = name, os.clock()
	return slot.image
end

-- The picture if it is painted already.
function ArtPaint.ready(name: string): EditableImage?
	local slot = find(name)
	return if slot then slot.image else nil
end

-- The picture, painted now if need be (yields). Nil for an unknown name, when the engine refuses, or when every picture
-- is in use.
function ArtPaint.get(name: string): EditableImage?
	if not (drawings[name] or BEASTS[name]) or refused then
		return ArtPaint.ready(name)
	end
	while busy do -- one at a time
		task.wait()
	end
	local ready = ArtPaint.ready(name)
	if ready then
		return ready
	end
	busy = true
	local ok, result = pcall(paint, name)
	busy = false
	if not ok then
		warn(`[AbilityFx] could not paint {name}: {result}`)
		return nil
	end
	return result
end

return ArtPaint
