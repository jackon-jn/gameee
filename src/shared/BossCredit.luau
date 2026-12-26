--!strict
-- Who earned a boss's reward and how much of it (docs/MVP-SPEC.md "Boss credit"): pure bookkeeping, fed by the server's
-- WorldEvent/Credit. Checked by BossCredit.spec.
local BossCredit = {}

BossCredit.MIN_SHARE = 0.02 -- of the boss's health a player must have taken off to be paid
BossCredit.FLOOR = 0.6 -- of the full reward for everyone who is paid; the rest follows their damage against the top one's
BossCredit.HELP_RANGE = 150 -- studs from the boss within which mending a fighter counts
BossCredit.FIGHTING_FOR = 30 -- seconds since a player last hurt the boss that they still count as one of its fighters
BossCredit.SCALE_PER = 0.7 -- of its base health, added for each fighter after the first
BossCredit.SCALE_CAP = 8 -- fighters past this add no more

local WHOLE = 1e-6 -- share of health under which a boss counts as unhurt

-- Players by UserId. `dealt` is the damage of each that still stands, as a share of the boss's whole health, so more or
-- less MaxHealth moves nothing. `mended` lists the players each helper mended, `tended` who did what the site asked for.
-- `left` is the boss's share of health after the last hit, and `last` who dealt that hit (nil: nobody who counts).
-- `since` is os.clock() of the first hit on it while it was whole: when this fight began.
export type Ledger = {
	dealt: { [number]: number },
	mended: { [number]: { [number]: boolean } },
	tended: { [number]: boolean },
	left: number,
	last: number?,
	since: number,
}

function BossCredit.new(): Ledger
	return { dealt = {}, mended = {}, tended = {}, left = 1, since = os.clock() }
end

-- What a boss's base health is multiplied by while `fighters` players fight it. Less than one more for each, so a group
-- is always quicker than one of them alone.
function BossCredit.scale(fighters: number): number
	return 1 + BossCredit.SCALE_PER * (math.clamp(fighters, 1, BossCredit.SCALE_CAP) - 1)
end

-- One hit of `damage` that left the boss at `health`, by `who` (nil: it counts for nobody). Damage past the health that
-- was left counts for nothing. What the boss lost since the last hit without one (a staggered golem takes half as much
-- again) goes to who dealt that hit. What it healed since comes off everyone's part alike, and a boss that healed up
-- again owes nobody, helpers included. Help given before anybody hurt it still counts.
function BossCredit.hit(ledger: Ledger, who: number?, damage: number, health: number, maxHealth: number)
	local before = if health > 0 then math.min((health + damage) / maxHealth, 1) else ledger.left
	if ledger.last and before < ledger.left then
		ledger.dealt[ledger.last] += ledger.left - before
	end
	local wasHurt = 1 - ledger.left >= WHOLE
	ledger.left = math.max(health, 0) / maxHealth
	ledger.last = who
	local sum = 0
	for _, share in ledger.dealt do
		sum += share
	end
	local standing = 1 - before
	if standing < WHOLE then
		ledger.since = os.clock()
	end
	if wasHurt and standing < WHOLE then
		ledger.mended = {}
		ledger.tended = {}
	end
	if sum > standing then
		for id, share in ledger.dealt do
			ledger.dealt[id] = share * standing / sum
		end
	end
	if who then
		ledger.dealt[who] = (ledger.dealt[who] or 0) + math.min(damage / maxHealth, before)
	end
end

-- `helper` gave `patient` `restored` health back. Only real healing of somebody who is already in the fight counts.
function BossCredit.mended(ledger: Ledger, helper: number, patient: number, restored: number)
	if restored <= 0 or (ledger.dealt[patient] or 0) <= 0 then
		return
	end
	local patients = ledger.mended[helper] or {}
	patients[patient] = true
	ledger.mended[helper] = patients
end

-- `helper` did what the site asks for in the fight (the server has checked it: WorldEvent/Fire).
function BossCredit.tended(ledger: Ledger, helper: number)
	ledger.tended[helper] = true
end

-- The part of the full reward (FLOOR to 1) for each player who earned one: everybody who dealt at least MIN_SHARE, and
-- at FLOOR whoever mended one of them or tended the site. It is no split: nobody's part gets smaller because more
-- people fought.
function BossCredit.parts(ledger: Ledger): { [number]: number }
	local top = 0
	for _, share in ledger.dealt do
		top = math.max(top, share)
	end
	local parts: { [number]: number } = {}
	for id, share in ledger.dealt do
		if share >= BossCredit.MIN_SHARE then
			parts[id] = BossCredit.FLOOR + (1 - BossCredit.FLOOR) * share / top
		end
	end
	for helper, patients in ledger.mended do
		for patient in patients do
			if not parts[helper] and (ledger.dealt[patient] or 0) >= BossCredit.MIN_SHARE then
				parts[helper] = BossCredit.FLOOR
			end
		end
	end
	for helper in ledger.tended do
		parts[helper] = parts[helper] or BossCredit.FLOOR
	end
	return parts
end

-- For the server's book: which part of all the damage done to it each player did who is paid, 0 to 1. A helper who
-- never hurt it is in it with 0.
function BossCredit.shares(ledger: Ledger): { [number]: number }
	local sum = 0
	for _, share in ledger.dealt do
		sum += share
	end
	local shares: { [number]: number } = {}
	for id in BossCredit.parts(ledger) do
		shares[id] = if sum > 0 then (ledger.dealt[id] or 0) / sum else 0
	end
	return shares
end

-- Hands each earner their reward. One who errors is reported and costs nobody else theirs.
function BossCredit.each<K>(earned: { [K]: number }, give: (K, number) -> (), report: (K, any) -> ())
	for who, part in earned do
		local ok, err: any = pcall(give, who, part)
		if not ok then
			report(who, err)
		end
	end
end

return BossCredit
