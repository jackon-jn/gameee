--!strict
-- Runs the drawn weapons' passives and their full blow (numbers: Shared.WeaponPowers). Server.Systems.Combat calls
-- `scale` before a blow's damage and `struck` after it, and `count` once per hit of the combo that struck anyone. How full a weapon
-- is stands in the Tool attribute `Charge`; the statuses on a target are its attribute `Statuses` ("Soul Rend").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Harm = require(script.Parent.Harm)

local Powers = {}

local TICK = 0.5 -- seconds between ticks of a status
local ROW_KEEPS = 4 -- seconds after which hits no longer count as in a row
local SPLASH = Vector3.new(16, 10, 16) -- round the struck one

type Row = { target: Model, count: number, at: number }
local rows: { [Model]: Row } = setmetatable({}, { __mode = "k" }) :: any -- by attacker
local hasted: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- by attacker: when it ends

type Effect = { ends: number, damage: number?, by: Model? } -- by: whose damage it is
local effects: { [Model]: { [string]: Effect } } = setmetatable({}, { __mode = "k" }) :: any

local function humanoidOf(model: Model): Humanoid?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function show(target: Model, on: { [string]: Effect })
	local names = {}
	for name in on do
		table.insert(names, name)
	end
	table.sort(names)
	target:SetAttribute("Statuses", if #names > 0 then table.concat(names, ",") else nil)
end

-- One loop per target while it has any effect: ticks the damage and ends what is over.
local function run(target: Model, on: { [string]: Effect })
	while next(on) and target.Parent do
		task.wait(TICK)
		local humanoid = humanoidOf(target)
		local now, changed = os.clock(), false
		for name, effect in table.clone(on) do
			if humanoid and effect.damage then
				Harm.deal(effect.by, target, effect.damage, "tick")
			end
			if not humanoid or now >= effect.ends then
				on[name], changed = nil, true
			end
		end
		if changed then
			show(target, on)
		end
	end
	effects[target] = nil
end

local function put(target: Model, name: string, time: number): Effect
	local on = effects[target]
	local fresh = on == nil
	if not on then
		on = {}
		effects[target] = on
	end
	local effect: Effect = on[name] or { ends = 0 }
	effect.ends = os.clock() + time
	if not on[name] then
		on[name] = effect
		show(target, on)
	end
	if fresh then
		task.spawn(run, target, on)
	end
	return effect
end

local function heal(character: Model, amount: number)
	local humanoid = humanoidOf(character)
	if humanoid then
		humanoid.Health = math.min(humanoid.Health + amount, humanoid.MaxHealth)
	end
end

-- Hits in a row `character` has landed on `target`.
local function rowOn(character: Model, target: Model): number
	local row = rows[character]
	return if row and row.target == target and os.clock() - row.at < ROW_KEEPS then row.count else 0
end

-- What this blow's damage is multiplied by on this target.
function Powers.scale(character: Model, weapon: string, target: Model): number
	local humanoid = if WeaponPowers.DATA[weapon] then humanoidOf(target) else nil
	if not humanoid then
		return 1
	end
	return WeaponPowers.scale(weapon, humanoid.Health / math.max(humanoid.MaxHealth, 1), rowOn(character, target))
end

-- Every hit adds a share of attack speed; `time` seconds after the last one it is gone.
local function hurry(character: Model, share: number, time: number)
	local now = character:GetAttribute("WeaponHaste")
	local most = share * WeaponPowers.MOST
	character:SetAttribute("WeaponHaste", math.min((if type(now) == "number" then now else 0) + share, most))
	local ends = os.clock() + time
	hasted[character] = ends
	task.delay(time, function()
		if hasted[character] == ends then
			character:SetAttribute("WeaponHaste", nil)
		end
	end)
end

-- The passives that follow a blow of `damage` on `target`, of which `done` came through (player share, block, shield);
-- `drain` = the stab of a full weapon, which also heals. `reached` = whom this stroke has hurt or will: splash leaves them
-- out and adds its own, or a stroke through a crowd would hurt everyone once for every neighbour.
function Powers.struck(
	character: Model,
	target: Model,
	weapon: string,
	damage: number,
	done: number,
	drain: boolean,
	reached: { [Model]: boolean }
)
	local powers = WeaponPowers.DATA[weapon]
	if not powers then
		return -- a plain weapon
	end
	if drain then
		heal(character, done * powers.burst.drain)
	end
	for _, p in powers.passives do
		if p.kind == "dot" then
			-- a new hit replaces the damage left if it is stronger; they do not add up
			local time = p.time :: number
			local effect = put(target, p.status :: string, time)
			effect.damage = math.max(effect.damage or 0, damage * p.share * TICK / time)
			effect.by = character
		elseif p.kind == "leech" then
			heal(character, done * p.share)
		elseif p.kind == "ramp" then
			rows[character] = { target = target, count = rowOn(character, target) + 1, at = os.clock() }
		elseif p.kind == "haste" then
			hurry(character, p.share, p.time :: number)
		elseif p.kind == "splash" then
			local frame = CFrame.new(target:GetPivot().Position)
			for _, other in Harm.only(character, Weapons.inBox(character, frame, SPLASH, true)) do
				if not reached[other] then
					reached[other] = true
					Harm.deal(character, other, damage * p.share, "tick")
				end
			end
		end
	end
end

function Powers.full(key: Instance, weapon: string): boolean
	return WeaponPowers.full(weapon, key:GetAttribute("Charge"))
end

-- One hit of the combo struck something: it fills the weapon by one, or empties it if it was the full one.
function Powers.count(key: Instance, weapon: string, full: boolean)
	if not WeaponPowers.DATA[weapon] then
		return -- a plain weapon
	end
	local most = WeaponPowers.DATA[weapon].burst.every - 1 -- two shots can land in one moment
	local before = key:GetAttribute("Charge")
	key:SetAttribute("Charge", if full then 0 else math.min((if type(before) == "number" then before else 0) + 1, most))
end

return Powers
