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
local Pvp = require(ReplicatedStorage.Shared.Pvp)
local SkillEffects = require(ReplicatedStorage.Shared.SkillEffects)
local Status = require(script.Parent.Parent.Abilities.Status)
local World = require(script.Parent.Parent.Abilities.World)

local DASH_SPEED = MovementConfig.DASH_SPEED * 0.9 -- studs/s along the ground, 65; the fastest boosted sprint is 58

type State = {
	readyAt: { [string]: number }, -- rune id to the os.clock() at which it works again
	opening: { foe: Model, ends: number }?, -- the parried foe the next weapon hit is stronger on
	hits: number, -- weapon hits since the last mana from them
	dashed: number, -- os.clock() of the last frame seen dashing
	fast: boolean, -- as fast as a dash in the last frame, whatever moved the body
	blow: { at: number, lost: number }?, -- the last blow that landed, for a dash seen just after it
}

return function(has: (player: Player, id: string) -> boolean)
	local states: { [Player]: State } = {}
	local returning = false -- while a parry throws a blow back: Slow Poison must not lift it over its cap
	local staggered: { [Model]: boolean } = {} -- foes that Stagger leaves alone for now

	local function stateOf(player: Player): State
		local state = states[player]
		if not state then
			state = { readyAt = {}, hits = 0, dashed = -math.huge, fast = false }
			states[player] = state
		end
		return state
	end

	local function ready(player: Player, id: string): boolean
		return SkillEffects.ready(stateOf(player).readyAt, id, os.clock())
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

	-- What follows a dodged blow, on time or late.
	local function dodged(player: Player, body: Model)
		-- A count for the client's cue, the same one a blow stepped out of adds to. Nothing on the server reads it.
		body:SetAttribute("Dodge", (tonumber(body:GetAttribute("Dodge")) or 0) + 1)
		if has(player, "dodge_3") then
			giveStamina(player, P.dodge_3.stamina)
		end
		if has(player, "dodge_4") and ready(player, "dodge_4") then
			Status.cleanse(body)
		end
		if has(player, "dodge_5") then
			Status.speed(body, "tailwind", 1 + P.dodge_5.share, P.dodge_5.lasts)
		end
		if has(player, "dodge_6") and ready(player, "dodge_6") then
			task.defer(Status.hide, body, P.dodge_6.lasts) -- a blow reveals, so only after this one is over
		end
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
		if has(player, "parry_4") and not staggered[attacker] then
			staggered[attacker] = true
			task.delay(P.parry_4.every, function()
				staggered[attacker] = nil
			end)
			Status.speed(attacker, "stagger", 1 - P.parry_4.share, P.parry_4.lasts, target)
		end
		if has(player, "parry_6") then
			local back = math.min(damage * P.parry_6.share, P.parry_6.most)
			if Players:GetPlayerFromCharacter(attacker) then
				back /= Pvp.SHARE -- `damage` is already cut to it, and Harm.deal cuts again
			end
			-- A tick: it is no strike, so it cannot be parried back and sets off nothing that a hit would.
			returning = true
			local ok, problem = pcall(Harm.deal, target, attacker, back, "tick" :: "tick")
			returning = false -- whatever happened, or Slow Poison would stay off for everybody
			if not ok then
				error(problem, 0)
			end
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
		if
			kind ~= "tick"
			and has(player, "dodge_1")
			and SkillEffects.onTime(os.clock(), stateOf(player).dashed, has(player, "dodge_2"))
			and ready(player, "dodge_1")
		then
			damage *= 1 - P.dodge_1.share
			dodged(player, target)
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

	Harm.onDealt(function(attacker, target, damage, kind)
		local player = Players:GetPlayerFromCharacter(target)
		if player and kind ~= "tick" and attacker ~= target and has(player, "dodge_1") then
			stateOf(player).blow = { at = os.clock(), lost = damage }
		end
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
			if ailment then
				local at, felledPlayer = root.Position, Players:GetPlayerFromCharacter(target) ~= nil
				-- Later: a burn that fells the foe does so while Status goes through its lists.
				task.defer(function()
					local near = SkillEffects.spreadTo(World.around(body, at, P.ailment_4.range), function(model: Model)
						return Players:GetPlayerFromCharacter(model) ~= nil
					end, felledPlayer)
					if near then
						Status.add(near, ailment, body, P.ailment_4.layers)
					end
				end)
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

	-- With lag the dash is seen only after the blow it was pressed against: the part it would have kept comes back now.
	local function dodgeLate(player: Player, body: Model, humanoid: Humanoid)
		local state, now = stateOf(player), os.clock()
		local blow = state.blow
		if blow and SkillEffects.late(now, blow.at, player:GetNetworkPing()) and ready(player, "dodge_1") then
			humanoid.Health += SkillEffects.giveBack(blow.lost, humanoid.Health, humanoid.MaxHealth)
			dodged(player, body)
		end
	end

	-- A dash is the client's own move, so the server knows one by its speed. Being carried or thrown is no dash.
	RunService.Heartbeat:Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = World.root(character)
			local humanoid = World.living(character)
			if not character or not root or not humanoid or not has(player, "dodge_1") then
				continue
			end
			local state = stateOf(player)
			local was = state.fast
			state.fast = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude >= DASH_SPEED
			if
				state.fast
				and not humanoid.PlatformStand
				and not root:FindFirstChild("Shove") -- Combat.Shove and Cast.push move a body as fast as a dash
				and not root:FindFirstChild("AbilityPush")
				and not character:GetAttribute("Stunned")
				and not player:GetAttribute("Riding")
				and player:GetAttribute("Surfing") == nil
			then
				if not was then -- a push that just ended leaves the body fast, and starts no dash
					dodgeLate(player, character, humanoid)
				end
				state.dashed = os.clock()
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end
