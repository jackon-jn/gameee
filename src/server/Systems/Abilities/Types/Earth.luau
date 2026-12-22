--!strict
-- What each Earth ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Earth: { [string]: (Cast.Cast) -> () } = {}

return Earth
