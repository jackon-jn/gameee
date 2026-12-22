--!strict
-- What each Time ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Time: { [string]: (Cast.Cast) -> () } = {}

return Time
