--!strict
-- Invite rewards (pure): who counts as having been invited, and when each side is paid (docs/MVP-SPEC.md, Referral).
local ReferralConfig = {}

ReferralConfig.GOLD = 200 -- each side, once
ReferralConfig.CAP = 5 -- invited new players an inviter is paid for, ever
ReferralConfig.NEAR = 6 -- studs beside the inviter an invited player starts, when both are in one server

-- The inviter's UserId from Player:GetJoinData(), or nil. Only Roblox's own ReferredByPlayerId counts: LaunchData can be
-- written by anyone who makes a join link.
function ReferralConfig.inviterOf(joinData: any, userId: number): number?
	local by = if type(joinData) == "table" then joinData.ReferredByPlayerId else nil
	if type(by) ~= "number" or by <= 0 or by ~= math.floor(by) or by == userId then
		return nil
	end
	return by
end

-- An invited player is paid on their very first session only, and only once.
function ReferralConfig.paysInvitee(inviter: number?, firstSession: boolean, savedBy: number): boolean
	return inviter ~= nil and firstSession and savedBy == 0
end

-- The inviter is paid once per new player (`credited` holds the UserIds already paid, as strings), up to CAP players.
function ReferralConfig.paysInviter(credited: { [string]: boolean }, invitee: number): boolean
	if credited[tostring(invitee)] then
		return false
	end
	local n = 0
	for _ in credited do
		n += 1
	end
	return n < ReferralConfig.CAP
end

return ReferralConfig
