--!strict
-- Sound that can be seen: the figures sand makes on a plate that rings (one for every note), scalloped rings that open and
-- come apart, and a body that rings like a struck string.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local Souls = require(Client.WeaponFx.Souls)
local Stage = require(script.Parent.Stage)

local Rings = {}

local rng = Random.new()

Rings.FIGURES = { -- drawn by art/heavensharp/waves.py
	"rbxassetid://121999838438843",
	"rbxassetid://72073015106087",
	"rbxassetid://111302526303638",
	"rbxassetid://133757252962945",
}

-- The figure of note `n` facing the eye, `size` studs across, with its dark edge under it.
function Rings.figure(at: Vector3, n: number, size: number, life: number)
	local spec: Kit.Spec = {
		texture = Rings.FIGURES[(n - 1) % 4 + 1],
		size = { 0.45, 0.9, 1 },
		life = { life, life },
		speed = { 0, 0 },
		rot = { -20, 20 },
		rotSpeed = { 30, 50 },
		emission = 1,
		brightness = 1.8,
		shades = { 0.7, 0.1, -0.1 },
		alpha = { 0, 0.05, 1 },
		zOffset = 1.6,
	}
	local under = table.clone(spec)
	under.emission, under.brightness, under.shades = 0, 1, { 0, 0 }
	under.size, under.zOffset = { 0.38, 0.97, 1.16 }, 1.3
	local frame = CFrame.new(at)
	Kit.burst(under, frame, Stage.DEEP, size, 1)
	Kit.burst(spec, frame, Stage.GLOW, size, 1)
end

-- Short dashes of light flying from `at` along `way` (all round without it).
function Rings.dashes(at: Vector3, way: Vector3?, amount: number, scale: number?)
	Kit.burst(SoulKit.LINES, if way then Kit.facing(at, way) else CFrame.new(at), Stage.GLOW, scale or 1, amount)
end

-- A scalloped ring with `n` waves. Its axis is the up axis of `frame`; it opens from radius `from` to `to`, turns, and gets
-- thin until nothing is left of it. `way` is how far it travels along its axis.
function Rings.open(frame: CFrame, n: number, from: number, to: number, life: number, way: number?, color: Color3?)
	local bright = Stage.take(`Crown{(n - 1) % 4 + 1}`, color or Stage.GLOW:Lerp(Stage.PALE, 0.35))
	local dark = Stage.take(`Crown{(n - 1) % 4 + 1}`, Stage.DEEP)
	if not (bright and dark) then
		return
	end
	local turn = rng:NextNumber(0, 6.28)
	local spin = if rng:NextNumber() < 0.5 then -2.2 else 2.2
	Stage.run(life, function(t)
		local x = t / life
		local out = 1 - (1 - x) ^ 3
		local radius = from + (to - from) * out
		-- it stays high while it opens, then the wave flattens to a line
		local tall = radius * (1.1 - x)
		local at = frame * CFrame.new(0, (way or 0) * out, 0) * CFrame.Angles(0, turn + spin * out, 0)
		local by = Vector3.new(radius, tall, radius)
		bright.part.CFrame = Stage.stretch(bright, at, by)
		dark.part.CFrame = Stage.stretch(dark, at, by * Vector3.new(1.06, 0.7, 1.06))
		bright.part.Transparency = 0.1 + 0.9 * Stage.ease(x, 0.45, 1)
		dark.part.Transparency = 0.5 + 0.5 * Stage.ease(x, 0.3, 0.9)
	end, function()
		Stage.give(bright)
		Stage.give(dark)
	end)
end

-- What the player sees of a target: its middle and size.
function Rings.box(target: Model): (Vector3, Vector3)
	local frame, size = Souls.bodyOf(target):GetBoundingBox()
	return frame.Position, size
end

local ringing: { [Model]: Highlight } = {}

-- The body rings: it lights up and trembles between light and dark as the note dies away.
function Rings.body(target: Model, strong: boolean)
	local old = ringing[target]
	if old then
		old:Destroy()
	end
	local light = Instance.new("Highlight")
	light.Adornee = Souls.bodyOf(target)
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.FillColor, light.OutlineColor = Stage.GLOW, Stage.PALE
	light.Parent = Kit.folder()
	ringing[target] = light
	local life = if strong then 0.5 else 0.32
	Stage.run(life, function(t)
		local fade = 1 - t / life
		local beat = 0.62 + 0.38 * math.cos(t * 62)
		light.FillTransparency = 1 - (if strong then 0.75 else 0.55) * fade * beat
		light.OutlineTransparency = 1 - fade * beat
	end, function()
		light:Destroy()
		if ringing[target] == light then
			ringing[target] = nil
		end
	end)
end

-- Draws every figure before the eye once, as good as invisible, so that the first hit does not wait for its picture.
function Rings.warm()
	local camera = workspace.CurrentCamera
	for i in Rings.FIGURES do
		Kit.burst({
			texture = Rings.FIGURES[i],
			size = { 0.3, 0.3 },
			life = { 6, 6 },
			speed = { 0, 0 },
			alpha = { 0.98, 0.98 },
		}, camera.CFrame * CFrame.new(i - 2.5, 0, -6), Stage.GLOW, 1, 1)
	end
end

return Rings
