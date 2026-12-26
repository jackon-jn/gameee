--!strict
-- Knows which players dash (rule: Shared.JustDodge), for itself and for the dodge runes of SkillTree/Effects. And it tells
-- every client that a player dashed out of a blow at the last moment: the character attribute `Dodge` goes up by one and
-- ImpactFrames draws a picture for it. SkillTree/Effects adds to the same count when a dodge rune softens a blow. Nothing
-- else may hang on the count, no reward, resource or change of damage: a body's position and speed come from its player's
-- own client, so a cheater can fake a dodge, and that picture is all it gains.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Rule = require(ReplicatedStorage.Shared.JustDodge)

local LATE = 0.5 -- seconds past its time after which a blow that was never judged counts as lost
local GROUND = Vector3.new(1, 0, 1)

local JustDodge = {}

type Body = Rule.Body & { dashed: number } -- os.clock() of the last frame of a dash
local bodies: { [Player]: Body } = {}
local onDash: { (Player) -> () } = {}

-- Calls `listener` in the first frame of every dash.
function JustDodge.onDash(listener: (Player) -> ())
	table.insert(onDash, listener)
end

-- The os.clock() of the player's last frame seen dashing.
function JustDodge.dashed(player: Player): number
	local body = bodies[player]
	return if body then body.dashed else -math.huge
end

-- A character the blow could have hit.
local function exposed(player: Player): (Model?, BasePart?)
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
		return character, root
	end
	return nil, nil
end

-- The speed along the ground of the fastest push on a body: Cast.push hangs an `AbilityPush` on the root, Combat.Shove a
-- `Shove` with the mover in it.
local function pushOf(root: BasePart): number
	local fastest = 0
	for _, child in root:GetChildren() do
		if child.Name == "AbilityPush" and child:IsA("LinearVelocity") then
			fastest = math.max(fastest, (child.VectorVelocity * GROUND).Magnitude)
		elseif child.Name == "Shove" then
			local mover = child:FindFirstChildOfClass("LinearVelocity")
			fastest = math.max(fastest, if mover then mover.PlaneVelocity.Magnitude else 0)
		end
	end
	return fastest
end

-- A dash is the client's own move, so the server knows one by its speed. Being carried or thrown is no dash.
function JustDodge.start()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not character or not humanoid or not root or not root:IsA("BasePart") then
				continue
			end
			local body: Body = bodies[player] or { pushed = -math.huge, dashed = -math.huge }
			bodies[player] = body
			local was = body.run
			local held = humanoid.PlatformStand
				or character:GetAttribute("Stunned") ~= nil
				or player:GetAttribute("Riding") ~= nil
				or player:GetAttribute("Surfing") ~= nil
			local speed = (root.AssemblyLinearVelocity * GROUND).Magnitude
			if Rule.follow(body, now, speed, held, pushOf(root), player:GetNetworkPing()) then
				body.dashed = now
				if not was then
					for _, listener in onDash do
						listener(player)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		bodies[player] = nil
	end)
end

-- Call it as a blow's windup starts, with the windup's seconds and the blow's own zone test; call what it returns as the
-- blow lands. A lost blow is simply never judged. Only the end of the windup is sampled, and only bodies that stood in
-- the zone.
function JustDodge.watch(windup: number, inside: (Vector3) -> boolean): () -> ()
	local tracks: { [Model]: { Rule.Sample } } = {}
	local function sample(now: number)
		for _, player in Players:GetPlayers() do
			local character, root = exposed(player)
			if character and root and (tracks[character] or inside(root.Position)) then
				local track = tracks[character] or {}
				tracks[character] = track
				local body = bodies[player]
				local dashing = body ~= nil and body.run == "dash"
				table.insert(track, { at = now, position = root.Position, dashing = dashing })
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
