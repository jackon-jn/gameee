--!strict
-- Pooled chips of stone or wood thrown by a blow on a node (docs/MVP-SPEC.md "Gathering").
local TweenService = game:GetService("TweenService")

local Chips = {}

local POOL = 40
local FLY = 0.45

local pool: { Part } = {}
local nextChip = 0
local rng = Random.new()

local function take(): Part
	nextChip = nextChip % POOL + 1
	local old: Part? = pool[nextChip]
	if old then
		return old
	end
	local chip = Instance.new("Part")
	chip.Anchored = true
	chip.CanCollide, chip.CanTouch, chip.CanQuery = false, false, false
	chip.CastShadow = false
	chip.Parent = workspace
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

return Chips
