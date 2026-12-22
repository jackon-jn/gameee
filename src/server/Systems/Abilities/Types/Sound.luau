--!strict
-- What each Sound ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Cast = require(script.Parent.Parent.Cast)

local Sound: { [string]: (Cast.Cast) -> () } = {}

return Sound
