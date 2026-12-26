--!strict
-- Tells every client that a player dashed out of a blow at the last moment (rule: Shared.JustDodge): the character
-- attribute `Dodge` goes up by one and ImpactFrames draws a picture for it. SkillTree/Effects adds to the same count when
-- a dodge rune softens a blow. Nothing else may hang on the count, no reward, resource or change of damage: a body's
-- position and speed come from its player's own client, so a cheater can fake a dodge, and that picture is all it gains.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rule = require(ReplicatedStorage.Shared.JustDodge)

local LATE = 0.5 -- seconds past its time after which a blow that was never judged counts as lost

local JustDodge = {}

-- A character the blow could have hit.
local function exposed(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		character
		and humanoid
		and humanoid.Health > 0
		and root
		and root:IsA("BasePart")
		and not root.Anchored
		and not player:GetAttribute("Travelling")
		and not character:FindFirstChildOfClass("ForceField")
	then
		return character, humanoid, root
	end
	return nil, nil, nil
end

-- Speed along the ground by the player's own feet: 0 while carried, thrown or held.
local function ownSpeed(player: Player, character: Model, humanoid: Humanoid, root: BasePart): number
	if
		humanoid.PlatformStand
		or root:FindFirstChild("Shove") -- Combat.Shove and Cast.push move a body as fast as a dash
		or root:FindFirstChild("AbilityPush")
		or character:GetAttribute("Stunned")
		or player:GetAttribute("Riding")
		or player:GetAttribute("Surfing") ~= nil
	then
		return 0
	end
	return (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
end

-- Call it as a blow's windup starts, with the windup's seconds and the blow's own zone test; call what it returns as the
-- blow lands. A lost blow is simply never judged. Only the end of the windup is sampled, and only bodies that stood in
-- the zone.
function JustDodge.watch(windup: number, inside: (Vector3) -> boolean): () -> ()
	local tracks: { [Model]: { Rule.Sample } } = {}
	local function sample(now: number)
		for _, player in Players:GetPlayers() do
			local character, humanoid, root = exposed(player)
			if character and humanoid and root and (tracks[character] or inside(root.Position)) then
				local track = tracks[character] or {}
				tracks[character] = track
				local speed = ownSpeed(player, character, humanoid, root)
				table.insert(track, { at = now, position = root.Position, speed = speed })
			end
		end
	end

	local judged = false
	local lost = os.clock() + windup + LATE
	task.delay(windup - Rule.WINDOW - Rule.STEP, function()
		while not judged and os.clock() < lost do
			sample(os.clock())
			task.wait(Rule.STEP)
		end
	end)
	return function()
		judged = true
		local now = os.clock()
		sample(now)
		for character, track in tracks do
			if Rule.dodged(track, now, inside) then
				character:SetAttribute("Dodge", (tonumber(character:GetAttribute("Dodge")) or 0) + 1)
			end
		end
	end
end

return JustDodge
