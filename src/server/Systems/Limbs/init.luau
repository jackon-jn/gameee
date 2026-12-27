--!strict
-- Limb injuries (docs/MVP-SPEC.md "Limb injuries"): holds each player's four limbs, breaks them when a boss system
-- reports a hit or Falls a hard landing, and heals them (splint, bandage, a teammate, hub, respawn). Rules and numbers: Shared.Limbs. A client
-- can only ask to use a splint or a bandage; HelpPrompt lets others treat you, Apothecary sells the first-aid kit. State goes out as character attributes; the character attribute LimbTreating names the limb being splinted.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local Apothecary = require(script.Apothecary)
local Falls = require(script.Falls)
local HelpPrompt = require(script.HelpPrompt)
local HubSafeZone = require(script.Parent.HubSafeZone)
local Inventory = require(script.Parent.Inventory)
local Journal = require(script.Parent.Journal)
local LimbGear = require(script.Parent.LimbGear)
local Credit = require(script.Parent.WorldEvent.Credit)

local STEP = 0.25 -- seconds between recovery steps

type LimbState = { health: number, status: Limbs.Status, lastHit: number, healAt: number }
type Body = { character: Model, limbs: { [Limbs.Limb]: LimbState }, treating: boolean, hubTime: number }

local bodies: { [Player]: Body } = {}
local starters: { [Player]: number } = {} -- free splints left this session, spent before the ones in the bag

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
	local amount = spec.damage or damage
	if state.status ~= "Broken" then -- gear does not wear out on a limb that is past saving
		amount = LimbGear.absorb(player, limb, amount)
	end
	local health: number, status: Limbs.Status = Limbs.damage(state.health, state.status, amount)
	set(player, body, limb, health, status, source)
end

-- Something from right above or below (a hard landing, a falling rock): neither side is nearer, so the leg that is
-- already worse off takes it.
function System.hurtLeg(player: Player, source: "Fall" | "Rockfall")
	local character, _, root = living(player)
	if character and root then
		local limbs = bodyOf(player, character).limbs
		local left: Limbs.Limb, right: Limbs.Limb = "LeftLeg", "RightLeg"
		local leg = Limbs.landingLeg(limbs[left].health, limbs[right].health)
		System.hit(player, 0, source, root.Position, leg)
	end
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

local function supply(player: Player, item: "Splint" | "Bandage"): number
	local free = if item == "Splint" then starters[player] or 0 else 0
	return free + Inventory.count(player, item)
end

-- Player attributes for the client: how many of each it can use.
local function publish(player: Player)
	player:SetAttribute("Splints", supply(player, "Splint"))
	player:SetAttribute("Bandages", supply(player, "Bandage"))
end

local function spend(player: Player, item: "Splint" | "Bandage"): boolean
	local free = starters[player] or 0
	local ok = true
	if item == "Splint" and free > 0 then
		starters[player] = free - 1
	else
		ok = Inventory.remove(player, item, 1)
	end
	publish(player)
	return ok
end

-- Called by a boss system for each player it pays: first aid, gear from the limbs that were broken on its `model`, and
-- the comeback card for a win on a broken leg.
function System.bossFelled(player: Player, boss: "Golem" | "Warden", model: Model)
	for item, n in Limbs.DROPS[boss] do
		Inventory.add(player, item, n)
	end
	LimbGear.loot(player, model, if boss == "Golem" then "Stone" else "Iron")
	local character = living(player)
	if Limbs.onOneLeg(character) then
		Net.fire("Limbs.Comeback", player)
	end
end

-- `helper` held the prompt on `patient` for TREAT_TIME: their splint heals the worst broken limb at once, else their
-- bandage the worst sprain.
local function help(helper: Player, patient: Player)
	local _, _, from = living(helper)
	local character, _, to = living(patient)
	if helper == patient or not from or not character or not to then
		return
	end
	local limb: Limbs.Limb? = Limbs.nextTreatment(function(l: Limbs.Limb)
		return Limbs.read(character, l)
	end, supply(helper, "Splint"), supply(helper, "Bandage"))
	local item: Limbs.Remedy? = if limb then Limbs.remedy(Limbs.read(character, limb)) else nil
	if not limb or not item then
		return
	end
	-- twice the range: the helper may drift, and the server sees both a little late
	if (from.Position - to.Position).Magnitude > Limbs.HELP_RANGE * 2 or not spend(helper, item) then
		return
	end
	-- in a boss fight it earns a reward (docs/MVP-SPEC.md "Boss credit"), for the limb health it gives back
	Credit.mended(helper, patient, to.Position, Limbs.HEALTH - bodyOf(patient, character).limbs[limb].health)
	System.healLimb(patient, limb)
	Journal.count(helper, "mend", 1)
	Net.fire("Limbs.Helped", helper, limb, patient.DisplayName, true)
	Net.fire("Limbs.Helped", patient, limb, helper.DisplayName, false)
end

local function treat(player: Player, limb: Limbs.Limb)
	local character, hum, root = living(player)
	if not character or not hum or not root then
		return
	end
	local body = bodyOf(player, character)
	local state = body.limbs[limb]
	local was: Limbs.Status = state.status
	local item: Limbs.Remedy? = Limbs.remedy(was)
	if body.treating or not item or supply(player, item) <= 0 then
		return
	end
	body.treating = true
	character:SetAttribute("LimbTreating", limb)
	local start, waited = root.Position, 0
	local share = hum.Health / math.max(hum.MaxHealth, 1) -- not the number: that also falls when a helm comes off
	local done = true
	while waited < Limbs.TREAT_TIME do
		waited += task.wait()
		if
			player.Character ~= character
			or hum.Health <= 0
			or hum.Health / math.max(hum.MaxHealth, 1) < share - 1e-4
			or state.status ~= was -- the hub or a friend healed it meanwhile, or it got worse
			or (root.Position - start).Magnitude > Limbs.TREAT_MOVE
		then
			done = false
			break
		end
		share = hum.Health / math.max(hum.MaxHealth, 1)
	end
	body.treating = false
	character:SetAttribute("LimbTreating", nil)
	if not done or not player.Parent or not spend(player, item) then
		return
	end
	if item == "Splint" then
		state.healAt = os.clock() + Limbs.SPLINT_TIME
		set(player, body, limb, Limbs.HEALTH, "Splinted")
	else
		set(player, body, limb, Limbs.HEALTH, "Normal")
	end
end

-- Recovery of one player: the hub heals everything after HUB_HEAL_TIME, a splint after SPLINT_TIME. A campfire speeds
-- a splint up and heals a sprain that was not hit for RECOVER_DELAY. A limb that is only scratched recovers by itself; a
-- sprain or a break does not.
local function step(player: Player, dt: number)
	local character, _, root = living(player)
	local body = bodies[player]
	if not character or not root or not body or body.character ~= character then
		return
	end
	HelpPrompt.show(player, root, Limbs.nextTreatment(function(limb: Limbs.Limb)
		return body.limbs[limb].status
	end, 1, 1) ~= nil)
	local now = os.clock()
	body.hubTime = if HubSafeZone.inHub(root.Position) then body.hubTime + dt else 0
	local byFire = player:GetAttribute("ByFire") == true
	for limb: Limbs.Limb, state in body.limbs do
		if state.health == Limbs.HEALTH and state.status == "Normal" then
			continue
		end
		if byFire and state.status == "Splinted" then
			state.healAt -= dt * (Limbs.SPLINT_TIME / Limbs.FIRE_SPLINT_TIME - 1)
		end
		local rested = now - state.lastHit >= Limbs.RECOVER_DELAY
		if
			body.hubTime >= Limbs.HUB_HEAL_TIME
			or (state.status == "Splinted" and now >= state.healAt)
			or (state.status == "Sprained" and byFire and rested)
		then
			set(player, body, limb, Limbs.HEALTH, "Normal")
		elseif Limbs.recovers(state.status) and rested then
			local health = math.min(Limbs.HEALTH, state.health + Limbs.RECOVER_RATE * dt)
			set(player, body, limb, health, state.status)
		end
	end
	if body.hubTime >= Limbs.HUB_HEAL_TIME then
		body.hubTime = 0
	end
end

function System.start()
	for _, name in { "Comeback", "Helped", "Shop", "Sync" } do
		Net.declare(`Limbs.{name}`)
	end
	HelpPrompt.start(help)
	Apothecary.start()
	Falls.start(function(player)
		System.hurtLeg(player, "Fall")
	end)
	Net.on("Limbs.Treat", {
		perSecond = 4,
		check = function(_, limb)
			return type(limb) == "string" and table.find(Limbs.ORDER, limb :: any) ~= nil
		end,
	}, treat)

	local function join(player: Player)
		starters[player] = Limbs.STARTER_SPLINTS
		publish(player)
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		bodies[player] = nil
		starters[player] = nil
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
			publish(player) -- the bag changes elsewhere: drops, purchases, trades
			step(player, dt)
		end
	end
end

return System
