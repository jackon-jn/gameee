--!strict
-- Limb injuries (docs/MVP-SPEC.md "Limb injuries"): holds each player's four limbs, breaks them when a boss system
-- reports a hit, and heals them (splint, hub, respawn). Rules and numbers: Shared.Limbs. A client can only ask to use a
-- splint. State goes out as character attributes; the character attribute LimbTreating names the limb being splinted.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local HubSafeZone = require(script.Parent.HubSafeZone)

local STEP = 0.25 -- seconds between recovery steps

type LimbState = { health: number, status: Limbs.Status, lastHit: number, healAt: number }
type Body = { character: Model, limbs: { [Limbs.Limb]: LimbState }, treating: boolean, hubTime: number }

local bodies: { [Player]: Body } = {}

local System = {}

local function living(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return character, hum, root
	end
	return nil, nil, nil
end

-- The state of the player's current character; a new character starts unhurt.
local function bodyOf(player: Player, character: Model): Body
	local known = bodies[player]
	if known and known.character == character then
		return known
	end
	local limbs: { [Limbs.Limb]: LimbState } = {}
	for _, limb: Limbs.Limb in Limbs.ORDER do
		limbs[limb] = { health = Limbs.HEALTH, status = "Normal", lastHit = 0, healAt = 0 }
	end
	local body: Body = { character = character, limbs = limbs, treating = false, hubTime = 0 }
	bodies[player] = body
	return body
end

-- The hand lets go of the weapon and cannot take one for REDRAW_TIME.
local function disarm(character: Model, hum: Humanoid)
	hum:UnequipTools()
	local link = character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			task.defer(hum.UnequipTools, hum) -- a Tool cannot be moved while it is being parented
		end
	end)
	task.delay(Limbs.REDRAW_TIME, link.Disconnect, link)
end

local function set(player: Player, body: Body, limb: Limbs.Limb, health: number, status: Limbs.Status, source: string?)
	local state = body.limbs[limb]
	state.health = health
	if state.status == status then
		return
	end
	state.status = status
	body.character:SetAttribute(Limbs.attribute(limb), if status == "Normal" then nil else status)
	Net.fire("Limbs.Sync", player, limb, status, source or "")
	if status == "Broken" and limb == "RightArm" then
		local hum = body.character:FindFirstChildOfClass("Humanoid")
		if hum then
			disarm(body.character, hum)
		end
	end
end

-- Called by the system that just dealt `damage` HP; `from` is where the blow came from. Unlisted sources never injure.
function System.hit(player: Player, damage: number, source: string, from: Vector3, partName: string?)
	local spec = Limbs.SOURCES[source]
	local character, _, root = living(player)
	if not spec or not character or not root or character:FindFirstChildOfClass("ForceField") then
		return
	end
	local body = bodyOf(player, character)
	local limb: Limbs.Limb = Limbs.pick(spec.group, root.CFrame, from, partName)
	local state = body.limbs[limb]
	state.lastHit = os.clock()
	local health: number, status: Limbs.Status = Limbs.damage(state.health, state.status, spec.damage or damage)
	set(player, body, limb, health, status, source)
end

function System.breakLimb(player: Player, limb: Limbs.Limb, source: string?)
	local character = living(player)
	if character then
		local body = bodyOf(player, character)
		body.limbs[limb].lastHit = os.clock()
		set(player, body, limb, 0, "Broken", source)
	end
end

function System.healLimb(player: Player, limb: Limbs.Limb)
	local character = living(player)
	if character then
		set(player, bodyOf(player, character), limb, Limbs.HEALTH, "Normal")
	end
end

local function splints(player: Player): number
	local n = player:GetAttribute("Splints")
	return if type(n) == "number" then n else 0
end

local function treat(player: Player, limb: Limbs.Limb)
	local character, hum, root = living(player)
	if not character or not hum or not root or splints(player) <= 0 then
		return
	end
	local body = bodyOf(player, character)
	local state = body.limbs[limb]
	if body.treating or state.status ~= "Broken" then
		return
	end
	body.treating = true
	character:SetAttribute("LimbTreating", limb)
	local start, health, waited = root.Position, hum.Health, 0
	local done = true
	while waited < Limbs.TREAT_TIME do
		waited += task.wait()
		if
			player.Character ~= character
			or hum.Health <= 0
			or hum.Health < health
			or state.status ~= "Broken" -- the hub or a system healed it meanwhile
			or (root.Position - start).Magnitude > Limbs.TREAT_MOVE
		then
			done = false
			break
		end
		health = hum.Health
	end
	body.treating = false
	character:SetAttribute("LimbTreating", nil)
	if done and player.Parent then
		player:SetAttribute("Splints", splints(player) - 1)
		state.healAt = os.clock() + Limbs.SPLINT_TIME
		set(player, body, limb, Limbs.HEALTH, "Splinted")
	end
end

-- Recovery of one player: the hub heals everything after HUB_HEAL_TIME, a splint after SPLINT_TIME, a bruise by itself.
local function step(player: Player, dt: number)
	local character, _, root = living(player)
	local body = bodies[player]
	if not character or not root or not body or body.character ~= character then
		return
	end
	local now = os.clock()
	body.hubTime = if HubSafeZone.inHub(root.Position) then body.hubTime + dt else 0
	for limb: Limbs.Limb, state in body.limbs do
		if state.health == Limbs.HEALTH and state.status == "Normal" then
			continue
		elseif body.hubTime >= Limbs.HUB_HEAL_TIME or (state.status == "Splinted" and now >= state.healAt) then
			set(player, body, limb, Limbs.HEALTH, "Normal")
		elseif state.status ~= "Broken" and now - state.lastHit >= Limbs.RECOVER_DELAY then
			local health = math.min(Limbs.HEALTH, state.health + Limbs.RECOVER_RATE * dt)
			set(player, body, limb, health, if state.status == "Splinted" then "Splinted" else Limbs.stage(health))
		end
	end
	if body.hubTime >= Limbs.HUB_HEAL_TIME then
		body.hubTime = 0
	end
end

function System.start()
	Net.declare("Limbs.Sync")
	Net.on("Limbs.Treat", {
		perSecond = 4,
		check = function(_, limb)
			return type(limb) == "string" and table.find(Limbs.ORDER, limb :: any) ~= nil
		end,
	}, treat)

	local function join(player: Player)
		player:SetAttribute("Splints", Limbs.STARTER_SPLINTS)
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		bodies[player] = nil
	end)

	-- Studio only: setting the workspace attribute DebugBreakLimb to a limb name breaks it for every player (playtests).
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("DebugBreakLimb"):Connect(function()
			local limb = workspace:GetAttribute("DebugBreakLimb")
			if table.find(Limbs.ORDER, limb :: any) then
				for _, player in Players:GetPlayers() do
					System.breakLimb(player, limb :: any)
				end
			end
		end)
	end

	while true do
		local dt = task.wait(STEP)
		for _, player in Players:GetPlayers() do
			step(player, dt)
		end
	end
end

return System
