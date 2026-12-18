--!strict
-- Headless spec for ReferralConfig (`lune run test`).
local ReferralConfig = require(script.Parent.ReferralConfig)

return function()
	local R = ReferralConfig
	assert(R.inviterOf({ ReferredByPlayerId = 42 }, 7) == 42, "an invite names the inviter")
	assert(R.inviterOf({ ReferredByPlayerId = 0 }, 7) == nil, "0 means no invite")
	assert(R.inviterOf({ ReferredByPlayerId = 7 }, 7) == nil, "no self-invite")
	assert(R.inviterOf({ ReferredByPlayerId = -3 }, 7) == nil, "negative ids are not users")
	assert(R.inviterOf({ ReferredByPlayerId = 1.5 }, 7) == nil, "ids are whole")
	assert(R.inviterOf({ ReferredByPlayerId = "42" }, 7) == nil, "ids are numbers")
	assert(R.inviterOf({ LaunchData = "42" }, 7) == nil, "launch data does not count")
	assert(R.inviterOf(nil, 7) == nil, "no join data")
	assert(R.paysInvitee(42, true, 0), "a new invited player is paid")
	assert(not R.paysInvitee(42, false, 0), "not on a later session")
	assert(not R.paysInvitee(42, true, 42), "not twice")
	assert(not R.paysInvitee(nil, true, 0), "not without an invite")
	local paid: { [string]: boolean } = {}
	assert(R.paysInviter(paid, 1), "the first new player pays")
	paid["1"] = true
	assert(not R.paysInviter(paid, 1), "the same new player pays once")
	for i = 2, R.CAP do
		assert(R.paysInviter(paid, i), "pays up to the cap")
		paid[tostring(i)] = true
	end
	assert(not R.paysInviter(paid, R.CAP + 1), "inviter capped")
	assert(R.GOLD > 0 and R.GOLD <= 1000 and R.CAP >= 1 and R.CAP <= 10, "small, bounded reward")
end
