--!strict
-- Casting: players press Q E R (V swaps the set), the server checks key, cooldown and mana, waits for the hands, then runs the ability
-- from Types/<Type>. Monsters and practice rivals cast through Abilities.cast. Client half: client Systems/Abilities.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)
local List = require(ReplicatedStorage.Shared.Abilities)
local Net = require(ReplicatedStorage.Shared.Net)
local Mana = require(script.Parent.Mana)
local ManaRules = require(ReplicatedStorage.Shared.Mana)
local PlayerData = require(script.Parent.PlayerData)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Cast = require(script.Cast)
local Status = require(script.Status)
local World = require(script.World)

type Recast = { ends: number, fn: (c: any) -> () }
type Out = { slot: number, name: string, since: number, id: number, weapon: string } -- an ability in hand
type Caster = {
	loadout: { string },
	ready: { [string]: number }, -- ability to the time it is ready again
	recast: { [string]: Recast },
	held: { [number]: any }, -- slot to its running cast (charge or channel)
	tracks: { [string]: { cast: any, ends: number } }, -- casts that follow the mouse for a while (`track`)
	charging: { [number]: { since: number, id: number } },
	out: Out?,
	last: number,
	power: number, -- see `imbue`
	imbued: number, -- until when
	aim: Vector3?, -- last one sent while a key is held
}

local Abilities = {}

local GAP = 0.08 -- least seconds between two casts
local SWAP = 2 -- seconds before a newly equipped ability can be cast
local IMBUE = 5 -- seconds the weapon keeps the element of the last cast
local EARLY = 0.05 -- the effect leaves this much before the hands arrive, to hide the trip to the server

local AWAY = 0.4 -- least seconds between putting an ability away and taking it out again
local ACTIONS = { down = true, up = true, throw = true, lob = true, away = true }

local casters: { [Player]: Caster } = {}
local runs: { [string]: (c: any) -> () } = {}

PlayerData.register("Abilities", { loadout = {} })

Net.declare("Abilities.Fx")
Net.declare("Abilities.Slot")
Net.declare("Abilities.Loadout")

-- The weapon takes the element of the last ability its owner cast, for IMBUE seconds (attribute `Element`; Types/<Type>
-- says what its blows then do). Casting the same element again before that makes it stronger (`ElementPower`, 1 to 3).
local function fan(player: Player, state: Caster, kind: string, power: number, seconds: number)
	local ends = os.clock() + seconds
	state.power, state.imbued = power, ends
	player:SetAttribute("Element", kind)
	player:SetAttribute("ElementPower", power)
	task.delay(seconds, function()
		if state.imbued == ends then
			player:SetAttribute("Element", nil)
			player:SetAttribute("ElementPower", nil)
		end
	end)
end

local function imbue(player: Player, state: Caster, name: string)
	local kind = List.BY_NAME[name].type
	fan(player, state, kind, if player:GetAttribute("Element") == kind then math.min(3, state.power + 1) else 1, IMBUE)
end

local function stateOf(player: Player): Caster
	local state = casters[player]
	if not state then
		state = {
			loadout = List.loadout(nil),
			ready = {},
			recast = {},
			held = {},
			tracks = {},
			charging = {},
			out = nil,
			last = 0,
			power = 0,
			imbued = 0,
			aim = nil,
		}
		casters[player] = state
	end
	return state
end

local function setMana(player: Player, mana: number)
	local missing = ManaRules.MAX - math.clamp(mana, 0, ManaRules.MAX)
	player:SetAttribute(ManaRules.ATTRIBUTE, workspace:GetServerTimeNow() + missing / ManaRules.REGEN)
end

local function tellSlot(player: Player, slot: number, what: string, value: any)
	Net.fire("Abilities.Slot", player, slot, what, value)
end

local function slotOf(state: Caster, name: string): number?
	return table.find(state.loadout, name)
end

local function cool(player: Player, name: string, seconds: number)
	local state = stateOf(player)
	state.ready[name] = os.clock() + seconds
	local slot = slotOf(state, name)
	if slot then
		tellSlot(player, slot, "cooldown", seconds)
	end
end

local function able(caster: Model): boolean
	local player = Players:GetPlayerFromCharacter(caster)
	return World.living(caster) ~= nil
		and not (player and player:GetAttribute("Riding"))
		and World.root(caster) ~= nil
		and not caster:GetAttribute("Stunned")
		and not caster:GetAttribute("Silenced")
end

local function finite(v: any): boolean
	return typeof(v) == "Vector3" and v == v and math.abs(v.X) < 1e5 and math.abs(v.Y) < 1e5 and math.abs(v.Z) < 1e5
end

-- The aim point, pulled in to the ability's range.
local function reach(root: BasePart, aim: Vector3, range: number): Vector3
	local from = root.Position
	local move = aim - from
	if move.Magnitude > range then
		move = move.Unit * range
	end
	-- Behind a wall: only a place that is open from above your head (a lob over it) counts.
	local wall = World.ray(from, move)
	if wall and (wall.Position - from - move).Magnitude > 3 then
		local lift = Vector3.new(0, 12, 0)
		local over = World.ray(from + lift, move - lift)
		if World.ray(from, lift) or (over and (over.Position - from - move).Magnitude > 3) then
			return wall.Position + wall.Normal * 0.3
		end
	end
	return from + move
end

local function rangeOf(move: List.Move, weapon: string): number
	return (move.range or List.RANGE) * (if move.ready or move.place then Casting.style(weapon).range else 1)
end

local function weaponOf(caster: Model): string
	local _, name = Weapons.held(caster)
	return name or Weapons.DEFAULT
end

-- When the effect leaves: abilities that are called with the weapon take the weapon's own time.
local function hitOf(move: List.Move, weapon: string): number
	return if move.ready
		then Casting.style(weapon).draw.hit
		elseif move.place then Casting.style(weapon).raise.hit
		else move.hit
end

local function run(c: any, fn: (c: any) -> ())
	local ok, err = xpcall(fn :: any, debug.traceback, c)
	if not ok then
		warn(`[Abilities] {c.name}: {err}`)
	end
end

local function go(c: any)
	local before = Cast.casting[c.kind]
	if before then
		run(c, before)
	end
	local fn = runs[c.name]
	if fn then
		run(c, fn)
	end
end

-- Casts for anyone, without cost: practice rivals, bosses, tests. `how`: "throw" (default) or "lob", when it is taken in
-- hand first. Returns false when it can not.
function Abilities.cast(caster: Model, name: string, aim: Vector3, charge: number?, how: string?): boolean
	local ability = List.BY_NAME[name]
	local root = World.root(caster)
	if not ability or not root or not able(caster) then
		return false
	end
	local weapon = weaponOf(caster)
	local c = Cast.new(caster, name, reach(root, aim, rangeOf(ability.move, weapon)))
	c.charge = charge or 1
	local hit = hitOf(ability.move, weapon)
	c:tell("cast", { aim = c.aim, time = hit })
	if ability.move.ready then
		local way = if ability.move.channel then "raise" else how or "throw"
		c.how = way
		local wait = hit + (ability.move.charge or 0) * c.charge
		local swing = (Casting.style(weapon) :: any)[way].hit
		task.delay(wait, function()
			c:tell(if able(caster) then way else "away", { aim = c.aim, time = swing, charge = c.charge })
		end)
		hit = wait + swing
	end
	task.delay(hit, function()
		if able(caster) then
			c.held = ability.move.channel ~= nil
			if ability.move.channel then
				task.delay(ability.move.channel, function()
					c.held = false
				end)
			end
			go(c)
		end
	end)
	return true
end

local function release(player: Player, state: Caster, slot: number, aim: Vector3?)
	local held = state.held[slot]
	if held then
		held.held = false
	end
	state.held[slot] = nil
	local charging = state.charging[slot]
	if not charging then
		return
	end
	state.charging[slot] = nil
	local caster = player.Character
	local name = state.loadout[slot]
	local ability = List.BY_NAME[name]
	local root = caster and World.root(caster)
	if not (caster and root) then
		return
	end
	if not able(caster) then
		World.tell(caster, name, "end", charging.id, {})
		return
	end
	local c = Cast.new(caster, name, reach(root, aim or root.Position, ability.move.range or List.RANGE))
	c.slot = slot
	c.charge = math.clamp((os.clock() - charging.since) / (ability.move.charge or 1), 0.15, 1)
	World.tell(caster, name, "end", charging.id, {})
	c:tell("release", { aim = c.aim, charge = c.charge })
	go(c)
end

-- Back into nothing: the same key, the time is up, a stun, another weapon. Free.
-- `quiet`: the client asked for it, so it knows; a late "stop" would take the next ability out of its hand.
local function putAway(player: Player, state: Caster, quiet: boolean?)
	local out = state.out
	if not out then
		return
	end
	state.out = nil
	state.ready[out.name] = math.max(state.ready[out.name] or 0, os.clock() + AWAY)
	if player.Character then
		World.tell(player.Character, out.name, "away", out.id, {})
	end
	if not quiet then
		tellSlot(player, out.slot, "cooldown", AWAY)
		tellSlot(player, out.slot, "stop", 0)
	end
end

-- What it costs right now, or nil when there is not enough mana for it (the player is told).
local function costOf(player: Player, caster: Model, slot: number, ability: List.Ability): number?
	local cost = ability.mana * (if Status.has(caster, "dear") then 2 else 1)
	if ManaRules.of(player) < cost then
		tellSlot(player, slot, "poor", 0)
		return nil
	end
	return cost
end

-- A channel runs until its button comes up (`release`) or its time is over.
local function hold(player: Player, state: Caster, slot: number, c: any, time: number)
	c.held = true
	state.held[slot] = c
	task.delay(time, function()
		c.held = false
		if state.held[slot] == c then
			state.held[slot] = nil
			tellSlot(player, slot, "stop", 0)
		end
	end)
end

-- Throws or lobs what is in hand, or raises it and holds it on (`channel`). Mana and cooldown start here.
local function throw(player: Player, slot: number, how: string, aim: Vector3)
	local state = stateOf(player)
	local caster = player.Character
	local root = caster and World.root(caster)
	if not (caster and root) then
		return
	end
	local out = state.out
	if not out or out.slot ~= slot then
		local ability = List.BY_NAME[state.loadout[slot]]
		if not (how == "throw" and ability and ability.move.dive and Cast.ignite(caster, aim)) then
			tellSlot(player, slot, "stop", 0)
		end
		return
	end
	local ability = List.BY_NAME[out.name]
	local cost = if able(caster) then costOf(player, caster, slot, ability) else nil
	if not cost then
		putAway(player, state)
		return
	end
	local now = os.clock()
	local style = Casting.style(out.weapon)
	local drawn = out.since + style.draw.hit
	state.out = nil
	state.last = now
	Mana.trySpend(player, cost)
	imbue(player, state, out.name)
	cool(player, out.name, ability.cooldown)
	local c = Cast.new(caster, out.name, reach(root, aim, rangeOf(ability.move, out.weapon)))
	local way = if ability.move.channel then "raise" else how
	c.slot, c.how, c.weapon = slot, way, out.weapon
	c.charge = math.clamp((now - out.since) / (ability.move.charge or 1), 0.15, 1)
	local hit = (style :: any)[way].hit
	c:tell(way, { aim = c.aim, time = hit, charge = c.charge })
	hit += math.max(0, drawn - now)
	if ability.move.channel then
		hold(player, state, slot, c, hit + ability.move.channel)
	end
	task.delay(hit - EARLY, function()
		if able(caster) then
			go(c)
		end
	end)
end

local function press(player: Player, slot: number, aim: Vector3)
	local state = stateOf(player)
	local name = state.loadout[slot]
	local ability = List.BY_NAME[name]
	local caster = player.Character
	local root = caster and World.root(caster)
	local now = os.clock()
	if not ability then
		return
	end
	local move = ability.move
	-- The client shows a press at once, so what it may hold in its hands must be taken back when the press is refused.
	local function refuse()
		if move.ready or move.channel or move.charge then
			tellSlot(player, slot, "stop", 0)
		end
	end
	if not (caster and root) or not able(caster) or now - state.last < GAP then
		refuse()
		return
	end
	local out = state.out
	if out then
		putAway(player, state, out.slot ~= slot)
		if out.slot == slot then
			return
		end
	end
	local weapon = weaponOf(caster)
	local point = reach(root, aim, rangeOf(move, weapon))
	local again = state.recast[name]
	if again and again.ends > now then
		state.recast[name] = nil
		state.last = now
		imbue(player, state, name)
		local c = Cast.new(caster, name, point)
		c.slot = slot
		c:tell("again", { aim = point })
		cool(player, name, ability.cooldown)
		run(c, again.fn)
		return
	end
	if (state.ready[name] or 0) > now + 0.05 then
		refuse()
		return
	end
	local cost = costOf(player, caster, slot, ability)
	if not cost then
		return
	end
	state.last = now
	if move.ready then
		local id = World.id()
		local mine: Out = { slot = slot, name = name, since = now, id = id, weapon = weapon }
		state.out = mine
		World.tell(caster, name, "cast", id, { aim = point, time = hitOf(move, weapon) })
		task.delay(move.ready, function()
			if state.out == mine then
				putAway(player, state)
			end
		end)
		return
	end
	Mana.trySpend(player, cost)
	imbue(player, state, name)
	Status.speed(caster, "cast", 0.55, math.min(move.root or 0.25, List.LOCK))
	cool(player, name, ability.cooldown)
	if move.charge then
		local id = World.id()
		state.charging[slot] = { since = now, id = id }
		World.tell(caster, name, "charge", id, { thing = id, time = move.charge, aim = point })
		task.delay(move.charge + 1.5, function() -- never held for ever
			local still = state.charging[slot]
			if still and still.id == id then
				release(player, state, slot, state.aim or point)
			end
		end)
		return
	end
	local c = Cast.new(caster, name, point)
	c.slot = slot
	local hit = hitOf(move, weapon)
	c:tell("cast", { aim = point, time = hit })
	if move.track then
		state.tracks[name] = { cast = c, ends = now + move.track }
	end
	if move.channel then
		hold(player, state, slot, c, hit + move.channel)
	end
	task.delay(math.max(0, hit - EARLY), function()
		if able(caster) then
			go(c)
		end
	end)
end

local function equip(player: Player, names: any, save: boolean)
	local state = stateOf(player)
	local before = state.loadout
	if save and table.concat(List.loadout(names), "|") == table.concat(before, "|") then
		return -- nothing changed
	end
	for _, c in state.held do
		c.held = false
	end
	table.clear(state.held)
	putAway(player, state)
	if player.Character then
		for slot, charging in state.charging do
			World.tell(player.Character, state.loadout[slot], "end", charging.id, {})
		end
	end
	table.clear(state.charging)
	state.loadout = List.loadout(names)
	if player.Character then
		World.clear(player.Character)
		-- what still lasts from the old set ends with it (Kit.loop)
		player.Character:SetAttribute("KitNumber", (player.Character:GetAttribute("KitNumber") :: number? or 0) + 1)
	end
	for name in state.recast do
		if not slotOf(state, name) then
			state.recast[name] = nil
		end
	end
	Net.fire("Abilities.Loadout", player, state.loadout)
	for slot, name in state.loadout do
		if save and not table.find(before, name) then -- no swapping in the middle of a fight for a fresh one
			state.ready[name] = math.max(state.ready[name] or 0, os.clock() + SWAP)
		end
		local left = (state.ready[name] or 0) - os.clock()
		if left > 0 then
			tellSlot(player, slot, "cooldown", left)
		end
	end
	local data = PlayerData.get(player)
	if save and data then
		data.Abilities.loadout = table.clone(state.loadout)
	end
end

Abilities.equip = equip -- the test place switches between sets

local function slotOk(slot: any): boolean
	return type(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= List.SLOTS
end

function Abilities.start()
	for _, kind in List.TYPES do
		local file = script.Types:FindFirstChild(kind)
		if file then
			-- One broken file must not take the other types down with it.
			local ok, list = pcall(require, file)
			if not ok then
				warn(`[Abilities] {kind} failed to load: {list}`)
				continue
			end
			for name, fn in list :: any do
				if List.BY_NAME[name] then
					runs[name] = fn
				else
					warn(`[Abilities] {kind} has no ability "{name}"`)
				end
			end
		end
	end
	Cast.onRecast = function(c, time, fn)
		local player = c.player
		if not player then
			return
		end
		local state = stateOf(player)
		local entry = { ends = os.clock() + time, fn = fn }
		state.recast[c.name] = entry
		local slot = slotOf(state, c.name)
		if slot then
			tellSlot(player, slot, "again", time)
		end
		task.delay(time, function()
			if state.recast[c.name] == entry then
				state.recast[c.name] = nil
				local ready = state.ready[c.name] or 0
				local index = slotOf(state, c.name)
				if index then
					tellSlot(player, index, "cooldown", math.max(0, ready - os.clock()))
				end
			end
		end)
	end
	Cast.onCooldown = function(c, seconds)
		if c.player then
			cool(c.player, c.name, seconds)
		end
	end
	Cast.onFan = function(player, kind, seconds) -- a weapon that holds an element keeps it
		fan(player, stateOf(player), (player:GetAttribute("Element") :: string?) or kind, 3, seconds)
	end
	Cast.onSooner = function(player, kind, seconds)
		local state = stateOf(player)
		local now = os.clock()
		for name, ends in state.ready do
			if ends > now and List.BY_NAME[name].type == kind then
				local left = math.max(0, ends - now - seconds)
				state.ready[name] = now + left
				local slot = slotOf(state, name)
				if slot and not state.recast[name] then
					tellSlot(player, slot, "cooldown", left)
				end
			end
		end
	end
	Cast.onMana = function(player, amount)
		setMana(player, ManaRules.of(player) + amount)
	end
	Cast.onCount = function(c, text)
		if c.player then
			for slot, name in stateOf(c.player).loadout do
				if name == c.name or List.BY_NAME[c.name] == nil then
					tellSlot(c.player, slot, "count", text)
				end
			end
		end
	end
	Status.start()
	Cast.start()

	Net.on("Abilities.Cast", {
		check = function(_, slot, action, aim)
			return slotOk(slot) and type(action) == "string" and ACTIONS[action] ~= nil and finite(aim)
		end,
		perSecond = 20,
	}, function(player, slot, action, aim)
		if action == "down" then
			press(player, slot, aim)
		elseif action == "throw" or action == "lob" then
			throw(player, slot, action, aim)
		elseif action == "away" then
			putAway(player, stateOf(player), true)
		else
			release(player, stateOf(player), slot, aim)
		end
	end)
	Net.on("Abilities.Aim", {
		check = function(_, aim)
			return finite(aim)
		end,
		perSecond = 15,
	}, function(player, aim)
		local state = stateOf(player)
		state.aim = aim
		local root = player.Character and World.root(player.Character)
		if root then
			for _, c in state.held do
				c.aim = reach(root, aim, rangeOf(List.BY_NAME[c.name].move, c.weapon))
			end
			for name, track in state.tracks do
				if track.ends < os.clock() then
					state.tracks[name] = nil
				else
					track.cast.aim = reach(root, aim, rangeOf(List.BY_NAME[name].move, track.cast.weapon))
				end
			end
		end
	end)
	Net.on("Abilities.Equip", {
		check = function(_, names)
			return type(names) == "table"
		end,
		perSecond = 4,
	}, function(player, names)
		equip(player, names, true)
	end)

	PlayerData.onLoaded(function(player, data)
		equip(player, data.Abilities.loadout, false)
	end)
	local function joined(player: Player)
		stateOf(player)
		player.CharacterRemoving:Connect(function(character)
			local state = stateOf(player)
			for _, c in state.held do
				c.held = false
			end
			table.clear(state.held)
			table.clear(state.charging)
			state.out = nil
			table.clear(state.recast)
			Cast.forget(character)
		end)
		player.CharacterAdded:Connect(function()
			local state = stateOf(player)
			setMana(player, ManaRules.MAX)
			table.clear(state.ready)
			Net.fire("Abilities.Loadout", player, state.loadout)
		end)
	end
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
	Players.PlayerAdded:Connect(joined)
	Players.PlayerRemoving:Connect(function(player)
		casters[player] = nil
	end)

	task.spawn(function()
		while true do
			local dt = task.wait(0.25)
			for player, state in casters do
				if not player.Parent then
					casters[player] = nil
					continue
				end
				local caster = player.Character
				local out = state.out
				if out and not (caster and able(caster) and weaponOf(caster) == out.weapon) then
					putAway(player, state)
				end
				if caster and not able(caster) then -- stunned or silenced: nothing is held on
					for slot, c in table.clone(state.held) do
						c.held = false
						state.held[slot] = nil
						tellSlot(player, slot, "stop", 0)
					end
					for slot in table.clone(state.charging) do
						release(player, state, slot)
					end
				end
				local mana = ManaRules.of(player)
				if mana < ManaRules.MAX and caster and Status.has(caster, "dry") then
					setMana(player, mana - ManaRules.REGEN * dt) -- takes back what came in by itself
				end
				if caster and World.living(caster) and World.root(caster) then
					local done = {}
					for _, name in state.loadout do
						local kind = List.BY_NAME[name].type
						local rule = Cast.ticking[kind]
						if rule and not done[kind] then
							done[kind] = true
							task.spawn(run, Cast.new(caster, name, caster:GetPivot().Position), rule)
						end
					end
				end
			end
		end
	end)
end

return Abilities
