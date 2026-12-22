--!strict
-- What each Poison ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Poison: { [string]: (Cast.Cast) -> () } = {}

return Poison
