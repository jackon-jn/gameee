--!strict
-- The hand-drawn moving pictures (flames, bursts, smoke, shock waves...), unpacked from code into EditableImages. They
-- need no uploaded asset, so they show for everyone, also in a Studio that is logged out. Frames.luau holds the frames
-- in five levels; an INK gives each level its colour. Used by particles (`book` in a Kit.Spec) and by cards (Paint.Fx.card).
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")

local Frames = require(script.Frames)

local Books = {}

type Raw = { wide: number, high: number, cols: number, rows: number, loop: boolean, data: string }
export type Book = {
	image: EditableImage,
	wide: number,
	high: number,
	cols: number,
	rows: number,
	loop: boolean,
	ready: boolean,
}

local function ink(edge: string, low: string, high: string, heart: string): { number }
	local list = { 0 }
	for _, hex in { edge, low, high, heart } do
		local c = Color3.fromHex(hex)
		local r, g, b = math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)
		table.insert(list, 0xFF000000 + b * 0x10000 + g * 0x100 + r)
	end
	list[1] = list[2] - 0xFF000000 -- clear pixels keep the edge colour, so edges get no pale fringe
	return list
end

-- Colours of the dark edge, the two bands, and the heart. `plain` is for tinting.
Books.INK = {
	fire = ink("8f1606", "f2500c", "ffb41f", "fff6cf"),
	blue = ink("101f8f", "1c6bf2", "57d2ff", "f2fdff"),
	-- Smoke has bands that are almost alike, so it reads as one mass and not as a spotted hide.
	soot = ink("1f1614", "261b18", "30231f", "43312b"),
	ash = ink("8d827b", "988d86", "a89d95", "bbb0a7"),
	plain = ink("555555", "999999", "cccccc", "ffffff"),
} :: { [string]: { number } }

-- Shown at half size: a full sheet is 4 MB, and eight of them left no memory for the weapon models.
local HALF = 2
local BUDGET = 0.003 -- seconds of unpacking in one frame
local made: { [string]: Book } = {}
local runs: { [string]: buffer } = {}
local turn = 0 -- one picture at a time
local serving = 1

local function unpack(book: Book, name: string, colors: { number })
	local raw = (Frames :: any)[name] :: Raw
	if not runs[name] then
		local packed = EncodingService:Base64Decode(buffer.fromstring(raw.data))
		runs[name] = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	end
	local data = runs[name]
	local wide, high, cols = raw.wide, raw.high, raw.cols
	local small = Vector2.new(book.wide, book.high)
	local pixels = buffer.create(small.X * small.Y * 4)
	local read = 0
	local started = os.clock()
	for cell = 0, cols * raw.rows - 1 do
		local at = 0
		while at < wide * high do
			local byte = buffer.readu8(data, read)
			local color = colors[byte % 8 + 1]
			read += 1
			for _ = 0, byte // 8 do
				local x, y = at % wide, at // wide
				if x % HALF == 0 and y % HALF == 0 then
					buffer.writeu32(pixels, (y // HALF * small.X + x // HALF) * 4, color)
				end
				at += 1
			end
			if read % 512 == 0 and os.clock() - started > BUDGET then
				task.wait()
				started = os.clock()
			end
		end
		book.image:WritePixelsBuffer(Vector2.new(cell % cols, cell // cols) * small, small, pixels)
	end
	book.ready = true
end

-- The sheet of `name` in `inkName`; nil when this experience does not allow EditableImages. Fills in over some frames.
function Books.get(name: string, inkName: string): Book?
	local key = name .. "/" .. inkName
	if made[key] then
		return made[key]
	end
	local raw = (Frames :: any)[name] :: Raw
	local wide, high = raw.wide // HALF, raw.high // HALF
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(wide * raw.cols, high * raw.rows) })
	end)
	if not ok or not image then
		return nil
	end
	local book: Book = {
		image = image,
		wide = wide,
		high = high,
		cols = raw.cols,
		rows = raw.rows,
		loop = raw.loop,
		ready = false,
	}
	made[key] = book
	turn += 1
	local mine = turn
	task.spawn(function()
		while serving ~= mine do
			task.wait()
		end
		local fine, err = pcall(unpack :: any, book, name, Books.INK[inkName])
		serving += 1
		if not fine then
			warn("[AbilityFx]", err)
		end
	end)
	return book
end

-- Unpacks what fire needs before the first cast.
function Books.warm()
	for _, name in { "flame", "burst", "column", "spark", "slash", "wave" } do
		Books.get(name, "fire")
	end
	Books.get("smoke", "soot")
	Books.get("smoke", "ash")
end

return Books
