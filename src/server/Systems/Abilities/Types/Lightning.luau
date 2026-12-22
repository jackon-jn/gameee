--!strict
-- What each Lightning ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Lightning: { [string]: (Cast.Cast) -> () } = {}

return Lightning
