--!strict
-- How each Blood ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
local Paint = require(script.Parent.Parent.Paint)

local Blood: { [string]: { [string]: (Paint.Fx) -> () } } = {}

return Blood
