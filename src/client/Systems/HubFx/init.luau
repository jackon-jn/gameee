--!strict
-- Hub ambience on the client: Hover props bob and spin, Pulse parts breathe in transparency and hold their brightest
-- while this player stands beside them. Look only, no remotes.
-- Tags and attributes are set by tools/world/gazebo_retheme.luau (docs/MVP-SPEC.md, Spawn hub).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local HubFx = {}

local RANGE = 220 -- studs from the camera (a Hover prop can set its own `HoverRange`); the Book floats ~58 studs up, pads sit 42 out
local BESIDE, NEARBY = 6, 16 -- studs from the player at which a Pulse part answers in full, and from which it starts to
local TAU = 2 * math.pi

type Hover = { base: CFrame, amp: number, period: number, spin: number, phase: number, range: number }
type Pulse = { low: number, high: number, period: number, phase: number }

local hovers: { [PVInstance]: Hover } = {}
local pulses: { [BasePart]: Pulse } = {}

local function number(inst: Instance, name: string, default: number): number
	local value = inst:GetAttribute(name)
	return if type(value) == "number" then value else default
end

-- Read on every add: a streamed-in copy starts from the server's resting CFrame.
local function addHover(inst: Instance)
	if inst:IsA("PVInstance") then
		hovers[inst] = {
			base = inst:GetPivot(),
			amp = number(inst, "HoverAmp", 0),
			period = math.max(number(inst, "HoverPeriod", 4), 0.1),
			spin = number(inst, "Spin", 0),
			range = number(inst, "HoverRange", RANGE),
			phase = math.random() * TAU,
		}
	end
end

local function addPulse(inst: Instance)
	if inst:IsA("BasePart") then
		pulses[inst] = {
			low = number(inst, "PulseLow", inst.Transparency),
			high = number(inst, "PulseHigh", inst.Transparency),
			period = math.max(number(inst, "PulsePeriod", 2), 0.1),
			phase = 0, -- every pad breathes together
		}
	end
end

local function watch(tag: string, add: (Instance) -> (), list: { [any]: any })
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		list[inst] = nil
	end)
end

function HubFx.start()
	watch("Hover", addHover, hovers)
	watch("Pulse", addPulse, pulses)

	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		local t = os.clock()
		for inst, h in hovers do
			if (h.base.Position - eye).Magnitude <= h.range then
				local y = h.amp * math.sin(t * TAU / h.period + h.phase)
				inst:PivotTo(h.base * CFrame.Angles(0, math.rad(h.spin * t), 0) + Vector3.new(0, y, 0))
			end
		end
		for part, p in pulses do
			if (part.Position - eye).Magnitude <= RANGE then
				local k = 0.5 + 0.5 * math.sin(t * TAU / p.period + p.phase)
				if root then
					local away = (part.Position - root.Position).Magnitude
					k *= math.clamp((away - BESIDE) / (NEARBY - BESIDE), 0, 1)
				end
				part.Transparency = p.low + (p.high - p.low) * k
			end
		end
	end)
end

return HubFx
