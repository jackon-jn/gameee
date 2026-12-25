--!strict
-- `lune run tools/check_contract`: fails when src/ adds, removes or renames a remote or a save key (or its fields,
-- or a remote's direction) without updating src/shared/CombatAndStoryContract.luau.
-- shortcut: scans string literals, so a name built any other way is invisible; the two known loops are handled below.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local Contract: any = luau.load(fs.readFile("src/shared/CombatAndStoryContract.luau"), { debugName = "contract" })()

local DIRECTION: { [string]: string } =
	{ on = "toServer", fireServer = "toServer", fire = "toClient", fireAll = "toAll" }

local remotes: { [string]: { [string]: boolean } } = {} -- name -> set of directions seen
local saves: { [string]: { [string]: boolean } } = { PlayerData = { version = true } }

local function seen(name: string, direction: string?)
	remotes[name] = remotes[name] or {}
	if direction then
		remotes[name][direction] = true
	end
end

local function walk(dir: string)
	for _, entry in fs.readDir(dir) do
		local path = `{dir}/{entry}`
		if fs.isDir(path) then
			if entry ~= "Packages" then
				walk(path)
			end
		elseif
			string.match(entry, "%.luau$")
			and path ~= "src/shared/Net.luau"
			and not string.match(entry, "%.spec%.luau$")
		then
			local source = fs.readFile(path)
			for method, name in string.gmatch(source, 'Net%.(%a+)%(%s*"(%u%a*%.%u%a*)"') do
				seen(name, DIRECTION[method])
			end
			-- Declare loops: `for _, name in { "A.B", ... } do Net.declare(name)` and the `Feature.{name}` form.
			for list in string.gmatch(source, "in (%b{}) do%s*Net%.declare%(name%)") do
				for name in string.gmatch(list, '"(%u%a*%.%u%a*)"') do
					seen(name)
				end
			end
			for list, prefix in string.gmatch(source, "in (%b{}) do%s*Net%.declare%(`(%u%a*)%.{name}`%)") do
				for name in string.gmatch(list, '"(%u%a*)"') do
					seen(`{prefix}.{name}`)
				end
			end
			for key, default in string.gmatch(source, 'PlayerData%.register%(%s*"(%a+)",%s*(%b{})') do
				saves[key] = {}
				for field in string.gmatch(default, "([%w_]+)%s*=") do
					saves[key][field] = true
				end
			end
		end
	end
end
walk("src")

local problems: { string } = {}
local contractRemotes: { [string]: any } = {}
for _, remote in Contract.REMOTES do
	contractRemotes[remote.name] = remote
end
for name, directions in remotes do
	local remote = contractRemotes[name]
	if not remote then
		table.insert(problems, `remote {name} is in src but not in the contract`)
	elseif next(directions) ~= nil and not directions[remote.direction] then
		table.insert(problems, `remote {name}: contract says {remote.direction}, src uses another direction`)
	end
end
for name in contractRemotes do
	if not remotes[name] then
		table.insert(problems, `remote {name} is in the contract but not in src`)
	end
end

local contractSaves: { [string]: any } = {}
for _, save in Contract.SAVE do
	contractSaves[save.key] = save
end
for key, fields in saves do
	local save = contractSaves[key]
	if not save then
		table.insert(problems, `save key {key} is in src but not in the contract`)
		continue
	end
	for field in fields do
		if save.fields[field] == nil then
			table.insert(problems, `save field {key}.{field} is in src but not in the contract`)
		end
	end
	for field in save.fields do
		if not fields[field] then
			table.insert(problems, `save field {key}.{field} is in the contract but not in src`)
		end
	end
end
for key in contractSaves do
	if not saves[key] then
		table.insert(problems, `save key {key} is in the contract but not in src`)
	end
end

-- The hunt's words travel in a row of Journal.Data, which no remote name covers: each field the server sends is parsed and
-- used by the page that draws the row (docs/MVP-SPEC.md, "The hunt"). `site` is for the maps: Minimap reads it.
local huntRow =
	string.match(fs.readFile("src/server/Systems/Journal/Hunt.luau"), "local function row%b().-return (%b{})")
if not huntRow then
	table.insert(problems, "Journal/Hunt.luau: row() returns no table")
end
for _, file in { "Ui", "QuestsTab" } do
	local source = fs.readFile(`src/client/Systems/MemoryBook/{file}.luau`)
	for field in string.gmatch(huntRow or "", "\n%s*(%a+) = ") do
		if field ~= "site" and not string.find(source, `%f[%w]q%.{field}%f[%W]`) then
			table.insert(problems, `the hunt's row sends {field}, but MemoryBook/{file}.luau never reads q.{field}`)
		end
	end
end
if not string.find(fs.readFile("src/client/Systems/Minimap/init.luau"), "%f[%w]row%.site%f[%W]") then
	table.insert(problems, "the hunt's row sends site, but Minimap never reads row.site")
end

if #problems > 0 then
	table.sort(problems)
	print(`FAIL contract: {#problems} problem(s)\n  {table.concat(problems, "\n  ")}`)
	process.exit(1)
end
local nRemotes, nSaves = 0, 0
for _ in remotes do
	nRemotes += 1
end
for _ in saves do
	nSaves += 1
end
print(`PASS contract: {nRemotes} remotes, {nSaves} save keys match src`)
