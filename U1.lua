-- UmbraX BOOT (v1) - cache-proof loader. Exec THIS; it fetches the newest main build
-- from several independent hosts with a fresh time-buster each run, retrying until it
-- gets a plausible script, then runs it. Re-exec this same link forever.
local REPO = "dacostavianaluizhenrique-bit/UmbraX"
local stamp = tostring(os.time()) .. tostring(math.random(1000, 99999))
local urls = {
	"https://raw.githubusercontent.com/" .. REPO .. "/main/UmbraX.lua?r=" .. stamp,
	"https://raw.githack.com/" .. REPO .. "/main/UmbraX.lua?r=" .. stamp,
	"https://cdn.jsdelivr.net/gh/" .. REPO .. "@main/UmbraX.lua?r=" .. stamp,
	"https://raw.githubusercontent.com/" .. REPO .. "/main/UmbraX.lua",
}
local best, bestLen = nil, 0
for attempt = 1, 2 do
	for _, u in ipairs(urls) do
		local ok, body = pcall(function() return game:HttpGet(u) end)
		if ok and type(body) == "string" and #body > 20000 then
			-- prefer the longest copy: newer builds are larger, stale caches are older/smaller
			if #body > bestLen then
				best, bestLen = body, #body
			end
			if attempt == 1 and #body > 0 then
				-- good enough on first sweep; keep the longest to be safe
			end
		end
	end
	if best and bestLen > 20000 then
		break
	end
	task.wait(1)
end
if not best then
	-- last resort: the plain path (whatever cache has)
	local ok, body = pcall(function() return game:HttpGet("https://raw.githubusercontent.com/" .. REPO .. "/main/UmbraX.lua") end)
	if ok and type(body) == "string" and #body > 20000 then
		best = body
	end
end
if not best then
	warn("[UmbraX boot] could not fetch the build from any host")
	return
end
print("[UmbraX boot] loaded " .. tostring(bestLen) .. " bytes")
local fn, err = loadstring(best)
if not fn then
	warn("[UmbraX boot] fetched build does not compile: " .. tostring(err))
	return
end
pcall(fn)