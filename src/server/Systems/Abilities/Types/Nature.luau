--!strict
-- What each Nature ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Nature: { [string]: (Cast.Cast) -> () } = {}

return Nature
