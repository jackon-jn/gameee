--!strict
-- What the taken runes do in a fight (docs/MVP-SPEC.md "Skill tree"). All of it is decided and applied here on the
-- server with the numbers of Shared.SkillTree.POWER: it listens to Harm (blows, parries) and to Status (ailments that
-- react), and asks `has` whether the fighter carries the rune. Only stamina lives on the client: that gets told an amount.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cast = require(script.Parent.Parent.Abilities.Cast)
local Harm = require(script.Parent.Parent.Combat.Harm)
local Mana = require(script.Parent.Parent.Mana)
local ManaRules = require(ReplicatedStorage.Shared.Mana)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local P = require(ReplicatedStorage.Shared.SkillTree).POWER
local Status = require(script.Parent.Parent.Abilities.Status)
local World = require(script.Parent.Parent.Abilities.World)

local DASH_SPEED = MovementConfig.DASH_SPEED * 0.9 -- studs/s along the ground, 65; the fastest boosted sprint is 58
local DASH_GRACE = 0.1 -- s a dash still counts after its last fast frame: the server sees it a little late

type State = {
	readyAt: { [string]: number }, -- rune id to the os.clock() at which it works again
	opening: { foe: Model, ends: number }?, -- the parried foe the next weapon hit is stronger on
	hits: number, -- weapon hits since the last mana from them
	dashed: number, -- os.clock() of the last frame seen dashing
}

return function(has: (player: Player, id: string) -> boolean)
	local states: { [Player]: State } = {}
	local returning = false -- while a parry throws a blow back: Slow Poison must not lift it over its cap

	local function stateOf(player: Player): State
		local state = states[player]
		if not state then
			state = { readyAt = {}, hits = 0, dashed = -math.huge }
			states[player] = state
		end
		return state
	end

	-- True at most once in the rune's `every` seconds.
	local function ready(player: Player, id: string): boolean
		local readyAt, now = stateOf(player).readyAt, os.clock()
		if now < (readyAt[id] or 0) then
			return false
		end
		readyAt[id] = now + P[id].every
		return true
	end

	local function heal(body: Model, share: number)
		local humanoid = World.living(body)
		if humanoid then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * share)
		end
	end

	local function giveMana(player: Player, body: Model, amount: number)
		if Cast.onMana and not Status.has(body, "dry") then
			Cast.onMana(player, amount)
		end
	end

	-- A running total, so two gifts in one frame both arrive.
	local function giveStamina(player: Player, amount: number)
		player:SetAttribute("StaminaGiven", ((player:GetAttribute("StaminaGiven") :: number?) or 0) + amount)
	end

	Harm.parryWindow = function(target)
		local player = Players:GetPlayerFromCharacter(target)
		return if player and has(player, "parry_3") then P.parry_3.window else 0
	end

	Harm.onParry(function(attacker, target, damage)
		local player = Players:GetPlayerFromCharacter(target)
		if not player then
			return
		end
		if has(player, "parry_1") then
			giveStamina(player, P.parry_1.stamina)
		end
		if has(player, "parry_5") and ready(player, "parry_5") then
			heal(target, P.parry_5.heal)
		end
		if not attacker then
			return
		end
		if has(player, "parry_2") then
			stateOf(player).opening = { foe = attacker, ends = os.clock() + P.parry_2.lasts }
		end
		if has(player, "parry_4") then
			Status.speed(attacker, "stagger", 1 - P.parry_4.share, P.parry_4.lasts, target)
		end
		if has(player, "parry_6") then
			-- A tick: it is no strike, so it cannot be parried back and sets off nothing that a hit would.
			returning = true
			Harm.deal(target, attacker, math.min(damage * P.parry_6.share, P.parry_6.most), "tick")
			returning = false
		end
	end)

	Harm.filter(function(attacker, target, damage, kind)
		local player = attacker and Players:GetPlayerFromCharacter(Harm.master(attacker))
		if not player then
			return damage
		elseif kind == "tick" then
			return damage * (if has(player, "ailment_3") and not returning then 1 + P.ailment_3.share else 1)
		elseif kind == "ability" then
			return damage * (if has(player, "mana_3") then 1 + P.mana_3.share else 1)
		end
		if has(player, "ailment_6") then
			for _, layers in Status.all(target) do
				if layers >= P.ailment_6.layers then
					damage *= 1 + P.ailment_6.share
					break
				end
			end
		end
		local state = stateOf(player)
		local opening = state.opening
		if opening and opening.foe == target then
			state.opening = nil
			if os.clock() <= opening.ends then
				damage *= 1 + P.parry_2.share
			end
		end
		return damage
	end)

	-- After the guard, for the blow that really lands.
	Harm.last(function(attacker, target, damage, kind)
		local player = Players:GetPlayerFromCharacter(target)
		local humanoid = World.living(target)
		if not player or not humanoid or damage <= 0 or attacker == target then
			return damage
		end
		local window = DASH_GRACE + (if has(player, "dodge_2") then P.dodge_2.window else 0)
		if
			kind ~= "tick"
			and has(player, "dodge_1")
			and os.clock() - stateOf(player).dashed <= window
			and ready(player, "dodge_1")
		then
			damage *= 1 - P.dodge_1.share
			if has(player, "dodge_3") then
				giveStamina(player, P.dodge_3.stamina)
			end
			if has(player, "dodge_4") and ready(player, "dodge_4") then
				Status.cleanse(target)
			end
			if has(player, "dodge_5") then
				Status.speed(target, "tailwind", 1 + P.dodge_5.share, P.dodge_5.lasts)
			end
			if has(player, "dodge_6") and ready(player, "dodge_6") then
				task.defer(Status.hide, target, P.dodge_6.lasts) -- a blow reveals, so only after this one is over
			end
		end
		if
			has(player, "mana_5")
			and damage > humanoid.MaxHealth * P.mana_5.over
			and Mana.trySpend(player, P.mana_5.cost)
		then
			damage *= 1 - P.mana_5.share
		end
		return damage
	end)

	Harm.onDealt(function(attacker, target, _, kind)
		local body = attacker and Harm.master(attacker)
		local player = body and Players:GetPlayerFromCharacter(body)
		if not body or not player or Harm.ally(body, target) then
			return
		end
		if kind == "ability" and has(player, "mana_1") and ready(player, "mana_1") then
			local low = has(player, "mana_4") and ManaRules.of(player) < P.mana_4.below
			giveMana(player, body, P.mana_1.mana * (if low then P.mana_4.times else 1))
		elseif kind == "weapon" and has(player, "mana_2") then
			local state = stateOf(player)
			state.hits += 1
			if state.hits >= P.mana_2.hits and ready(player, "mana_2") then
				state.hits = 0
				giveMana(player, body, P.mana_2.mana)
			end
		end

		local humanoid = target:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health > 0 then
			return
		end
		if has(player, "mana_6") and ready(player, "mana_6") then
			giveMana(player, body, P.mana_6.mana)
		end
		local root = World.root(target)
		if has(player, "ailment_4") and root then
			local ailment, most = nil :: string?, 0
			for name, layers in Status.all(target) do
				if layers > most then
					ailment, most = name, layers
				end
			end
			local near = if ailment then World.around(body, root.Position, P.ailment_4.range)[1] else nil
			if ailment and near then
				Status.add(near, ailment, body, P.ailment_4.layers)
			end
		end
	end)

	Status.onReaction = function(target, by, older)
		local body = Harm.master(by)
		local player = Players:GetPlayerFromCharacter(body)
		if not player or Harm.ally(body, target) then
			return
		end
		if has(player, "ailment_1") then
			Status.speed(target, "crosscurrent", 1 - P.ailment_1.share, P.ailment_1.lasts, body)
		end
		if has(player, "ailment_5") and ready(player, "ailment_5") then
			heal(body, P.ailment_5.heal)
		end
		if has(player, "ailment_2") then
			Status.add(target, older, body, P.ailment_2.layers)
		end
	end

	-- A dash is the client's own move, so the server knows one by its speed. Being carried or thrown is no dash.
	RunService.Heartbeat:Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = World.root(character)
			local humanoid = World.living(character)
			if
				character
				and root
				and humanoid
				and has(player, "dodge_1")
				and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude >= DASH_SPEED
				and not humanoid.PlatformStand
				and not root:FindFirstChild("Shove") -- Combat.Shove pushes as fast as a dash
				and not character:GetAttribute("Stunned")
				and not player:GetAttribute("Riding")
				and player:GetAttribute("Surfing") == nil
			then
				stateOf(player).dashed = os.clock()
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end
