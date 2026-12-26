--!nocheck
-- Works out how each weapon must turn in the hand so that it never enters its owner or the floor, and writes
-- src/shared/GuardTurns.luau: `lune run scripts/guard_bake` (after style_solve, or after a weapon's outline changed).
-- A weapon pack: `lune run scripts/guard_bake <Id>` writes src/shared/WeaponPacks/<Id>/Turns.luau.
-- For every frame of a clip it lists the turns that are clear, picks the smoothest small path through the whole clip
-- (Viterbi), then relaxes that path. A live guard cannot do this: it only sees the frame it is in, so it would jump.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local stdio = require("@lune/stdio")
local task = require("@lune/task")
local headless = require("./headless")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

headless.replace("src/shared/GuardTurns.luau", {})
local W = headless.load("src/shared/WeaponAnims.luau")
local G = headless.load("src/shared/WeaponGuard.luau")
local STEP = 1 / G.RATE
local ROOM = 0.09
local JUMP = 14 -- how much worse a turn between two frames is than the same turn away from the pose

local function axisAngle(axis, angle)
	local s = math.sin(angle / 2)
	return { axis.X * s, axis.Y * s, axis.Z * s, math.cos(angle / 2) }
end
local function cframe(q)
	return CFrame.new(0, 0, 0, q[1], q[2], q[3], q[4])
end
local function times(a, b)
	return {
		a[4] * b[1] + a[1] * b[4] + a[2] * b[3] - a[3] * b[2],
		a[4] * b[2] - a[1] * b[3] + a[2] * b[4] + a[3] * b[1],
		a[4] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[4],
		a[4] * b[4] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3],
	}
end
local function angle(a, b)
	local d = math.abs(a[1] * b[1] + a[2] * b[2] + a[3] * b[3] + a[4] * b[4])
	return 2 * math.acos(math.min(d, 1))
end
local NONE = { 0, 0, 0, 1 }

local function mix(a, b, u)
	local sign = if a[1] * b[1] + a[2] * b[2] + a[3] * b[3] + a[4] * b[4] < 0 then -1 else 1
	local q, n = {}, 0
	for i = 1, 4 do
		q[i] = a[i] * (1 - u) + sign * b[i] * u
		n += q[i] ^ 2
	end
	for i = 1, 4 do
		q[i] /= math.sqrt(n)
	end
	return q
end

-- The clear turns of one frame: { q, cost }.
local ROLLS = { 0, 25, -25, 50, -50, 85, -85 }
local function options(frame)
	local list = {}
	local function try(q)
		if frame.ok(q) then
			table.insert(list, { q, angle(q, NONE) ^ 2 })
			return true
		end
		return false
	end
	local free = try(NONE)
	local dir = frame.held.UpVector
	local e1 = dir:Cross(if math.abs(dir.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
	local e2 = dir:Cross(e1)
	for _, roll in ROLLS do
		local base = axisAngle(dir, math.rad(roll))
		if roll ~= 0 then
			try(base)
		end
		for k = 1, 12 do
			local way = 2 * math.pi * k / 12
			local axis = e1 * math.cos(way) + e2 * math.sin(way)
			for ring = 1, if free then 4 else 14 do
				if try(times(axisAngle(axis, math.rad(ring * 10)), base)) and not free then
					break
				end
			end
		end
	end
	return list
end

local stuck = 0
-- frames -> one turn a frame; `first` and `last` are pinned when given
local function solve(frames, first, last)
	local lists = {}
	for i, frame in frames do
		local pin = if i == 1 then first elseif i == #frames then last else nil
		lists[i] = if pin then { { pin, 0 } } else options(frame)
		if #lists[i] == 0 then
			stuck += 1
			stdio.ewrite(`no clear turn at frame {i - 1} of {#frames - 1}\n`)
			lists[i] = { { NONE, 0 } }
		end
	end
	local cost, from = {}, {}
	for i, list in lists do
		cost[i], from[i] = {}, {}
		for j, option in list do
			local best, at = math.huge, 0
			if i == 1 then
				best = 0
			else
				for k, before in lists[i - 1] do
					local c = cost[i - 1][k] + JUMP * angle(before[1], option[1]) ^ 2
					if c < best then
						best, at = c, k
					end
				end
			end
			cost[i][j], from[i][j] = best + option[2], at
		end
	end
	local at, best = 1, math.huge
	for j, c in cost[#frames] do
		if c < best then
			at, best = j, c
		end
	end
	local path = {}
	for i = #frames, 1, -1 do
		path[i] = lists[i][at][1]
		at = from[i][at]
	end
	for _ = 1, 40 do
		for i, frame in frames do
			if (i == 1 and first) or (i == #frames and last) then
				continue
			end
			local goal = mix(path[math.max(i - 1, 1)], path[math.min(i + 1, #frames)], 0.5)
			goal = mix(goal, NONE, 0.08)
			for _, u in { 1, 0.5, 0.2 } do
				local q = mix(path[i], goal, u)
				if frame.ok(q) then
					path[i] = q
					break
				end
			end
		end
	end
	return path
end

local function frameOf(id, set, row, side)
	local points = G.points(id)
	local held, slide, blocks, floor = G.scene(id, set, row, side)
	local at, turn = CFrame.new(held.Position), held.Rotation * CFrame.new(0, slide, 0)
	return {
		held = held,
		ok = function(q)
			return G.clear(at * cframe(q) * turn, points, blocks, floor, ROOM)
		end,
	}
end

-- One turn that is clear all through a hold's stride.
local function holdTurn(id, set, move, side)
	local frames = {}
	for k = 0, 7 do
		table.insert(frames, frameOf(id, set, W.holdRow(set.hold, move, k / 8), side))
	end
	local all = {
		held = frames[1].held,
		ok = function(q)
			for _, frame in frames do
				if not frame.ok(q) then
					return false
				end
			end
			return true
		end,
	}
	return solve({ all })[1]
end

local function text(path)
	local parts = {}
	for _, q in path do
		local s = if q[4] < 0 then -1 else 1
		local n = math.sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2)
		local a = if n < 1e-6 then 0 else math.deg(2 * math.atan2(n, q[4] * s)) / n * s
		for i = 1, 3 do
			table.insert(parts, tostring(math.round(q[i] * a * 10) / 10))
		end
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

-- One weapon: its lines of the file, and what it did (to stderr).
local function bake(id)
	local set, out = W.SETS[id], { `\t{id} = \{` }
	for _, side in { 1, -1 } do
		if (side == 1 and set.leftOnly) or (side == -1 and not set.leftWrist) then
			continue
		end
		local idle, run = holdTurn(id, set, 0, side), holdTurn(id, set, 1, side)
		table.insert(out, `\t\t[{side}] = \{ hold = {text({ idle, run })}, combo = \{`)
		local worst, jump, where = 0, 0, ""
		for step, clip in W.clips(set) do
			local frames = {}
			local n = math.ceil(W.length(clip) / STEP)
			for i = 0, n do
				table.insert(frames, frameOf(id, set, W.sample(clip.keys, math.min(i * STEP, W.length(clip))), side))
			end
			local path = solve(frames, idle, idle)
			for i, q in path do
				worst = math.max(worst, angle(q, NONE))
				local now = if i > 1 then angle(q, path[i - 1]) else 0
				if now > jump then
					jump, where = now, string.format("clip %d %.2f s", step, (i - 1) * STEP)
				end
			end
			table.insert(out, `\t\t\t{text(path)},`)
		end
		table.insert(out, "\t\t} },")
		stdio.ewrite(
			string.format(
				"%-10s %2d: idle %.0f run %.0f, clips %.0f, a frame %.0f (%s), %d stuck\n",
				id,
				side,
				math.deg(angle(idle, NONE)),
				math.deg(angle(run, NONE)),
				math.deg(worst),
				math.deg(jump),
				where,
				stuck
			)
		)
	end
	table.insert(out, "\t},")
	return table.concat(out, "\n")
end

local PACK = "src/shared/WeaponPacks/"
local one = process.args[1]
if one and fs.isDir(PACK .. one) then
	assert(G.points(one), `{one}: no guard outline`)
	local lines = bake(one):split("\n")
	lines[1] = "return {"
	lines[#lines] = "}"
	table.insert(lines, 1, "--!strict\n-- GENERATED by `lune run scripts/guard_bake`: do not edit by hand.\n-- stylua: ignore")
	fs.writeFile(`{PACK}{one}/Turns.luau`, table.concat(lines, "\n") .. "\n")
	return
elseif one then
	stdio.write(bake(one))
	return
end
-- Every weapon in its own process, a few at a time.
local names, done, left = {}, {}, 0
for id in W.SETS do
	if G.points(id) and not fs.isDir(PACK .. id) then
		table.insert(names, id)
	end
end
table.sort(names)
local next = 0
for _ = 1, 6 do
	left += 1
	task.spawn(function()
		while next < #names do
			next += 1
			local id = names[next]
			local result = process.exec("lune", { "run", "scripts/guard_bake", id })
			assert(result.ok, result.stderr)
			stdio.ewrite(result.stderr)
			done[id] = result.stdout
		end
		left -= 1
	end)
end
while left > 0 do
	task.wait(0.05)
end
local out = {
	"--!strict",
	"-- GENERATED by `lune run scripts/guard_bake`: do not edit by hand.",
	"-- How a weapon turns in the hand to stay out of its owner and the floor (Shared.WeaponGuard): by weapon and hand",
	"-- (1 right, -1 left), rotation vectors in degrees, 30 a second for each clip of the combo; hold = idle, then run.",
	"-- stylua: ignore",
	"return {",
}
for _, id in names do
	table.insert(out, done[id])
end
table.insert(out, "}")
fs.writeFile("src/shared/GuardTurns.luau", table.concat(out, "\n") .. "\n")
