--!strict
-- What each drawn weapon does beyond its blows: passives that work on every hit, and one full blow after enough hits.
-- There are no skill buttons. Shared by Server.Systems.Combat.Powers (which runs them) and the client (effects and
-- texts). Shares are parts of the hit's own damage; `power` is in seconds of the weapon's damage a second; times in
-- seconds, distances in studs.
local WeaponPacks = require(script.Parent.WeaponPacks)
local WeaponStyles = require(script.Parent.WeaponStyles)

local WeaponPowers = {}

export type Passive = {
	kind: string, -- a key of KINDS
	name: string,
	text: string,
	status: string?, -- dot: the name shown on the target
	share: number,
	time: number?, -- dot, haste
	below: number?, -- execute: under this share of the target's health
}

-- Each hit that strikes someone fills the weapon by one. Once it holds `every - 1`, the next click is the last hit of
-- the combo, with `power` more damage; a weapon with a `drain` stabs first and heals for that share of the stab. It
-- stays full until that hit strikes someone.
-- A burst that does its damage round the place its shot ends: everyone within `radius` is dragged to the middle and
-- thrown into the sky (StormLift), and `delay` seconds later the blow falls, drives them into the ground and strikes
-- whoever else is within `blast` of the middle.
-- A blade's storm starts round the one its last cut struck and does the `power`; the cut has done its own damage.
-- `held`: "sky" (nil) throws them up, "middle" only drags them in and holds them there, "still" holds them where they
-- stand. `beats`: seconds into the storm of blows before the last one, which falls at `delay`; all share the damage.
export type Storm = { radius: number, delay: number, blast: number, held: string?, beats: { number }? }
export type Burst = {
	name: string,
	text: string,
	every: number,
	power: number,
	drain: number,
	storm: Storm?,
}

export type Powers = { passives: { Passive }, burst: Burst }

WeaponPowers.KINDS = { dot = true, leech = true, execute = true, splash = true, ramp = true, haste = true }
WeaponPowers.MOST = 5 -- hits that ramp and haste add up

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
local function splash(name: string, share: number): Passive
	return {
		kind = "splash",
		name = name,
		share = share,
		text = `Foes near the struck one take {percent(share)} of the hit`,
	}
end
local function ramp(name: string, share: number): Passive
	return {
		kind = "ramp",
		name = name,
		share = share,
		text = `Each hit in a row on the same foe does {percent(share)} more, up to {percent(share * WeaponPowers.MOST)}`,
	}
end
local function haste(name: string, share: number, time: number): Passive
	return {
		kind = "haste",
		name = name,
		share = share,
		time = time,
		text = `Each hit makes you attack {percent(share)} faster for {time} s, up to {percent(
			share * WeaponPowers.MOST
		)}`,
	}
end

WeaponPowers.MAKE = { dot = dot, leech = leech, execute = execute, splash = splash, ramp = ramp, haste = haste } :: any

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

for id, pack in WeaponPacks do
	local passives = {}
	for _, row in pack.powers.passives do
		table.insert(passives, WeaponPowers.MAKE[row[1]](table.unpack(row, 2)))
	end
	WeaponPowers.DATA[id] = { passives = passives, burst = pack.powers.burst }
end

-- What one hit's damage is multiplied by; `health` is the share of health the target has left, `row` the hits in a row it
-- has taken before this one.
function WeaponPowers.scale(id: string, health: number, row: number): number
	local factor = 1
	for _, p in WeaponPowers.DATA[id].passives do
		if p.kind == "execute" and health < (p.below :: number) then
			factor += p.share
		elseif p.kind == "ramp" then
			factor += p.share * math.min(row, WeaponPowers.MOST)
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
