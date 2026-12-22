--!strict
-- What each Metal ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Metal: { [string]: (Cast.Cast) -> () } = {}

return Metal
