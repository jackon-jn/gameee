--!strict
local Voice = {}
function Voice.nail(_at: Vector3) end
function Voice.slam(_at: Vector3) end
function Voice.storm(_at: Vector3) end
function Voice.struck(_at: Vector3, _kind: string) end
function Voice.swing() end
function Voice.hit() end
function Voice.reveal() end
function Voice.stow() end
function Voice.raise() end
return Voice
