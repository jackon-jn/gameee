--!strict
-- Lava (server): a living character whose feet are inside a part tagged `Lava` loses Lava.DAMAGE_SHARE of its
-- MaxHealth a second and is told to hop (Lava.Bounce). The zones are invisible parts laid over molten surfaces by
-- tools/world/MapBuilder/WorldLava.luau. Clients send nothing.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.Lava)

local Lava = {}

local lastBounce: { [Player]: number } = {}

-- The character's feet and humanoid, or nil while it has no living humanoid and root.
local function feet(character: Model): (Vector3?, Humanoid?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil
	end
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	return root.Position - Vector3.new(0, legs + root.Size.Y / 2, 0), humanoid
end

local function inLava(point: Vector3): boolean
	for _, zone in CollectionService:GetTagged("Lava") do
		if zone:IsA("Part") and Rules.inside(zone.CFrame, zone.Size, zone.Shape == Enum.PartType.Cylinder, point) then
			return true
		end
	end
	return false
end

function Lava.start()
	Net.declare("Lava.Bounce")
	Players.PlayerRemoving:Connect(function(player)
		lastBounce[player] = nil
	end)
	local last = os.clock()
	while true do
		task.wait(Rules.TICK)
		local now = os.clock()
		local dt = math.min(now - last, Rules.TICK * 2) -- a server hitch never lands as one big burn
		last = now
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if not character then
				continue
			end
			local point, humanoid = feet(character)
			if point and humanoid and inLava(point) then
				humanoid:TakeDamage(humanoid.MaxHealth * Rules.DAMAGE_SHARE * dt)
				if now - (lastBounce[player] or -math.huge) >= Rules.BOUNCE_GAP then
					lastBounce[player] = now
					Net.fire("Lava.Bounce", player, Rules.BOUNCE_SPEED)
				end
			end
		end
	end
end

return Lava
