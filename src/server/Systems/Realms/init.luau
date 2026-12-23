--!strict
-- Keeps a visitor to the sky isles alive on the way home. The client slows the fall (client system Realms), but the fall
-- damage counts the fastest moment of the whole fall. So a character in a lift or up at the isles gets an unseen
-- ForceField until it has come to rest below. Where that holds is shared/Realms.wards.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Realms)

local EVERY = 0.25
local REST_SECONDS = 2 -- after the landing, so the fall damage has been and gone, and a short lag does not end it

type Ward = { shield: ForceField, last: number, rest: number, low: number }

local Realms = {}
local wards: { [Model]: Ward } = {}

local function step(character: Model, now: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local ward = wards[character]
	if Config.wards(root.Position) then
		if not ward or not ward.shield.Parent then
			local shield = Instance.new("ForceField")
			shield.Name = "SkyfallWard"
			shield.Visible = false
			shield.Parent = character
			wards[character] = { shield = shield, last = now, rest = 0, low = root.Position.Y }
		else
			ward.last, ward.rest, ward.low = now, 0, root.Position.Y
		end
		return
	end
	if not ward then
		return
	end
	local y = root.Position.Y
	ward.rest = if Config.stillFalling(y, ward.low, EVERY) then 0 else ward.rest + EVERY
	ward.low = math.min(ward.low, y)
	if ward.rest >= REST_SECONDS or now - ward.last > Config.WARD_LONGEST then
		ward.shield:Destroy()
		wards[character] = nil
	end
end

function Realms.start()
	while true do
		task.wait(EVERY)
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			if player.Character then
				step(player.Character, now)
			end
		end
		for character in wards do
			if not character.Parent then
				wards[character] = nil
			end
		end
	end
end

return Realms
