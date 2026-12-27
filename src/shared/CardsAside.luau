--!strict
-- Who wants the quest cards out of the way. The `CardsAside` attribute stands while any reason holds, so one writer
-- cannot clear another's. Readers only read the attribute.
local reasons: { [string]: true } = {}

local CardsAside = {}

function CardsAside.set(holder: any, reason: string, on: boolean)
	if on then
		reasons[reason] = true
	else
		reasons[reason] = nil
	end
	holder:SetAttribute("CardsAside", if next(reasons) then true else nil)
end

return CardsAside
