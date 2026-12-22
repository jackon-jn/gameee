--!strict
-- What each Mirrors ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Mirrors: { [string]: (Cast.Cast) -> () } = {}

return Mirrors
