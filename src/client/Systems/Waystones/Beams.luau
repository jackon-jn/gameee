--!strict
-- How the waystones answer the player. From afar: a soft shaft of light over the nearest stones not found yet (the
-- server's WaystonesUnlocked attribute lists the found ones), fading out as the player walks up. Beside a stone, found
-- or not: a flat ring that turns round its foot, and a few motes of gold dust. The hub's own stone has neither.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local DepthConfig = require(ReplicatedStorage.Shared.DepthConfig)
local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local GlowConfig = require(ReplicatedStorage.Shared.GlowConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local LightShaft = require(script.Parent.Parent.Parent.LightShaft)
local Theme = require(script.Parent.Parent.Parent.Theme)

local LOOK = GlowConfig.WAYSTONE_BEAM
local HEIGHT, DEEP_HEIGHT = 700, 140 -- studs; the second under the ground, below the cavern's roof
local STEP = 0.2 -- seconds between updates
local SHAFT_FADE = 1 -- seconds a shaft takes to come or go when another stone is nearer
local NEAR = 30 -- studs from the eye to the stone beside the player
local RING_RADIUS = 4
local RING_DROP = Vector3.new(0, -6.2, 0) -- from the tagged part to just over the base
local RING_LIGHT, RING_FADE = 0.5, 0.4
local TURN_SECONDS = 18 -- once round: 20 degrees a second
local MOTE_LIFE = EffectBudget.LIFE.StoneMotes

type Far = { host: Part, shaft: LightShaft.Shaft }
type Row = { stone: BasePart, far: Far, away: number, light: number }

local player = Players.LocalPlayer
local shafts: { [BasePart]: Far } = {}

local Beams = {}

Beams.TIP = Vector3.new(0, 13, 0) -- from the tagged part to the stone's crystal

local function buildMotes(host: Part): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/glow.png"
	e.Color = ColorSequence.new(Theme.GOLD)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Top
	e.Lifetime = NumberRange.new(MOTE_LIFE * 0.6, MOTE_LIFE)
	e.Speed = NumberRange.new(0.6, 1.6)
	e.SpreadAngle = Vector2.new(20, 20)
	e.Size = NumberSequence.new(0.4, 0.1)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission = 0.6
	e.Enabled = false
	e.Parent = host
	return e
end

-- The ids of the stones found, or nil while the save is still loading (then no shaft shows).
local function foundSet(): { [string]: boolean }?
	local list = player:GetAttribute("WaystonesUnlocked")
	if type(list) ~= "string" then
		return nil
	end
	local set: { [string]: boolean } = {}
	for id in string.gmatch(list, "[^,]+") do
		set[id] = true
	end
	return set
end

local function farOf(stone: BasePart): Far
	local far = shafts[stone]
	if not far then
		local host = LightShaft.host("WaystoneShaft", workspace)
		far = { host = host, shaft = LightShaft.shaft(host, LOOK.color, 0.5) }
		shafts[stone] = far
	end
	return far
end

-- Shows the `most` nearest shafts. One that loses its place fades out before the next one comes, so there are never more;
-- when something else needs the beams, those out of place go at once.
local function showFar(rows: { Row }, showing: number, most: number)
	table.sort(rows, function(a, b)
		return a.away < b.away
	end)
	local cut = showing > most
	for i, row in rows do
		local shaft = row.far.shaft
		local shown = shaft.shown
		local want = if i <= most and (shown > 0 or showing < most) then row.light else 0
		if want > 0 and shown == 0 then
			showing += 1
		end
		if want > 0 or shown > 0 then
			local from = row.stone.Position + Beams.TIP
			local height = if from.Y < DepthConfig.UNDERGROUND_Y then DEEP_HEIGHT else HEIGHT
			local width = math.max(LOOK.width, row.away * LOOK.widthPerStud)
			LightShaft.place(shaft, from, from + Vector3.new(0, height, 0), width, width / 2)
			local step = if cut and want == 0 then 1 else STEP / SHAFT_FADE * (1 - LOOK.farTransparency)
			LightShaft.show(shaft, math.clamp(want, shown - step, shown + step))
		end
	end
end

function Beams.start()
	local host = LightShaft.host("WaystoneRing", workspace)
	host.Size = Vector3.new(8, 10, 8) -- the motes rise from all of it
	local ring = LightShaft.ring(host, Theme.GOLD, 0.5)
	LightShaft.placeRing(ring, RING_DROP, RING_RADIUS, Vector3.yAxis)
	local motes = buildMotes(host)
	local turning = TweenService:Create(
		host,
		TweenInfo.new(TURN_SECONDS, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1),
		{ Orientation = Vector3.new(0, 360, 0) }
	)
	local ringOn, turningNow = false, false

	local function refresh()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local under = eye.Y < DepthConfig.UNDERGROUND_Y
		local found = foundSet()
		for stone, far in shafts do
			if not stone.Parent or not found or found[stone:GetAttribute("WaystoneId") :: string] then
				far.host:Destroy()
				shafts[stone] = nil
			end
		end

		local rows: { Row } = {}
		local beside: BasePart? = nil
		local least = NEAR
		for _, stone in CollectionService:GetTagged("Waystone") do
			if stone:IsA("BasePart") and stone:GetAttribute("Hub") ~= true then
				local away = (stone.Position - eye).Magnitude
				if away < least then
					beside, least = stone, away
				end
				if found and not found[stone:GetAttribute("WaystoneId") :: string] then
					local seen = math.clamp((away - LOOK.fadeTo) / (LOOK.fadeFrom - LOOK.fadeTo), 0, 1)
					if (stone.Position.Y < DepthConfig.UNDERGROUND_Y) ~= under then
						seen = 0 -- the ground lies between
					end
					table.insert(rows, {
						stone = stone,
						far = farOf(stone),
						away = if seen > 0 then away else math.huge, -- an unseen one takes no other's place
						light = seen * (1 - LOOK.farTransparency),
					})
				end
			end
		end

		local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string] or VisualDirection.TIERS.Ultra
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local scale = WeatherConfig.particleScale(tier.weather, touch)
		local showing = 0
		for _, far in shafts do
			showing += if far.shaft.shown > 0 then 1 else 0
		end
		local others = LightShaft.count() - 2 * showing - (if ring.shown > 0 then 1 else 0)
		local ringNow, most = EffectBudget.waystones(beside ~= nil, others, scale)
		showFar(rows, showing, most)

		if beside then
			host.Position = beside.Position
		end
		motes.Rate = EffectBudget.rate("StoneMotes", scale)
		motes.Enabled = beside ~= nil and motes.Rate > 0
		if ringNow ~= ringOn then
			ringOn = ringNow
			LightShaft.fade(ring, if ringOn then RING_LIGHT else 0, RING_FADE)
		end
		local turn = ringOn and not GuiService.ReducedMotionEnabled -- the player may switch it while standing here
		if turn ~= turningNow then
			turningNow = turn
			if turn then
				turning:Play()
			else
				turning:Pause()
			end
		end
	end

	task.spawn(function()
		while true do
			refresh()
			task.wait(STEP)
		end
	end)
end

return Beams
