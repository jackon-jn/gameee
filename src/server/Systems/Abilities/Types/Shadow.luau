--!strict
-- What each Shadow ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Shadow: { [string]: (Cast.Cast) -> () } = {}

return Shadow
