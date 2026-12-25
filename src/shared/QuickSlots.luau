--!strict
-- The hotbar's six slots as saved values, and what each one shows (docs/MVP-SPEC.md "Quick slots"). Pure: the server
-- checks and saves with it, the client draws with it. A value is "" (fills itself), "Lantern", a Consumables item id
-- or "tool:<tool name>". The lantern is always in one of the slots: it can move, not go.
local Consumables = require(script.Parent.Consumables)

local QuickSlots = {}

QuickSlots.COUNT = 6
QuickSlots.LANTERN = "Lantern"
QuickSlots.TOOL = "tool:"
QuickSlots.DEFAULT = { "", "", "", "", "", "Lantern" }

local MAX_NAME = 40 -- bytes of a tool name

-- Whether a player may put `value` in slot `i`.
function QuickSlots.valid(i: any, value: any): boolean
	if type(i) ~= "number" or i % 1 ~= 0 or i < 1 or i > QuickSlots.COUNT or type(value) ~= "string" then
		return false
	end
	if value == "" or value == QuickSlots.LANTERN or Consumables.EFFECTS[value] ~= nil then
		return true
	end
	local name = string.match(value, "^tool:(.+)$")
	return name ~= nil and #name <= MAX_NAME and utf8.len(name) ~= nil and string.find(name, "[|%c]") == nil
end

-- A saved list made safe: always six values, bad and repeated ones left to fill themselves.
function QuickSlots.clean(saved: any): { string }
	if type(saved) ~= "table" then
		return table.clone(QuickSlots.DEFAULT)
	end
	local slots, used = {}, {}
	for i = 1, QuickSlots.COUNT do
		local value = saved[i]
		local good = QuickSlots.valid(i, value) and not used[value]
		slots[i] = if good then value else ""
		if good then
			used[value] = value ~= ""
		end
	end
	if not used[QuickSlots.LANTERN] then
		slots[QuickSlots.COUNT] = QuickSlots.LANTERN
	end
	return slots
end

-- `slots` with `value` in slot `i`. A value that was already in another slot changes places with what was there; a new
-- one on the lantern moves the lantern to the last slot that fills itself, and is refused when there is none.
function QuickSlots.assign(slots: { string }, i: number, value: string): { string }
	local result = table.clone(slots)
	local before = if value ~= "" then table.find(slots, value) else nil
	if before then
		result[before] = slots[i]
	elseif slots[i] == QuickSlots.LANTERN then
		local free = QuickSlots.COUNT
		while free > 0 and slots[free] ~= "" do
			free -= 1
		end
		if free == 0 or value == "" then
			return result
		end
		result[free] = QuickSlots.LANTERN
	end
	result[i] = value
	return result
end

-- What each slot shows. Slots that fill themselves take the tools not placed elsewhere, in order, then the potions
-- and food carried; "" is a slot with nothing left to show.
function QuickSlots.resolve(slots: { string }, tools: { string }, counts: { [string]: number }): { string }
	local waiting: { string } = {}
	local function offer(value: string)
		if not table.find(slots, value) then
			table.insert(waiting, value)
		end
	end
	for _, name in tools do
		offer(QuickSlots.TOOL .. name)
	end
	for _, id in Consumables.ORDER do
		if (counts[id] or 0) > 0 then
			offer(id)
		end
	end
	local shown, taken = {}, 0
	for i = 1, QuickSlots.COUNT do
		if slots[i] == "" then
			taken += 1
			shown[i] = waiting[taken] or ""
		else
			shown[i] = slots[i]
		end
	end
	return shown
end

return QuickSlots
