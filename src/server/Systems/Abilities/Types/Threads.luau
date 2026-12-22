--!strict
-- What each Threads ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Threads: { [string]: (Cast.Cast) -> () } = {}

return Threads
