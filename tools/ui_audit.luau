--!strict
-- `lune run tools/ui_audit`: counts what the UI code asks for (fonts, text sizes, icon pictures, gold lines, black
-- outlines, small touch targets) and what it costs (per-frame work, polling loops, blur, viewport frames, colours,
-- spacing and motion written by hand), with file and line.
-- shortcut: it reads source text, so a size or colour worked out at run time shows as "computed" or not at all. Real
-- sizes on a phone are measured in Studio from AbsoluteSize.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local theme = string.gsub(fs.readFile("src/client/Theme.luau"), "\r", "")
local TOKENS: { [string]: number } = {}
for name, value in string.gmatch(theme, "Theme%.(TEXT_[%u_]+) = (%d+)") do
	TOKENS[name] = tonumber(value) :: number
end

-- What the helpers draw is read from this tree's Theme, so the same script counts before and after a change to it.
local function body(name: string): string
	return string.match(theme, `\nfunction Theme%.{name}%f[%(].-\nend`) or ""
end
local function draws(helper: string): boolean
	return string.find(body(helper), "GOLD") ~= nil
end
local OUTLINED = string.find(body("label"), "TextStrokeTransparency = 1") == nil
local SNAPS = string.find(theme, "local function textSize") ~= nil
-- The size a helper really sets when asked for `asked` (mirrors Theme's `textSize`).
local function helperSize(asked: string): string
	local n = tonumber(asked)
	if not (SNAPS and n) then
		return asked
	end
	for _, step in { 12, 14, 16, 20, 26 } do
		local top = ({ [12] = 12, [14] = 14, [16] = 17, [20] = 22, [26] = 30 })[step] :: number
		if n <= top then
			return tostring(step)
		end
	end
	return asked
end

local files: { string } = {}
local function walk(dir: string)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path)
		elseif string.match(name, "%.luau$") and not string.match(name, "%.spec%.luau$") then
			table.insert(files, path)
		end
	end
end
walk("src/client")
table.sort(files)

type Hits = { [string]: { string } }
local fonts: Hits, sizes: Hits, gold: Hits, outlines: Hits, targets: Hits, images: Hits = {}, {}, {}, {}, {}, {}
local frames: Hits, polls: Hits, heavy: Hits, byHand: Hits = {}, {}, {}, {}

local function hit(into: Hits, key: string, where: string)
	into[key] = into[key] or {}
	table.insert(into[key], where)
end

local function lineOf(source: string, at: number): number
	local _, breaks = string.gsub(string.sub(source, 1, at), "\n", "")
	return breaks + 1
end

-- The text of the call that opens at `open` (a "("), up to its matching ")".
local function call(source: string, open: number): string
	return string.match(source, "^%b()", open) or ""
end

-- The arguments of a call, split at the top level.
local function arguments(text: string): { string }
	local out: { string }, depth, from = {}, 0, 2
	for i = 2, #text - 1 do
		local c = string.sub(text, i, i)
		if c == "(" or c == "{" or c == "[" then
			depth += 1
		elseif c == ")" or c == "}" or c == "]" then
			depth -= 1
		elseif c == "," and depth == 0 then
			table.insert(out, (string.match(string.sub(text, from, i - 1), "^%s*(.-)%s*$")) :: string)
			from = i + 1
		end
	end
	table.insert(out, (string.match(string.sub(text, from, #text - 1), "^%s*(.-)%s*$")) :: string)
	return out
end

local function size(expression: string): string
	local literal = tonumber(expression)
	if literal then
		return tostring(literal)
	end
	local token = string.match(expression, "^Theme%.(TEXT_[%u_]+)$")
	if token and TOKENS[token] then
		return tostring(TOKENS[token])
	end
	return "computed"
end

assert(#arguments("(a, f(b, c), { d, e })") == 3, "arguments")
assert(size("14") == "14" and size("x + 1") == "computed", "size")

for _, path in files do
	local source = string.gsub(fs.readFile(path), "\r", "")
	local short = string.gsub(path, "^src/client/", "")
	local function where(at: number): string
		return `{short}:{lineOf(source, at)}`
	end
	local function each(pattern: string, fn: (number, string) -> ())
		local from = 1
		while true do
			local s, e, capture = string.find(source, pattern, from)
			if not s or not e then
				return
			end
			fn(s, capture or string.sub(source, s, e))
			from = e + 1
		end
	end

	each("Enum%.Font%.(%w+)", function(at, name)
		hit(fonts, name, where(at))
	end)

	for _, pattern in { "TextSize = ([^\n]-),?\n", "MaxTextSize = ([^\n]-),?\n", "MinTextSize = ([^\n]-),?\n" } do
		each(`%f[%a]{pattern}`, function(at, expression)
			local key = size(expression)
			if not string.match(expression, "^opts%.") and not string.match(expression, "^size or") then
				hit(sizes, key, where(at))
			end
		end)
	end
	each("Theme%.label%f[%(]()", function(at, _)
		local text = call(source, at + #"Theme.label")
		local asked = string.match(text, "%f[%a]size = ([^\n}]+)")
		asked = asked and (string.match(asked, "^([^,]-)%s*,") or string.match(asked, "^(.-)%s*$"))
		hit(sizes, helperSize(if asked then size(asked) else tostring(TOKENS.TEXT_BODY)), where(at))
		if OUTLINED then
			hit(outlines, "Theme.label (its own faint black stroke)", where(at))
		end
	end)
	for _, helper in { "button", "tab" } do
		each(`Theme%.{helper}%f[%(]()`, function(at, _)
			local third = arguments(call(source, at + #helper + 6))[3]
			hit(sizes, helperSize(if third then size(third) else tostring(TOKENS.TEXT_BODY)), where(at))
			if helper == "button" and draws("button") then
				hit(gold, "Theme.button (1 line)", where(at))
			end
		end)
	end
	for helper, label in
		{
			panel = "Theme.panel (2 lines)",
			slot = "Theme.slot (2 lines)",
			brown = "Theme.brown (1 line)",
			strip = "Theme.strip (1 bar)",
		}
	do
		if short ~= "Theme.luau" and draws(helper) then
			each(`Theme%.{helper}%f[%(]()`, function(at, _)
				hit(gold, label :: string, where(at))
			end)
		end
	end
	each("Theme%.stroke%f[%(]()", function(at, _)
		local colour = arguments(call(source, at + #"Theme.stroke"))[2]
		if not colour or string.find(colour, "GOLD") then
			hit(gold, "Theme.stroke in gold", where(at))
		end
	end)
	each("%.Color = Theme%.[%u_]*GOLD", function(at, _)
		hit(gold, "stroke or gradient .Color = gold", where(at))
	end)
	each("TextStrokeTransparency = ([^\n]+)", function(at, value)
		local amount = tonumber((string.match(value, "^[%d%.]+")))
		if amount == nil or amount < 1 then
			hit(outlines, "TextStrokeTransparency under 1 or computed", where(at))
		end
	end)

	-- Buttons given a fixed size under 44 px on a side.
	for _, pattern in
		{
			"local ([%w_]+) = Theme%.button%(",
			"local ([%w_]+) = Theme%.slot%(",
			"local ([%w_]+) = Theme%.tab%(",
			'local ([%w_]+) = Instance%.new%("TextButton"%)',
			'local ([%w_]+) = Instance%.new%("ImageButton"%)',
		}
	do
		each(pattern, function(at, name)
			local block = string.sub(source, at, at + 900)
			local w, h = string.match(block, `%f[%w_]{name}%.Size = UDim2%.fromOffset%((%d+), (%d+)%)`)
			if w and h and math.min(tonumber(w) or 0, tonumber(h) or 0) < 44 and w ~= "0" then
				hit(targets, `{w} x {h}`, where(at))
			end
		end)
	end

	if short ~= "Icons.luau" then
		each('"rbxassetid://(%d+)"', function(at, id)
			hit(images, id, where(at))
		end)
	end

	-- What it costs: only in files that draw text or panels, so world effects are not counted.
	if string.find(source, "Theme%.[lsbtp]%l+%(") or string.find(source, '"ScreenGui"') then
		for _, signal in
			{ "RenderStepped", "Heartbeat", "PreRender", "PreAnimation", "PreSimulation", "PostSimulation" }
		do
			each(`%.{signal}:(%u%l+)%(`, function(at, use)
				hit(frames, if use == "Wait" then "a loop that waits a frame" else "a frame connection", where(at))
			end)
		end
		each("BindToRenderStep%(", function(at, _)
			hit(frames, "BindToRenderStep", where(at))
		end)
		each("\n[ \t]*while ([^\n]-) do%f[%W]", function(at, condition)
			hit(polls, if condition == "true" then "while true" else "while <condition>", where(at + 1))
		end)
		for _, class in { "BlurEffect", "ViewportFrame", "CanvasGroup" } do
			each(`Instance%.new%("{class}"%)`, function(at, _)
				hit(heavy, class, where(at))
			end)
		end
		if short ~= "Theme.luau" then
			each("Color3%.fromRGB%(", function(at, _)
				hit(byHand, "colour (Color3.fromRGB)", where(at))
			end)
			each("TweenInfo%.new%(", function(at, _)
				hit(byHand, "motion (TweenInfo.new)", where(at))
			end)
			each('Instance%.new%("UICorner"%)', function(at, _)
				hit(byHand, "corner (UICorner)", where(at))
			end)
			each('Instance%.new%("UIStroke"%)', function(at, _)
				hit(byHand, "line (UIStroke)", where(at))
			end)
			each("Padding%a* = UDim%.new%(0, (%d+)%)", function(at, px)
				if not table.find({ "0", "2", "4", "8", "12", "16", "24" }, px) then
					hit(byHand, "spacing off the scale", where(at))
				end
			end)
		end
	end
end

-- Icon names per picture, read from the module itself.
local source = fs.readFile("src/client/Icons.luau")
local Icons: any = luau.load(source, { debugName = "Icons", environment = { Color3 = roblox.Color3 } })()
local pictures: Hits = {}
for _, name in { "GOLEM", "WAYSTONE", "BOOK" } do
	hit(pictures, Icons[name], name)
end
for _, group in { "CHAPTER", "POI" } do
	for name, id in Icons[group] do
		hit(pictures, id, `{group}.{name}`)
	end
end
for name, cell in Icons.BAG do
	local tint = Icons.TINT[name] -- the same cell in another colour is another icon
	hit(pictures, `bag sheet cell {cell}{if tint then " #" .. tint:ToHex() else ""}`, `BAG.{name}`)
end
local hud = assert(string.match(source, "local HUD =%s*(%b{})"), "no HUD table")
for name, cell in string.gmatch(hud, "(%w+) = (%d+)") do
	hit(pictures, `HUD sheet cell {cell}`, `HUD.{name}`)
end

local function sorted(map: { [string]: { string } }): { string }
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		local x, y = tonumber(a), tonumber(b)
		if x and y then
			return x < y
		end
		return a < b
	end)
	return keys
end

local function report(title: string, map: Hits, unit: string)
	local keys, total = sorted(map), 0
	for _, key in keys do
		total += #map[key]
	end
	print(`\n### {title}: {#keys} {unit}, {total} places`)
	for _, key in keys do
		print(`- **{key}** ({#map[key]}): {table.concat(map[key], ", ")}`)
	end
end

local shared: Hits, names = {}, 0
for picture, list in pictures do
	names += #list
	table.sort(list)
	if #list > 1 then
		shared[picture] = list
	end
end

report("Fonts", fonts, "families named")
report("Text sizes", sizes, "values (computed counts as one)")
print(`\n### Icons: {names} names on {#sorted(pictures)} pictures`)
report("Pictures with two or more names", shared, "pictures")
report("Other images set by id outside Icons", images, "ids")
report("Gold lines", gold, "ways")
report("Black text outlines", outlines, "ways")
report("Buttons with a fixed side under 44 px", targets, "sizes")
report("Per-frame work in UI files", frames, "ways")
report("Polling loops in UI files", polls, "ways")
report("Heavy instances in UI files", heavy, "classes")
report("Written by hand, not from Theme", byHand, "kinds")
