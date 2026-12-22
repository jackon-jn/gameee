--!strict
-- How each Threads ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
local Paint = require(script.Parent.Parent.Paint)

local Threads: { [string]: { [string]: (Paint.Fx) -> () } } = {}

return Threads
