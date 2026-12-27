--!strict
-- The save schema version and its ordered migration steps. Pure: the PlayerData system runs migrate() on every
-- loaded save before any other system reads it, which is the one place that may touch another system's key.
-- The version is saved as PlayerData.version; a save without one is version 1.
-- To change the saved shape or rename a saved id: append a step to STEPS (step N takes a save from version N to
-- N + 1) and add its case to SaveMigrations.spec. A step must tolerate missing or malformed keys.
local Bloodlines = require(script.Parent.Bloodlines)
local Looks = require(script.Parent.Looks)
local SkillTree = require(script.Parent.SkillTree)

local SaveMigrations = {}

type Data = { [string]: any }
type Step = (Data) -> ()

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function field(data: Data, key: string, name: string): { [any]: any }?
	local own = data[key]
	local value = if type(own) == "table" then own[name] else nil
	return if type(value) == "table" then value else nil
end

-- Renames a zone or waystone id everywhere it is saved: the found-zone list, the unlocked waystones and the Memory
-- Book pages "zone:<id>" / "way:<id>" (their note is the place's name). Keeps one entry when both ids are saved.
local function renameWorldId(data: Data, old: string, new: string, label: string)
	local found = field(data, "ZoneDiscovery", "found")
	while found do
		local at = table.find(found, old)
		if not at then
			break
		elseif table.find(found, new) then
			table.remove(found, at)
		else
			found[at] = new
		end
	end

	local unlocked = field(data, "Waystones", "Unlocked")
	if unlocked and unlocked[old] ~= nil then
		unlocked[old] = nil
		unlocked[new] = true
	end

	local entries = field(data, "MemoryBook", "entries")
	if entries then
		for _, kind in { "zone:", "way:" } do
			local taken = false
			for _, entry in entries do
				taken = taken or (type(entry) == "table" and entry.id == kind .. new)
			end
			for index = #entries, 1, -1 do
				local entry = entries[index]
				if type(entry) == "table" and entry.id == kind .. old then
					if taken then
						table.remove(entries, index)
					else
						entry.id, entry.note, taken = kind .. new, label, true
					end
				end
			end
		end
	end
end

-- Step 3 -> 4: what each pre-2026-12-24 face and starter outfit became (eyes, mouth, mark / OUTFIT_KINDS).
local OLD_FACES: { [any]: { string } } = {
	Calm = { "Calm", "Level", "None" },
	Smile = { "Bright", "Smile", "None" },
	Freckles = { "Bright", "Smile", "Freckles" },
	Skeptic = { "Keen", "Smirk", "None" },
	Uneasy = { "Weary", "Frown", "None" },
	Wry = { "Sly", "Smirk", "None" },
	Sly = { "Sly", "Smile", "None" },
	Stitched = { "Weary", "Level", "Stitches" },
}
local OUTFIT_KINDS = { "shirt", "shirtColor", "trousers", "trousersColor", "accessory", "accent" }
local OLD_OUTFITS: { [any]: { string } } = {
	Scribe = { "Tunic", "Royal", "Plain", "Charcoal", "None", "Gold" },
	Wayfarer = { "Tunic", "Tan", "Plain", "Umber", "Sash", "Leather" },
	Warden = { "Tunic", "Forest", "Plain", "Charcoal", "Sash", "Bronze" },
	Smith = { "Tunic", "Brick", "Plain", "Charcoal", "None", "Copper" },
}

local STEPS: { Step } = {
	-- 1 -> 2: WorldLayout renamed the zone and the waystone "VolcanicManor" to "Cinderhold". Unmigrated, the old
	-- zone id is dropped on load as unknown and the old waystone key never matches a stone: the progress is lost.
	function(data)
		renameWorldId(data, "VolcanicManor", "Cinderhold", "Cinderhold Manor")
	end,
	-- 2 -> 3: bloodlines got a lock. One rolled before it that a new roll would lock is locked, so nobody rolls over it
	-- by accident.
	function(data)
		local own = data.Bloodline
		local line = if type(own) == "table" then Bloodlines.get(own.id) else nil
		if line and Bloodlines.RARITIES[line.rarity].rank >= Bloodlines.GUARD_RANK then
			own.locked = true
		end
	end,
	-- 3 -> 4: the look grew from face + outfit to eyes, mouth, mark, shirt, colours, accessory and a name. Each old face
	-- and outfit becomes the closest new picks; anything new, or an id this table does not know, takes the default.
	function(data)
		local own = data.Appearance
		if type(own) ~= "table" then
			return
		end
		local picks = OLD_FACES[own.face]
		if picks then
			own.eyes, own.mouth, own.mark = own.eyes or picks[1], own.mouth or picks[2], own.mark or picks[3]
		end
		picks = OLD_OUTFITS[own.outfit]
		if picks then
			for index, kind in OUTFIT_KINDS do
				own[kind] = own[kind] or picks[index]
			end
		end
		own.face, own.outfit = nil, nil
		for kind, id in Looks.DEFAULT do
			own[kind] = own[kind] or id
		end
	end,
	-- 4 -> 5: nothing to rewrite. StoryQuest.step 5 meant "all done" and is now "cut timber", so an older server would cut
	-- a finished 8 back to 5 and the new steps would pay again: the new version makes it refuse the save instead.
	function() end,
	-- 5 -> 6: nothing to rewrite, each system's defaults fill the new fields (Inventory.Locked, Settings.QualityPc and
	-- QualityPhone, Reputation score, bounty and debt, the Journal's hunt, the narrator's told lines). An older server
	-- would drop a locked item and let a Wanted player trade without paying the debt: it must refuse the save instead.
	function() end,

	-- 6 -> 7: the skill tree arrives. Every older save starts with an empty one; a key that is there already is made whole.
	function(data)
		data.SkillTree = SkillTree.clean(data.SkillTree)
	end,
}

SaveMigrations.VERSION = #STEPS + 1

-- The schema version a save was written with.
function SaveMigrations.versionOf(data: Data): number
	local own = data.PlayerData
	local version = if type(own) == "table" then own.version else nil
	return if type(version) == "number" then version else 1
end

-- Returns `data` brought up to version #steps + 1. An old save is migrated on a copy, so `data` itself never
-- changes and a step that errors leaves the save exactly as it was loaded. A save that is already current is
-- returned as it is. Errors on a version this server cannot read (newer than its own, or not a version at all).
function SaveMigrations.run(data: Data, steps: { Step }): Data
	local target = #steps + 1
	local version = SaveMigrations.versionOf(data)
	if version % 1 ~= 0 or version < 1 or version > target then
		error(`save version {version} cannot be read by a server that writes version {target}`)
	end
	if version == target then
		return data
	end
	local copy: Data = deepCopy(data)
	for from = version, target - 1 do
		steps[from](copy)
	end
	if type(copy.PlayerData) ~= "table" then
		copy.PlayerData = {}
	end
	copy.PlayerData.version = target
	return copy
end

function SaveMigrations.migrate(data: Data): Data
	return SaveMigrations.run(data, STEPS)
end

return SaveMigrations
