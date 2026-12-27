--!strict
-- An omen in the sky over a boss's ground: thin rings of light that touch and turn against each other, in the boss's
-- colour. Faint and slow while the boss lurks and could wake, bright once it is awake; it closes when the boss falls or
-- the player leaves. One circle at a time: the nearest boss's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local LightShaft = require(script.Parent.Parent.Parent.LightShaft)

local HEIGHT = 160 -- studs over the ground
-- Each ring touches the next one: radius, how far off the middle, which way it turns.
local RINGS = {
	{ radius = 90, off = 0, way = 1 },
	{ radius = 60, off = 30, way = -1 },
	{ radius = 30, off = -60, way = 1 },
}
local RANGE, EDGE = 600, 120 -- studs: gone at RANGE (a boss farther away may not have streamed in), full EDGE nearer
local LURKING, AWAKE = 0.25, 0.9 -- how strong it shows
local SLOW, FAST = 3, 9 -- degrees a second
local EMISSION = 0.6
local EVERY, FADE = 0.25, 1.5 -- seconds

type Circle = {
	boss: Model,
	turn: number, -- degrees a second
	rings: { LightShaft.Shaft },
	lights: { number }, -- what each ring fades to
	close: () -> (),
}

local player = Players.LocalPlayer
local grounds: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any

local SkyCircle = {}

-- The middle of the boss's ground: its home, or for a world event the spot where it was first seen.
local function groundOf(model: Model): Vector3
	local known = grounds[model]
	if known then
		return known
	end
	local at = model:GetPivot().Position
	for _, entry in WorldLayout.MINIBOSSES do
		if entry.id == model:GetAttribute("BossId") and not model:GetAttribute("WorldEvent") then
			at = Vector3.new(entry.home.X, at.Y, entry.home.Y)
		end
	end
	grounds[model] = at
	return at
end

-- As the server decides it (RoamingMiniBoss): a night-only boss sleeps through the day, but not through an eclipse.
local function couldWake(spec: Bosses.Mini): boolean
	if not spec.nightOnly or workspace:GetAttribute("EclipseEndsAt") then
		return true
	end
	local start = workspace:GetAttribute("CycleStart")
	if type(start) ~= "number" then
		return false
	end
	local _, night = WorldClock.phaseAt(workspace:GetServerTimeNow() - start)
	return night
end

-- How many of `rings` may show: fewer when other light needs the beams.
local function room(rings: { LightShaft.Shaft }): number
	local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string] or VisualDirection.TIERS.Ultra
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local scale = WeatherConfig.particleScale(tier.weather, touch)
	local others = LightShaft.count()
	for _, ring in rings do
		if ring.beams[1].Enabled then
			others -= 1
		end
	end
	return math.min(EffectBudget.beams("SkyCircle", scale), EffectBudget.godRays(others, scale))
end

local function open(boss: Model, at: Vector3, color: Color3): Circle
	local hosts: { Part }, rings: { LightShaft.Shaft } = {}, {}
	local middle = CFrame.new(at + Vector3.new(0, HEIGHT, 0))
	for i, spec in RINGS do
		hosts[i] = LightShaft.host("SkyCircle")
		hosts[i].CFrame = middle
		rings[i] = LightShaft.ring(hosts[i], color, EMISSION)
		LightShaft.placeRing(rings[i], Vector3.new(spec.off, 0, 0), spec.radius, Vector3.yAxis)
	end
	local circle: Circle
	local angle = 0
	local turning = RunService.Heartbeat:Connect(function(dt)
		angle += math.rad(circle.turn) * dt
		for i, host in hosts do
			host.CFrame = middle * CFrame.Angles(0, angle * RINGS[i].way, 0)
		end
	end)
	circle = {
		boss = boss,
		turn = SLOW,
		rings = rings,
		lights = { 0, 0, 0 },
		close = function()
			for _, ring in rings do
				LightShaft.fade(ring, 0, FADE)
			end
			task.delay(FADE + 0.1, function()
				turning:Disconnect()
				for _, host in hosts do
					host:Destroy()
				end
			end)
		end,
	}
	return circle
end

-- `bosses`: every boss model this client knows of. Does not return.
function SkyCircle.watch(bosses: { [Model]: number }, alive: (Model) -> boolean)
	local circle: Circle? = nil
	while true do
		task.wait(EVERY)
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local boss: Model?, near, awake = nil, RANGE, false
		for model in bosses do
			local spec = Bosses.MINI[model:GetAttribute("BossId") :: string]
			if spec and model:IsDescendantOf(workspace) and alive(model) then
				local up = model:GetAttribute("Awake") ~= false
				local far = (groundOf(model) - eye).Magnitude
				if far < near and (up or couldWake(spec)) then
					boss, near, awake = model, far, up
				end
			end
		end
		if circle and circle.boss ~= boss then
			circle.close()
			circle = nil
		end
		if boss then
			local shown = circle
				or open(boss, groundOf(boss), Bosses.MINI[boss:GetAttribute("BossId") :: string].accent)
			circle = shown
			shown.turn = if awake then FAST else SLOW
			local light = (if awake then AWAKE else LURKING) * math.min(1, (RANGE - near) / EDGE)
			local most = room(shown.rings)
			for i, ring in shown.rings do
				local want = if i <= most then math.round(light * 50) / 50 else 0
				if want ~= shown.lights[i] then
					shown.lights[i] = want
					LightShaft.fade(ring, want, FADE)
				end
			end
		end
	end
end

return SkyCircle
