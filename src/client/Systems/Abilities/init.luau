--!strict
-- The four ability keys (Q E R F, the shoulder and top buttons of a gamepad, or the HUD's circles by touch): reads them,
-- finds the aim point, shows the player's own cast at once and asks the server for it. The server decides what happens
-- and answers with Abilities.Fx (drawn by AbilityFx), Abilities.Slot (the HUD) and Abilities.Loadout.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local AbilityFx = require(script.Parent.Parent.AbilityFx)
local Body = require(script.Parent.Parent.AbilityFx.Body)
local Paint = require(script.Parent.Parent.AbilityFx.Paint)
local CombatHud = require(script.Parent.CombatHud)
local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Map = require(script.Map)

local MEMORY, MEMORY_TOUCH = 0.15, 0.2 -- seconds a press that came too early is kept
local HELP, HELP_TOUCH = 5, 16 -- degrees around the aim in which it settles on an enemy
local AIM_EVERY = 1 / 12 -- seconds between aim updates while a key is held
local GAP = 0.14 -- seconds between two casts; the server allows 0.12

type Slot = {
	ready: number, -- os.clock() at which its cooldown is over
	again: number, -- until when a second press does the ability's second part
	down: boolean,
	held: boolean, -- a charge or a channel runs while the key is down
}

local Client = {}
local player = Players.LocalPlayer
local loadout: { string } = {}
local slots: { Slot } = {}
for i = 1, Abilities.SLOTS do
	slots[i] = { ready = 0, again = 0, down = false, held = false }
end
local last = 0
local waiting: { slot: number, untilTime: number }? = nil -- the newest press that came too early
local sinceAim = 0

local function hudId(slot: number): string
	return `Ability{slot}`
end

local function onTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function root(): BasePart?
	local char = player.Character
	return if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- The point under the pointer or the screen's centre; near an enemy, that enemy.
local function aimPoint(from: Vector3, range: number): Vector3
	local camera = workspace.CurrentCamera
	local mouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local at = if mouse then UserInputService:GetMouseLocation() else camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	local reach = range + (camera.CFrame.Position - from).Magnitude
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: any, camera, Kit.folder() }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * reach, params)
	local best: Vector3? = nil
	local least = if mouse then HELP else HELP_TOUCH
	local side = (player.Character :: Model):GetAttribute("Side")
	for _, model in Weapons.inRadius(player.Character :: Model, from, range, true) do
		local other = Players:GetPlayerFromCharacter(model)
		local party = (player :: any).PartyId
		if
			model:GetAttribute("Hidden")
			or (side ~= nil and side == model:GetAttribute("Side"))
			or (other and party ~= "" and (other :: any).PartyId == party)
		then
			continue
		end
		local middle = model:GetPivot().Position
		local way = middle - ray.Origin
		local angle = math.deg(math.acos(math.clamp(way.Unit:Dot(ray.Direction.Unit), -1, 1)))
		if angle < least then
			local wall = workspace:Raycast(from, middle - from, params)
			if wall and not wall.Instance:IsDescendantOf(model) and (wall.Position - middle).Magnitude > 4 then
				continue
			end
			best, least = middle, angle
		end
	end
	return best or (if hit then hit.Position else ray.Origin + ray.Direction * reach)
end

local function aimFor(slot: number): Vector3?
	local body = root()
	local ability = Abilities.BY_NAME[loadout[slot]]
	return if body and ability then aimPoint(body.Position, ability.move.range or Abilities.RANGE) else nil
end

local function face(at: Vector3)
	local body = root()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if body and humanoid and not humanoid.Sit then
		local way = (at - body.Position) * Vector3.new(1, 0, 1)
		if way.Magnitude > 1 then
			body.CFrame = CFrame.lookAlong(body.Position, way.Unit)
		end
	end
end

local function able(): boolean
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	return char ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and not char:GetAttribute("Stunned")
		and not char:GetAttribute("Silenced")
end

-- Starts slot's ability if it can start now. False: too early, worth keeping.
local function try(slot: number): boolean
	local name = loadout[slot]
	local ability = Abilities.BY_NAME[name]
	local char, body = player.Character, root()
	local aim = aimFor(slot)
	if not (ability and char and body and aim) then
		return true
	end
	local state = slots[slot]
	local now = os.clock()
	local again = state.again > now
	if not able() or now - last < GAP or (not again and state.ready > now) then
		return false
	end
	if not again and (player:GetAttribute("Mana") :: number? or Abilities.MANA) < ability.mana then
		CombatHud.poor(hudId(slot))
		Kit.play("denied", body)
		return true
	end
	last = now
	CombatHud.pressSlot(hudId(slot))
	face(aim)
	local move = ability.move
	state.held = not again and (move.charge ~= nil or move.channel ~= nil)
	Body.play(char, name, state.held)
	if again then
		state.again = 0
	else
		state.ready = now + 0.5 -- until the server's answer says how long
		if not move.charge then
			AbilityFx.predict(char, name, { aim = aim, time = move.hit })
		end
	end
	Net.fireServer("Abilities.Cast", slot, true, aim)
	if not state.down then -- a kept press whose key is already up
		Client.lift(slot)
	end
	return true
end

function Client.lift(slot: number)
	local state = slots[slot]
	state.down = false
	if not state.held then
		return
	end
	state.held = false
	local char = player.Character
	if char then
		Body.release(char, loadout[slot])
	end
	local aim = aimFor(slot)
	if aim then
		face(aim)
		Net.fireServer("Abilities.Cast", slot, false, aim)
	end
end

local function press(slot: number)
	if not player:GetAttribute("IntroDone") or player:GetAttribute("KeysTaken") or Map.isOpen() then
		return
	end
	slots[slot].down = true
	waiting = nil
	if not try(slot) then
		waiting = { slot = slot, untilTime = os.clock() + (if onTouch() then MEMORY_TOUCH else MEMORY) }
	end
end

local function step(dt: number)
	local kept = waiting
	if kept then
		if os.clock() > kept.untilTime then
			waiting = nil
			local body = root()
			if body and able() then
				Kit.play("denied", body)
			end
		elseif try(kept.slot) then
			waiting = nil
		end
	end
	sinceAim += dt
	if sinceAim >= AIM_EVERY then
		for slot, state in slots do
			local aim = if state.held then aimFor(slot) else nil
			if aim then
				sinceAim = 0
				face(aim)
				Net.fireServer("Abilities.Aim", aim)
				break
			end
		end
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Abilities"
	for slot = 1, Abilities.SLOTS do
		local action = Instance.new("InputAction")
		action.Name = hudId(slot)
		action.Type = Enum.InputActionType.Bool
		for _, def in CombatUIConfig.SLOTS do
			if def.id == hudId(slot) then
				for _, code in { def.key, `Button{def.pad}` } do
					local binding = Instance.new("InputBinding")
					binding.KeyCode = (Enum.KeyCode :: any)[code]
					binding.Parent = action
				end
			end
		end
		action.Pressed:Connect(function()
			press(slot)
		end)
		action.Released:Connect(function()
			Client.lift(slot)
		end)
		action.Parent = context
	end
	context.Parent = ReplicatedStorage
	CombatHud.onAbility(function(slot, down)
		if down then
			press(slot)
		else
			Client.lift(slot)
		end
	end)
end

local function showLoadout(names: { string })
	loadout = names
	for slot, name in names do
		local ability = Abilities.BY_NAME[name]
		if ability then
			CombatHud.setSlot(hudId(slot), { name = name, color = Paint.colors(ability.type).main, locked = false })
		end
		CombatHud.setCooldown(hudId(slot), 0)
		CombatHud.setCount(hudId(slot), nil)
		slots[slot].ready, slots[slot].again, slots[slot].held = 0, 0, false
	end
	Map.setLoadout(names)
end

local function onSlot(slot: number, what: string, value: any)
	local state = slots[slot]
	local id = hudId(slot)
	if not state then
		return
	elseif what == "cooldown" then
		state.ready, state.again = os.clock() + value, 0
		CombatHud.setCooldown(id, value)
		CombatHud.setCount(id, nil)
	elseif what == "again" then
		state.again = os.clock() + value
		CombatHud.setCooldown(id, 0)
		CombatHud.setCount(id, "again")
	elseif what == "count" then
		CombatHud.setCount(id, value)
	elseif what == "poor" then
		state.ready, state.held = 0, false
		CombatHud.poor(id)
	elseif what == "stop" then
		state.held = false
		local char = player.Character
		if char then
			Body.release(char, loadout[slot])
		end
	end
end

function Client.start()
	AbilityFx.start()
	Map.start(function(names: { string })
		Net.fireServer("Abilities.Equip", names)
	end)
	local function mana()
		CombatHud.setMana(player:GetAttribute("Mana") :: number? or Abilities.MANA, Abilities.MANA)
	end
	player:GetAttributeChangedSignal("Mana"):Connect(mana)
	mana()
	Net.onClient("Abilities.Loadout", showLoadout)
	Net.onClient("Abilities.Slot", onSlot)
	makeInput()
	RunService.Heartbeat:Connect(step)
end

return Client
