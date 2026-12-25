--!strict
-- What each drawn weapon does beyond its blows: passives that work on every hit, and one full blow after enough hits.
-- There are no skill buttons. Shared by Server.Systems.Combat.Powers (which runs them) and the client (effects and
-- texts). Shares are parts of the hit's own damage; `power` is in seconds of the weapon's damage a second; times in
-- seconds, distances in studs.
local WeaponStyles = require(script.Parent.WeaponStyles)

local WeaponPowers = {}

export type Passive = {
	kind: string, -- a key of KINDS
	name: string,
	text: string,
	status: string?, -- dot: the name shown on the target
	share: number,
	time: number?, -- dot
	below: number?, -- execute: under this share of the target's health
}

-- Each hit that strikes someone fills the weapon by one. Once it holds `every - 1`, the next click is the last hit of
-- the combo, with `power` more damage; a weapon with a `drain` stabs first and heals for that share of the stab. It
-- stays full until that hit strikes someone.
-- A burst that does its damage round the place its shot ends: everyone within `radius` is dragged to the middle and
-- thrown into the sky (StormLift), and `delay` seconds later the blow falls, drives them into the ground and strikes
-- whoever else is within `blast` of the middle.
export type Storm = { radius: number, delay: number, blast: number }
export type Burst = {
	name: string,
	text: string,
	every: number,
	power: number,
	drain: number,
	storm: Storm?,
}

export type Powers = { passives: { Passive }, burst: Burst }

WeaponPowers.KINDS = { dot = true, leech = true, execute = true }

local function percent(share: number): string
	return `{math.round(share * 100)}%`
end

local function dot(name: string, status: string, share: number, time: number): Passive
	return {
		kind = "dot",
		name = name,
		status = status,
		share = share,
		time = time,
		text = `Hits leave {status}: {percent(share)} more damage over {time} s`,
	}
end
local function leech(name: string, share: number): Passive
	return { kind = "leech", name = name, share = share, text = `Heals you for {percent(share)} of the damage` }
end
local function execute(name: string, below: number, share: number): Passive
	return {
		kind = "execute",
		name = name,
		below = below,
		share = share,
		text = `+{percent(share)} damage to foes under {percent(below)} health`,
	}
end

WeaponPowers.DATA = {
	SoulSword = {
		passives = {
			leech("Soul Drinker", 0.08),
			dot("Torn Soul", "Soul Rend", 0.25, 3),
			execute("Last Breath", 0.3, 0.5),
		},
		burst = {
			name = "The Blade Made Whole",
			text = "Five hits fill the blade. The sixth tears out the soul, heals you, and ends in a heavy cut",
			every = 6,
			power = 1.6,
			drain = 0.5,
		},
	},
	SunSpear = {
		passives = {
			dot("Scouring Wind", "Scour", 0.3, 3),
			leech("Oasis", 0.05),
			execute("Buried Alive", 0.3, 0.5),
		},
		burst = {
			name = "Sandstorm",
			text = "Five hits fill the hourglass. The sixth raises a sandstorm that drags everyone in it to its middle and into the sky, and a giant Sun Spear nails them to the ground",
			every = 6,
			power = 1.6,
			drain = 0,
			storm = { radius = 13, delay = 1.3, blast = 6 },
		},
	},
} :: { [string]: Powers }

-- What one hit's damage is multiplied by; `health` is the share of health the target has left.
function WeaponPowers.scale(id: string, health: number): number
	local factor = 1
	for _, p in WeaponPowers.DATA[id].passives do
		if p.kind == "execute" and health < (p.below :: number) then
			factor += p.share
		end
	end
	return factor
end

-- Whether a weapon that holds `count` hits makes its full blow next.
function WeaponPowers.full(id: string, count: unknown): boolean
	local powers = WeaponPowers.DATA[id]
	return powers ~= nil and type(count) == "number" and count >= powers.burst.every - 1
end

-- What the full blow adds to the damage.
function WeaponPowers.burstDamage(id: string): number
	return math.round(WeaponPowers.DATA[id].burst.power * WeaponStyles.dps(WeaponStyles.DATA[id].tier))
end

return WeaponPowers
