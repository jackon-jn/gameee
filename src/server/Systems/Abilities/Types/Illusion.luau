--!strict
-- What each Illusion ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Illusion: { [string]: (Cast.Cast) -> () } = {}

return Illusion
