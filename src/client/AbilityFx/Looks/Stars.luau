--!strict
-- How each Stars ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
local Paint = require(script.Parent.Parent.Paint)

local Stars: { [string]: { [string]: (Paint.Fx) -> () } } = {}

return Stars
