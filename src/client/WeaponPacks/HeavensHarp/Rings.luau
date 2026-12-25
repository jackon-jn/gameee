--!strict
-- Sound that can be seen: rings of loose arcs that open, straighten and break, a body that rings like a struck string, and the
-- figures sand makes on a plate that rings (one for every note), which only ever lie on the ground.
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

-- The same dashes with less light, so that gold stays gold: the others burn out to white.
local GILT: Kit.Spec = table.clone(SoulKit.LINES)
GILT.size, GILT.life = { 1.25, 0.8, 0 }, { 0.3, 0.6 }
GILT.emission, GILT.brightness, GILT.shades = 0.3, 1.5, { 0.12, 0 }

-- Short dashes of light flying from `at` along `way` (all round without it).
function Rings.dashes(at: Vector3, way: Vector3?, amount: number, scale: number?, color: Color3?)
	local frame = if way then Kit.facing(at, way) else CFrame.new(at)
	local size = scale or 1
	if (workspace.CurrentCamera.CFrame.Position - at).Magnitude < 5 then
		size = math.min(size, 0.3) -- one of them would be a slab before the eye
	end
	Kit.burst(if color == Stage.GOLD then GILT else SoulKit.LINES, frame, color or Stage.GLOW, size, amount)
end

local ARCS = { 2, 3, 3, 4 } -- pieces of the ring of each note
local SPAN = { 128, 74, 92, 58 } -- degrees of one piece

-- The ring of note `n`: loose arcs of string, no two alike, round the up axis of `frame`. They open from radius `from` to
-- `to`, turn, straighten out and break into dashes. `way` is how far they travel along the axis.
function Rings.open(frame: CFrame, n: number, from: number, to: number, life: number, way: number?, color: Color3?)
	local note = (n - 1) % 4 + 1
	local turn, spin = rng:NextNumber(0, 6.28), if rng:NextNumber() < 0.5 then -1.6 else 1.6
	for i = 1, ARCS[note] do
		local bright = Stage.take("Arc", color or Stage.GLOW)
		local dark = Stage.take("Arc", if color == Stage.GOLD then Stage.AMBER else Stage.DEEP)
		if not (bright and dark) then
			for _, lone in { bright, dark } do
				if lone then
					Stage.give(lone)
				end
			end
			return
		end
		local angle = turn + (i + rng:NextNumber(-0.16, 0.16)) * math.pi * 2 / ARCS[note]
		local half = math.rad(SPAN[note]) / 2 * rng:NextNumber(0.75, 1.1)
		local far, late = rng:NextNumber(0.86, 1.12), rng:NextNumber(0, 0.12)
		local at = frame
		Stage.run(life, function(t)
			local x = math.clamp((t / life - late) / (1 - late), 0, 1)
			local out = 1 - (1 - x) ^ 3
			local radius = (from + (to - from) * out) * far
			local straight = Stage.ease(x, 0.45, 1)
			-- outwards is the way the arc bows, its chord lies along the ring
			at = frame * CFrame.Angles(0, angle + spin * out, 0) * CFrame.new(0, (way or 0) * out, 0)
			local arc = at
				* CFrame.new(0, 0, -radius * math.cos(half * (1 - straight)))
				* CFrame.Angles(-math.pi / 2, 0, 0)
			local bow = radius * (1 - math.cos(half)) / 0.39 * (1 - straight)
			local by = Vector3.new(2 * radius * math.sin(half), math.max(bow, 0.18), radius * (1 - 0.7 * straight) + 1)
			bright.part.CFrame = Stage.stretch(bright, arc, by)
			dark.part.CFrame = Stage.stretch(dark, arc, by * Vector3.new(1.04, 1.12, 0.8))
			dark.part.Transparency = 0.3
			at = arc
		end, function()
			Rings.dashes(at.Position, at.RightVector, 1, 0.5)
			Stage.give(bright)
			Stage.give(dark)
		end)
	end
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
