--!strict
-- Forge numbers and the pure strike rule both sides use (docs/MVP-SPEC.md, Forge): strike or stop, push your luck.
local Forge = {}

export type Rarity = { id: string, rank: number, value: number, color: Color3 }

-- `value`: the blade value from which a blade is this rarity.
Forge.RARITIES = {
	{ id = "Common", rank = 1, value = 0, color = Color3.fromRGB(205, 200, 190) },
	{ id = "Uncommon", rank = 2, value = 20, color = Color3.fromRGB(120, 205, 110) },
	{ id = "Rare", rank = 3, value = 50, color = Color3.fromRGB(90, 150, 255) },
	{ id = "Epic", rank = 4, value = 90, color = Color3.fromRGB(190, 110, 255) },
	{ id = "Legendary", rank = 5, value = 160, color = Color3.fromRGB(255, 190, 60) },
} :: { Rarity }

Forge.BASES = { "Blade", "Greatsword", "Axe", "Spear", "Warhammer" }
Forge.COOLDOWN = 2 -- seconds between one player's forges
Forge.MAX_DISTANCE = 14 -- studs from the anvil (or altar) the server accepts
Forge.PROMPT_DISTANCE = 10
Forge.ANNOUNCE_RANK = 4 -- Epic and better are announced to the whole server
Forge.DISPLAY_SECONDS = 6
Forge.IDLE_SECONDS = 20 -- a blade with no strike for this long is banked

-- Strikes (tuned with a simulation, 2026-12-18: stopping at Epic survives ~17% slow, ~31% on a heat streak).
Forge.MAX_VALUE = 160 -- a blade that reaches Legendary banks itself
Forge.GAIN_MIN = 6
Forge.GAIN_MAX = 10
Forge.SHATTER_BASE = 0.03 -- chance the first strike shatters the blade
Forge.SHATTER_STEP = 0.02 -- added per strike that has landed
Forge.SHATTER_MAX = 0.40
Forge.MIN_GAP = 0.2 -- seconds; a faster strike is ignored
Forge.STREAK_GAP = 0.6 -- a strike this soon after the last one adds heat
Forge.HEAT_MAX = 6 -- heat that makes the blade White-hot
Forge.WHITE_HOT = 1.0 -- seconds a White-hot blade cannot shatter
Forge.HOURLY_KEEP = 30 -- blades one player keeps per rolling hour; more are forged for show only
Forge.PITY = 5 -- shattered blades in a row before a Tempered forge
Forge.TEMPER_VALUE = 90 -- a Tempered blade cannot shatter below this value (Epic)

-- Altar offerings: session-only charges, server-held and mirrored to the player attribute `attribute`.
Forge.STEADY_FACTOR = 0.7
Forge.LONG_HEAT_BONUS = 1.0
export type Boost = {
	id: string,
	name: string,
	cost: string, -- item id
	count: number,
	charges: number,
	cap: number,
	attribute: string,
	text: string,
}
Forge.BOOSTS = {
	{
		id = "Steady",
		name = "Steady Hand",
		cost = "BladeCommon",
		count = 3,
		charges = 3,
		cap = 9,
		attribute = "ForgeSteady",
		text = "Shatter chance x0.7 for your next 3 forges",
	},
	{
		id = "LongHeat",
		name = "Long Heat",
		cost = "BladeUncommon",
		count = 2,
		charges = 3,
		cap = 9,
		attribute = "ForgeLongHeat",
		text = "White-hot lasts 1 s longer for your next 3 forges",
	},
	{
		id = "Ward",
		name = "Ward",
		cost = "BladeRare",
		count = 1,
		charges = 1,
		cap = 3,
		attribute = "ForgeWard",
		text = "Your next shatter is blocked",
	},
} :: { Boost }

function Forge.boost(id: string): Boost?
	for _, boost in Forge.BOOSTS do
		if boost.id == id then
			return boost
		end
	end
	return nil
end

function Forge.rarity(id: string): Rarity?
	for _, rarity in Forge.RARITIES do
		if rarity.id == id then
			return rarity
		end
	end
	return nil
end

-- The rarity a blade of this value banks as.
function Forge.rarityFor(value: number): Rarity
	local best = Forge.RARITIES[1]
	for _, rarity in Forge.RARITIES do
		if value >= rarity.value then
			best = rarity
		end
	end
	return best
end

-- The Inventory item a banked blade of this rarity becomes (src/shared/Items.luau).
function Forge.itemId(rarityId: string): string
	return "Blade" .. rarityId
end

-- `times` holds the clock times of the blades a player kept. Drops entries older than an hour (in place); returns
-- whether another blade may be kept and the seconds until the next slot frees (0 if it may).
function Forge.canKeep(times: { number }, now: number): (boolean, number)
	for i = #times, 1, -1 do
		if now - times[i] >= 3600 then
			table.remove(times, i)
		end
	end
	if #times < Forge.HOURLY_KEEP then
		return true, 0
	end
	local oldest = times[1]
	for _, time in times do
		oldest = math.min(oldest, time)
	end
	return false, math.max(0, oldest + 3600 - now)
end

export type Entry = { rarity: string, mutation: string?, at: number }

-- True when forge `a` ranks above `b` (Finest this server): higher rarity rank, then a mutation, then earlier.
function Forge.better(a: Entry, b: Entry): boolean
	local rarityA = Forge.rarity(a.rarity)
	local rarityB = Forge.rarity(b.rarity)
	local rankA = if rarityA then rarityA.rank else 0
	local rankB = if rarityB then rarityB.rank else 0
	if rankA ~= rankB then
		return rankA > rankB
	end
	local mutatedA = a.mutation ~= nil
	if mutatedA ~= (b.mutation ~= nil) then
		return mutatedA
	end
	return a.at < b.at
end

export type Blade = {
	value: number,
	landed: number, -- strikes that landed
	heat: number,
	lastAt: number, -- clock time of the last accepted strike
	hotUntil: number, -- clock time the White-hot state ends
	tempered: boolean,
	steady: boolean,
	longHeat: boolean,
}
export type Outcome = "Ignored" | "Landed" | "Warded" | "Shattered"

function Forge.newBlade(tempered: boolean, steady: boolean, longHeat: boolean): Blade
	return {
		value = 0,
		landed = 0,
		heat = 0,
		lastAt = -math.huge,
		hotUntil = -math.huge,
		tempered = tempered,
		steady = steady,
		longHeat = longHeat,
	}
end

-- The chance a strike at clock time `at` shatters the blade; 0 while White-hot or Tempered.
function Forge.risk(blade: Blade, at: number): number
	if at < blade.hotUntil or (blade.tempered and blade.value < Forge.TEMPER_VALUE) then
		return 0
	end
	local chance = math.min(Forge.SHATTER_MAX, Forge.SHATTER_BASE + Forge.SHATTER_STEP * blade.landed)
	return if blade.steady then chance * Forge.STEADY_FACTOR else chance
end

-- One strike at clock time `at`; changes `blade`. `roll` returns a uniform number in [0, 1). `ward` says the
-- player holds a Ward charge: a shatter roll then lands as "Warded" and the caller spends the charge.
function Forge.strike(blade: Blade, at: number, roll: () -> number, ward: boolean): Outcome
	if at - blade.lastAt < Forge.MIN_GAP or blade.value >= Forge.MAX_VALUE then
		return "Ignored"
	end
	local hot = at < blade.hotUntil
	local outcome: Outcome = "Landed"
	if roll() < Forge.risk(blade, at) then
		if not ward then
			blade.lastAt = at
			return "Shattered"
		end
		outcome = "Warded"
	end
	local gain = Forge.GAIN_MIN + math.floor(roll() * (Forge.GAIN_MAX - Forge.GAIN_MIN + 1))
	blade.value = math.min(Forge.MAX_VALUE, blade.value + gain)
	blade.landed += 1
	if not hot then
		blade.heat = if at - blade.lastAt <= Forge.STREAK_GAP then blade.heat + 1 else 1
		if blade.heat >= Forge.HEAT_MAX then
			blade.heat = 0
			blade.hotUntil = at + Forge.WHITE_HOT + (if blade.longHeat then Forge.LONG_HEAT_BONUS else 0)
		end
	end
	blade.lastAt = at
	return outcome
end

return Forge
