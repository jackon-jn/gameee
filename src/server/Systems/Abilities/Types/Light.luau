--!strict
-- What each Light ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Light: { [string]: (Cast.Cast) -> () } = {}

return Light
