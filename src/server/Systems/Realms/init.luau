--!strict
-- Keeps a visitor to the sky isles alive on the way home. The client slows the fall (client system Realms), but the fall
-- damage counts the fastest moment of the whole fall. So a character in a lift or up at the isles gets an unseen
-- ForceField until it has come to rest below. Where that holds is shared/Realms.wards.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Realms)

local EVERY = 0.25
local REST_SPEED = -20 -- falling faster than this is still falling
local REST_SECONDS = 1 -- after the landing, so the fall damage has been and gone
local LONGEST = 60 -- since the character was last at the isles or in a lift, whatever it claims to be doing

type Ward = { shield: ForceField, last: number, rest: number }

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
			wards[character] = { shield = shield, last = now, rest = 0 }
		else
			ward.last, ward.rest = now, 0
		end
		return
	end
	if not ward then
		return
	end
	local resting = root.Position.Y < Config.WARD_ENDS and root.AssemblyLinearVelocity.Y > REST_SPEED
	ward.rest = if resting then ward.rest + EVERY else 0
	if ward.rest >= REST_SECONDS or now - ward.last > LONGEST then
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
