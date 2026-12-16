--!strict
-- Internal checks of CombatAndStoryContract; the src/ cross-check lives in tools/check_contract.luau (specs cannot read files).
local Contract = require(script.Parent.CombatAndStoryContract)
local Chronicle = require(script.Parent.Chronicle)
local Chapters = require(script.Parent.Chapters)

local DIRECTIONS = { toServer = true, toClient = true, toAll = true }

return function()
	local names: { [string]: boolean } = {}
	for _, remote in Contract.REMOTES do
		assert(string.match(remote.name, "^%u%a*%.%u%a*$"), `remote name not Feature.Action: {remote.name}`)
		assert(not names[remote.name], `duplicate remote {remote.name}`)
		names[remote.name] = true
		assert(DIRECTIONS[remote.direction], `{remote.name}: bad direction {remote.direction}`)
		for _, ty in remote.payload do
			assert(string.match(ty, "^%w+%??$"), `{remote.name}: bad payload type {ty}`)
		end
	end

	local keys: { [string]: boolean } = {}
	for _, save in Contract.SAVE do
		assert(not keys[save.key], `duplicate save key {save.key}`)
		keys[save.key] = true
		assert(save.owner ~= "", `save key {save.key} has no owner`)
		assert(next(save.fields) ~= nil, `save key {save.key} has no fields`)
	end

	-- Hooks must equal the real tables, both ways.
	local lines: { string } = {}
	for id in Chronicle.LINES do
		table.insert(lines, id)
	end
	table.sort(lines)
	assert(
		table.concat(lines, ",") == table.concat(Contract.HOOKS.chronicleLines, ","),
		"chronicleLines differ from Chronicle.LINES"
	)
	local prefixes: { string } = {}
	for _, chapter in Chapters.LIST do
		table.insert(prefixes, chapter.prefix)
	end
	assert(
		table.concat(prefixes, ",") == table.concat(Contract.HOOKS.chapterPrefixes, ","),
		"chapterPrefixes differ from Chapters.LIST"
	)
end
