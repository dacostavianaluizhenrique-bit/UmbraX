-- ============================================================================
-- TELEPORT TEST (standalone) - does TeleportService actually move you to a DBR
-- world, or does the game block it? Run it and watch the console + the world.
-- Change TARGET to try other worlds.
-- ============================================================================

local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local TS = game:GetService("TeleportService")

local TARGET = 3336119605 -- Beerus. Others: Hell 15669378828, Gravity 3371469539, Earth 71315343

print("[tp-test] current PlaceId=" .. tostring(game.PlaceId) .. "  Name=" .. tostring(game.Name)
	.. "  JobId=" .. tostring(game.JobId))
print("[tp-test] TARGET place=" .. tostring(TARGET) .. "  (same place? " .. tostring(game.PlaceId == TARGET) .. ")")

-- listen for the failure signals BEFORE calling, so we can read the reason
pcall(function()
	TS.TeleportInitFailed:Connect(function(placeId, server, result)
		print("[tp-test] TeleportInitFailed place=" .. tostring(placeId) .. " result=" .. tostring(result))
	end)
end)
pcall(function()
	TS.TeleportError:Connect(function(err)
		print("[tp-test] TeleportError: " .. tostring(err))
	end)
end)

print("[tp-test] calling TeleportService:Teleport(TARGET, player) ...")
local ok, res = pcall(function()
	return TS:Teleport(TARGET, lp)
end)
print("[tp-test] Teleport call -> ok=" .. tostring(ok) .. " returned=" .. tostring(res)
	.. (ok and res == false and "  (returned FALSE: request refused)" or ""))

print("[tp-test] RESULT: if the world did NOT change within ~5s, TeleportService is blocked by the game")
print("[tp-test]         and Auto Train must use the in-game WORLDS menu instead of raw teleport.")
