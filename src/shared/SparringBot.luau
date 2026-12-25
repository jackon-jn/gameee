--!strict
-- Rules of the sparring bot in the training yard (pure): what a player may put on it, how close it fights, and how much
-- of its damage arrives. The body and its fight: server Systems/SparringBot. The panel: client Systems/SparringBot.
local Abilities = require(script.Parent.Abilities)
local Pvp = require(script.Parent.Pvp)
local Weapons = require(script.Parent.Weapons)
local WeaponStyles = require(script.Parent.WeaponStyles)

local SparringBot = {}

SparringBot.TAG = "SparringBot"
SparringBot.PROMPT = "SparringBotPrompt"
SparringBot.LEASH = 70 -- studs from its spot: it follows no further, and nobody further away can set it
SparringBot.NO_DAMAGE = 0.001 -- share left when damage is off: blows still push, stun and slow, health stays

local ARM = 5 -- studs between the bodies when it fights hand to hand
local AWAY = 22 -- and when it throws things

-- What it can hold: "" is nothing at all (it only casts).
SparringBot.WEAPONS = { { id = "", name = "None" }, { id = Weapons.DEFAULT, name = "Fists" } }
for _, id in WeaponStyles.ORDER do
	table.insert(SparringBot.WEAPONS, { id = id, name = WeaponStyles.DATA[id].name })
end

-- Checks what a client asks for: known weapon id or "", known ability name or "", damage on or off.
function SparringBot.valid(weapon: any, ability: any, hurts: any): boolean
	if type(weapon) ~= "string" or type(ability) ~= "string" or type(hurts) ~= "boolean" then
		return false
	end
	if ability ~= "" and not Abilities.BY_NAME[ability] then
		return false
	end
	for _, entry in SparringBot.WEAPONS do
		if entry.id == weapon then
			return true
		end
	end
	return false
end

-- How far from its opponent it stands.
function SparringBot.gap(weapon: string, ability: string): number
	local data = Weapons.DATA[weapon]
	if data then
		return if data.shots then AWAY else ARM
	end
	local spell = Abilities.BY_NAME[ability]
	if not spell or spell.style == "Warrior" or spell.style == "Tank" then
		return ARM
	end
	return math.min(AWAY, (spell.move.range or AWAY) * 0.6)
end

-- The share of its damage that arrives: as much as from another player, or next to nothing.
function SparringBot.share(hurts: boolean): number
	return if hurts then Pvp.SHARE else SparringBot.NO_DAMAGE
end

return SparringBot
