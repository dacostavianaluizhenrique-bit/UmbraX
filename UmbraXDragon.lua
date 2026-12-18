-- UmbraXDragon v1 - cross-server DRAGON BALL hunt, persistent. LOCAL standalone; it AUTO-RELOADS itself
-- after every teleport so one exec keeps hunting across server hops until you hold all 7 stars.
--
-- Forked from UmbraXDaily (same proven core): autoload re-run + game-native server hop + persistent files.
-- Combat is removed (no blast/lock). The only difference is the finder + the "collect" action.
--
-- How it works (all dump/owner-confirmed):
--   * A wild Dragon Ball = a Model under workspace.Map whose Name is a random GUID, e.g.
--     workspace.Map["{3507acb4-0f0d-4a66-b91e-3d5dca071e4a}"]. It has exactly 3 parts: Main, Force, Decor.
--     It ALSO carries the CollectionService tag "DragonBall" (dump:145785 observeTag("DragonBall")).
--   * Collection is SERVER-SIDE on proximity - there is NO client collect remote. Stand on it -> the server
--     grants the star and sends the DragonBallFound notify (dump:129989). So we just teleport ONTO Main.Position.
--   * Owned state is a replicated string: LocalPlayer.Stats.DragonBalls.Value = "1=2;4=1;..." parsed by
--     DragonBallUtils.StringToDict (dump:79311). That is the SERVER TRUTH we read to know which stars we still need.
--   * No wanted ball on THIS server (none left, or every one is a star we already own) -> the daily's REAL hopper:
--     net:FireServer("RequestServerList") + read ReplicatedStorage._servers.<placeId> + net:InvokeServer("TeleportToServer", place, jobId).
--   * Survives teleports: queue_on_teleport re-runs the HOSTED copy on the next server.
--   * Remembers which balls we already grabbed/dup'd per server (0A/dragon_balls.txt, NEVER deleted) so a re-join
--     never wastes time standing on an empty pedestal spot.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local LP = Players.LocalPlayer

-- wait for the place to finish loading (re-runs BEFORE the place is ready after a hop)
pcall(function()
	repeat task.wait(0.25) until game:IsLoaded()
end)
task.wait(1)

local net, bus, DBU
pcall(function() net = require(RS.Modules.Library.Network) end)
pcall(function() bus = require(RS.Modules.Library.EventBus) end)
pcall(function() DBU = require(RS.Modules.Shared.DragonBallUtils) end)

-- ---- tuning (one block) ----
local STANDOFF = 2          -- land this close to the ball so we're inside the prompt's MaxActivationDistance (st)
local PROMPT_INTERVAL = 0.12 -- s between fireproximityprompt taps on the ball (the real collect trigger)
local COLLECT_HOLD = 0.5    -- s to sit on a ball before re-checking the server's owned list
local TP_CD = 0.2           -- min s between movement teleports
local HOP_COOLDOWN = 6      -- s between new-server hop attempts (stop the spam)
local DRAIN_COOLDOWN = 900  -- s: don't re-hop to a server we already drained within this window
local HOP_WAIT = 8          -- s to wait after firing a hop (the server teleports us + autoload re-runs)

local SKIP_FILE = "0A/dragon_balls.txt" -- per-server list of ball guids already grabbed / dup'd (NEVER deleted)
local CHECK_FILE = "0A/dragon_checked.txt" -- jobId -> last time we scanned it with no gain

-- ---- autoload: survive teleports by re-running the HOSTED copy (HttpGet url,false busts Delta cache) ----
local HOSTED_URL = "https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/UmbraXDragon.lua"
local QT = (queue_on_teleport) or (queueonteleport) or (syn and syn.queue_on_teleport)
	or (fluxus and fluxus.queue_on_teleport) or (delta and delta.queue_on_teleport) or nil
if QT then
	pcall(QT, 'loadstring(game:HttpGet("' .. HOSTED_URL .. '", false))()')
end

-- ---- teleport helpers (GAME's own remotes, identical to the daily - no HttpService, no client TeleportService) ----
local function hopToServer(placeId, jobId)
	local ok, res = pcall(function() return net:InvokeServer("TeleportToServer", placeId, jobId) end)
	return ok and res ~= false
end
local function worldHop(placeId)
	pcall(function() net:InvokeServer("TeleportToWorld", placeId) end)
end
local function requestServerList()
	pcall(function() net:FireServer("RequestServerList") end)
end
local function otherServers(placeId)
	local out = {}
	local rootF = RS:FindFirstChild("_servers")
	local folder = rootF and rootF:FindFirstChild(tostring(placeId))
	if folder then
		for _, s in ipairs(folder:GetChildren()) do
			if s.Name ~= game.JobId then
				out[#out + 1] = s.Name
			end
		end
	end
	return out
end

-- ---- persistent files (define the tables + savers BEFORE any helper that reads them) ----
local skip = {} -- jobId -> { guid = true }   (balls here we already took or that were a dup star)
pcall(function()
	local raw = readfile and readfile(SKIP_FILE)
	if type(raw) == "string" then
		for line in raw:gmatch("[^\r\n]+") do
			local j, g = line:match("^(.-)|(.+)$")
			if j and g then
				skip[j] = skip[j] or {}
				skip[j][g] = true
			end
		end
	end
end)
local function saveSkip()
	pcall(function()
		makefolder("0A")
		local out = {}
		for j, set in pairs(skip) do
			for g in pairs(set) do
				out[#out + 1] = j .. "|" .. g
			end
		end
		writefile(SKIP_FILE, table.concat(out, "\n"))
	end)
end

local checked = {} -- jobId -> unix last scanned with no gain
pcall(function()
	local raw = readfile and readfile(CHECK_FILE)
	if type(raw) == "string" then
		for line in raw:gmatch("[^\r\n]+") do
			local j, c = line:match("^(.-)|(%d+)$")
			if j then checked[j] = tonumber(c) end
		end
	end
end)
local function saveChecked()
	pcall(function()
		makefolder("0A")
		local out = {}
		for j, c in pairs(checked) do
			out[#out + 1] = j .. "|" .. math.floor(c)
		end
		writefile(CHECK_FILE, table.concat(out, "\n"))
	end)
end
-- pick a server we have NOT recently drained; else any other listed server. (after `checked` exists)
local function pickFreshServer(placeId)
	local list = otherServers(placeId)
	if #list == 0 then return nil, 0 end
	local nowT = os.time()
	for _, jid in ipairs(list) do
		local ck = checked[jid]
		if not ck or (nowT - ck) >= DRAIN_COOLDOWN then
			return jid, #list
		end
	end
	return nil, #list
end

-- ---- character / owned reading ----
local function root()
	local ch = LP.Character
	if not ch then return end
	return ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChildOfClass("BasePart")
end
local function ownedDict()
	local out = {}
	pcall(function()
		local st = LP:FindFirstChild("Stats")
		local v = st and st:FindFirstChild("DragonBalls")
		if v and DBU then
			out = DBU.StringToDict(v.Value) or out
		end
	end)
	return out
end
local function ownedCount(d)
	local c = 0
	for k = 1, 7 do
		if d[k] and d[k] >= 1 then c = c + 1 end
	end
	return c
end
local function ownedList(d)
	local s = ""
	for k = 1, 7 do
		if d[k] and d[k] >= 1 then s = s .. k .. " " end
	end
	if s == "" then s = "-" end
	return s
end
local function allOwned(d)
	for k = 1, 7 do
		if not (d[k] and d[k] >= 1) then return false end
	end
	return true
end
-- the ball's star number. Sources (in order): a server attribute, else the StarEmitter texture reversed against
-- DBU.StarToIconMap (dump:79309; the shop/spawn set Main.StarAttachment.StarEmitter.Texture = StarToIconMap[num] dump:97650).
local ICON_TO_STAR = nil
local function buildIconMap()
	if ICON_TO_STAR or not (DBU and DBU.StarToIconMap) then return end
	ICON_TO_STAR = {}
	for num, tex in pairs(DBU.StarToIconMap) do
		local n = tonumber(num)
		local id = (type(tex) == "string") and tonumber(tex:match("%d+")) or tonumber(tex)
		if n and id then ICON_TO_STAR[id] = n end
	end
end
local function ballStar(m)
	local a = m:GetAttribute("Star") or m:GetAttribute("Number") or m:GetAttribute("DragonBallNum")
		or m:GetAttribute("Num") or m:GetAttribute("Ball")
	if a == nil then
		local main = m:FindFirstChild("Main")
		if main then
			a = main:GetAttribute("Star") or main:GetAttribute("Number") or main:GetAttribute("DragonBallNum")
		end
	end
	if a ~= nil then return tonumber(a) end
	-- reverse the emitter texture -> star number
	local ok, num = pcall(function()
		buildIconMap()
		local main = m:FindFirstChild("Main")
		local att = main and main:FindFirstChild("StarAttachment")
		local em = att and att:FindFirstChild("StarEmitter")
		if em and ICON_TO_STAR then
			local id = tonumber(tostring(em.Texture):match("%d+"))
			return id and ICON_TO_STAR[id]
		end
	end)
	if ok then return num end
	return nil
end
-- the collect trigger: the real ball asset carries a ProximityPrompt (dump:241685 removes it only for cosmetic copies).
-- There is NO client collect remote -> we must fire this prompt while standing inside its MaxActivationDistance.
local function findPrompt(m)
	local okP, pr = pcall(function()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ProximityPrompt") then return d end
		end
	end)
	if okP then return pr end
end

-- ---- ball detection ----
local GUID_RE = "^%{[0-9a-fA-F]+%-%d-4%x?%x?%-?[^}]*%}$" -- loose GUID-ish match; the structural check is the real gate
local function isBallModel(m)
	if not m:IsA("Model") then return false end
	if CS:HasTag(m, "DragonBall") then return true end
	local hasMain = m:FindFirstChild("Main")
	if hasMain and m:FindFirstChild("Force") and m:FindFirstChild("Decor") then
		return true
	end
	return false
end
-- find the nearest ball on this server that we still want (not in our skip list, and not a star we already own)
local function findBall(hrp, have, skipSet)
	if not hrp then return nil end
	local cands = {}
	pcall(function()
		for _, m in ipairs(CS:GetTagged("DragonBall")) do
			cands[#cands + 1] = m
		end
	end)
	local map = workspace:FindFirstChild("Map")
	if map then
		for _, m in ipairs(map:GetChildren()) do
			cands[#cands + 1] = m
		end
	end
	local best, bestD, bestPos
	for _, m in ipairs(cands) do
		if m and m.Parent and isBallModel(m) and not (skipSet and skipSet[m.Name]) then
			local num = ballStar(m)
			if not (num and have[num] and have[num] >= 1) then
				local main = m:FindFirstChild("Main")
				local pos
				if main then
					pos = main.Position
				else
					local okP
					okP, pos = pcall(function() return m:GetPivot().Position end)
					if not okP then pos = nil end
				end
				if pos then
					local d = (pos - hrp.Position).Magnitude
					if not bestD or d < bestD then
						best, bestD, bestPos = m, d, pos
					end
				end
			end
		end
	end
	return best, bestD, bestPos
end

-- ---- movement: plain throttled hrp.CFrame write (the daily-proven standalone TP, no hook, preserves rotation) ----
local function tpTo(hrp, pos)
	pcall(function()
		local rot = hrp.CFrame - hrp.Position
		hrp.CFrame = CFrame.new(pos) * rot
		hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end)
end
local function perchOn(hrp, ballPos)
	local out = Vector3.new(hrp.Position.X - ballPos.X, 0, hrp.Position.Z - ballPos.Z)
	if out.Magnitude < 0.5 then out = Vector3.new(1, 0, 0) end
	out = out.Unit
	tpTo(hrp, ballPos + out * STANDOFF + Vector3.new(0, 1.5, 0))
end

-- =================== RUN ===================
print("=== UmbraXDragon v1 (cross-server dragon ball hunt) ===")
print("job=" .. tostring(game.JobId):sub(1, 8) .. " place=" .. tostring(game.PlaceId))
if not net then print("FATAL: no Network"); return "no net" end
if not DBU then print("WARN: no DragonBallUtils (owned read may fail)") end

local have = ownedDict()
print("owned: " .. ownedCount(have) .. "/7  [" .. ownedList(have) .. "]")
if allOwned(have) then
	print("already have all 7 - nothing to hunt")
	return "complete"
end

local skipSet = skip[game.JobId] or {}
skip[game.JobId] = skipSet

local lastHop, lastTP, lastGainCheck, lastLog, lastPromptFire = 0, 0, 0, 0, 0
local curBall, curBallPos, curPrompt, curLandTime, curBefore = nil, nil, nil, 0, 0

while LP.Character and LP.Character.Parent do
	local hrp = root()
	local now = os.clock()
	local wnow = os.time()
	if not hrp then
		task.wait(0.3)
	else
		-- refresh owned from the SERVER string every tick (cheap)
		have = ownedDict()

		-- done?
		if allOwned(have) then
			print("ALL 7 DRAGON BALLS COLLECTED  [" .. ownedList(have) .. "]")
			return "complete"
		end

		-- periodic status
		if now - lastLog >= 5 then
			lastLog = now
			print(string.format("have %d/7 [%s]  hunting on job %s", ownedCount(have), ownedList(have), tostring(game.JobId):sub(1, 8)))
		end

		-- we're standing on a ball -> fire its ProximityPrompt (the real collect trigger) + poll the server owned list
		if curBall and curBall.Parent then
			perchOn(hrp, curBallPos) -- re-pin every tick so we stay inside the prompt's activation radius
			if curPrompt and curPrompt.Parent then
				if now - lastPromptFire >= PROMPT_INTERVAL then
					lastPromptFire = now
					pcall(function()
						curPrompt.Enabled = true
						if type(fireproximityprompt) == "function" then fireproximityprompt(curPrompt) end
					end)
				end
			end
			if now - lastGainCheck >= COLLECT_HOLD then
				lastGainCheck = now
				if ownedCount(have) > curBefore then
					-- it worked -> record this ball as taken and move on
					skipSet[curBall.Name] = true
					saveSkip()
					print(string.format("GOT a star on %s -> now %d/7 [%s]", tostring(curBall.Name):sub(1, 10), ownedCount(have), ownedList(have)))
					curBall, curBallPos, curPrompt, curBefore = nil, nil, nil, nil
				elseif now - curLandTime >= 8 then
					-- sat on it + fired the prompt 8s, no gain -> either a dup star or a blocked prompt -> skip it
					skipSet[curBall.Name] = true
					saveSkip()
					if not curPrompt then
						print("ball has NO ProximityPrompt -> skipping " .. tostring(curBall.Name):sub(1, 10))
					else
						print("dup ball (already own that star) -> skipping " .. tostring(curBall.Name):sub(1, 10))
					end
					curBall, curBallPos, curPrompt, curBefore = nil, nil, nil, nil
				end
			end
		else
			curBall, curPrompt = nil, nil
		end

		-- no active ball -> pick the next one to chase
		if not curBall then
			local ball, dist, pos = findBall(hrp, have, skipSet)
			if ball then
				curBall, curBallPos = ball, pos
				curPrompt = findPrompt(ball)
				curLandTime = now
				curBefore = ownedCount(have)
				lastGainCheck = now
				lastPromptFire = 0
				local nm = ballStar(ball)
				print(string.format("chasing ball %s%s  dist=%d  prompt=%s", tostring(ball.Name):sub(1, 10),
					(nm and (" star" .. nm) or " star?"), math.floor(dist or 0), curPrompt and "YES" or "NONE"))
			else
				-- no wanted ball here -> hop to a fresh server
				curBall, curBallPos = nil, nil
				if now - lastHop >= HOP_COOLDOWN then
					lastHop = now
					if #otherServers(game.PlaceId) == 0 then
						requestServerList()
						task.wait(1.2)
					end
					-- this server is drained for us -> remember it
					checked[game.JobId] = wnow
					saveChecked()
					local jid, count = pickFreshServer(game.PlaceId)
					if jid then
						print(string.format("no new ball here -> TeleportToServer job %s (%d listed)", tostring(jid):sub(1, 8), count or 0))
						hopToServer(game.PlaceId, jid)
						task.wait(HOP_WAIT) -- autoload re-runs on the new instance
					else
						print("no fresh server listed - worldHopping for any new instance")
						worldHop(game.PlaceId)
						task.wait(HOP_WAIT)
					end
				end
			end
		end

		-- TP throttle handled inside perchOn callers; brief yield keeps identity at script level
		task.wait(0.05)
	end
end
return "done"
