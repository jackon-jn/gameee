--!strict
-- What each Wind ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Wind: { [string]: (Cast.Cast) -> () } = {}

return Wind
