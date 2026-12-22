--!strict
-- What each Water ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Water: { [string]: (Cast.Cast) -> () } = {}

return Water
