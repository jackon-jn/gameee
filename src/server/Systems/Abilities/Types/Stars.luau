--!strict
-- What each Stars ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Stars: { [string]: (Cast.Cast) -> () } = {}

return Stars
