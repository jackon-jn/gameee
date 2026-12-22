--!strict
-- How each Lightning ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
local Paint = require(script.Parent.Parent.Paint)

local Lightning: { [string]: { [string]: (Paint.Fx) -> () } } = {}

return Lightning
