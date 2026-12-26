--!strict
-- The dragon of Inkdragon: a head with a jaw and a mane, and a body of 20 bones that swims along a curve. It comes out of
-- one point of ink (the start of the curve) and can run into another (its end). Made by art/inkdragon/dragon.py.
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Ink = require(script.Parent.Ink)
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Dragon = {}

type Piece = { name: string, mesh: number, middle: Vector3 }
-- Middles are measured from the neck; the dragon looks along -Z and its body hangs down.
local PIECES: { Piece } = {
	{ name = "Head", mesh = 129088536619533, middle = Vector3.new(0, 1.8046, 1.337) },
	{ name = "Jaw", mesh = 127006423562540, middle = Vector3.new(0, -1.3825, -0.5174) },
	{ name = "Eyes", mesh = 82928072752587, middle = Vector3.new(0, 0.7093, -0.8) },
	{ name = "Mane", mesh = 131842958131999, middle = Vector3.new(0, 0.4487, 3.0263) },
	{ name = "Body", mesh = 101457882866545, middle = Vector3.new(0, -14.39, 0.6427) },
}
local BONES = 20
local HINGE = CFrame.new(0, -0.1, 0.7)
local TURN = CFrame.Angles(0, math.pi, 0) -- how the import turns a bone
local MELT = 0.45 -- seconds in which it runs apart into ink at the end of its way
local VEIL = 0.1 -- it is ink, not flesh: a little see-through
Dragon.LENGTH = 28.78 -- studs from the neck to the tail

-- A curve through points, walked by studs --------------------------------------------------------------------------------------

export type Curve = { length: number, at: (studs: number) -> Vector3 }

function Dragon.curve(points: { Vector3 }): Curve
	local count = #points
	local function raw(u: number): Vector3
		local i = math.clamp(math.floor(u), 0, count - 2)
		local k = u - i
		local b, c = points[i + 1], points[i + 2]
		local a, d = points[i] or b * 2 - c, points[i + 3] or c * 2 - b
		return 0.5 * (b * 2 + (c - a) * k + (a * 2 - b * 5 + c * 4 - d) * k ^ 2 + (b * 3 - a - c * 3 + d) * k ^ 3)
	end
	local steps = (count - 1) * 16
	local spots, studs = { raw(0) }, { 0 }
	for i = 1, steps do
		spots[i + 1] = raw(i / 16)
		studs[i + 1] = studs[i] + (spots[i + 1] - spots[i]).Magnitude
	end
	local length = studs[steps + 1]
	return {
		length = length,
		at = function(want)
			if want <= 0 then
				return spots[1]
			end
			local low, high = 1, steps + 1
			if want >= length then
				return spots[high]
			end
			while high - low > 1 do
				local middle = (low + high) // 2
				if studs[middle] <= want then
					low = middle
				else
					high = middle
				end
			end
			return spots[low]:Lerp(spots[high], (want - studs[low]) / math.max(studs[high] - studs[low], 1e-3))
		end,
	}
end

-- The model ----------------------------------------------------------------------------------------------------------------------

local template: Model?
local loading = false

-- Builds the dragon once. Yields.
function Dragon.load()
	if template or loading then
		return
	end
	loading = true
	local ok, problem = pcall(function()
		local model = Instance.new("Model")
		local skins = script.Parent:WaitForChild("Skins")
		for _, piece in PIECES do
			local part = AssetService:CreateMeshPartAsync(
				Content.fromAssetId(piece.mesh),
				{ CollisionFidelity = Enum.CollisionFidelity.Box }
			)
			part.Name = piece.name
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
			part.Transparency = VEIL
			local skin = skins:FindFirstChild(piece.name)
			if skin then
				skin:Clone().Parent = part
			end
			if piece.name == "Body" then
				for i = 0, BONES - 1 do
					local bone = Instance.new("Bone")
					bone.Name = string.format("Body%02d", i)
					bone.CFrame = CFrame.new(0, part.Size.Y * (0.5 - i / (BONES - 1)), 0) * TURN
					bone.Parent = part
				end
			end
			part.Parent = model
		end
		template = model
	end)
	loading = false
	if not ok then
		warn("[Inkdragon] dragon: " .. tostring(problem))
		return
	end
	-- its pictures load only when it is drawn, and until then it is white: a tiny one, as good as invisible, goes first
	local made: Model? = template
	if not made then
		return
	end
	local first = made:Clone()
	for _, part in first:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 0.98
		end
	end
	first:ScaleTo(0.1)
	first.Parent = workspace.CurrentCamera
	local link = RunService.PreRender:Connect(function()
		first:PivotTo(workspace.CurrentCamera.CFrame * CFrame.new(0, 1, -9))
	end)
	task.delay(20, function()
		link:Disconnect()
		first:Destroy()
	end)
end

function Dragon.ready(): boolean
	return template ~= nil
end

-- Swimming -------------------------------------------------------------------------------------------------------------------------

export type Swim = {
	curve: Curve, -- in the space of `frame`, or the world
	frame: (() -> CFrame)?,
	scale: number,
	seconds: number, -- until the head is at the end of the curve
	power: number?, -- how the head gains speed: 1 = even
	gape: ((k: number) -> number)?, -- radians the mouth is open, k = 0..1 of the way
	sink: boolean?, -- the whole body runs into the end of the curve, instead of stopping there
	step: ((neck: CFrame, k: number) -> ())?,
	done: (() -> ())?,
}

-- The way a dragon's back points at a spot: up, but turned with the way it swims.
local function pose(at: Vector3, way: Vector3, back: Vector3): CFrame
	local up = back - way * back:Dot(way)
	up = if up.Magnitude > 0.05 then up.Unit else way:Cross(Vector3.xAxis).Unit
	return CFrame.lookAlong(at, way, up)
end

function Dragon.swim(swim: Swim)
	local source = template
	if not source then
		if swim.done then
			task.delay(swim.seconds, swim.done)
		end
		return
	end
	local model = source:Clone()
	local scale, curve = swim.scale, swim.curve
	model:ScaleTo(scale)
	local parts: { [string]: MeshPart } = {}
	for _, part in model:GetChildren() do
		parts[part.Name] = part :: MeshPart
	end
	local body = parts.Body
	local bones: { Bone } = {}
	for i = 1, BONES do
		bones[i] = body:FindFirstChild(string.format("Body%02d", i - 1)) :: Bone
	end
	local spacing = Dragon.LENGTH * scale / (BONES - 1)
	local far = curve.length + (if swim.sink then Dragon.LENGTH * scale else 0)
	local born = os.clock()

	-- where the spine is, `studs` along the way: the way itself, and a wave that runs through the body
	local function spine(studs: number, behind: number): Vector3
		local wave = math.sin(studs * 0.34 / scale - (os.clock() - born) * 5) * scale * math.min(behind * 0.12, 1.1)
		local at = curve.at(studs)
		local way = curve.at(studs + 0.3) - curve.at(studs - 0.3)
		local side = way:Cross(Vector3.yAxis)
		return if side.Magnitude > 0.01 then at + side.Unit * wave else at
	end

	-- a vein of light along its back, and light on what it passes: it is seen at night
	local near = ViewAngle.first() -- right before the eye fewer drops
	local host = Kit.part("Vein")
	host.CFrame = CFrame.identity
	local vein = Ink.strip(host, 8, Ink.EDGE, Ink.GLOW, 1)
	for _, beam in vein.beams do
		beam.ZOffset = 0.6 * scale
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = Ink.GLOW, 11 * scale, 1.4, false
	lamp.Parent = parts.Head

	-- `gone`: how far it has run apart, 0..1
	local function place(k: number, gone: number)
		local base = CFrame.new(0, -2.5 * gone * gone * scale, 0)
			* (if swim.frame then swim.frame() else CFrame.identity)
		local veil = VEIL + (1 - VEIL) * gone
		local head = far * k ^ (swim.power or 1)
		local back = Vector3.yAxis
		local frames = table.create(BONES)
		for i = 0, BONES - 1 do
			local studs = head - spacing * i
			local ahead, behind = spine(studs + spacing * 0.5, i - 0.5), spine(studs - spacing * 0.5, i + 0.5)
			local way = ahead - behind
			if studs <= 0 or studs >= curve.length or way.Magnitude < 1e-3 then
				local s = math.clamp(studs, 0.2, curve.length - 0.2)
				way = curve.at(s + 0.2) - curve.at(s - 0.2)
			end
			local frame = pose(spine(studs, i), way.Unit, back)
			back = frame.UpVector * 0.7 + Vector3.yAxis * 0.3 -- turns over slowly, from the neck to the tail
			frames[i + 1] = base * frame
		end
		local neck = frames[1]
		-- right before a camera it is a smooth lump without scales: it clears away, like the strokes
		local eye = workspace.CurrentCamera.CFrame.Position
		local face, trunk = Ink.sight((neck.Position - eye).Magnitude), 1
		for i = 2, BONES do
			trunk = math.min(trunk, Ink.sight((frames[i].Position - eye).Magnitude))
		end
		local mouth = -(if swim.gape then swim.gape(k) else 0.3)
		for _, piece in PIECES do
			if piece.name == "Body" then
				continue
			end
			local at = CFrame.new(piece.middle * scale)
			if piece.name == "Jaw" then
				local hinge = CFrame.new(HINGE.Position * scale)
				at = hinge * CFrame.Angles(mouth, 0, 0) * hinge:Inverse() * at
			end
			parts[piece.name].CFrame = neck * at
			-- the head is not there before it has come out, or after it went in
			local out = if swim.sink and head > curve.length then 1 else veil
			parts[piece.name].Transparency = if head < scale * 1.5 then 1 else 1 - (1 - out) * face
		end
		body.Transparency = 1 - (1 - veil) * trunk
		lamp.Brightness = 1.4 * (1 - gone)
		Ink.lay(vein, function(s)
			local n = math.clamp(s, 0, 1) * (BONES - 1) * 0.9
			local i = math.min(math.floor(n), BONES - 2)
			local a, b = frames[i + 1], frames[i + 2]
			return a.Position:Lerp(b.Position, n - i) + a.UpVector:Lerp(b.UpVector, n - i) * 0.5 * scale
		end, 0.5 * scale, workspace.CurrentCamera.CFrame.Position, 0.4)
		Ink.wipe(vein, 0, 1, 1 - 0.85 * (1 - gone) * trunk)
		if gone > 0 then
			for _ = 1, if near then (if math.random() < 0.6 then 1 else 0) else 3 do
				local frame = frames[math.random(BONES)]
				Ink.fall(
					frame.Position + frame.RightVector * (math.random() - 0.5) * 2 * scale,
					(if near then 0.5 else 1.1) * scale
				)
			end
		end
		body.CFrame = CFrame.new(frames[BONES // 2].Position)
		for i, bone in bones do
			-- a bone's Y runs toward the neck, its Z toward the back
			local frame = frames[i]
			local want = CFrame.fromMatrix(frame.Position, frame.RightVector, frame.LookVector, frame.UpVector)
			bone.Transform = (body.CFrame * bone.CFrame):Inverse() * want * TURN
		end
		if swim.step then
			swim.step(neck, k)
		end
	end

	place(0, 0)
	model.Parent = Kit.folder()
	local over = false
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		local age = os.clock() - born
		local gone = if swim.sink then 0 else math.clamp((age - swim.seconds) / MELT, 0, 1)
		place(math.min(age / swim.seconds, 1), gone)
		if age >= swim.seconds and not over then
			over = true
			if swim.done then
				swim.done()
			end
		end
		if over and (swim.sink or gone >= 1) then
			link:Disconnect()
			model:Destroy()
			host:Destroy()
		end
	end)
end

return Dragon
