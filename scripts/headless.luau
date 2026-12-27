--!strict
-- Runs the pure modules of src/ without Studio, for `lune run test` and the scripts that make tables.
-- Shims `script` / `require(script.Parent.X)` / `script:GetChildren()` onto files, and Vector3/Color3/CFrame from
-- @lune/roblox. `game` knows only ReplicatedStorage.Shared and an empty Lighting. `load(path)` loads a file;
-- `replace(path, value)` puts a value in place of a file first.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

-- Index the tree up front: fs calls yield, and yielding inside __index is not allowed.
local sources: { [string]: string } = {}
local dirs: { [string]: boolean } = {}
local specs: { string } = {}

local function walk(dir: string)
	dirs[dir] = true
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path)
		elseif string.match(name, "%.luau$") then
			sources[path] = fs.readFile(path)
			if string.match(name, "%.spec%.luau$") then
				table.insert(specs, path)
			end
		end
	end
end
walk("src")
table.sort(specs)

local PATHS: { [any]: string } = setmetatable({}, { __mode = "k" }) :: any
local cache: { [string]: any } = {}

local function dirname(path: string): string
	return string.match(path, "^(.*)/[^/]+$") or "."
end

local node: (string) -> any

local function children(dir: string): { any }
	local list = {}
	for path in sources do
		if dirname(path) == dir and not string.match(path, "/init%.luau$") then
			table.insert(list, path)
		end
	end
	for path in dirs do
		if dirname(path) == dir and sources[`{path}/init.luau`] then
			table.insert(list, path)
		end
	end
	table.sort(list)
	for i, path in list do
		list[i] = node(path)
	end
	return list
end

function node(path: string): any
	local n = setmetatable({}, {
		__index = function(_self, key: string)
			if key == "Parent" then
				return node(dirname(path))
			elseif key == "Name" then
				return (string.gsub(string.match(path, "[^/]+$") or path, "%.luau$", ""))
			end
			local dir = if dirs[path] then path else dirname(path)
			if sources[`{dir}/{key}.luau`] then
				return node(`{dir}/{key}.luau`)
			elseif dirs[`{dir}/{key}`] then
				return node(`{dir}/{key}`)
			end
			if key == "GetChildren" then
				return function()
					return children(dir)
				end
			end
			error(`{key} is not a valid member of {path}`, 2)
		end,
	})
	PATHS[n] = path
	return n
end

local SERVICES: { [string]: any } = { ReplicatedStorage = { Shared = node("src/shared") }, Lighting = {} }
local game = {
	GetService = function(_self, name: string): any
		return SERVICES[name] or error(`no headless {name}`, 2)
	end,
}

local load: (string) -> any

local function shimRequire(target: any): any
	local path = PATHS[target]
	if not path then
		error("require: only script-relative module paths are supported headless", 2)
	end
	return load(if dirs[path] then `{path}/init.luau` else path)
end

function load(file: string): any
	if cache[file] == nil then
		local env = {
			game = game,
			script = node((string.gsub(file, "/init%.luau$", ""))), -- a folder's init is the folder itself, as in Rojo
			require = shimRequire,
			Vector3 = roblox.Vector3,
			Vector2 = roblox.Vector2,
			Color3 = roblox.Color3,
			CFrame = roblox.CFrame,
			readFile = fs.readFile, -- for specs that check a doc against the data (nil in Studio)
		}
		cache[file] = luau.load(assert(sources[file], `no source: {file}`), { debugName = file, environment = env })()
	end
	return cache[file]
end

return {
	load = load,
	sources = sources,
	specs = specs,
	replace = function(file: string, value: any)
		cache[file] = value
	end,
}
