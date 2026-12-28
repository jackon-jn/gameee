--!strict
-- Every ability of the game as data (pure): what it is called, what it costs, how the body casts it, how it is aimed.
-- Data/<Type> is generated from the designs; Moves/<Type> is written by hand. What it does: server Systems/Abilities/Types.
-- What it looks like: client AbilityFx/Looks. An ability's name is its id everywhere.
local WeaponAnims = require(script.Parent.WeaponAnims)

export type Move = {
	keys: { WeaponAnims.Row }, -- the body, same columns as a weapon clip
	hit: number, -- seconds until the effect leaves the hands
	range: number?, -- studs the aim point may be away (default 90)
	charge: number?, -- hold the key up to this many seconds; let go to cast
	channel: number?, -- keeps working while the key is held, up to this many seconds
	track: number?, -- seconds after the press in which the ability still follows the mouse
	hold: number?, -- charging or channelling: the clip waits at this time until the key is let go
	ready: number?, -- stays in hand this many seconds: click to throw or lob, same key to put away (see Casting). With `channel`: it works while the attack button is held
	place: number?, -- in hand and while held, a ground circle of this radius follows the aim
	area: number?, -- while a `charge` is held, a ground circle of this radius shows on the aim ...
	grow: number?, -- ... and grows by this many studs until the charge is full
	dive: number?, -- the caster shoots up, looks round in first person and falls where they look, at most this many studs from the start
	root: number?, -- seconds the feet are slowed at the start (never above 0.4)
	cooldown: number?,
	mana: number?,
}
export type Ability = {
	name: string,
	type: string,
	style: string,
	role: string,
	rarity: string,
	text: string,
	versus: string,
	earn: string,
	myth: string,
	cooldown: number,
	mana: number,
	move: Move,
}
-- What a player reads about a passive: what it does, and one line for each state it can be in. `on` has a line per level.
export type Passive = {
	name: string,
	text: string,
	ready: string,
	on: { string },
	wait: string,
}
export type Type = {
	name: string,
	color: Color3,
	status: string,
	rule: string,
	weakness: string,
	same: string,
	passives: { Passive },
	abilities: { Ability },
}

local Abilities = {}

Abilities.TYPES = { "Fire" }
Abilities.STYLES = {
	"Burst mage",
	"Battle mage",
	"Shooter",
	"Controller",
	"Assassin",
	"Duelist",
	"Bruiser",
	"Tank",
	"Support",
	"Trickster",
	"Summoner",
}
Abilities.KEYS = 3 -- ability keys: Q E R
Abilities.SLOTS = 6 -- two sets of KEYS; the swap key changes between them
Abilities.BLOW = 12 -- ability damage counts in these "blows"
Abilities.MONSTER = 3 -- times that against monsters: weapons hit for 25 to 180 there, a player has 100 health
Abilities.LAYERS = 5 -- most layers of one type's status on a target
Abilities.LAYER_TIME = 6 -- seconds a status stays after the last hit of its type
Abilities.RANGE = 90
Abilities.LOCK = 0.4 -- longest time a cast may hold the feet back
Abilities.START = { "Flicked Sun", "Breathe Out", "Running Fire", "Lift the Field", "The Burning House", "Flicker" }

-- Used by an ability whose own move is not written yet: one hand forward.
Abilities.PLAIN = {
	hit = 0.16,
	keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.16, 95, 5, 0, 0, -25, 15, 0, 8, 25, 0, 0.3, 0, 0, 0 },
		{ 0.3, 88, 8, 0, 0, -18, 12, 0, 5, 15, 0, 0.2, 0, 0, 0 },
		{ 0.5, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
} :: Move

Abilities.BY_TYPE = {} :: { [string]: Type }
Abilities.BY_NAME = {} :: { [string]: Ability }
Abilities.PASSIVES = {} :: { [string]: Passive }

for _, kind in Abilities.TYPES do
	local data = require((script :: any).Data[kind]) :: any
	local moves = require((script :: any).Moves[kind]) :: any
	for _, ability in data.abilities do
		local move: Move = moves[ability.name] or Abilities.PLAIN
		ability.type = kind
		ability.move = move
		ability.cooldown = move.cooldown or ability.cooldown
		ability.mana = move.mana or ability.mana
		Abilities.BY_NAME[ability.name] = ability
	end
	for _, passive in data.passives do
		Abilities.PASSIVES[passive.name] = passive
	end
	Abilities.BY_TYPE[kind] = data
end

-- A loadout from anywhere (a client, a save), made safe: known names, no repeats, exactly SLOTS of them.
function Abilities.loadout(names: any): { string }
	local list, seen = {}, {}
	for _, source in { names, Abilities.START } do
		if type(source) == "table" then
			for i = 1, Abilities.SLOTS do
				local name = source[i]
				if
					type(name) == "string"
					and Abilities.BY_NAME[name]
					and not seen[name]
					and #list < Abilities.SLOTS
				then
					seen[name] = true
					table.insert(list, name)
				end
			end
		end
	end
	return list
end

return Abilities
