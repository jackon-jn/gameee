--!strict
-- The blows of the Glass Rose. A stab drives a thorn of rose glass out along its line: it is whole at once, cracks from
-- the hand to the point and flies on in shards. The one cut tears two thorn stems open, one to each side.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Glass = require(script.Parent.Glass)
local Stage = require(script.Parent.Stage)
local Vine = require(script.Parent.Vine)

local Lance = {}

local rng = Random.new()

local HEDGE = 5 -- thorns to each side of the one cut
local PARTS = 6 -- pieces of a thorn, from its root to its point
local ROOT = 2 -- how many of them are dark glass
local LONG = 5 -- studs from root to point at size 1
-- In first person the root would be a dark lump beside whom he strikes. A second point, turned round, closes the thorn
-- there: where the root ends, where the point piece begins, and how much wider the thorn is at the first of the two.
local CUT, TIP, WIDER = 1.7, 4.2, Vector3.new(3.3, 1.5, 3.3)
local OUT = 0.05 -- seconds until it is whole
local CRACK, NEXT = 0.1, 0.02 -- when its root cracks, and how much later each next piece does

-- A thorn from `at` along `way`, `length` studs long and `thick` times as wide as it was modelled; `lit` is light on top.
function Lance.stab(at: Vector3, way: Vector3, length: number, thick: number, scale: number, pace: number, lit: number?)
	local frame = Kit.facing(at, way) * CFrame.Angles(0, rng:NextNumber(-3, 3), 0)
	local pieces: { [number]: Stage.Piece } = {}
	local near = ViewAngle.first()
	local light = lit or if near then 0.8 else 0
	for i = if near then ROOT else 1, PARTS do
		local piece = Stage.take(`Lance{if near and i == ROOT then PARTS else i}`)
		if piece then
			pieces[i] = piece
			Stage.shine(piece, 3)
		end
	end
	local long = length / LONG
	Glass.needles(at + way * length * 0.45, way, 7 * scale, 1)
	Stage.run((CRACK + NEXT * PARTS + 0.05) / pace, function(t)
		t *= pace
		local grown = math.clamp(t / OUT, 0, 1) ^ 0.6
		for i = 1, PARTS do
			local piece = pieces[i]
			if not piece then
				continue
			end
			if t < CRACK + NEXT * i then
				local wide = thick * (0.35 + 0.65 * grown)
				local part = piece.part
				local by = Vector3.new(wide, long * (0.3 + 0.7 * grown), wide)
				if near and i == ROOT then
					local cut = frame * CFrame.new(0, CUT * by.Y, 0) * CFrame.Angles(math.pi, 0, 0)
					by *= WIDER
					part.CFrame = Stage.stretch(piece, cut * CFrame.new(0, -TIP * by.Y, 0), by)
				else
					part.CFrame = Stage.stretch(piece, frame, by)
				end
				part.Transparency = Glass.veil(part.Position)
				-- brighter to the point, so that the eye follows it
				Stage.shine(piece, light + 0.6 + 0.28 * i + 2.6 * (1 - math.clamp(t / 0.12, 0, 1)))
				continue
			end
			pieces[i] = nil
			local where = piece.part.Position
			if i <= ROOT then -- the root is dark glass: loose in the air it is a dirty lump, so it goes to splinters
				Stage.shine(piece, 1)
				Stage.give(piece)
				Glass.spill(where, way * 30, 7, 40)
				continue
			end
			local away = way * rng:NextNumber(16, 34) + rng:NextUnitVector() * 7
			Glass.release(piece, away, {
				life = rng:NextNumber(0.26, 0.4) / math.max(pace, 1), -- a quick row does not pile up
				fall = 26,
				drag = 2.4,
				spin = 11,
			})
			if i % 2 == 0 then
				Glass.spill(where, way * 30, 5 * scale, 40)
			end
		end
	end, function()
		for _, piece in pieces do
			Stage.shine(piece, 1)
			Stage.give(piece)
		end
	end)
end

-- Thorns past the wielder on the hand's own side, one for each of `turns` (radians from straight ahead to the right): he
-- hides what goes straight ahead from the eye behind him.
function Lance.fan(frame: CFrame, turns: { number }, rise: number, length: number, scale: number, pace: number)
	for i, a in turns do
		local way = frame:VectorToWorldSpace(Vector3.new(math.sin(a), rise, -math.cos(a)).Unit)
		local from = frame.Position + frame.RightVector * math.sign(a) * 1.1 + way * 0.4
		task.delay(0.022 * (i - 1) / pace, Lance.stab, from, way, length * (1 - 0.13 * (i - 1)), 2, scale * 0.6, pace)
	end
end

-- A low blow: two rows of thorns break out of the ground, away from the wielder and apart.
function Lance.furrow(frame: CFrame, amount: number, reach: number, scale: number, pace: number)
	for i = 1, amount do
		for _, side in { -1, 1 } do
			local u = (i - 0.5) / amount
			local at = Kit.ground(frame * Vector3.new(side * (1.3 + 2.6 * u), 1, -0.6 - reach * u), 12)
			local way = frame:VectorToWorldSpace(Vector3.new(side * 0.75, 1, -0.75).Unit)
			local long = 2.4 + 2.6 * math.sin(math.pi * (0.25 + 0.6 * u))
			task.delay(0.02 * (i - 1) / pace, Lance.stab, at - way * 0.3, way, long, 1.6, scale * 0.4, pace)
		end
	end
end

-- The crown of a stab: where the thorn goes in, `amount` smaller ones burst out to the sides. They show the blow on both
-- sides of the wielder, who hides the thorn itself from the eye behind him. `middle` is where the crown points, in
-- radians from straight up to the right; `wide` how much of the circle it takes.
function Lance.crown(
	frame: CFrame,
	middle: number,
	wide: number,
	amount: number,
	length: number,
	scale: number,
	pace: number
)
	for i = 1, amount do
		local share = if amount > 1 then (i - 1) / (amount - 1) - 0.5 else 0
		local a = middle + wide * share + rng:NextNumber(-0.12, 0.12)
		local way = frame:VectorToWorldSpace(Vector3.new(math.sin(a), math.cos(a), -0.4).Unit)
		local long = length * (1 - 0.5 * math.abs(share)) * rng:NextNumber(0.9, 1.1)
		task.delay(
			(0.02 + 0.015 * math.abs(share)) / pace,
			Lance.stab,
			frame.Position + way * 0.5,
			way,
			long,
			0.8 + length * 0.1,
			scale * 0.4,
			pace
		)
	end
end

-- Two stems torn open from the middle of `frame` (-Z ahead), `reach` studs to each side, a rose at three of their thorns.
-- A hedge of glass thorns shoots up along them, from the middle out: two crescents to the eye behind the wielder.
function Lance.rip(frame: CFrame, reach: number, scale: number, pace: number)
	for _, side in { -1, 1 } do
		local vine = Vine.make(8, 1.15)
		if ViewAngle.first() then
			vine.gone = 2 -- the first links would hang right before the eye
		end
		local a = frame * Vector3.new(-side * 0.9, -0.7 * side, -1.4)
		local b = frame * Vector3.new(side * 0.6, 0.3, -reach * 1.7)
		local c = frame * Vector3.new(side * reach, 0.8 + 0.9 * side, -1.6)
		local function curve(u: number): Vector3
			return a:Lerp(b, u):Lerp(b:Lerp(c, u), u)
		end
		local roses: { { piece: Stage.Piece, at: number, turn: number } } = {}
		for i = 1, 3 do
			local piece = Stage.take("Bloom")
			if piece then
				piece.part.Transparency = 1
				table.insert(roses, { piece = piece, at = 0.2 + 0.25 * i, turn = rng:NextNumber(0, 6) })
			end
		end
		for i = 0, HEDGE - 1 do
			local u = 0.38 + 0.6 * i / (HEDGE - 1)
			local at = curve(u)
			local out = ((at - frame.Position) * Vector3.new(1, 0, 1)).Unit
			local lean = Vector3.new(0, 0.95 - 0.75 * u, 0)
			task.delay(
				(0.02 + 0.016 * i) / pace,
				Lance.stab,
				at - out * 0.5,
				(out + lean).Unit,
				reach * (0.42 + 0.5 * math.sin(math.pi * (i + 0.5) / HEDGE)),
				1.5,
				scale * 0.35,
				pace
			)
		end
		local broken = 0
		Stage.run(0.36 / pace, function(t)
			t *= pace
			local grown = math.clamp(t / 0.09, 0, 1) ^ 0.7
			Vine.lay(vine, curve, grown)
			for i, rose in roses do
				if grown < rose.at then
					continue
				end
				local open = Stage.ease(t, rose.at * 0.09, rose.at * 0.09 + 0.07)
				local out = (curve(rose.at) - frame.Position).Unit
				local place = Kit.facing(curve(rose.at), out) * CFrame.Angles(0, rose.turn, 0)
				local size = 0.62 * open
				rose.piece.part.CFrame = Stage.at(rose.piece, place, size)
				rose.piece.part.Transparency = Glass.veil(place.Position)
				if t > 0.13 + rose.at * 0.17 then
					Glass.star(place.Position, 0.45)
					Glass.spill(place.Position, out * 20, 8 * scale, 70)
					Glass.release(rose.piece, out * 14, { life = 0.3, fall = 20, spin = 6 })
					table.remove(roses, i)
					break
				end
			end
			local due = math.floor(math.clamp((t - 0.13) / 0.19, 0, 1) * 8)
			if due > broken then
				local push = (curve(math.min(broken / 8 + 0.15, 1)) - curve(broken / 8)).Unit
				Vine.crack(vine, due - broken, push * 18, 0.35)
				broken = due
			end
		end, function()
			Vine.drop(vine)
			for _, rose in roses do
				Stage.give(rose.piece)
			end
		end)
	end
end

return Lance
