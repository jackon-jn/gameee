--!strict
-- Who fought which boss (docs/MVP-SPEC.md "Boss credit"): one BossCredit ledger for each standing boss, written from the
-- damage every hit really did (Combat's Harm) and from real help (Limbs calls `mended`). WorldEvent, RoamingBoss,
-- RoamingMiniBoss and SeaMonsters open a ledger when their boss stands up and pay whom it names when the boss falls. Kept
-- by UserId, so a player who drops out and comes back to this server keeps their part. The same hits set the boss's
-- health: more of it for each player who fights it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossCredit = require(ReplicatedStorage.Shared.BossCredit)
local Status = require(script.Parent.Parent.Abilities.Status)
local Harm = require(script.Parent.Parent.Combat.Harm)
local Frontier = require(script.Parent.Parent.Frontier)

type Fight = {
	ledger: BossCredit.Ledger,
	counts: ((Player) -> boolean)?,
	base: number, -- the health it stood up with
	struck: { [number]: number }, -- by UserId: when each player last hurt it
	heldUntil: number, -- os.clock() before which its health is not set
}

-- Cracked Luck (Abilities/Types/Mirrors) takes half of what its target heals and cannot tell more health from healing.
-- Its loop runs up to this much longer than its mark.
local LUCK_TAIL = 2

local fights: { [Model]: Fight } = {}

local Credit = {}

-- Starts the count for a boss that just stood up. `counts` may refuse the damage of a player (one out of its reach).
function Credit.open(model: Model, counts: ((Player) -> boolean)?): BossCredit.Ledger
	local ledger = BossCredit.new()
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	fights[model] = { ledger = ledger, counts = counts, base = humanoid.MaxHealth, struck = {}, heldUntil = 0 }
	model.Destroying:Once(function()
		fights[model] = nil
	end)
	return ledger
end

-- The players to pay for a boss that fell at `at`, each with their part of the full reward. They may stand anywhere or
-- have died just before the fall, but a sealed region pays nobody (Frontier.allows).
function Credit.earned(ledger: BossCredit.Ledger, at: Vector3): { [Player]: number }
	local parts = BossCredit.parts(ledger)
	local earned: { [Player]: number } = {}
	for _, player in Players:GetPlayers() do
		local part = parts[player.UserId]
		if part and Frontier.allows(player, at) then
			earned[player] = part
		end
	end
	return earned
end

-- Pays everyone `earned` names through `give`; `boss` names the fight in the warning when one player's pay errors.
function Credit.pay(ledger: BossCredit.Ledger, at: Vector3, boss: string, give: (Player, number) -> ())
	BossCredit.each(Credit.earned(ledger, at), give, function(player: Player, err: any)
		warn(`[Credit] {boss}: pay for {player.UserId} failed: {err}`)
	end)
end

-- `helper` gives a limb of `patient`, who stands at `at`, `restored` health back (Limbs checked and charged it): it
-- counts for every boss that stands within HELP_RANGE.
function Credit.mended(helper: Player, patient: Player, at: Vector3, restored: number)
	for model, fight in fights do
		if (model:GetPivot().Position - at).Magnitude <= BossCredit.HELP_RANGE then
			BossCredit.mended(fight.ledger, helper.UserId, patient.UserId, restored)
		end
	end
end

-- As much health as its fighters call for, keeping the share of it that is left. A fighter hurt it in the last
-- FIGHTING_FOR seconds and has done enough to be paid, so nobody makes it tougher for others with a tap now and then.
local function rescale(fight: Fight, model: Model, humanoid: Humanoid)
	if Status.has(model, "CrackedLuck") then
		fight.heldUntil = os.clock() + LUCK_TAIL
	end
	if os.clock() < fight.heldUntil then
		return
	end
	local fighters = 0
	for id, at in fight.struck do
		if os.clock() - at > BossCredit.FIGHTING_FOR then
			fight.struck[id] = nil
		elseif (fight.ledger.dealt[id] or 0) >= BossCredit.MIN_SHARE then
			fighters += 1
		end
	end
	local most = math.round(fight.base * BossCredit.scale(fighters))
	if humanoid.Health <= 0 or most == humanoid.MaxHealth then
		return
	end
	local left = humanoid.Health / humanoid.MaxHealth
	humanoid.MaxHealth = most
	humanoid.Health = most * left
end

Harm.onDealt(function(attacker, target, damage)
	local fight = fights[target]
	local humanoid = if fight then target:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid then
		return
	end
	local player = if attacker then Players:GetPlayerFromCharacter(Harm.master(attacker)) else nil
	local counted = player and (not fight.counts or fight.counts(player))
	local who = if player and counted then player.UserId else nil
	BossCredit.hit(fight.ledger, who, damage, humanoid.Health, humanoid.MaxHealth)
	if who then
		fight.struck[who] = os.clock()
	end
	rescale(fight, target, humanoid)
end)

return Credit
