--!strict
-- A streaming-safe list of the BaseParts carrying one CollectionService tag: fills from the tag's added/removed signals,
-- so parts that stream in later are tracked and parts that stream out are forgotten. Used by the client part animators.
local CollectionService = game:GetService("CollectionService")

local TaggedSet = {}

export type Set = { parts: { BasePart }, index: { [BasePart]: number } }

-- Calls onAdd(part) / onRemove(part) as parts join and leave the set (parts are swap-removed, so order is not stable).
function TaggedSet.watch(tag: string, onAdd: (BasePart) -> (), onRemove: (BasePart) -> ()): Set
	local set: Set = { parts = {}, index = {} }
	local function add(inst: Instance)
		if not inst:IsA("BasePart") or set.index[inst] then
			return
		end
		table.insert(set.parts, inst)
		set.index[inst] = #set.parts
		onAdd(inst)
	end
	local function remove(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		local at = set.index[inst]
		if not at then
			return
		end
		local last = set.parts[#set.parts]
		set.parts[at] = last
		set.index[last] = at
		set.parts[#set.parts] = nil
		set.index[inst] = nil
		onRemove(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	return set
end

return TaggedSet
