--!strict
-- What each Ice ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Ice: { [string]: (Cast.Cast) -> () } = {}

return Ice
