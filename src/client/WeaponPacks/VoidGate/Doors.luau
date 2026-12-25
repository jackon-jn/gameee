--!strict
-- The doors of the Void Gate: slits that open in the air, with the night inside. What goes into one comes out of another.
-- A door is a frame: it looks the way the blade travels through it, and its long axis (Y) points outward from the hand.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Cut = require(script.Parent.Cut)
local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)

local Doors = {}

local rad = math.rad
local rng = Random.new()
local LINE, OPEN, SHUT = 0.05, 0.09, 0.17 -- seconds: a line of light, unfolding, closing
local RUNS = 14 -- pictures a second of the rim's light
local THIN = 0.12 -- the night in a door is almost flat: rounder, and the light makes an egg of it
local DEPTH = 0.5 -- the second rim looks as if it were this far behind the first, so that a door is a hole
local MOST = 0.36 -- a door is at most this high for each stud from the eye
local BEHIND = 0.35 -- a piece this far past a door's plane is through (studs, for a scythe of size 1)

-- Opens a door at `frame()` (asked every frame) for `hold` seconds; `size` 1 is two studs high.
function Doors.open(frame: () -> CFrame, size: number, hold: number, points: number?)
	local sky = Stage.take("Sky")
	local deep = Stage.take("Door3")
	local rims = Stage.reel("Door", 4)
	local ends = math.max(hold, LINE + OPEN) + SHUT
	local at = frame()
	local burst = false
	Kit.flash(at.Position, Stage.LIGHT, 2.6 * size)
	Stage.run(ends, function(t)
		at = frame()
		local eye = at:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
		local now = math.min(size, eye.Magnitude * MOST)
		local veil = 1 - math.clamp((eye.Magnitude - 1.5) / 2, 0, 1)
		local wide, high = 1, 1
		local left = ends - t
		if t < LINE then
			wide, high = 0.06, 0.35 + 0.65 * t / LINE
		elseif t < LINE + OPEN then
			local x = (t - LINE) / OPEN
			wide = 0.06 + 0.94 * x + 0.3 * math.sin(x * math.pi) * x
		elseif left < SHUT then
			local x = 1 - left / SHUT -- to a line, then to a point
			wide = math.max(1 - x / 0.55, 0.05)
			high = 1 - math.clamp((x - 0.45) / 0.55, 0, 1) ^ 2
			if x > 0.5 and not burst then
				burst = true
				for side = -1, 1, 2 do
					local tip = at * Vector3.new(0, side * now * 0.6, 0)
					Dust.spill(tip, (at.Position - tip) * 4 / size, points or 3, 30)
				end
			end
		end
		local rim = Stage.show(rims, 1 + math.floor(t * RUNS) % 4, at)
		if rim then
			rim.part.CFrame = Stage.stretch(rim, at, Vector3.new(wide, high, math.max(wide, 0.4)) * now)
			rim.part.Transparency = veil
		end
		if sky then
			sky.part.CFrame = Stage.stretch(sky, at, Vector3.new(wide, high, THIN) * now)
			sky.part.Transparency = veil
		end
		if deep then
			-- drawn on the night, where the eye would see it through the hole
			local away = math.max(math.abs(eye.Z), 0.5)
			local far = DEPTH * now / (away + DEPTH * now)
			local shift = Vector3.new(
				math.clamp(eye.X * far, -0.16 * now, 0.16 * now) * wide,
				math.clamp(eye.Y * far, -0.24 * now, 0.24 * now) * high,
				(if eye.Z < 0 then -0.09 else 0.09) * now
			)
			local by = Vector3.new(0.52 * wide, 0.56 * high, 0.1) * now
			deep.part.CFrame = Stage.stretch(deep, at * CFrame.new(shift) * CFrame.Angles(0, 0, math.pi), by)
			deep.part.Transparency = math.max(veil, 0.45, 1.5 - 1.1 * wide)
		end
	end, function()
		for _, rim in rims do
			Stage.give(rim)
		end
		if sky then
			Stage.give(sky)
		end
		if deep then
			Stage.give(deep)
		end
	end)
end

-- Turns a door that is seen from its edge toward the eye, by at most 48 degrees.
function Doors.toEye(frame: CFrame): CFrame
	local eye = (workspace.CurrentCamera.CFrame.Position - frame.Position)
	eye -= frame.YVector * eye:Dot(frame.YVector)
	if eye.Magnitude < 0.5 then
		return frame
	end
	eye = eye.Unit
	local face = eye:Dot(frame.LookVector)
	if math.abs(face) > 0.85 then
		return frame
	end
	local side = if face < 0 then -1 else 1
	local lean = math.min(math.acos(math.abs(face)) - math.acos(0.85), rad(48))
	local turn = math.sign(frame.LookVector:Cross(eye * side):Dot(frame.YVector))
	return frame * CFrame.Angles(0, turn * lean, 0)
end

-- The slit a blade cuts on its way into (`into`) or out of a door at `frame`: it ends or begins there.
function Doors.slit(frame: () -> CFrame, radius: number, rate: number, into: boolean, stay: number?)
	local eye = workspace.CurrentCamera.CFrame.Position
	-- a slit seen from its edge is a wire: lean its plane toward the eye
	local first = frame()
	local lean, best = 0, 0
	for _, degrees in { 0, 34, -34 } do
		local plane = (first * CFrame.Angles(0, 0, rad(degrees))).XVector
		local seen = math.abs(plane:Dot((eye - first.Position).Unit)) + if degrees == 0 then 0.15 else 0
		if seen > best then
			lean, best = degrees, seen
		end
	end
	local a = rad(if into then -58 else 58)
	Cut.slash(function()
		local at = frame() * CFrame.Angles(0, 0, rad(lean))
		local out, on = at.YVector, at.LookVector
		return CFrame.fromMatrix(
			at.Position - out * radius,
			out * math.cos(a) + on * math.sin(a),
			on * math.cos(a) - out * math.sin(a)
		)
	end, radius, rate, false, stay)
end

-- The cut through a body at `at`, along `way`: it lies in the view, so that every eye sees its whole width. It arches
-- upward, or hangs down when `deep`: a very wide one would else end under the ground.
function Doors.through(at: Vector3, way: Vector3, radius: number, rate: number, stay: number?, deep: boolean?)
	local view = (workspace.CurrentCamera.CFrame.Position - at).Unit
	local on = way - view * way:Dot(view)
	on = if on.Magnitude > 0.2 then on.Unit else view:Cross(Vector3.yAxis).Unit
	local out = on:Cross(view)
	if (out.Y < 0) ~= (deep == true) then
		view, out = -view, -out
	end
	local frame = CFrame.fromMatrix(at - out * radius * 0.9, out, on, view)
	Cut.slash(function()
		return frame
	end, radius, rate, false, stay)
end

-- The blade that comes out of a door at `frame`: only what is through is there. With a second number from `pose` (0 to
-- 1) it is that big and there as a whole, for a blade that grows out of the door and back into it.
local BLADE = { "Blade6", "Blade5", "Blade4", "Blade3", "Blade2", "Blade1" }
local CLEAR = 6 -- a piece nearer than this to a camera behind the wielder is left out: it would fill the view
local ARM = 4.3 -- from the hand to the middle of the blade
local REST = CFrame.new(0, -ARM, 0) * CFrame.Angles(0, rad(90), 0) -- the blade points along the way of the cut
local function comes(frame: () -> CFrame, scale: number, lasts: number, pose: (real: number) -> (CFrame, number?))
	local pieces: { Stage.Piece } = {}
	for _, name in BLADE do
		local piece = Stage.take(name)
		if piece then
			piece.part.Transparency = 1
			table.insert(pieces, piece)
		end
	end
	Stage.run(lasts, function(real)
		local door = frame()
		local eye = workspace.CurrentCamera
		local least = if (eye.Focus.Position - eye.CFrame.Position).Magnitude < 2 then 3 else CLEAR
		local at, grown = pose(real)
		local size = scale * (grown or 1)
		local hand = at * CFrame.new(REST.Position * size) * REST.Rotation
		for _, piece in pieces do
			local place = Stage.at(piece, hand, size)
			local world = door * place
			local near = (world.Position - eye.CFrame.Position).Magnitude < least
			local through = if grown then grown > 0.03 else place.Z < -BEHIND * scale
			piece.part.Transparency = if through and not near then piece.veil else 1
			piece.part.CFrame = world
		end
	end, function()
		for _, piece in pieces do
			Stage.give(piece)
		end
	end)
end

-- The blade shoots up out of the door and swings round its root like a claw, stands for a blink and is drawn back in.
-- It grows and shrinks from its root, so that the root is in the door in every frame and from every side.
local ROOT = Vector3.new(0, 1.26, 0.58) -- the middle of `Blade1` in the pose of `REST`
local OUT = -0.1 -- where the root stays, seen from the door's plane
function Doors.blade(frame: () -> CFrame, scale: number, rate: number)
	comes(frame, scale, 0.42 / rate, function(real)
		local t = real * rate
		local grown = (1 - (1 - math.min(t / 0.08, 1)) ^ 2) * (1 - Stage.ease(t, 0.3, 0.42))
		local swing = 1 - (1 - math.clamp((t - 0.04) / 0.13, 0, 1)) ^ 2.4
		local a = -46 + 72 * swing + 4 * Stage.ease(t, 0.15, 0.25) - 70 * Stage.ease(t, 0.25, 0.38)
		return CFrame.new(0, 0, OUT * scale) * CFrame.Angles(rad(-a), 0, 0) * CFrame.new(-ROOT * scale * grown), grown
	end)
end

-- The blade shoots straight out of the door, tip first, and stays with its root in it. `drives` seconds later it goes a
-- little deeper, and at `lasts` it has been drawn back.
Doors.TIP = Vector3.new(0, -1.85, -2.7) -- where its tip ends, seen from the door, for a blade of size 1
function Doors.thrust(frame: () -> CFrame, scale: number, lasts: number, drives: number)
	comes(frame, scale, lasts, function(t)
		local out = 1 - (1 - math.min(t / 0.1, 1)) ^ 3
		local deep = Stage.ease(t, drives, drives + 0.07)
		local back = Stage.ease(t, lasts - 0.16, lasts)
		local far = 3.6 - 3.4 * out - 0.25 * deep + 3.5 * back - 0.06 * math.min(t, 0.6)
		return CFrame.new(0, 0, far * scale) * CFrame.Angles(rad(7 * (1 - deep)), 0, 0)
	end)
end

-- A door opens at `frame` and the blade cuts out of it. `scale` 1 for a person. `alone`: nobody is there, so the cut
-- shows where the blow went.
function Doors.exit(frame: () -> CFrame, scale: number, rate: number, alone: boolean)
	Doors.open(frame, 2.5 * scale, 0.42 / rate)
	task.delay(0.07 / rate, function()
		Doors.blade(frame, 1.4 * scale, rate)
		if alone then
			Doors.slit(frame, 6.4 * scale, rate, false)
		end
		local at = frame()
		Dust.spill(at.Position, at.LookVector * 26, 7, 24)
	end)
end

-- The worn scythe goes into a door that waits at `place` (in the space of `root`) for `waits` seconds. From then on the
-- door rides on the end of the haft, so that a haft without a blade always ends in a door. In the end, after `lasts`
-- seconds, the door runs up the scythe and off its tip. A piece is there whenever it is on the near side of the door.
local ORDER = { "Head", "Orb", "Pane", "ShardA", "ShardB", "Blade1", "Blade2", "Blade3", "Blade4", "Blade5", "Blade6" }
local WIDE = 5 -- studs from the middle of the door in which the blade still finds it
local GRABS, DRAWS = 0.05, 0.1 -- seconds until the door sits on the haft, and to run up the scythe
local HAFT = Vector3.new(0.3193, 0.46, 0) -- from the middle of the piece `Haft` to the hand
local NECK, TIP = Vector3.new(0.6, 2, 0), Vector3.new(0.5, 6.6, 0) -- of the door, seen from the hand
local LEANS = Vector3.new(0.31, 0.95, 0).Unit -- its way there: the end of the haft and the point of the blade are both past it
local inside: { [Model]: number } = {}
function Doors.enter(root: BasePart, model: Model, place: CFrame, waits: number, lasts: number, size: number)
	local haft = model:FindFirstChild("Haft")
	if not haft or not haft:IsA("BasePart") then
		return
	end
	local ticket = (inside[model] or 0) + 1
	inside[model] = ticket
	local parts: { { part: BasePart, veil: number, through: boolean } } = {}
	for _, name in ORDER do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(parts, { part = part, veil = (part:GetAttribute("Veil") :: number?) or 0, through = false })
		end
	end
	local leaned = root.CFrame:ToObjectSpace(Doors.toEye(root.CFrame * place))
	local time = 0
	local left: CFrame? = nil -- where the door is when the scythe has left it, in the space of `root`
	local function door(): CFrame
		local stays: CFrame? = left
		if stays then
			return root.CFrame * stays
		end
		local waiting = root.CFrame * leaned
		if time <= waits then
			return waiting
		end
		local up = Stage.ease(time, lasts - DRAWS, lasts)
		local middle = HAFT + NECK:Lerp(TIP, up)
		local riding = haft.CFrame * CFrame.lookAlong(middle, LEANS, Vector3.zAxis)
		return waiting:Lerp(riding, math.min((time - waits) / GRABS, 1))
	end
	Doors.open(door, size, lasts)
	Stage.run(lasts, function(t)
		time = t
		if inside[model] ~= ticket then
			return
		end
		local at = door()
		for _, piece in parts do
			local rel = at:PointToObjectSpace(piece.part.Position)
			local past = rel.Z < 0 and math.abs(rel.Y) < WIDE and math.abs(rel.X) < WIDE
			-- while the door turns onto the haft, what is through stays through
			piece.through = past or (piece.through and t < lasts - DRAWS)
			piece.part.Transparency = if piece.through then 1 else piece.veil
		end
	end, function()
		local ends = root.CFrame:ToObjectSpace(door())
		left = ends
		if inside[model] == ticket then
			inside[model] = nil
			for _, piece in parts do
				piece.part.Transparency = piece.veil
			end
			local tip = root.CFrame * ends
			Dust.spill(tip.Position, tip.LookVector * 6, 5, 60)
		end
	end)
end

-- Splinters of a rim: they fly out from `at`, and with `into` they are drawn back there.
function Doors.splinters(at: Vector3, way: Vector3, amount: number, speed: number, into: boolean?)
	for _ = 1, amount do
		local piece = Stage.take("Splinter")
		if not piece then
			return
		end
		local out = (way + rng:NextUnitVector() * 0.9).Unit * speed * rng:NextNumber(0.6, 1.2)
		local spin, big, life = rng:NextUnitVector(), rng:NextNumber(0.45, 0.95), rng:NextNumber(0.5, 0.75)
		local turn = rng:NextNumber(8, 16)
		Stage.run(life, function(t)
			local u = t / life
			local run = (1 - math.exp(-5 * t)) / 5
			local place = at + out * run + Vector3.new(0, if into then 0 else -9 * t * t, 0)
			if into then
				place = place:Lerp(at, Stage.ease(u, 0.45, 1))
			end
			local frame = CFrame.new(place) * CFrame.fromAxisAngle(spin, t * turn)
			-- one that flies at the eye shrinks away, or it fills the view
			local near = Stage.ease((place - workspace.CurrentCamera.CFrame.Position).Magnitude, 2.5, 9)
			piece.part.CFrame = Stage.at(piece, frame, big * near * (1 - Stage.ease(u, 0.55, 1)))
		end, function()
			Stage.give(piece)
		end)
	end
end

-- The living body that a blow of `root` is aimed at, within `reach` studs in front.
function Doors.foe(root: BasePart, reach: number): Model?
	local best: Model?, least = nil, reach
	local function try(body: Instance?)
		if not body or not body:IsA("Model") or body == root.Parent or not body:IsDescendantOf(workspace) then
			return
		end
		local human = body:FindFirstChildOfClass("Humanoid")
		if human and human.Health <= 0 then
			return
		end
		local middle, size = Dust.box(body)
		local rel = root.CFrame:PointToObjectSpace(middle)
		local far = Vector3.new(rel.X, 0, rel.Z).Magnitude - math.max(size.X, size.Z) / 2
		if rel.Z < 1 and math.abs(rel.X) < math.abs(rel.Z) + 3 and math.abs(rel.Y) < size.Y / 2 + 6 and far < least then
			best, least = body, far
		end
	end
	for _, tag in { "Enemy", "TrainingDummy" } do
		for _, body in CollectionService:GetTagged(tag) do
			try(body)
		end
	end
	for _, player in Players:GetPlayers() do
		try(player.Character)
	end
	return best
end

return Doors
