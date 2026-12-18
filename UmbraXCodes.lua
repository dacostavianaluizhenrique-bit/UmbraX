-- UmbraXCodes v2 - redeem the known-working DBR promo codes (hardcoded), log which still go through.
-- Confirmed-active list (tested 2026-12-18) + 1bVisits. RedeemCode is server-validated (dump:36689); a code you
-- already claimed on this account returns false, so run once per account. Writes 0A/codes_result.txt + clipboard.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
pcall(function() repeat task.wait(0.25) until game:IsLoaded() end)
task.wait(1)

local net
pcall(function() net = require(RS.Modules.Library.Network) end)
if not net then print("FATAL: no Network"); return "no net" end

-- ---- config ----
local CODES = {
	"1bVisits",          -- best (1 billion visits reward)
	"The2026Harvest", "404SpyVC", "600KLikesCapsules", "600KLIKES", "TRICKorZENI",
	"NEXT_WEEK", "CodeBreaker", "2MILLION", "ZENIUpdate", "550K",
}
local CODES_FILE = "0A/codes_result.txt"
local REDEEM_GAP = 0.5
local ONLY_TEST = false -- true = log without actually redeeming (dry run)

-- ---- redeem each + log ----
print("=== UmbraXCodes v2 (hardcoded working codes) ===")
local okList, failList = {}, {}
for _, code in ipairs(CODES) do
	local result
	if ONLY_TEST then
		result = "dry"
	else
		local pok, res = pcall(function() return net:InvokeServer("RedeemCode", code) end)
		result = (pok and res ~= nil and res ~= false) and "ok" or ("fail:" .. tostring(res))
	end
	if result == "ok" or result == "dry" then
		okList[#okList + 1] = code .. " -> " .. result
		print("REDEEMED: " .. code)
	else
		failList[#failList + 1] = code .. " -> " .. result
		print("FAILED/CLAIMED: " .. code .. " (" .. result .. ")")
	end
	task.wait(REDEEM_GAP)
end

local rpt = "=== DBR codes " .. os.date("!%Y-%m-%d %H:%M UTC") .. " (" .. (ONLY_TEST and "DRY" or "LIVE") .. ") ===\n"
	.. "REDEEMED (" .. #okList .. "):\n"
for _, l in ipairs(okList) do rpt = rpt .. "  " .. l .. "\n" end
rpt = rpt .. "FAILED/CLAIMED (" .. #failList .. "):\n"
for _, l in ipairs(failList) do rpt = rpt .. "  " .. l .. "\n" end
rpt = rpt .. "\nTOTAL=" .. #CODES .. " OK=" .. #okList .. " FAIL=" .. #failList
pcall(function()
	makefolder("0A")
	writefile(CODES_FILE, rpt)
end)
pcall(setclipboard, rpt)
print(string.format("done: OK=%d FAIL=%d -> %s + clipboard", #okList, #failList, CODES_FILE))
return rpt
