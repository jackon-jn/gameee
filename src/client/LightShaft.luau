--!strict
-- Light drawn with beams instead of Neon parts: a shaft (a soft strip, clear at both sides and both ends) and a flat
-- ring on the ground. Positions are in the host part's own space; `host` stands at the world's origin unless moved.
-- Destroying the host removes everything on it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)

local LightShaft = {}

export type Shaft = {
	from: Attachment,
	knee: Attachment?, -- a shaft's brightest point; a ring has none
	to: Attachment,
	beams: { Beam },
	width: number,
	shown: number,
	fades: number, -- counts its fades, so that only the newest one runs
}

local STRIP = "rbxassetid://79892533546000" -- the soft strip of the leash and the trails; its two ends match
local RING = "rbxassetid://116604875426361" -- the thin drawn ring of the impacts
local RING_REACH = 0.41 -- the drawn ring's radius, as a share of its picture's side
local KNEE = 0.15 -- how far along a shaft it is brightest
local CLEAR = 0.99 -- a large beam is not drawn at all when its transparency ends at 1
local WARM_SECONDS = 10

local drawn: { Beam } = {} -- every beam made here or watched that still exists, for LightShaft.count

function LightShaft.host(name: string, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.identity
	part.Parent = parent or workspace.CurrentCamera
	return part
end

local function point(host: BasePart): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Parent = host
	return attachment
end

local function beam(from: Attachment, to: Attachment, texture: string, color: Color3, emission: number): Beam
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = from, to
	b.Texture, b.TextureMode, b.TextureLength, b.TextureSpeed = texture, Enum.TextureMode.Stretch, 1, 0
	b.Color = ColorSequence.new(color)
	b.LightEmission, b.LightInfluence = emission, 0
	b.FaceCamera = true
	b.Segments = 6
	b.Enabled = false
	b.Parent = from.Parent
	table.insert(drawn, b)
	return b
end

-- `emission` 1 adds light, for the dark and the deep; about 0.5 keeps the colour in front of a bright sky.
-- Two beams that meet at the brightest point: a far beam loses segments, and one beam would then fade away whole.
function LightShaft.shaft(host: BasePart, color: Color3, emission: number): Shaft
	local from, knee, to = point(host), point(host), point(host)
	local beams = { beam(from, knee, STRIP, color, emission), beam(knee, to, STRIP, color, emission) }
	return { from = from, knee = knee, to = to, beams = beams, width = 0, shown = 0, fades = 0 }
end

function LightShaft.ring(host: BasePart, color: Color3, emission: number): Shaft
	local from, to = point(host), point(host)
	local flat = beam(from, to, RING, color, emission)
	flat.FaceCamera, flat.Segments = false, 1
	return { from = from, to = to, beams = { flat }, width = 0, shown = 0, fades = 0 }
end

function LightShaft.place(shaft: Shaft, from: Vector3, to: Vector3, width: number, farWidth: number)
	local knee = assert(shaft.knee, "a ring is placed with placeRing")
	local middle = width + (farWidth - width) * KNEE
	shaft.from.Position, knee.Position, shaft.to.Position = from, from:Lerp(to, KNEE), to
	shaft.beams[1].Width0, shaft.beams[1].Width1 = width, middle
	shaft.beams[2].Width0, shaft.beams[2].Width1 = middle, farWidth
	shaft.width = width
end

-- A ring round `at`, flat on ground that faces `up` (one beam holds the whole picture: it runs along one side of it).
function LightShaft.placeRing(ring: Shaft, at: Vector3, radius: number, up: Vector3)
	local side = radius / RING_REACH
	local along = up:Cross(Vector3.zAxis).Unit
	local across = along:Cross(up)
	ring.from.CFrame = CFrame.fromMatrix(at - along * side / 2, along, across)
	ring.to.CFrame = CFrame.fromMatrix(at + along * side / 2, along, across)
	ring.beams[1].Width0, ring.beams[1].Width1 = side, side
	ring.width = side
end

-- 0 is gone, 1 is solid.
function LightShaft.show(shaft: Shaft, strength: number)
	local shown = math.round(math.clamp(strength, 0, 1) * 100) / 100 -- in steps, so a slow fade is not a write a frame
	if shown == shaft.shown then
		return
	end
	shaft.shown = shown
	for i, b in shaft.beams do
		b.Enabled = shown > 0
		b.Transparency = if not shaft.knee
			then NumberSequence.new(1 - shown)
			elseif i == 1 then NumberSequence.new(CLEAR, 1 - shown)
			else NumberSequence.new(1 - shown, CLEAR)
	end
end

-- From what it shows now to `strength` over `seconds`; ends early if the shaft is destroyed or fades anew.
function LightShaft.fade(shaft: Shaft, strength: number, seconds: number)
	local from, began = shaft.shown, os.clock()
	shaft.fades += 1
	local mine = shaft.fades
	task.spawn(function()
		local done = 0
		while done < 1 and shaft.fades == mine and shaft.beams[1].Parent do
			done = math.min(1, (os.clock() - began) / seconds)
			LightShaft.show(shaft, from + (strength - from) * done)
			RunService.Heartbeat:Wait()
		end
	end)
end

-- Counts a beam that was made elsewhere too.
function LightShaft.watch(b: Beam)
	table.insert(drawn, b)
end

-- How many of these beams show now: the world's god rays (client Rays) get what they leave of the budget.
function LightShaft.count(): number
	local showing = 0
	for i = #drawn, 1, -1 do
		local b = drawn[i]
		if not b.Parent then
			table.remove(drawn, i)
		elseif b.Enabled then
			showing += 1
		end
	end
	return showing
end

-- How many of `own` rings may show now: what EffectBudget.BEAMS[name] allows, and fewer when other light needs the beams.
function LightShaft.room(name: string, own: { Shaft }): number
	local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
		or VisualDirection.TIERS.Ultra
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local scale = WeatherConfig.particleScale(tier.weather, touch)
	local others = LightShaft.count()
	for _, ring in own do
		if ring.beams[1].Enabled then
			others -= 1
		end
	end
	return math.min(EffectBudget.beams(name, scale), EffectBudget.godRays(others, scale))
end

-- Draws both pictures once, as good as invisible, before the eye: until a beam's picture has been drawn it is a solid
-- slab (as FireballFx.Kit does for its trail).
function LightShaft.warm()
	local host = LightShaft.host("LightShaftWarm", workspace)
	for i, texture in { STRIP, RING } do
		local from, to = point(host), point(host)
		from.Position, to.Position = Vector3.new(-0.5, i, 0), Vector3.new(0.5, i, 0)
		local b = beam(from, to, texture, Color3.new(1, 1, 1), 0)
		b.Transparency, b.Enabled = NumberSequence.new(0.98), true
	end
	local drawing = RunService.PreRender:Connect(function()
		host.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0, -1.5, -6)
	end)
	task.delay(WARM_SECONDS, function()
		drawing:Disconnect()
		host:Destroy()
	end)
end

return LightShaft
