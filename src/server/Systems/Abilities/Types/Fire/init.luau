--!strict
-- Fire: the 17 abilities (Far, Near) and what a weapon does while Fire is in it.
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local Far = require(script.Far)
local Kit = require(script.Kit)
local Near = require(script.Near)
local Status = require(script.Parent.Parent.Status)

local Fire: { [string]: (c: Cast.Cast) -> () } = {}
for _, half in { Far, Near } do
	for name, run in half do
		Fire[name] = run
	end
end

-- The weapon burns ------------------------------------------------------------------------------------------------

-- How strong the fire in this character's weapon is (1 to 1.5), nil without fire.
local function fireIn(character: Model): number?
	local player = Players:GetPlayerFromCharacter(character)
	if not player or player:GetAttribute("Element") ~= "Fire" or character:GetAttribute("Shaving") then
		return nil -- Close Shave plants embers with it instead
	end
	return 0.75 + 0.25 * ((player:GetAttribute("ElementPower") :: number?) or 1)
end

Kit.on(Kit.hurts, function(attacker, target, _, kind)
	if kind == "weapon" and attacker and fireIn(attacker) then
		Status.add(target, "Fire", attacker)
	end
end)

Kit.on(Kit.swings, function(character: Model, ranged: boolean)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local power = fireIn(character)
	if power and root and not ranged then
		local look = root.CFrame.LookVector
		local c = Cast.new(character, "Up in Flames", root.Position + look * 20)
		c:tell("sweep", { at = root.Position, dir = look, radius = 8 * power, arc = 100, step = 1, heat = 0 })
	end
end)

return Fire
