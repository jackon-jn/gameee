--!strict
-- The admin commands (docs/spec/PHASE1.md): which arguments each one takes, and the places `goto` knows. The server
-- checks every call against its own copy of this table; the panel only lists from it. Who is an admin is not in here.
local BodyGear = require(script.Parent.BodyGear)
local Items = require(script.Parent.Items)
local LimbGear = require(script.Parent.LimbGear)
local Mana = require(script.Parent.Mana)
local ReputationConfig = require(script.Parent.ReputationConfig)
local WeaponStyles = require(script.Parent.WeaponStyles)
local WorldClock = require(script.Parent.WorldClock)
local WorldLayout = require(script.Parent.WorldLayout)

local AdminCommands = {}

-- `at` is where the ground is looked for. A waystone's own landing and the two realms are found by the server.
export type Place = { id: string, label: string, at: Vector2? }
type Field = (any) -> boolean
type Shape = { [string]: Field }

AdminCommands.GOLEM = "StoneGolem"
AdminCommands.RANDOM = "random"
-- The world box `goto` accepts: the sea reaches further south than the land, the isles stand high above the hub.
AdminCommands.BOX = { min = Vector3.new(-4096, -700, -4096), max = Vector3.new(4096, 6300, 6144) }

local places: { Place } = {}
for _, stone in WorldLayout.WAYSTONES do
	table.insert(places, { id = stone.id, label = stone.label })
end
for _, site in WorldLayout.WILD_SITES do
	if not site.beacon then -- a beacon site has its waystone
		local out = site.across or -site.at.Unit
		table.insert(places, { id = site.id, label = site.name, at = site.at + out * site.half * 0.98 })
	end
end
for _, boss in WorldLayout.MINIBOSSES do
	table.insert(places, { id = boss.id, label = boss.id, at = boss.home })
end
table.insert(places, { id = "Whisperdeep", label = "Whisperdeep Cave", at = WorldLayout.POI.whisperdeepCave })
table.insert(places, { id = "SableveinMine", label = "Sablevein Mine", at = WorldLayout.POI.sableveinMine })
table.insert(places, { id = "SkyRealm", label = "Sky Realm" })
table.insert(places, { id = "Underworld", label = "Underworld" })
AdminCommands.PLACES = places

local function setOf(list: { any }): { [string]: boolean }
	local set = {}
	for _, entry in list do
		set[if type(entry) == "table" then entry.id else entry] = true
	end
	return set
end

local beacons: { string } = {}
for _, site in WorldLayout.WILD_SITES do
	if site.beacon then
		table.insert(beacons, site.id)
	end
end
AdminCommands.EVENT_SITES = beacons

local bosses: { string } = { AdminCommands.GOLEM }
for _, boss in WorldLayout.MINIBOSSES do
	table.insert(bosses, boss.id)
end
AdminCommands.BOSSES = bosses

local gear: { [string]: boolean } = {}
for _, pieces in { BodyGear.PIECES, LimbGear.PIECES } :: { { [string]: any } } do
	for id in pieces do
		gear[id] = true
	end
end
for id, item in Items do
	if item.kind == "Blade" then
		gear[id] = true
	end
end
AdminCommands.GEAR = gear

-- NaN fails both comparisons and an infinity one of them, so neither needs its own check.
local function number(min: number, max: number, whole: boolean?): Field
	return function(value: any): boolean
		return type(value) == "number" and value >= min and value <= max and (not whole or value % 1 == 0)
	end
end

local function oneOf(set: { [string]: any }): Field
	return function(value: any): boolean
		return type(value) == "string" and set[value] ~= nil
	end
end

local function boolean(value: any): boolean
	return type(value) == "boolean"
end

local item = oneOf(Items)
local amount = number(1, 999, true)
local box = AdminCommands.BOX
local bossIds = setOf(bosses)
bossIds[AdminCommands.RANDOM] = true
local MAX_USER_ID = 2 ^ 53

-- One command, one or more shapes: the arguments must fit one of them exactly.
local COMMANDS: { [string]: { Shape } } = {
	fly = { { on = boolean } },
	noclip = { { on = boolean } },
	speed = { { mult = number(1, 10) } },
	["goto"] = { -- quoted: StyLua reads the bare word as a keyword
		{ x = number(box.min.X, box.max.X), y = number(box.min.Y, box.max.Y), z = number(box.min.Z, box.max.Z) },
		{ place = oneOf(setOf(places)) },
		{ player = number(-MAX_USER_ID, MAX_USER_ID, true) }, -- below zero: the test accounts of a Studio server
	},
	weapon = { { id = oneOf(WeaponStyles.DATA) }, { id = oneOf({ [""] = true }) } },
	give = { { item = item, n = amount } },
	take = { { item = item, n = amount } },
	gear = { { id = oneOf(gear) } },
	gold = { { n = number(-1e6, -1, true) }, { n = number(1, 1e6, true) } },
	stat = {
		{ stat = oneOf({ Health = true }), value = number(0, 1e6) }, -- the server also caps it at MaxHealth
		{ stat = oneOf({ Mana = true }), value = number(0, Mana.MAX) },
		{ stat = oneOf({ Alignment = true }), value = number(ReputationConfig.MIN, ReputationConfig.MAX, true) },
	},
	hour = { { hour = number(0, 24) } },
	weather = { { id = oneOf(WorldClock.WEATHER) } },
	eclipse = { { on = boolean } },
	boss = { { id = oneOf(bossIds), action = oneOf({ spawn = true, reset = true }) } },
	event = { { site = oneOf(setOf(beacons)), action = oneOf({ start = true, stop = true }) } },
}

local function fits(args: { [any]: any }, shape: Shape): boolean
	for key in args do
		if type(key) ~= "string" or shape[key] == nil then
			return false
		end
	end
	for key, field in shape do
		if not field(args[key]) then
			return false
		end
	end
	return true
end

function AdminCommands.known(command: any): boolean
	return type(command) == "string" and COMMANDS[command] ~= nil
end

-- True when `args` holds exactly the keys the command takes, each inside its range.
function AdminCommands.valid(command: string, args: any): boolean
	local shapes = COMMANDS[command]
	if shapes == nil or type(args) ~= "table" or getmetatable(args) ~= nil then
		return false
	end
	for _, shape in shapes do
		if fits(args, shape) then
			return true
		end
	end
	return false
end

return AdminCommands
