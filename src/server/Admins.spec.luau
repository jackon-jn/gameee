--!strict
-- Spec for Admins: who is refused and who is not. It reads RunService and workspace, so `lune run test` skips it: run it
-- in a Studio playtest, on the server.
local Admins = require(script.Parent.Admins)

local TEST_USER = "AdminTestUser"

local function account(userId: number): Player
	return { UserId = userId } :: any
end

return function()
	local before = workspace:GetAttribute(TEST_USER)
	workspace:SetAttribute(TEST_USER, nil)
	for _, userId in { 1, 0, -1, -2, 373612492, 373612494, -373612493 } do
		assert(not Admins.has(account(userId)), `{userId} is off the list`)
		assert(not Admins.check(account(userId), "Spec"), `a call from {userId} is refused`)
	end
	for _, userId in { 373612493, 6011831852 } do
		assert(Admins.has(account(userId)) and Admins.check(account(userId), "Spec"), `{userId} is on the list`)
	end

	workspace:SetAttribute(TEST_USER, -1)
	assert(Admins.has(account(-1)), "the named local test account counts in Studio")
	assert(not Admins.has(account(-2)), "the other test account does not")
	workspace:SetAttribute(TEST_USER, 1)
	assert(not Admins.has(account(1)), "a real account never counts through the attribute")
	workspace:SetAttribute(TEST_USER, before)
end
