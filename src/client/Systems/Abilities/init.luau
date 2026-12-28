--!strict
-- The three ability keys (Q E R, the shoulder and top buttons of a gamepad, or the HUD's circles by touch) and the swap
-- key (V, L3) that puts the second set of three on them: reads them,
-- finds the aim point, shows the player's own cast at once and asks the server for it. The server decides what happens
-- and answers with Abilities.Fx (drawn by AbilityFx), Abilities.Slot (the HUD) and Abilities.Loadout.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)
local CivilianConfig = require(ReplicatedStorage.Shared.CivilianConfig)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Mana = require(ReplicatedStorage.Shared.Mana)
local Net = require(ReplicatedStorage.Shared.Net)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local AbilityFx = require(script.Parent.Parent.AbilityFx)
local Forge = require(script.Parent.Parent.AbilityFx.Forge)
local Preview = require(script.Parent.Parent.AbilityFx.Preview)
local SkyAim = require(script.Parent.Parent.AbilityFx.SkyAim)
local Body = require(script.Parent.Parent.AbilityFx.Body)
local Paint = require(script.Parent.Parent.AbilityFx.Paint)
local CombatHud = require(script.Parent.CombatHud)
local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Map = require(script.Map)

local MEMORY, MEMORY_TOUCH = 0.15, 0.2 -- seconds a press that came too early is kept
local HELP, HELP_TOUCH = 5, 16 -- degrees around the aim in which it settles on an enemy
local AIM_EVERY = 1 / 12 -- seconds between aim updates while a key is held
local GAP = 0.14 -- seconds between two casts; the server allows 0.12
local AWAY = 0.45 -- seconds before an ability that was put away can be taken out again; the server allows 0.4
local LET_GO = 0.15 -- seconds the mouse still belongs to an ability after it left the hand
local HOLD_TOUCH = 0.25 -- a finger this long on the slot lobs; shorter puts away
local LANDING = 13 -- radius of its landing circle
local OUT_TEXT = "throw / lob / put away"
local HOLD_TEXT = "hold attack / put away" -- an ability that works while the attack button is held

type Slot = {
	ready: number, -- os.clock() at which its cooldown is over
	again: number, -- until when a second press does the ability's second part
	down: boolean,
	track: number, -- until when the last cast follows the mouse
	held: boolean, -- a charge or a channel runs while the key (after `ready`: the attack button) is down
}

local Client = {}
local player = Players.LocalPlayer
local loadout: { string } = {}
local slots: { Slot } = {}
for i = 1, Abilities.SLOTS do
	slots[i] = { ready = 0, again = 0, track = 0, down = false, held = false }
end
local set = 1 -- the set of abilities on the keys, 1 or 2
local last = 0
local waiting: { slot: number, untilTime: number }? = nil -- the newest press that came too early
local sinceAim = 0
-- The ability in hand, and the dive under way. While either runs, the attack and block buttons belong to it: the player
-- attribute `HandsFull` keeps Systems/Combat off them.
local out: { slot: number, name: string, since: number }? = nil
type Dive = {
	slot: number,
	force: LinearVelocity,
	since: number,
	aim: Vector3, -- the ground the player points at
	press: boolean, -- the player chose; it may still be on the way up
	down: { speed: number, goal: Vector3 }?,
}
local dive: Dive? = nil
local handsUntil = 0
local fingerSince: number? = nil -- a finger went down on the slot of the ability in hand
local tapAt: Vector2? = nil -- where the finger that throws touched the world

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

-- Everyone near that this player could hurt.
local function foes(from: Vector3, range: number): { Model }
	local char = player.Character :: Model
	local side, party = char:GetAttribute("Side"), (player :: any).PartyId
	local found = {}
	for _, model in Weapons.inRadius(char, from, range, true) do
		local other = Players:GetPlayerFromCharacter(model)
		if
			not model:GetAttribute("Hidden")
			and not model:HasTag(CivilianConfig.TAG)
			and (side == nil or side ~= model:GetAttribute("Side"))
			and not (other and party ~= "" and (other :: any).PartyId == party)
		then
			table.insert(found, model)
		end
	end
	return found
end

-- The point under the pointer or the screen's centre; near an enemy, that enemy.
local function aimPoint(from: Vector3, range: number): Vector3
	local camera = workspace.CurrentCamera
	local mouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local at = tapAt or if mouse then UserInputService:GetMouseLocation() else camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	local reach = range + (camera.CFrame.Position - from).Magnitude
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: any, camera, Kit.folder() }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * reach, params)
	local best: Vector3? = nil
	local least = if mouse then HELP else HELP_TOUCH
	for _, model in foes(from, range) do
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
	if not (body and ability) then
		return nil
	end
	local style = Casting.style(select(2, Weapons.held(player.Character :: Model)))
	return aimPoint(body.Position, (ability.move.range or Abilities.RANGE) * style.range)
end

-- The slot whose ability runs on the attack button instead of its key, so the fingers stay free to move.
local function byButton(): number?
	for slot, state in slots do
		if state.held and Abilities.BY_NAME[loadout[slot]].move.ready then
			return slot
		end
	end
	return nil
end

-- Keeps the weapon still while the hands are full: neither this client nor the engine swings it.
local function hands()
	local full = out ~= nil or dive ~= nil or byButton() ~= nil or os.clock() < handsUntil
	if full ~= (player:GetAttribute("HandsFull") ~= nil) then
		player:SetAttribute("HandsFull", if full then true else nil)
	end
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if tool and tool.ManualActivationOnly ~= full and tool:GetAttribute("Weapon") then
		tool.ManualActivationOnly = full
	end
end

local function dropOut()
	if out then
		CombatHud.setCount(hudId(out.slot), nil)
		out = nil
		fingerSince = nil
		handsUntil = os.clock() + LET_GO
		Forge.circle(nil)
		Preview.clear()
		hands()
	end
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
		and not player:GetAttribute("Riding")
		and not char:GetAttribute("Stunned")
		and not char:GetAttribute("Silenced")
end

local function poor(slot: number, ability: Abilities.Ability): boolean
	local body = root()
	if Mana.of(player) >= ability.mana then
		return false
	end
	CombatHud.poor(hudId(slot))
	if body then
		Kit.play("denied", body)
	end
	return true
end

local function putAway()
	local char = player.Character
	if out and char then
		slots[out.slot].ready = os.clock() + AWAY
		Body.release(char, out.name)
		AbilityFx.predict(char, out.name, {}, "away")
		Net.fireServer("Abilities.Cast", out.slot, "away", char:GetPivot().Position)
	end
	dropOut()
end

-- Throws or lobs what is in hand, or raises it and holds it on (`channel`).
local function send(how: string)
	local char, mine = player.Character, out
	if not (char and mine) or not able() or poor(mine.slot, Abilities.BY_NAME[mine.name]) then
		return
	end
	local aim = aimFor(mine.slot)
	local move = Abilities.BY_NAME[mine.name].move
	local way = if move.channel then "raise" else how
	local clip = Casting.clip(select(2, Weapons.held(char)), way)
	if not (aim and clip) then
		return
	end
	last = os.clock()
	face(aim)
	CombatHud.pressSlot(hudId(mine.slot))
	Body.phase(char, mine.name, way, if move.channel then move.channel + 1 else nil)
	local grown = (last - mine.since) / (move.charge or 1)
	AbilityFx.predict(char, mine.name, { aim = aim, time = clip.hit, charge = math.clamp(grown, 0.15, 1) }, way)
	Net.fireServer("Abilities.Cast", mine.slot, how, aim)
	slots[mine.slot].held = move.channel ~= nil
	dropOut()
end

local function ray(from: Vector3, move: Vector3): (Vector3?, Vector3?)
	local hit = Kit.ray(from, move)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

-- Where the diver lands who looks (or taps) there now.
local function diveAim(mine: Dive, body: Vector3): Vector3
	local origin = mine.force:GetAttribute("Origin") :: Vector3
	local reach = mine.force:GetAttribute("Reach") :: number
	return Casting.divePlace(body, origin, aimPoint(body, reach), reach, ray)
end

-- The attack button ("throw") or the block button ("lob") while they belong to an ability.
local function click(how: string)
	if out then
		if how == "throw" or not Abilities.BY_NAME[out.name].move.channel then
			send(how)
		end
	elseif dive and how == "throw" and not dive.press then
		local body = root()
		dive.press = true
		dive.aim = if body then diveAim(dive, body.Position) else dive.aim -- where the finger is now
	end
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
	if not again and poor(slot, ability) then
		return true
	end
	dropOut() -- another ability takes the hand; the server puts this one away too
	last = now
	CombatHud.pressSlot(hudId(slot))
	face(aim)
	local move = ability.move
	-- what stays in hand keeps its pose when the key comes up
	state.held = not again and not move.ready and (move.charge ~= nil or move.channel ~= nil)
	Body.play(char, name, state.held)
	if move.track and not again then
		state.track = now + move.track
	end
	if again then
		state.again = 0
	elseif move.ready then
		out = { slot = slot, name = name, since = now }
		CombatHud.setCount(hudId(slot), if move.channel then HOLD_TEXT else OUT_TEXT)
		hands()
		AbilityFx.predict(char, name, { aim = aim, time = move.hit })
	else
		state.ready = now + 0.5 -- until the server's answer says how long
		if not move.charge then
			AbilityFx.predict(char, name, { aim = aim, time = move.hit })
		end
	end
	Net.fireServer("Abilities.Cast", slot, "down", aim)
	if not state.down then -- a kept press whose key is already up
		Client.lift(slot)
	end
	return true
end

-- The key or button of a charge or channel came up: the ability finishes.
local function letGo(slot: number?)
	local state = slot and slots[slot]
	if not (slot and state and state.held) then
		return
	end
	state.held = false
	handsUntil = os.clock() + LET_GO
	local char = player.Character
	if char then
		Body.release(char, loadout[slot])
	end
	local aim = aimFor(slot)
	if aim then
		face(aim)
		Net.fireServer("Abilities.Cast", slot, "up", aim)
	end
end

function Client.lift(slot: number)
	local state = slots[slot]
	state.down = false
	if fingerSince and out and out.slot == slot then
		putAway()
	end
	fingerSince = nil
	if byButton() ~= slot or onTouch() then
		letGo(slot)
	end
end

local function press(slot: number)
	if not player:GetAttribute("IntroDone") or player:GetAttribute("KeysTaken") or Map.isOpen() then
		return
	end
	slots[slot].down = true
	waiting = nil
	if dive then
		if dive.slot == slot then
			click("throw")
		end
		return
	end
	local running = byButton()
	letGo(running) -- any ability key ends what the attack button holds
	if running == slot then
		return
	end
	if out and out.slot == slot then
		if onTouch() then
			fingerSince = os.clock() -- a short touch puts away, a long one lobs or holds on
		else
			putAway()
		end
		return
	end
	if not try(slot) then
		waiting = { slot = slot, untilTime = os.clock() + (if onTouch() then MEMORY_TOUCH else MEMORY) }
	end
end

-- As long as the ability is in hand: the path and the end of a throw and of a lob, whom each would hit, and the circle on
-- the ground under the lob.
local function stepOut()
	local mine, body, char = out, root(), player.Character
	if not mine then
		return
	end
	local move = Abilities.BY_NAME[mine.name].move
	if not (body and char) or not able() or os.clock() - mine.since > (move.ready or 0) then
		dropOut()
		return
	end
	if fingerSince and os.clock() - fingerSince > HOLD_TOUCH then
		send("lob")
		return
	elseif move.place then
		return -- stepPlace draws its circle
	end
	local aim = aimFor(mine.slot)
	if aim then
		local style = Casting.style(select(2, Weapons.held(char)))
		local big = math.clamp((os.clock() - mine.since) / (move.charge or 1), 0.15, 1)
		local way = aim - body.Position
		local flat = way * Vector3.new(1, 0, 1)
		local most = Casting.LOB * style.range
		local at = if flat.Magnitude > most then body.Position + flat.Unit * most else aim
		at = Kit.ground(Vector3.new(at.X, math.max(aim.Y, body.Position.Y) + 5, at.Z), 60)
		local flights = Casting.FLIGHTS[mine.name]
		local hand = CFrame.lookAlong(body.Position, if flat.Magnitude > 1 then flat else body.CFrame.LookVector)
		local from = hand:PointToWorldSpace(style.offset)
		local near = foes(body.Position, 130 * style.range)
		local lob = flights(style, true, big, from, at)
		local lobbed = Preview.path("lob", from, lob, near, true)
		Preview.mark(Preview.path("throw", from, flights(style, false, big, from, aim), near) or lobbed)
		Forge.circle(at, lob.burst)
	end
end

-- The circle of an ability that is placed: on the aim while in hand; once it runs, as fast as the server moves the real one.
local placed: Vector3? = nil
local grownSince: number? = nil -- when the growing circle of a held `area` ability began
local function stepPlace(dt: number)
	local body, char = root(), player.Character
	for slot, state in slots do
		local ability = Abilities.BY_NAME[loadout[slot]]
		local wide = ability and ability.move.area
		local spot = if wide and state.held then aimFor(slot) else nil
		if wide and spot and body and able() then
			local since = grownSince or os.clock()
			grownSince = since
			local share = math.clamp((os.clock() - since) / (ability.move.charge or 1), 0.15, 1)
			local way = spot - body.Position
			local most = ability.move.range or Abilities.RANGE
			local at = body.Position + (if way.Magnitude > most then way.Unit * most else way)
			placed = at
			Forge.circle(Kit.ground(at + Vector3.yAxis * 3), wide + (ability.move.grow or 0) * share)
			return
		end
		local radius = ability and ability.move.place
		local inHand = out ~= nil and out.slot == slot
		local aim = if (state.held or inHand) and radius then aimFor(slot) else nil
		if radius and aim and body and char and able() then
			local style = Casting.style(select(2, Weapons.held(char)))
			local way = (aim - body.Position) * Vector3.new(1, 0, 1)
			local most = Casting.PLACE_REACH * style.range
			local goal = body.Position + (if way.Magnitude > most then way.Unit * most else way)
			goal = Vector3.new(goal.X, math.max(aim.Y, body.Position.Y), goal.Z)
			local at = if inHand then goal else placed or goal
			local move = goal - at
			local far = Casting.PLACE_SPEED * dt
			at += if move.Magnitude > far then move.Unit * far else move
			placed = at
			Forge.circle(Kit.ground(at + Vector3.yAxis * 3), radius * style.size)
			return
		end
	end
	grownSince = nil
	if placed then
		placed = nil
		Forge.circle(nil)
	end
end

-- The place is chosen: the server hears it, and this client's body, look and view start down at once.
local function plunge(mine: Dive, char: Model, body: BasePart)
	local stand = mine.aim + Vector3.yAxis * Casting.STAND
	local name = loadout[mine.slot]
	local time = Casting.diveTime(body.Position, stand)
	mine.down = { speed = (stand - body.Position).Magnitude / time, goal = stand }
	Net.fireServer("Abilities.Cast", mine.slot, "throw", mine.aim)
	face(mine.aim)
	Body.phase(char, name, "fall", time + 0.4)
	AbilityFx.predict(char, name, { at = mine.aim, time = time }, "ignite")
end

-- The server starts and ends a dive; between them this client moves its own body: up, a look round, down.
local function stepDive(dt: number)
	local body, char = root(), player.Character
	local found = body and body:FindFirstChild(Casting.FORCE)
	if not (body and char and found and found:IsA("LinearVelocity")) then
		if dive then
			dive = nil
			handsUntil = os.clock() + LET_GO
			Forge.circle(nil)
			SkyAim.close()
		end
		return
	end
	local mine = dive
	if not mine or mine.force ~= found then
		local slot = 1
		for i, name in loadout do
			local ability = Abilities.BY_NAME[name]
			slot = if ability and ability.move.dive then i else slot
		end
		mine = { slot = slot, force = found, since = os.clock(), aim = body.Position, press = false }
		dive = mine
		if found:GetAttribute("Height") :: number >= Casting.LOW then
			SkyAim.open(body, aimFor(slot) or body.Position)
		end
	end
	local now = mine :: Dive
	local age, height = os.clock() - now.since, found:GetAttribute("Height") :: number
	local down = now.down
	if down then
		found.VectorVelocity = Casting.diveStep(down.goal - body.Position, down.speed, dt) -- there it waits for the server
		return
	end
	found.VectorVelocity = Casting.riseSpeed(age, height)
	if not now.press or (age < Casting.RISE and not onTouch()) then -- a click on the way up still follows the eyes
		now.aim = diveAim(now, body.Position)
	end
	Forge.circle(now.aim, LANDING)
	if age > Casting.RISE then
		SkyAim.free()
	end
	if age > Casting.RISE and (now.press or height < Casting.LOW or age > Casting.RISE + Casting.HOVER) then
		plunge(now, char, body)
	end
end

local function step(dt: number)
	stepOut()
	stepPlace(dt)
	stepDive(dt)
	hands()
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
			local aim = if state.held or state.track > os.clock() then aimFor(slot) else nil
			if aim then
				sinceAim = 0
				if state.held and not Abilities.BY_NAME[loadout[slot]].move.place then -- a circle needs no facing: walk on as you like
					face(aim)
				end
				Net.fireServer("Abilities.Aim", aim)
				break
			end
		end
	end
end

-- Only the keys change: cooldowns, a held cast and the ability in hand all go on.
local function swap()
	if player:GetAttribute("KeysTaken") or player:GetAttribute("Riding") or Map.isOpen() then
		return
	end
	set = 3 - set
	CombatHud.showSet(set)
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Abilities"
	local function bound(id: string): InputAction
		local action = Instance.new("InputAction")
		action.Name = id
		action.Type = Enum.InputActionType.Bool
		for _, def in CombatUIConfig.SLOTS do
			if def.id == id then
				for _, code in { def.key, `Button{def.pad}` } do
					local binding = Instance.new("InputBinding")
					binding.KeyCode = (Enum.KeyCode :: any)[code]
					binding.Parent = action
				end
			end
		end
		action.Parent = context
		return action
	end
	for key = 1, Abilities.KEYS do
		local action = bound(hudId(key))
		local slot = key -- kept until the key is lifted: a swap in between must not end another ability
		action.Pressed:Connect(function()
			slot = key + (set - 1) * Abilities.KEYS
			press(slot)
		end)
		action.Released:Connect(function()
			Client.lift(slot)
		end)
	end
	bound("Swap").Pressed:Connect(swap)
	local triggers: { [string]: Enum.KeyCode } = { throw = Enum.KeyCode.ButtonR2, lob = Enum.KeyCode.ButtonL2 }
	local keyboard: { [string]: Enum.KeyCode } = { lob = Enum.KeyCode.F } -- the block key
	for how, code in triggers do
		local action = Instance.new("InputAction")
		action.Name = how
		action.Type = Enum.InputActionType.Bool
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
		if keyboard[how] then
			local key = Instance.new("InputBinding")
			key.KeyCode = keyboard[how]
			key.Parent = action
		end
		action.Pressed:Connect(function()
			click(how)
		end)
		if how == "throw" then
			action.Released:Connect(function()
				letGo(byButton())
			end)
		end
		action.Parent = context
	end
	context.Parent = ReplicatedStorage
	-- Mouse and touch need the "was it on the interface" flag, which only UserInputService gives (as in Systems/Combat).
	UserInputService.InputBegan:Connect(function(input, onInterface)
		if onInterface then
			return
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			click("throw")
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			letGo(byButton())
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position, onInterface)
		if not onInterface then
			tapAt = position
			click("throw")
			letGo(byButton())
			tapAt = nil
		end
	end)
	CombatHud.onAbility(function(slot, down)
		if slot == 0 then
			if down then
				swap()
			end
		elseif down then
			press(slot)
		else
			Client.lift(slot)
		end
	end)
end

local function showLoadout(names: { string })
	dropOut()
	loadout = names
	set = 1
	CombatHud.showSet(set)
	for slot, name in names do
		local ability = Abilities.BY_NAME[name]
		if ability then
			CombatHud.setSlot(
				hudId(slot),
				{ name = name, color = Paint.colors(ability.type).main, cost = ability.mana }
			)
		end
		CombatHud.setCooldown(hudId(slot), 0)
		CombatHud.setCount(hudId(slot), nil)
		slots[slot].ready, slots[slot].again, slots[slot].held = 0, 0, false
	end
	Map.setLoadout(names)
end

-- The server did not let it happen, or ended it: out of the hand, and the body goes on.
local function takeBack(slot: number)
	slots[slot].held = false
	if out and out.slot == slot then
		dropOut()
	end
	local char, ability = player.Character, Abilities.BY_NAME[loadout[slot]]
	if char and ability then
		Body.release(char, ability.name)
		if ability.move.ready then
			Forge.out(char, ability.name)
		end
	end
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
		state.ready = 0
		CombatHud.poor(id)
		takeBack(slot)
	elseif what == "stop" then
		takeBack(slot)
	end
end

function Client.start()
	AbilityFx.start()
	Map.start(function(names: { string })
		Net.fireServer("Abilities.Equip", names)
	end)
	Net.onClient("Abilities.Loadout", showLoadout)
	Net.onClient("Abilities.Slot", onSlot)
	makeInput()
	RunService.Heartbeat:Connect(step)
end

return Client
