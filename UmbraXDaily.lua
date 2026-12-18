-- UmbraXDaily v3 - cross-server BOSS hunt (Carl etc), persistent. LOCAL standalone, but it now AUTO-RELOADS
-- itself after every teleport so one exec keeps farming across server hops until the daily is done.
--
-- How it works (all confirmed from the dump + owner tests):
--   * Accept the daily (RequestDailyQuest, dump:96241) -> QuestDataHandler gives {target,count}.
--   * Target present on THIS server?  Map.NPCs child / Spawned_<name> (BossSpawnState dump:80946) OR HitboxUtil
--     scan. If yes -> aim via the KiBlastState.launch fake-target patch (NOT real lock-on) + tap Q until it dies.
--   * On a kill: record (jobId -> cleared time) to a FILE that is NEVER wiped, and the kill COUNT to a file.
--     Carl respawn = 540s (RespawnDelay dump:75116); we also LEARN the real gap from observed despawn->spawn.
--   * If no live target here: world-hop for a fresh server via the GAME's own hopper
--     (net:InvokeServer("TeleportToWorld", placeId) - same call UmbraX uses, dump/UltraInstinct 10695). Each new
--     server re-runs this script (autoload) and we skip JobIds we already cleared.
--   * After too many empty hops: rejoin the one server whose countdown is due soonest via
--     TeleportService:TeleportToPlaceInstance(placeId, jobId, LP) (proven on Delta), ~40s early, and camp there
--     until it spawns, then kill.
--   * Survives teleports: queue_on_teleport re-runs this script's own source on the next server.
--
-- NOTE: some daily mobs are tied to a specific world (Carl=Wasteland/Earth, Yardrat=Planet Yardrat, etc).
-- The script world-hops within the place you start on; to chase a different world, run it while on that world.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local LP = Players.LocalPlayer

-- wait for the game to finish loading (this script re-runs BEFORE the place is ready after a hop)
pcall(function()
	repeat task.wait(0.25) until game:IsLoaded()
end)
task.wait(1)

local net, bus, HitboxUtil, QDH, Quests, peek
pcall(function() net = require(RS.Modules.Library.Network) end)
pcall(function() bus = require(RS.Modules.Library.EventBus) end)
pcall(function() HitboxUtil = require(RS.Modules.Shared.HitboxUtil) end)
pcall(function() Quests = require(RS.Modules.Quests.Quests) end)
pcall(function() QDH = require(RS.Modules.Quests.QuestDataHandler) end)
pcall(function() peek = require(RS.Modules.Library.Fusion).peek end)

-- ---- tuning (one block) ----
local EARTH = 71315343      -- DBR Earth place id (Wasteland/Desert/Tropical are Earth islands)
local FORCE_ACCEPT = true   -- always try to accept if a daily isn't readable
local ARRIVE = 6            -- stand this close to Dracius for his prompt
local SETTLE = 14           -- max TP retries to reach Dracius
local SCAN = 18000000           -- enemy scan radius (st) - big enough to find a boss on a far/high rock
local BLAST_RANGE = 150     -- blast reaches this far; beyond it we hop toward the mob
local STANDOFF = 60         -- perch distance from the target
local PERCH_Y = 6           -- perch this far above the target's hitbox so we stay level on its rock (no falling)
local SAFE_MIN = 40         -- closer than this, back off so we're not in melee
local BLAST_INTERVAL = 0.15
local TP_CD = 0.6           -- min s between movement teleports
local BOSS_DEFAULT_CYCLE = 540  -- s; Carl respawn (dump:75116); learned per-name from real gaps
local HOP_LIMIT = 50        -- world-hops with no live target before falling back to rejoin-a-countdown server
local REJOIN_LEAD = 40      -- rejoin a known server this many s before its respawn is due
local HOP_COOLDOWN = 6      -- s between new-server hop attempts (stop the spam)
local CHECK_COOLDOWN = 600  -- s: don't re-hop to a server we checked (no Carl) within this window
local PICK_TARGET = nil     -- e.g. "Carl": reroll dailies until you get that mission (nil = take any)
local REROLL_MAX = 15       -- max re-fires of RequestDailyQuest to try to land PICK_TARGET
local CAMP_MAX = 900        -- s to camp a server waiting for its respawn before giving up

local ROSTER_FILE = "0A/daily_roster.txt"   -- per-server cleared log (NEVER deleted)
local PROGRESS_FILE = "0A/daily_progress.txt" -- current daily target/kill-count/hop-count
local CYCLE_FILE = "0A/boss_cycle.txt"        -- learned respawn interval per boss name

local function root()
	local ch = LP.Character
	if not ch then return end
	return ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChildOfClass("BasePart")
end
local function getMachine()
	local m
	pcall(function() m = bus and bus:Invoke("GetPlayerMachine") end)
	if m then return m end
end

-- ---- autoload: survive teleports by re-running the HOSTED copy (proven pattern, HttpGet url,false busts cache) ----
local HOSTED_URL = "https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/UmbraXDaily.lua"
local QT = (queue_on_teleport) or (queueonteleport) or (syn and syn.queue_on_teleport)
	or (fluxus and fluxus.queue_on_teleport) or (delta and delta.queue_on_teleport) or nil
if QT then
	-- re-runs the latest hosted copy on every server after a hop
	pcall(QT, 'loadstring(game:HttpGet("' .. HOSTED_URL .. '", false))()')
end

-- ---- teleport helpers (all via the GAME's own remotes - no HttpService, no client TeleportService) ----
-- Cross-world: net:InvokeServer("TeleportToWorld", placeId) (random server of that world).
-- Specific server: net:InvokeServer("TeleportToServer", placeId, jobId) (dump:22727) - the SERVER teleports us,
-- so this is the legit way to change instance. Server list is READ from ReplicatedStorage._servers.<placeId>
-- (each child .Name = JobId, attrs code/region/plrCount) (dump:22769-22795).
local function worldHop(placeId)
	pcall(function() net:InvokeServer("TeleportToWorld", placeId) end)
end
local function hopToServer(placeId, jobId)
	local ok, res = pcall(function() return net:InvokeServer("TeleportToServer", placeId, jobId) end)
	return ok and res ~= false
end
local function requestServerList()
	pcall(function() net:FireServer("RequestServerList") end)
end
local function otherServers(placeId)
	local out = {}
	local root = RS:FindFirstChild("_servers")
	local folder = root and root:FindFirstChild(tostring(placeId))
	if folder then
		for _, s in ipairs(folder:GetChildren()) do
			if s.Name ~= game.JobId then
				out[#out + 1] = s.Name
			end
		end
	end
	return out
end


-- ---- persistent files ----
local roster = {} -- jobId -> { place = number, cleared = unix }
pcall(function()
	local raw = readfile and readfile(ROSTER_FILE)
	if type(raw) == "string" then
		for line in raw:gmatch("[^\r\n]+") do
			local j, pl, cl, ck = line:match("^(.-)|(%d+)|(%d+)|(%d+)$")
			if j then roster[j] = { place = tonumber(pl), cleared = tonumber(cl), checked = tonumber(ck) } end
		end
	end
end)
local function saveRoster()
	pcall(function()
		makefolder("0A")
		local out = {}
		for j, r in pairs(roster) do
			out[#out + 1] = j .. "|" .. r.place .. "|" .. math.floor(r.cleared or 0) .. "|" .. math.floor(r.checked or 0)
		end
		writefile(ROSTER_FILE, table.concat(out, "\n"))
	end)
end

local cycle = {} -- name -> learned seconds
pcall(function()
	local raw = readfile and readfile(CYCLE_FILE)
	if type(raw) == "string" then
		for line in raw:gmatch("[^\r\n]+") do
			local n, c = line:match("^(.-)|(%d+)$")
			if n then cycle[n] = tonumber(c) end
		end
	end
end)
local function saveCycle()
	pcall(function()
		makefolder("0A")
		local out = {}
		for n, c in pairs(cycle) do out[#out + 1] = n .. "|" .. math.floor(c) end
		writefile(CYCLE_FILE, table.concat(out, "\n"))
	end)
end
local function cycleFor(name)
	return cycle[name] or BOSS_DEFAULT_CYCLE
end
-- pick a server we have NOT cleared recently (so its Carl can be alive/fresh), else any other server.
-- Declared HERE (after roster + cycleFor) so those are real upvalues, not nil globals.
local function pickFreshServer(placeId, targetName)
	local list = otherServers(placeId)
	if #list == 0 then return nil, 0 end
	local nowT = os.time()
	for _, jid in ipairs(list) do
		local r = roster[jid]
		local clearedRecent = r and r.cleared and r.cleared > 0 and (nowT - r.cleared) < cycleFor(targetName)
		local checkedRecent = r and r.checked and (nowT - r.checked) < CHECK_COOLDOWN
		if not clearedRecent and not checkedRecent then
			return jid, #list
		end
	end
	return nil, #list -- all listed servers recently checked/cleared -> camp instead of ping-ponging
end

local progress = { name = nil, done = 0, hops = 0 }
pcall(function()
	local raw = readfile and readfile(PROGRESS_FILE)
	if type(raw) == "string" then
		local n, d, h = raw:match("^(.-)|(%d+)|(%d+)$")
		if n then progress = { name = n, done = tonumber(d), hops = tonumber(h) } end
	end
end)
local function saveProgress()
	pcall(function()
		makefolder("0A")
		writefile(PROGRESS_FILE, tostring(progress.name or "-") .. "|" .. (progress.done or 0) .. "|" .. (progress.hops or 0))
	end)
end

-- ---- quest reading ----
local function activeQuest()
	local out
	pcall(function()
		local d = peek and peek(QDH.Data)
		local cq = d and d.CurrentQuest
		local q = cq and Quests and Quests[cq]
		if q and q.Requirements and q.Requirements.Type == "Kill" then
			out = { key = cq, target = q.Requirements.Target, count = q.Requirements.Count or 1 }
		end
	end)
	return out
end
-- SERVER TRUTH (QDH.Data is the server payload: GetQuestData + QuestData event, dump:87750-87762).
-- QuestProgress[questKey] is the real credited count; DailyQuest is the assigned daily. Use these to prove
-- kills actually credit and that re-firing RequestDailyQuest really re-rolls (not just a client visual).
local function questProgress(key)
	local out = 0
	pcall(function()
		local d = peek and peek(QDH.Data)
		local qp = d and d.QuestProgress
		if qp and key then out = tonumber(qp[key]) or 0 end
	end)
	return out
end
local function dailyKey()
	local out
	pcall(function()
		local d = peek and peek(QDH.Data)
		out = d and d.DailyQuest
	end)
	return out
end
local function matchTarget(char, want)
	local hay = string.lower(char.Name)
	local mn = char:GetAttribute("ModelName")
	if type(mn) == "string" then hay = hay .. "|" .. string.lower(mn) end
	local k = char:GetAttribute("Key")
	if type(k) == "string" then hay = hay .. "|" .. string.lower(k) end
	if want then return hay:find(string.lower(want), 1, true) ~= nil end
end
local function fmtHMS(s)
	if s < 0 then s = 0 end
	return string.format("%02i:%02i:%02i", math.floor(s / 3600), math.floor(s / 60) % 60, s % 60)
end
local function fmtSec(s)
	if s < 0 then s = 0 end
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end
local function nextDaily()
	local now = os.time()
	local t = os.date("!*t", now)
	local secs = os.time({ year = t.year, month = t.month, day = t.day + 1, hour = 0, min = 0, sec = 0 }) - now
	if secs < 0 then secs = secs + 86400 end
	return secs
end
local function hopTo(hrp, pos)
	-- position only, keep our rotation (the old forced lookAt caused the spin)
	pcall(function()
		local rot = hrp.CFrame - hrp.Position
		hrp.CFrame = CFrame.new(pos) * rot
		hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end)
end

-- ---- combat ----
local dispFn, dispSelf
local function dispatcher()
	if dispFn then return dispFn, dispSelf end
	local ok, mod = pcall(function() return require(RS.Client.Input.PlayerInputHandler) end)
	if not (ok and type(mod) == "table") then return nil end
	local function hunt(t, depth)
		if type(t) ~= "table" or depth > 2 then return nil end
		local g = rawget(t, "handleInput")
		if type(g) == "function" then return g, t end
		for _, v in pairs(t) do
			if type(v) == "table" then
				local f2, o2 = hunt(v, depth + 1)
				if f2 then return f2, o2 end
			end
		end
	end
	local f, o = hunt(mod, 0)
	if f then dispFn, dispSelf = f, o end
	return f, o
end
local function blast()
	local f, s = dispatcher()
	if not f then return end
	task.spawn(function()
		pcall(function() f(s, nil, false, { IsMobile = true, KeyCode = Enum.KeyCode.Q, UserInputState = Enum.UserInputState.Begin }) end)
		task.wait(0.06)
		pcall(function() f(s, nil, false, { IsMobile = true, KeyCode = Enum.KeyCode.Q, UserInputState = Enum.UserInputState.End }) end)
	end)
end
-- PROVEN AIM (copied from UmbraX Fight.abInstall, dump line 12035: "NO LOCK-ON ANYMORE, the aim channel is the
-- KiBlastState.launch patch"). We must NOT set machine.lockOnTarget (that's the game's real lock-on = it ORBITS the
-- camera and spins the character). Instead we swap in a FAKE lockOnTarget only inside launch, call the real launch,
-- restore. dailyAim is a Vector3 updated each tick to the target's live position.
local dailyAim = nil
local launchPatched = false
local function patchLaunch()
	if launchPatched then return true end
	local okK, KB = pcall(function() return require(RS.Client.Input.PlayerInputHandler.CharacterSkills.KiBlastState) end)
	local real = (okK and type(KB) == "table") and rawget(KB, "launch") or nil
	if type(real) ~= "function" then return false end
	KB.launch = function(self, c, ...)
		if dailyAim and c then
			local prev = c.lockOnTarget
			c.lockOnTarget = {
				FindFirstChild = function()
					return nil
				end,
				Position = dailyAim,
			}
			local okL = pcall(real, self, c, ...)
			c.lockOnTarget = prev
			if okL then return end
		end
		pcall(real, self, c, ...)
	end
	launchPatched = true
	return true
end

-- ---- boss presence (live signal: workspace.Map.NPCs + Spawned_<name>) ----
local mapNpcs
pcall(function()
	local map = workspace:FindFirstChild("Map") or workspace:WaitForChild("Map", 5)
	mapNpcs = map and map.NPCs
end)
local function spawnAttr(n)
	return "Spawned_" .. tostring(n):gsub("[^%w_]", "")
end
local function bossModel(name)
	if not mapNpcs or not name then return nil end
	return mapNpcs:FindFirstChild(name)
end
local function bossPresent(name)
	if not mapNpcs or not name then return false end
	return mapNpcs:FindFirstChild(name) ~= nil or mapNpcs:GetAttribute(spawnAttr(name)) == true
end
-- learn the real respawn gap per boss from observed despawn->spawn transitions (refine cycle)
if mapNpcs then
	local lastSeenAbsent = {}
	mapNpcs.ChildAdded:Connect(function(c)
		local gap = lastSeenAbsent[c.Name] and (os.time() - lastSeenAbsent[c.Name]) or nil
		if gap and gap >= 30 and gap <= 3600 then
			cycle[c.Name] = math.floor((cycle[c.Name] or BOSS_DEFAULT_CYCLE) * 0.4 + gap * 0.6)
			saveCycle()
		end
	end)
	mapNpcs.ChildRemoved:Connect(function(c)
		lastSeenAbsent[c.Name] = os.time()
	end)
end

-- ---- find a live target ----
-- Primary: HitboxUtil within a big radius (now 1800, so a far/high boss is caught).
-- Fallback (throttled to 1s, cheap): scan workspace top level + one folder level for a live model matching the name.
local lastFB, fbHit = 0, nil
local function isPlayerChar(m)
	local ok, pl = pcall(function() return Players:GetPlayerFromCharacter(m) end)
	return ok and pl ~= nil
end
local function findTarget(hrp, want)
	if not hrp then return nil end
	if HitboxUtil then
		for _, e in ipairs(HitboxUtil.GetEnemiesInRadius(hrp.Position, SCAN, {}, nil)) do
			-- NPC ONLY: e.Player ~= nil means a real player (don't blast players whose name contains the target)
			if e.Character and e.Hitbox and not e.Player and matchTarget(e.Character, want) then
				return { char = e.Character, hum = e.Humanoid, hitbox = e.Hitbox }
			end
		end
	end
	if want and os.clock() - lastFB >= 1 then
		lastFB = os.clock()
		fbHit = nil
		local wl = string.lower(want)
		for _, c in ipairs(workspace:GetChildren()) do
			local list = { c }
			if c:IsA("Folder") or c:IsA("Model") == false then
				pcall(function()
					for _, m in ipairs(c:GetChildren()) do list[#list + 1] = m end
				end)
			end
			for _, m in ipairs(list) do
				if m:IsA("Model") and not isPlayerChar(m) and (string.lower(m.Name):find(wl, 1, true)
					or string.lower(tostring(m:GetAttribute("ModelName"))):find(wl, 1, true)) then
					local hum = m:FindFirstChildOfClass("Humanoid")
					local pp = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildOfClass("BasePart")
					if hum and hum.Health > 0 and pp then fbHit = { char = m, hum = hum, hitbox = pp } break end
				end
			end
			if fbHit then break end
		end
	end
	if fbHit and fbHit.char and fbHit.char.Parent and fbHit.hum and fbHit.hum.Health > 0 then
		return fbHit
	end
	return nil
end
local function nearestCountdownServer(myJob)
	local bestJob, bestPlace, bestRemain
	local wnow = os.time()
	for j, r in pairs(roster) do
		if j ~= myJob then
			local remain = (r.cleared + cycleFor(want)) - wnow
			if remain > -REJOIN_LEAD and (not bestRemain or remain < bestRemain) then
				bestJob, bestPlace, bestRemain = j, r.place, remain
			end
		end
	end
	return bestJob, bestPlace, bestRemain
end

-- ---- Dracius + accept ----
local function modelPos(m)
	local pos
	pcall(function() pos = m:GetPivot().Position end)
	if not pos then
		local pp = m.PrimaryPart or m:FindFirstChildOfClass("BasePart")
		if pp then pos = pp.Position end
	end
	return pos
end
local function findPrompt(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ProximityPrompt") then return d end
	end
end
local function findDracius()
	local hrp = root()
	local bestModel, bestPos, bestD
	for _, g in ipairs(CS:GetTagged("QuestGiver")) do
		local pos = modelPos(g)
		if pos then
			local isD = string.lower(g.Name):find("dracius", 1, true) ~= nil
				or string.lower(tostring(g:GetAttribute("ModelName"))):find("dracius", 1, true) ~= nil
			if isD then return g, pos end
			local d = hrp and (pos - hrp.Position).Magnitude or 0
			if not bestModel or d < bestD then bestModel, bestPos, bestD = g, pos, d end
		end
	end
	if bestModel then return bestModel, bestPos end
	local w = workspace:FindFirstChild("Dracius", true)
	if w then return w, modelPos(w) end
end
local function goToDraciusAndAccept()
	local hrp = root()
	if not hrp then return false end
	local npc, npcPos = findDracius()
	if not npc or not npcPos then print("Dracius not found here"); return false end
	local dir = Vector3.new(hrp.Position.X - npcPos.X, 0, hrp.Position.Z - npcPos.Z)
	if dir.Magnitude < 0.5 then dir = Vector3.new(1, 0, 0) end
	local dest = npcPos + dir.Unit * ARRIVE
	for _ = 1, SETTLE do
		local r = root()
		if r and (r.Position - npcPos).Magnitude <= ARRIVE + 2 then break end
		hopTo(r, dest)
		task.wait(0.05)
	end
	local prompt = findPrompt(npc)
	if prompt and type(fireproximityprompt) == "function" then pcall(fireproximityprompt, prompt) end
	task.wait(1.2)
	pcall(function() net:FireServer("RequestDailyQuest") end)
	task.wait(0.4)
	pcall(function() net:FireServer("RequestDailyQuest") end)
	return true
end
local function waitForQuest(maxSec)
	local deadline = os.clock() + maxSec
	local q
	repeat
		q = activeQuest()
		if not q then task.wait(0.4) end
	until q or os.clock() >= deadline
	return q
end
-- fire RequestDailyQuest to (re)roll a daily, then read it
local function requestNew()
	pcall(function() net:FireServer("RequestDailyQuest") end)
	return waitForQuest(4)
end
-- take a daily; if PICK_TARGET is set, re-fire until the rolled target matches (works only if the server
-- re-rolls on repeated calls - owner's re-exec evidence says it does)
local function rollDaily()
	local q = activeQuest() or requestNew()
	if PICK_TARGET and q and string.lower(tostring(q.target)) ~= string.lower(PICK_TARGET) then
		for _ = 1, REROLL_MAX do
			local nq = requestNew()
			if nq then
				q = nq
				if string.lower(tostring(nq.target)) == string.lower(PICK_TARGET) then break end
			end
		end
	end
	return q
end

-- =================== RUN ===================
print("=== UmbraXDaily v3 (cross-server boss hunt) ===")
print("job=" .. tostring(game.JobId) .. " place=" .. tostring(game.PlaceId) .. " next daily in " .. fmtHMS(nextDaily()))
if not net then print("FATAL: no Network"); return "no net" end
if not HitboxUtil then print("FATAL: no HitboxUtil"); return "no hitboxutil" end

local q = activeQuest()
if not q or (PICK_TARGET and string.lower(tostring(q.target)) ~= string.lower(PICK_TARGET)) then
	q = rollDaily()
end
if not q and FORCE_ACCEPT then
	goToDraciusAndAccept()
	q = waitForQuest(15)
end
local want = q and q.target
local goal = q and q.count or 1
local qkey = q and q.key
-- done is the SERVER's credited progress, not our local kill count (proves it's real, not visual)
local done = qkey and questProgress(qkey) or 0

if want then
	print(string.format("target=%s goal=%d serverProgress=%d (key=%s)", tostring(want), goal, done, tostring(qkey)))
else
	print("no readable KILL daily (done today / wrong world) - hunting Carl as fallback target")
	want = "Carl"
end

local machine = getMachine()
requestServerList() -- ask the server to populate ReplicatedStorage._servers so we can pick another instance
local cur, lastBlast, lastHop, lastLog, lastHopAttempt = nil, 0, 0, 0, 0
local campStart = nil

while LP.Character and LP.Character.Parent do
	machine = getMachine() or machine
	local hrp = root()
	local now = os.clock()
	local wnow = os.time()

	-- 1) a target died -> clear this server. Completion is judged by the SERVER's QuestProgress, not our count.
	if cur and ((not cur.char or not cur.char.Parent) or (cur.hum and cur.hum.Health <= 0)) then
		dailyAim = nil
		cur = nil
		roster[game.JobId] = { place = game.PlaceId, cleared = wnow }
		saveRoster()
		campStart = nil
		print(string.format("KILL %s (server %s cleared)", tostring(want), tostring(game.JobId):sub(1, 8)))
	end

	-- server-truth progress; only "complete" when the server actually credited it
	if qkey then done = questProgress(qkey) end
	if qkey and goal and done >= goal then
		local oldDaily = dailyKey()
		print(string.format("DAILY COMPLETE (server progress %d/%d). Re-rolling next mission...", done, goal))
		local nq = rollDaily()
		local newDaily = dailyKey()
		if (nq and nq.key and nq.key ~= qkey) or (newDaily and newDaily ~= oldDaily) then
			q = nq
			qkey = nq and nq.key
			want = nq and nq.target
			goal = nq and nq.count or 1
			done = qkey and questProgress(qkey) or 0
			cur = nil
			print(string.format("RE-ROLL REAL: key=%s target=%s goal=%d (server DailyQuest=%s)",
				tostring(qkey), tostring(want), goal, tostring(newDaily)))
		else
			print("RE-ROLL NOT CONFIRMED: server DailyQuest unchanged -> bypass is VISUAL only. Retrying in 20s.")
			task.wait(20)
		end
	end

	-- periodic proof the SERVER is crediting kills (if this never climbs, the daily is not real)
	if qkey and now - lastLog >= 5 then
		lastLog = now
		print(string.format("server progress: %d/%d (%s)", done, goal or 0, tostring(want)))
	end

	-- 2) find a live target on this server
	local found = findTarget(hrp, want)
	if not found and bossPresent(want) then
		-- spawned but maybe out of scan radius -> move to the model, then next tick scans it
		local bm = bossModel(want)
		local bp = bm and modelPos(bm)
		if bp and hrp and (bp - hrp.Position).Magnitude > SCAN - 40 then
			hopTo(hrp, bp - Vector3.new(0, 0, 0) + (hrp.Position - bp).Unit * STANDOFF)
		end
	end
	cur = found or cur

	-- 3) engage if we have a live target
	if cur and cur.hitbox and hrp then
		local tp = cur.hitbox.Position
		-- perch level with the target so a boss on a high rock is reachable and we don't fall:
		-- stay at ITS altitude, offset horizontally, re-pinned EVERY tick, preserving rotation (no forced
		-- lookAt -> that was the spin). Camera is left alone.
		local out = Vector3.new(hrp.Position.X - tp.X, 0, hrp.Position.Z - tp.Z)
		if out.Magnitude < 1 then out = Vector3.new(1, 0, 0) end
		out = out.Unit
		local perch = tp + out * STANDOFF + Vector3.new(0, PERCH_Y, 0)
		pcall(function()
			local rot = hrp.CFrame - hrp.Position
			hrp.CFrame = CFrame.new(perch) * rot
			hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end)
		-- aim via the launch-patch fake target (NOT machine.lockOnTarget - real lock-on = orbit/spin + locked cam)
		dailyAim = tp
		patchLaunch()
		if now - lastBlast >= BLAST_INTERVAL then
			blast()
			lastBlast = now
		end
	else
		-- No target on THIS server -> do a REAL new-server hop: pick another live Earth server by JobId (a Carl
		-- may already be up there) and TeleportToPlaceInstance to it. Throttled; camp this server if listing fails.
		dailyAim = nil
		if now - lastHopAttempt >= HOP_COOLDOWN then
			lastHopAttempt = now
			if #otherServers(game.PlaceId) == 0 then requestServerList() task.wait(1.2) end
			local jid, count = pickFreshServer(game.PlaceId, want)
			if jid then
				-- mark THIS server checked (no Carl here) so pickFreshServer won't bounce us back for CHECK_COOLDOWN
				local me = roster[game.JobId] or { place = game.PlaceId }
				me.checked = wnow
				roster[game.JobId] = me
				saveRoster()
				print(string.format("no %s here -> TeleportToServer job %s (%d listed)", tostring(want), tostring(jid):sub(1, 8), count or 0))
				hopToServer(game.PlaceId, jid)
				task.wait(8) -- the server teleports us; autoload re-runs on the new instance
			else
				if now - lastLog >= 15 then
					lastLog = now
					local hereCleared = roster[game.JobId]
					local dueHere = hereCleared and ((hereCleared.cleared + cycleFor(want)) - wnow)
					if dueHere and dueHere > 0 then
						print(string.format("no alt server listed - camping, %s respawns in ~%s", tostring(want), fmtSec(dueHere)))
					else
						print(string.format("no alt server listed - scanning this server for %s", tostring(want)))
					end
				end
			end
		end
	end

	task.wait(0.05)
end
return "done"
