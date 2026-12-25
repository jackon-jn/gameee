--!strict
-- Who fought which boss (docs/MVP-SPEC.md "Boss credit"): one BossCredit ledger for each standing boss, written from the
-- damage every hit really did (Combat's Harm) and from real help (Limbs calls `mended`). WorldEvent, RoamingBoss and
-- RoamingMiniBoss open a ledger when their boss stands up and pay whom it names when the boss falls. Kept by UserId, so
-- a player who drops out and comes back to this server keeps their part.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossCredit = require(ReplicatedStorage.Shared.BossCredit)
local Harm = require(script.Parent.Parent.Combat.Harm)
local Frontier = require(script.Parent.Parent.Frontier)

type Fight = { ledger: BossCredit.Ledger, counts: ((Player) -> boolean)? }

local fights: { [Model]: Fight } = {}

local Credit = {}

-- Starts the count for a boss that just stood up. `counts` may refuse the damage of a player (one out of its reach).
function Credit.open(model: Model, counts: ((Player) -> boolean)?): BossCredit.Ledger
	local ledger = BossCredit.new()
	fights[model] = { ledger = ledger, counts = counts }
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

-- `helper` gives a limb of `patient`, who stands at `at`, `restored` health back (Limbs checked and charged it): it
-- counts for every boss that stands within HELP_RANGE.
function Credit.mended(helper: Player, patient: Player, at: Vector3, restored: number)
	for model, fight in fights do
		if (model:GetPivot().Position - at).Magnitude <= BossCredit.HELP_RANGE then
			BossCredit.mended(fight.ledger, helper.UserId, patient.UserId, restored)
		end
	end
end

Harm.onDealt(function(attacker, target, damage)
	local fight = fights[target]
	local humanoid = if fight then target:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid then
		return
	end
	local player = if attacker then Players:GetPlayerFromCharacter(Harm.master(attacker)) else nil
	local counted = player and (not fight.counts or fight.counts(player))
	BossCredit.hit(
		fight.ledger,
		if player and counted then player.UserId else nil,
		damage,
		humanoid.Health,
		humanoid.MaxHealth
	)
end)

return Credit
