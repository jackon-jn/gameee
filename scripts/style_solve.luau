--!nocheck
-- Builds the fighting-style clips and writes src/shared/StyleClips.luau: `lune run scripts/style_solve`.
-- A weapon pack: `lune run scripts/style_solve <Id>` reads art/<id in small letters>/design.luau (one style, as in
-- style_design) and writes src/shared/WeaponPacks/<Id>/Clips.luau.
-- scripts/style_design.luau lists each weapon type's hold and moves as strokes (a cut on a tilted plane, a thrust, or
-- free poses). This turns every stroke into arm, body and leg angles for the R6 body: an R6 arm is one stiff piece, so
-- pitch and out follow from where the hand goes, roll and wrist from where the blade points, exactly. The
-- sword has two edges, so it never rolls half a turn for one of them: that spun the arm. Directions are in hip space: x right, y up, -z forward.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local W = luau.load(fs.readFile("src/shared/WeaponAnims.luau"), {
	debugName = "WeaponAnims",
	environment = {
		CFrame = roblox.CFrame,
		Vector3 = roblox.Vector3,
		script = { Parent = {} },
		require = function()
			return {}
		end,
	},
})()
local PACK = process.args[1]
local SOURCE = if PACK then `art/{PACK:lower()}/design.luau` else "scripts/style_design.luau"
local DESIGN = luau.load(fs.readFile(SOURCE), { debugName = SOURCE })()
if PACK then
	DESIGN = { [PACK] = DESIGN }
end
local V = roblox.Vector3.new
local deg, rad = math.deg, math.rad
local REACH, FRONT = math.sqrt(2.5), 0.95 -- hand from shoulder, and how far in front of the body's middle it stays
local ARM = deg(math.atan2(1.5, 0.5)) -- the hanging hand sits this far under the shoulder's outward line

local function vec(t)
	return if type(t) == "table" then V(t[1], t[2], t[3]) else t
end

local function near(angle, prev)
	return prev + (angle - prev + 180) % 360 - 180
end

-- Arm angles for one hand: `hand` where the arm points, `blade` where the weapon points, `edge` where its cutting edge
-- goes (all hip space). Side -1 is the left arm, solved in the mirror. `wrist` fixes the wrist angle.
local function solve(side, body, hand, blade, edge, prev, wrist)
	local function into(v)
		local t = body:VectorToObjectSpace(v.Unit)
		return V(t.X * side, t.Y, t.Z)
	end
	local h = into(hand)
	for _ = 1, 4 do -- a hand that would end in the chest or the belly goes in front of it
		local x, y, z = 1 + h.X * REACH, 0.5 + h.Y * REACH, h.Z * REACH
		if math.abs(x) < 1.42 and math.abs(y) < 1.42 and z > -FRONT and z < 0.95 then
			h = V(h.X, h.Y, -FRONT / REACH).Unit
		end
	end
	local pitch = near(deg(math.atan2(-h.Z, -h.Y)), prev[1])
	local out = ARM - deg(math.acos(math.clamp(h.X, -1, 1)))
	local arm = roblox.CFrame.Angles(rad(pitch), 0, 0) * roblox.CFrame.Angles(0, 0, rad(out))
	local e = arm:VectorToObjectSpace(into(edge))
	local edgeRoll = deg(math.atan2(-e.X, -e.Z))
	if wrist then
		return { pitch, out, near(edgeRoll, prev[3]), wrist }
	end
	local b = arm:VectorToObjectSpace(into(blade))
	local w = deg(math.asin(math.clamp(-b.Y, -1, 1)))
	local r = deg(math.atan2(-b.X, -b.Z))
	if math.abs(w - 90) < 12 then
		r = prev[3] -- blade in line with the arm: any roll will do, so it keeps the one it has
	end
	return { pitch, out, near(r, prev[3]), math.clamp(w, -100, 150) }
end

local function mix(a, b, u)
	return a + (b - a) * u
end

-- The 11 pose numbers of a hold (hand and blade directions, left arm angles or a direction).
local function holdRow(h, prev)
	local body = W.body(h.lean or 0, h.twist or 0, h.roll or 0)
	local r = solve(1, body, vec(h.hand), vec(h.blade), vec(h.edge or { 0, -1, -0.3 }), prev)
	local l = h.left or { 4, 8, 0 }
	if h.leftHand then
		l = solve(
			-1,
			body,
			vec(h.leftHand),
			vec(h.leftBlade or { 0, 0, -1 }),
			vec(h.leftEdge or { 0, 0, -1 }),
			{ 0, 0, 0, 0 },
			60
		)
	end
	return { r[1], r[2], r[3], r[4], l[1], l[2], l[3], h.lean or 0, h.twist or 0, h.roll or 0, h.st or 0, 0, 0, 0 }
end

local worst = 0

-- The keys of a move, filled in every STEP seconds on smooth curves through its directions, then solved into arm angles.
local STEP = 0.045
local FIRST = { "hand", "blade", "edge", "left" } -- 12 numbers, then lean and twist
local SECOND = { "roll", "st", "spin", "lift" }

local function build(design, move, idle, ending, name)
	local rows = {}
	local function add(t, r)
		table.insert(rows, table.move(r, 1, 14, 2, { t }))
	end
	add(0, idle)
	local first, second = {}, {}
	local function pack(key)
		local a, b = { key.t }, { key.t }
		for _, field in FIRST do
			local v = key[field]
			v = if field == "left" then V(v[1], v[2], v[3]) else vec(v).Unit
			table.insert(a, v.X)
			table.insert(a, v.Y)
			table.insert(a, v.Z)
		end
		table.insert(a, key.lean or 0)
		table.insert(a, key.twist or 0)
		for _, field in SECOND do
			table.insert(b, key[field] or 0)
		end
		table.insert(first, a)
		table.insert(second, table.move(table.create(10, 0), 1, 10, 6, b))
	end
	local start = table.clone(design.idle)
	start.t = 0
	pack(start)
	for _, key in move.keys do
		pack(key)
	end
	local prev = { idle[1], idle[2], idle[3], idle[4] }
	local function solved(t)
		local a, b = W.sample(first, t), W.sample(second, t)
		local lean, twist, roll = a[13], a[14], b[1]
		local r =
			solve(1, W.body(lean, twist, roll), V(a[1], a[2], a[3]), V(a[4], a[5], a[6]), V(a[7], a[8], a[9]), prev)
		prev = r
		add(t, { r[1], r[2], r[3], r[4], a[10], a[11], a[12], lean, twist, roll, b[2], b[3], b[4], 0 })
	end
	for i = 2, #first do
		local from, to = first[i - 1][1], first[i][1]
		local pieces = math.max(1, math.floor((to - from) / STEP))
		for k = 1, pieces do
			solved(mix(from, to, k / pieces))
		end
	end
	local last = rows[#rows]
	local t = move.over
	local done = math.max(t + move.rest, last[1] + 0.05)
	local spun = math.floor((move.keys[#move.keys].spin or 0) / 360 + 0.5) * 360
	local before = last
	local function settle(at, pose)
		local r = table.clone(pose)
		for _, c in { 1, 3, 5, 7 } do
			r[c] = near(pose[c], before[c + 1])
		end
		r[12] = spun
		add(at, r)
		before = rows[#rows]
	end
	if ending and not move.quiet then
		local drift = table.clone(last) -- the weight runs on a little before the fighter gathers
		for c = 2, 13 do
			drift[c] = mix(last[c], ending[c - 1], 0.1)
		end
		drift[2], drift[4] = last[2], last[4]
		drift[1], drift[13] = last[1] + 0.07, spun
		table.insert(rows, drift)
		settle(done + 0.14, ending)
		settle(done + 0.6, ending)
		settle(done + 1.1, idle)
	else
		settle(done, idle)
	end
	local windows = move.windows or { { t * 0.5, t } }
	local wind = windows[1][1]

	-- the hit of each window: where the tip is farthest in front
	local hits = {}
	for i, w in windows do
		local best, bestZ = (w[1] + w[2]) / 2, math.huge
		for k = 1, 19 do
			local at = w[1] + (w[2] - w[1]) * k / 20
			local row = W.sample(rows, at)
			local tip = W.tip(row, 3)
			if tip.Z < bestZ then
				best, bestZ = at, tip.Z
			end
		end
		if move.slam and i == #windows then
			best = w[1] + (w[2] - w[1]) * 0.72 -- it lands low
		end
		hits[i] = best
	end
	-- largest turn of the blade between two frames, to catch an arm that flips
	for k = 1, math.floor(t * 60) do
		local a, b = W.sample(rows, (k - 1) / 60), W.sample(rows, k / 60)
		local function blade(r)
			return W.blade(W.arm(1, r[1], r[2], r[3]), r[4])
		end
		local turn = deg(math.acos(math.clamp(blade(a):Dot(blade(b)), -1, 1)))
		if turn > 75 then
			print(string.format("  %s t=%.2f: blade turns %.0f deg in one frame", name, k / 60, turn))
		end
		worst = math.max(worst, turn)
	end
	return {
		keys = rows,
		windup = (wind or 0) * 0.8,
		windows = windows,
		hits = hits,
		gap = t + move.rest * 0.4,
		done = done,
		shape = move.shape or "cut",
		power = move.power or 1,
		step = move.step or 2.5,
		slam = move.slam,
	}
end

local function round(v)
	return math.floor(v * 100 + 0.5) / 100
end
local function fmt(list)
	local parts = {}
	for i, v in list do
		parts[i] = tostring(round(v))
	end
	return "{ " .. table.concat(parts, ", ") .. " }"
end
local function sorted(t)
	local names = {}
	for name in t do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

local out = {
	"--!strict",
	"-- GENERATED by `lune run scripts/style_solve` from scripts/style_design.luau: do not edit by hand.",
	"-- Fighting-style clips by weapon type (columns: Shared.WeaponAnims; how a weapon strings them: Shared.WeaponStyles).",
	"return {",
}
local count = 0
for _, kind in sorted(DESIGN) do
	local style = DESIGN[kind]
	local idle = holdRow(style.idle, { 0, 0, 0, 0 })
	local run = holdRow(style.run, { idle[1], idle[2], idle[3], idle[4] })
	local ending = style.ending and holdRow(style.ending, { idle[1], idle[2], idle[3], idle[4] })
	table.insert(out, `\t{kind} = \{`)
	table.insert(out, "\t\thold = {")
	table.insert(out, `\t\t\tidle = {fmt(idle)},`)
	table.insert(out, `\t\t\trun = {fmt(run)},`)
	table.insert(out, `\t\t\tswing = {style.swing or 8},`)
	table.insert(out, "\t\t\tleftFree = true,")
	table.insert(out, "\t\t},")
	table.insert(out, "\t\tmoves = {")
	for _, name in sorted(style.moves) do
		local c = build(style, style.moves[name], idle, ending, `{kind}.{name}`)
		count += 1
		table.insert(out, `\t\t\t{name} = \{`)
		table.insert(out, `\t\t\t\ttrail = {fmt({ c.windows[1][1], c.windows[1][2] })},`)
		if #c.windows > 1 then
			local more = {}
			for i = 2, #c.windows do
				table.insert(more, fmt({ c.windows[i][1], c.windows[i][2], c.hits[i], 1 }))
			end
			table.insert(out, `\t\t\t\tmore = \{ {table.concat(more, ", ")} },`)
		end
		if c.slam then
			table.insert(out, "\t\t\t\tslam = true,")
		end
		table.insert(out, `\t\t\t\thit = {round(c.hits[1])},`)
		table.insert(out, `\t\t\t\tgap = {round(c.gap)},`)
		table.insert(out, `\t\t\t\tdone = {round(c.done)},`)
		table.insert(out, `\t\t\t\twindup = {round(c.windup)},`)
		table.insert(out, `\t\t\t\tshape = "{c.shape}",`)
		table.insert(out, `\t\t\t\tpower = {c.power},`)
		table.insert(out, `\t\t\t\tstep = {c.step},`)
		table.insert(out, "\t\t\t\tkeys = {")
		for _, r in c.keys do
			table.insert(out, `\t\t\t\t\t{fmt(r)},`)
		end
		table.insert(out, "\t\t\t\t},")
		table.insert(out, "\t\t\t},")
	end
	table.insert(out, "\t\t},")
	table.insert(out, "\t},")
end
local target = "src/shared/StyleClips.luau"
if PACK then
	target = `src/shared/WeaponPacks/{PACK}/Clips.luau`
	for i = 1, 5 do -- the head, and the line that opens the id
		table.remove(out, 1)
	end
	table.remove(out)
	local head = "--!strict\n-- GENERATED by `lune run scripts/style_solve` from " .. SOURCE .. ": do not edit by hand."
	table.insert(out, 1, head .. "\nreturn {")
end
table.insert(out, "}")
fs.writeFile(target, table.concat(out, "\n") .. "\n")
print(string.format("wrote %d moves; fastest blade turn %.0f degrees a frame", count, worst))
