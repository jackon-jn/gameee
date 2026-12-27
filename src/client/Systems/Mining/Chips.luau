--!strict
-- Pooled chips of stone or wood thrown by a blow on a node, and the chunks a broken rock falls into
-- (docs/MVP-SPEC.md "Gathering").
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Chips = {}

local CHUNKS = 12 -- the most alive at once
local FALL, ROLL, FADE = 0.45, 0.6, 0.4 -- seconds: under 1.5 together
local POOL = 40
local FLY = 0.45

local pool: { Part } = {}
local nextChip = 0
local rng = Random.new()
local chunks: { Part } = {}
local turn: { number } = {} -- which break each chunk belongs to
local nextChunk = 0

local function loose(): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Parent = workspace
	return part
end

local function take(): Part
	nextChip = nextChip % POOL + 1
	local old: Part? = pool[nextChip]
	if old then
		return old
	end
	local chip = loose()
	pool[nextChip] = chip
	return chip
end

function Chips.burst(at: Vector3, color: Color3, material: Enum.Material, count: number)
	for _ = 1, count do
		local chip = take()
		local size = rng:NextNumber(0.2, 0.55)
		chip.Size = Vector3.new(size, size * 0.6, size)
		chip.Color = color
		chip.Material = material
		chip.CFrame = CFrame.new(at)
		local away = Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(-3, 1), rng:NextNumber(-4, 4))
		local spin = CFrame.Angles(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), 0)
		TweenService:Create(chip, TweenInfo.new(FLY, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(at + away) * spin,
		}):Play()
		chip.Transparency = 0
		TweenService:Create(
			chip,
			TweenInfo.new(0.2, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, FLY),
			{ Transparency = 1 }
		):Play()
	end
end

local function move(part: Part, seconds: number, ease: Enum.EasingDirection, goal: { [string]: any })
	TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, ease), goal):Play()
end

-- A rock breaks: 4 to 6 pieces of its own colour drop to its foot, roll and fade. None on Performance.
function Chips.shatter(from: Vector3, foot: number, color: Color3, material: Enum.Material)
	if Players.LocalPlayer:GetAttribute("QualityTier") == "Performance" then
		return
	end
	local count = rng:NextInteger(4, 6)
	for i = 1, count do
		nextChunk = nextChunk % CHUNKS + 1
		local slot = nextChunk
		local part = chunks[slot] or loose()
		chunks[slot] = part
		turn[slot] = (turn[slot] or 0) + 1
		local mine = turn[slot]
		local size = rng:NextNumber(0.8, 1.6)
		part.Size = Vector3.new(size, size * rng:NextNumber(0.6, 0.9), size * rng:NextNumber(0.7, 1.1))
		part.Color, part.Material = color, material
		move(part, 0, Enum.EasingDirection.Out, { Transparency = 0 }) -- also ends the slot's last fade
		part.CFrame = CFrame.new(from)
		local angle = (i + rng:NextNumber(-0.3, 0.3)) / count * math.pi * 2
		local away = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local land = Vector3.new(from.X, foot + part.Size.Y / 2, from.Z) + away * rng:NextNumber(1.5, 3)
		local spin = CFrame.Angles(0, -angle, 0)
		move(part, FALL, Enum.EasingDirection.In, { CFrame = CFrame.new(land) * spin })
		task.delay(FALL, function()
			if turn[slot] == mine then
				local rest = CFrame.new(land + away * rng:NextNumber(0.6, 1.6)) * spin * CFrame.Angles(0, 0, -2.5)
				move(part, ROLL, Enum.EasingDirection.Out, { CFrame = rest })
			end
		end)
		task.delay(FALL + ROLL, function()
			if turn[slot] == mine then
				move(part, FADE, Enum.EasingDirection.In, { Transparency = 1 })
			end
		end)
	end
end

return Chips
