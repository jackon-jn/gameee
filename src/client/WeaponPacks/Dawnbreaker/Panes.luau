--!strict
-- The light of the Dawnbreaker comes in solid panes: nine uploaded meshes that together are one crescent of radius 1.
-- Everything it throws (cuts, splinters, the whirl of the first draw, the open cut of the summon) is made of them, and
-- ends by breaking apart instead of fading.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local Panes = {}

-- Mesh and middle of each pane in the crescent: +Y points at its thickest part, the cut runs along +X, 1 to 9.
local HEART = Vector3.new(0.003, 0.827, 0)
local LIST: { { mesh: number, middle: Vector3 } } = {
	{ mesh = 102587081345516, middle = Vector3.new(-0.953, -0.5966, 0) },
	{ mesh = 103992930348449, middle = Vector3.new(-0.7679, -0.3556, 0) },
	{ mesh = 77707540170885, middle = Vector3.new(-0.5859, -0.1341, 0) },
	{ mesh = 98755843364398, middle = Vector3.new(-0.3, -0.0038, 0) },
	{ mesh = 133994353276722, middle = Vector3.zero },
	{ mesh = 108696937891797, middle = Vector3.new(0.272, -0.0627, 0) },
	{ mesh = 138683141372317, middle = Vector3.new(0.4375, -0.1591, 0) },
	{ mesh = 76044673345073, middle = Vector3.new(0.6282, -0.2814, 0) },
	{ mesh = 82709322348213, middle = Vector3.new(0.8445, -0.5805, 0) },
}
Panes.COUNT = #LIST
Panes.ALL = table.create(#LIST) :: { number }
for i in LIST do
	Panes.ALL[i] = i
end
local CHIPS = { 3, 5, 7, 9 } -- the small ones, for splinters
local THICK = 6 -- a pane is paper-thin: its thickness grows this many times slower than the rest

export type Skin = "Slash" | "Dawn"
-- Where pane `index` of a show is after `t` seconds and how large it is there; nil hides it.
export type Path = (index: number, t: number) -> (CFrame?, Vector3?)

local made: { [string]: { MeshPart } } = {}
local ready = false

-- One pane of `skin` as an anchored part of its own; the caller destroys it. Nil until the meshes are loaded.
function Panes.one(index: number, skin: Skin): (MeshPart?, Vector3)
	if not ready then
		return nil, Vector3.zero
	end
	local pane = made[skin][index]:Clone()
	pane.Parent = Kit.folder()
	return pane, pane.Size
end

-- The middle of pane `index` in a crescent of the half axes `size`.
function Panes.middle(index: number, size: Vector3): Vector3
	return (HEART + LIST[index].middle) * size
end

function Panes.play(skin: Skin, list: { number }, seconds: number, path: Path)
	if not ready then
		return
	end
	local parts = table.create(#list) :: { { part: MeshPart, size: Vector3 } }
	for i, index in list do
		local part, size = Panes.one(index, skin)
		if part then
			part.Transparency = 1
			parts[i] = { part = part, size = size }
		end
	end
	local t = 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(dt: number)
		t += dt
		for i, pane in parts do
			local at: CFrame?, scale: Vector3?
			if t < seconds then
				at, scale = path(i, t)
			end
			if at and scale then
				pane.part.Transparency = 0
				pane.part.CFrame = at
				pane.part.Size = (pane.size * scale):Max(Vector3.one * 0.01)
			else
				pane.part.Transparency = 1
			end
		end
		if t >= seconds then
			connection:Disconnect()
			for _, pane in parts do
				pane.part:Destroy()
			end
		end
	end)
end

export type Cut = {
	skin: Skin,
	size: Vector3, -- half axes of the crescent in studs
	passed: (t: number) -> number, -- how many panes the blade has passed after `t` seconds
	latest: number, -- seconds after which all of them are lit whatever the blade does
	hold: number, -- seconds the whole crescent stands
	life: number, -- seconds its pieces fly
	speed: number, -- how fast the pieces fly along the cut
	throw: Vector3?, -- the way they fly instead, in the world: a blow that breaks on the ground
}

local function thick(size: Vector3): Vector3
	return Vector3.new(size.X, size.Y, math.max(size.X, size.Y) / THICK)
end

-- A cut of light: each pane lights up when the blade has passed its place; then they stand for a moment as one crescent, then come
-- apart, the first ones first, and shrink while they tumble on along the cut.
function Panes.cut(frame: () -> CFrame, cut: Cut)
	local seat, whole = frame(), math.huge -- `whole`: when it starts to come apart
	local lit = table.create(Panes.COUNT) :: { number } -- when each pane lit up
	local spins, rushes = {} :: { Vector3 }, {} :: { number }
	for i = 1, Panes.COUNT do
		spins[i] = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 9
		rushes[i] = cut.speed * (0.6 + math.random() * 0.8)
	end
	local size = thick(cut.size)
	Panes.play(cut.skin, Panes.ALL, cut.latest + cut.hold + cut.life + 0.15, function(i: number, t: number)
		if i == 1 and #lit < Panes.COUNT then
			seat = frame()
			for n = #lit + 1, if t >= cut.latest then Panes.COUNT else cut.passed(t) do
				lit[n] = t
			end
			if #lit == Panes.COUNT then
				whole = t + cut.hold
			end
		end
		if not lit[i] then
			return nil, nil
		end
		local middle = Panes.middle(i, cut.size)
		local at = seat * CFrame.new(middle)
		local loose = t - whole - 0.012 * i
		if loose <= 0 then
			local pop = 1 + 0.25 * math.max(1 - (t - lit[i]) / 0.06, 0)
			return at, size * Vector3.new(pop, pop, 1)
		end
		local k = loose / cut.life
		if k >= 1 then
			return nil, nil
		end
		local out = middle.Unit
		local along = Vector3.new(out.Y, -out.X, 0)
		local way = (1 - (1 - k) ^ 2) * cut.life * 0.5 * rushes[i]
		local spin = spins[i] * loose
		local left = (1 - k) ^ 1.3
		local off = (along * 0.85 + out * 0.5) * way
		if cut.throw then
			off = off * 0.3 + seat:VectorToObjectSpace(cut.throw * way)
		end
		return at * CFrame.new(off + Vector3.new(0, 0, spins[i].Z * 0.12 * way)) * CFrame.fromEulerAnglesXYZ(
			spin.X,
			spin.Y,
			spin.Z
		),
			size * Vector3.new(left, left * left, 1)
	end)
end

-- `amount` splinters thrown from `frame` within `spread` radians of its up axis; they fall and shrink.
function Panes.splinters(frame: CFrame, skin: Skin, amount: number, speed: number, spread: number, size: number)
	local list, ways, spins = {} :: { number }, {} :: { Vector3 }, {} :: { Vector3 }
	for i = 1, amount do
		list[i] = CHIPS[math.random(#CHIPS)]
		local lean, round = spread * math.sqrt(math.random()), math.random() * math.pi * 2
		local dir = Vector3.new(math.sin(lean) * math.cos(round), math.cos(lean), math.sin(lean) * math.sin(round))
		ways[i] = frame:VectorToWorldSpace(dir) * speed * (0.5 + math.random() * 0.7)
		spins[i] = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 22
	end
	local life = 0.7
	Panes.play(skin, list, life, function(i: number, t: number)
		local k = t / life
		local spin = spins[i] * t
		local at = frame.Position + ways[i] * (1 - math.exp(-3.5 * t)) / 3.5 + Vector3.new(0, -14 * t * t, 0)
		return CFrame.new(at) * frame.Rotation * CFrame.fromEulerAnglesXYZ(spin.X, spin.Y, spin.Z),
			Vector3.one * size * (1 - k) ^ 0.8
	end)
end

task.spawn(function()
	local skins = script.Parent:WaitForChild("Skins")
	local all: { Instance } = skins:GetChildren()
	for _, skin in { "Slash", "Dawn" } do
		local set = table.create(#LIST) :: { MeshPart }
		for i, row in LIST do
			local pane = AssetService:CreateMeshPartAsync(
				Content.fromAssetId(row.mesh),
				{ CollisionFidelity = Enum.CollisionFidelity.Box }
			)
			pane.Name = "Pane"
			pane.Anchored, pane.CanCollide, pane.CanQuery, pane.CanTouch = true, false, false, false
			pane.CastShadow = false
			local look = skins:FindFirstChild(skin)
			if look then
				look:Clone().Parent = pane
			end
			set[i] = pane
			table.insert(all, pane)
		end
		made[skin] = set
	end
	ready = true
	ContentProvider:PreloadAsync(all)
	-- a skin is white until it has been drawn once, preloaded or not: draw one pane of each before the eye, as good as invisible
	local warm: { MeshPart } = {}
	for _, skin in { "Slash", "Dawn" } do
		local pane = Panes.one(5, skin :: Skin)
		if pane then
			pane.Transparency = 0.98
			table.insert(warm, pane)
		end
	end
	local drawing = RunService.PreRender:Connect(function()
		for _, pane in warm do
			pane.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -6)
		end
	end)
	task.wait(10)
	drawing:Disconnect()
	for _, pane in warm do
		pane:Destroy()
	end
end)

return Panes
