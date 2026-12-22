--!strict
-- How each Poison ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
local Paint = require(script.Parent.Parent.Paint)

local Poison: { [string]: { [string]: (Paint.Fx) -> () } } = {}

return Poison
