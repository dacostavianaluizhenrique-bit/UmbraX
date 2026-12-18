-- UmbraXCodes v1 - scrape live DBR code trackers, TEST every candidate via RedeemCode, and log which redeemed vs
-- which failed (expired / already claimed). Headless. Writes 0A/codes_result.txt + copies to clipboard.
-- Why scrape+test instead of a hardcoded list: the client has NO code table (dump:36675 Codes UI is a free text box,
-- "Check the game page for codes!" 36738) and RedeemCode is validated SERVER-side (dump:36689). Trackers lag and
-- disagree, so we gather candidates from several sources and let the SERVER be the source of truth.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
pcall(function() repeat task.wait(0.25) until game:IsLoaded() end)
task.wait(1)

local net
pcall(function() net = require(RS.Modules.Library.Network) end)
if not net then print("FATAL: no Network"); return "no net" end

-- ---- config ----
local CODE_PAGES = {
	"https://robloxden.com/game-codes/dragon-ball-rage",
	"https://www.dexerto.com/roblox/dragon-ball-rage-codes-3326342/",
	"https://beebom.com/dragon-ball-rage-codes/",
	"https://www.hermitgamer.com/dragon-ball-rage-codes/",
	"https://www.destructoid.com/dragon-ball-rage-codes/",
}
-- always-tested seed (kept so the script still works if every scrape is blocked)
local SEED = {
	"The2026Harvest", "404SpyVC", "600KLikesCapsules", "600KLIKES", "TRICKorZENI",
	"HaveABall", "NEXT_WEEK", "CodeBreaker", "550K", "2MILLION", "2MILFAVS",
	"HaveSomeExp", "ZENIUpdate", "500KLIKES", "L0LN0C0D3S", "800MIL??",
	"NewKeyboard", "4KSIGNUPS", "Sorry4Delay",
}
local CODES_FILE = "0A/codes_result.txt"
local REDEEM_GAP = 0.5
local ONLY_TEST = false -- true = log failures but do NOT actually redeem (dry run); false = redeem for real

-- ---- scrape -> candidate tokens ----
-- Codes live in attributes (verified in the live HTML): data-code="X", aria-label="Copy code X",
-- data-search-terms="[&quot;X&quot;,...]". Pull from all three, then the RedeemCode test filters junk.
local function extractCodes(html)
	local out = {}
	if type(html) ~= "string" then return out end
	local function addc(c)
		if type(c) ~= "string" then return end
		c = c:gsub("&quot;", "")
		c = c:match("^%s*(.-)%s*$") or c
		if c and #c >= 4 and #c <= 24 and c:find("%a") then out[#out + 1] = c end
	end
	for c in html:gmatch('data%-code="([^"]+)"') do addc(c) end
	for c in html:gmatch('Copy code ([^"]+)') do addc(c) end
	for blob in html:gmatch('data%-search%-terms="([^"]+)"') do
		for c in blob:gmatch('&quot;([^&]+)&quot;') do addc(c) end
	end
	return out
end
local function gatherCodes()
	local seen, list = {}, {}
	local function push(c)
		if type(c) == "string" then
			local k = c:lower()
			if #c >= 4 and #c <= 24 and not seen[k] then
				seen[k] = true
				list[#list + 1] = c
			end
		end
	end
	for _, c in ipairs(SEED) do push(c) end
	for _, url in ipairs(CODE_PAGES) do
		local ok, body = pcall(function() return game:HttpGet(url, false) end)
		if ok and type(body) == "string" then
			local got = extractCodes(body)
			print("scrape " .. tostring(url:match("https?://([^/]+)")) .. " -> " .. #got .. " candidates")
			for _, c in ipairs(got) do push(c) end
		else
			print("scrape FAILED (blocked/offline): " .. tostring(url:match("https?://([^/]+)")))
		end
	end
	return list
end

-- ---- test every candidate ----
print("=== UmbraXCodes v1 ===")
local codes = gatherCodes()
print("testing " .. #codes .. " candidate codes via RedeemCode (" .. (ONLY_TEST and "DRY RUN" or "live") .. ")...")
local okList, failList = {}, {}
for _, code in ipairs(codes) do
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
		print("FAILED/EXPIRED: " .. code .. " (" .. result .. ")")
	end
	task.wait(REDEEM_GAP)
end

local rpt = "=== DBR code test " .. os.date("!%Y-%m-%d %H:%M UTC") .. " (" .. (ONLY_TEST and "DRY" or "LIVE") .. ") ===\n"
	.. "REDEEMED (" .. #okList .. "):\n"
for _, l in ipairs(okList) do rpt = rpt .. "  " .. l .. "\n" end
rpt = rpt .. "FAILED/EXPIRED (" .. #failList .. "):\n"
for _, l in ipairs(failList) do rpt = rpt .. "  " .. l .. "\n" end
rpt = rpt .. "\nTOTAL TESTED=" .. #codes .. " OK=" .. #okList .. " FAIL=" .. #failList
pcall(function()
	makefolder("0A")
	writefile(CODES_FILE, rpt)
end)
pcall(setclipboard, rpt)
print(string.format("done: OK=%d FAIL=%d -> %s + clipboard", #okList, #failList, CODES_FILE))
return rpt
