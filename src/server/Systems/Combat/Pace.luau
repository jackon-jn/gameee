--!strict
-- Slows and speeds anyone up. Each effect sets its own named share of a model's speed; their product goes to the Humanoid
-- attribute `SpeedShare` (rule: MovementConfig.combineShares). Players: HubSafeZone and the client Movement multiply by
-- it. Everyone else: WalkSpeed is set here from the `OwnSpeed` attribute, kept while any share is set. Bosses that move
-- without WalkSpeed read `SpeedShare` themselves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)

local Pace = {}

local held: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

local function walk(humanoid: Humanoid, share: number?)
	local own = humanoid:GetAttribute("OwnSpeed")
	if type(own) ~= "number" then
		own = humanoid.WalkSpeed
		humanoid:SetAttribute("OwnSpeed", own)
	end
	humanoid.WalkSpeed = (own :: number) * (share or 1)
	if not share then
		humanoid:SetAttribute("OwnSpeed", nil)
	end
end

-- Sets the share named `key` (0 = rooted, 1 = normal, 1.5 = half as fast again); nil takes it away.
function Pace.set(model: Model, key: string, share: number?)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local shares: { [string]: number } = held[model] or {}
	if not humanoid or shares[key] == share then
		return
	end
	shares[key] = share :: any -- nil removes it
	local product: number? = nil
	if next(shares) then
		held[model] = shares
		product = MovementConfig.combineShares(shares)
	else
		held[model] = nil
	end
	humanoid:SetAttribute("SpeedShare", product)
	if not Players:GetPlayerFromCharacter(model) then
		walk(humanoid, product)
	end
end

return Pace
