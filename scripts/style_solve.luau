--!nocheck
-- Builds the fighting-style clips and writes src/shared/StyleClips.luau: `lune run scripts/style_solve`.
-- scripts/style_design.luau lists each weapon type's hold and moves as strokes (a cut on a tilted plane, a thrust, or
-- free poses). This turns every stroke into arm, body and leg angles for the R6 body: an R6 arm is one stiff piece, so
-- pitch and out follow from where the hand goes, roll and wrist from where the blade points, exactly. The roll is
-- chosen so the cutting edge leads the swing. Directions are in hip space: x right, y up, -z forward.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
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
local DESIGN = luau.load(fs.readFile("scripts/style_design.luau"), { debugName = "style_design" })()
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
	if math.abs(near(r, edgeRoll) - edgeRoll) > 90 then -- the same blade direction with the edge the other way round
		r, w = r + 180, 180 - w
	end
	if math.abs(w - 90) < 12 then
		r = edgeRoll -- blade in line with the arm: only the edge decides the roll
	end
	return { pitch, out, near(r, prev[3]), math.clamp(w, -100, 150) }
end

local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function mix(a, b, u)
	return a + (b - a) * u
end

local FORWARD = V(0, -0.1, -1).Unit
local TIME = { 0, 0.28, 0.5, 0.72, 1 } -- a stroke's inner keys ...
local GONE = { 0, 0.16, 0.52, 0.86, 1 } -- ... and how far the blade is by then: slow, whip, ease

-- What a stroke does at key i: { hand, blade, edge } for each arm it uses, and the body.
local function strokeAt(s, i, two)
	local u = GONE[i]
	if s.kind == "slash" then
		local across = V(math.cos(rad(s.tilt)), math.sin(rad(s.tilt)), 0)
		local theta = mix(s.from, s.to, u)
		local function dir(a)
			return across * math.sin(rad(a)) + FORWARD * math.cos(rad(a))
		end
		local way = if s.to > s.from then 1 else -1
		local edge = dir(theta + 90) * way
		-- the hand leads early and the blade overtakes it at the end
		local limit = if two then 62 else 96
		local handAt = math.clamp(theta * (if two then 0.5 else 0.72), -limit, limit)
		local hand = dir(handAt)
		if two then
			hand = (hand + V(-0.42, -0.12, 0)).Unit
		end
		local flat, up = math.cos(rad(s.tilt)), math.sin(rad(s.tilt))
		local size = s.body or 1
		return {
			main = { hand = hand, blade = dir(theta), edge = edge },
			lean = (8 - 0.13 * theta * up) * size,
			twist = -0.32 * theta * flat * size,
			roll = 0.06 * theta * flat * size,
			counter = if s.to < s.from
				then { mix(48, -40, u), mix(12, 36, u), 0 }
				else { mix(-10, -42, u), mix(16, 44, u), 0 },
		}
	elseif s.kind == "thrust" then
		local hand = V(mix(0.45, -0.12, u), mix(-0.75, s.height or -0.05, u), mix(0.5, -1, u))
		return {
			main = { hand = hand, blade = V(0, (s.height or 0) * 0.6, -1), edge = V(0, -1, 0) },
			lean = mix(-2, 15, u) * (s.body or 1),
			twist = mix(-34, 30, u) * (s.body or 1),
			roll = 0,
			counter = { mix(55, -45, u), mix(8, 30, u), 0 },
		}
	end
	local at = 1 -- free poses: blend the two neighbours
	local n = #s.poses
	local x = 1 + (n - 1) * u
	at = math.min(math.floor(x), n - 1)
	local a, b, f = s.poses[at], s.poses[math.min(at + 1, n)], x - at
	local function v3(k, default)
		return vec(a[k] or default):Lerp(vec(b[k] or default), f)
	end
	return {
		main = { hand = v3("hand"), blade = v3("blade", { 0, 0, -1 }), edge = V(0, -1, 0) },
		off = if a.left then { hand = v3("left"), blade = V(0, 1, 0), edge = v3("leftEdge", { 0, 0, -1 }) } else nil,
		lean = mix(a.lean or 0, b.lean or 0, f),
		twist = mix(a.twist or 0, b.twist or 0, f),
		roll = mix(a.roll or 0, b.roll or 0, f),
		counter = { 0, 10, 0 },
	}
end

local function mirror(part)
	local function flip(v)
		return V(-v.X, v.Y, v.Z)
	end
	return { hand = flip(part.hand), blade = flip(part.blade), edge = flip(part.edge) }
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

local function build(style, move, idle, ending, name)
	local tempo = style.tempo
	local slow = move.slow or 1
	local rows = {}
	local function add(t, r)
		table.insert(rows, table.move(r, 1, 14, 2, { t }))
	end
	add(0, idle)
	local prevR = { idle[1], idle[2], idle[3], idle[4] }
	local prevL = { idle[5], idle[6], idle[7], 60 }
	local t = 0
	local windows = {}
	local wind
	for n, s in move.strokes do
		local side = s.side or 1
		local windup = (if n == 1 then tempo[1] * slow else tempo[1] * 0.55) * (s.wait or 1)
		local time = tempo[2] * (s.time or 1) * (if n == #move.strokes then math.sqrt(slow) else 1)
		t += windup
		wind = wind or t
		for i = 1, 5 do
			local p = strokeAt(s, i, style.twoHand ~= nil)
			local main, off = p.main, p.off
			local lean, twist, roll = p.lean, p.twist, p.roll
			if side == -1 then
				main, off = nil, mirror(p.main)
				twist, roll = -twist, -roll
			elseif s.both then
				off = mirror(p.main)
				twist, roll = 0, 0
			end
			local body = W.body(lean, twist, roll)
			local r, l
			if main then
				r = solve(1, body, main.hand, main.blade, main.edge, prevR)
			else
				local g = p.counter -- the idle right hand counter-swings instead
				r = { idle[1] * 0.4 + g[1] * 0.6, math.max(idle[2], g[2]), idle[3], idle[4] }
			end
			if off then
				l = solve(-1, body, off.hand, off.blade, off.edge, prevL, 60)
			else
				l = table.clone(p.counter)
				l[3] = 0
			end
			prevR, prevL = r, { l[1], l[2], l[3], 60 }
			local st = (s.st or 26) * (0.45 + 0.55 * GONE[i]) * (if side == -1 then -1 else 1)
			add(t + time * TIME[i], { r[1], r[2], r[3], r[4], l[1], l[2], l[3], lean, twist, roll, st, 0, 0, 0 })
		end
		table.insert(windows, { t + time * 0.12, t + time * 0.97, side })
		t += time
	end
	local rest = tempo[3] * slow
	local last = table.clone(rows[#rows]) -- drifts on a little, then home
	for c = 2, 15 do
		last[c] = mix(last[c], idle[c - 1], 0.12)
	end
	last[1] = t + rest * 0.35
	table.insert(rows, last)
	local before = last
	local function settle(at, pose)
		local r = table.clone(pose)
		for _, c in { 1, 3, 5, 7 } do
			r[c] = near(pose[c], before[c + 1])
		end
		add(at, r)
		before = rows[#rows]
	end
	local done = t + rest
	if ending then
		settle(done + 0.12, ending)
		settle(done + 0.55, ending)
		settle(done + 1, idle)
	else
		settle(done, idle)
	end

	-- whole-body tracks: spin and flip ramp over the strokes, lift is a hop
	local from, to = (wind or 0) * 0.55, t
	if move.spin or move.flip or move.lift then
		local dense = { rows[1] }
		for i = 2, #rows do
			local a, b = rows[i - 1][1], rows[i][1]
			local pieces = math.ceil((b - a) / 0.05)
			for k = 1, pieces - 1 do
				local at = a + (b - a) * k / pieces
				table.insert(dense, table.move(W.sample(rows, at), 1, 14, 2, { at }))
			end
			table.insert(dense, rows[i])
		end
		rows = dense
		local landAt = if move.lift then to - tempo[2] * 0.25 else to
		for _, row in rows do
			local u = math.clamp((row[1] - from) / (to - from), 0, 1)
			local air = math.clamp((row[1] - from * 0.6) / (landAt - from * 0.6), 0, 1)
			row[13] = (move.spin or 0) * (0.35 * u + 0.65 * smooth(u))
			row[14] = (move.lift or 0) * 4 * air * (1 - air)
			row[15] = (move.flip or 0) * smooth(math.clamp((row[1] - from) / ((landAt - from) * 0.9), 0, 1))
		end
	end

	-- the hit of each window: where the tip is farthest in front
	local hits = {}
	for i, w in windows do
		local best, bestZ = (w[1] + w[2]) / 2, math.huge
		for k = 1, 19 do
			local at = w[1] + (w[2] - w[1]) * k / 20
			local row = W.sample(rows, at)
			local tip = if w[3] == -1
				then W.whole(row) * W.body(row[8], row[9], row[10]) * W.hand(-1, W.arm(-1, row[5], row[6], row[7]))
				else W.tip(row, 3)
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
		gap = t + rest * 0.4,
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
	table.insert(out, `\t\t\tleftFree = {tostring(style.twoHand == nil and not style.guard)},`)
	if style.twoHand then
		table.insert(out, `\t\t\ttwoHand = {style.twoHand},`)
	end
	if style.drag then
		table.insert(out, "\t\t\tdrag = true,")
	end
	if style.float then
		table.insert(out, "\t\t\tfloat = true,")
	end
	table.insert(out, "\t\t},")
	table.insert(out, `\t\tblock = {fmt(holdRow(style.block, { idle[1], idle[2], idle[3], idle[4] }))},`)
	table.insert(out, "\t\tmoves = {")
	for _, name in sorted(style.moves) do
		local c = build(style, style.moves[name], idle, ending, `{kind}.{name}`)
		count += 1
		table.insert(out, `\t\t\t{name} = \{`)
		table.insert(out, `\t\t\t\ttrail = {fmt({ c.windows[1][1], c.windows[1][2] })},`)
		if #c.windows > 1 then
			local more = {}
			for i = 2, #c.windows do
				table.insert(more, fmt({ c.windows[i][1], c.windows[i][2], c.hits[i], c.windows[i][3] }))
			end
			table.insert(out, `\t\t\t\tmore = \{ {table.concat(more, ", ")} },`)
		end
		if c.windows[1][3] == -1 then
			table.insert(out, "\t\t\t\tleft = true,")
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
table.insert(out, "}")
fs.writeFile("src/shared/StyleClips.luau", table.concat(out, "\n") .. "\n")
print(string.format("wrote %d moves; fastest blade turn %.0f degrees a frame", count, worst))
