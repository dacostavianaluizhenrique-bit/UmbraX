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

local net, bus, DBU, SU, TRAIN
pcall(function() net = require(RS.Modules.Library.Network) end)
pcall(function() bus = require(RS.Modules.Library.EventBus) end)
pcall(function() DBU = require(RS.Modules.Shared.DragonBallUtils) end)
pcall(function() SU = require(RS.Modules.Shared.StatUtils) end)
pcall(function() TRAIN = require(RS.Constants).Training end)

-- ---- tuning (one block) ----
local STANDOFF = 2          -- land this close to the ball so we're inside the prompt radius (st)
local MAX_TRIES = 4         -- instant-collect attempts on one ball before we move on
local COLLECT_WAIT = 0.45   -- s to wait after each instant-collect attempt before re-checking the server owned list
-- wish phase (run after a full set of 7): turn in at the Pedestal -> SelectWish "ZenkaiBoost"
local WISH_AFTER_FULL = true     -- when we hold all 7, summon Shenron + wish (false = just stop at 7)
local LOOP_AFTER_WISH = true     -- after a granted wish, KEEP hunting for the next set (infinite zenkai farm)
local WISH_KEY = "ZenkaiBoost"   -- dump:227550 the Zenkai wish key passed to SelectWish (dump:136180)
local SUMMON_WAIT = 12           -- s to wait for ShowShenronWishes after firing the pedestal prompt
local SUMMON_TRIES = 6           -- pedestal-prompt attempts before giving up on this server
local PEDESTAL_STAND = 8         -- stand this close to the pedestal to be in its prompt radius
-- auto-redeem promo codes on boot (net:InvokeServer("RedeemCode", code), dump:36689). FILL THESE IN.
local REDEEM_ON_BOOT = true
-- active codes cross-checked 2026-12-18 (robloxden/dexerto/beebom; trackers lag ~Dec 1-2, server rejects dead ones harmlessly)
local CODES = {
	"The2026Harvest", "404SpyVC", "600KLikesCapsules", "600KLIKES", "TRICKorZENI",
	"HaveABall", "NEXT_WEEK", "CodeBreaker", "550K", "2MILLION", "2MILFAVS",
	"HaveSomeExp", "ZENIUpdate", "500KLIKES", "L0LN0C0D3S", "800MIL??",
	"NewKeyboard", "4KSIGNUPS", "Sorry4Delay",
}
-- live code-hub pages to scrape at runtime (union of these + the seed list above are all TESTED via RedeemCode)
local CODE_PAGES = {
	"https://robloxden.com/game-codes/dragon-ball-rage",
	"https://www.dexerto.com/roblox/dragon-ball-rage-codes-3326342/",
	"https://beebom.com/dragon-ball-rage-codes/",
	"https://www.hermitgamer.com/dragon-ball-rage-codes/",
	"https://www.destructoid.com/dragon-ball-rage-codes/",
}
local CODES_FILE = "0A/codes_result.txt" -- full test log: which redeemed vs failed
local REDEEM_GAP = 0.5                   -- s between RedeemCode calls
local TP_CD = 0.2           -- min s between movement teleports
local HOP_COOLDOWN = 6      -- s between new-server hop attempts (stop the spam)
local DRAIN_COOLDOWN = 1300 -- s: don't re-hop to a server we already drained within this window (balls respawn ~1200s)
local HOP_WAIT = 8          -- s to wait after firing a hop (the server teleports us + autoload re-runs)

local SKIP_FILE = "0A/dragon_balls.txt" -- per-server list of ball guids already grabbed / dup'd (NEVER deleted)
local CHECK_FILE = "0A/dragon_checked.txt" -- jobId -> last time we scanned it with no gain

-- ---- autoload: survive teleports by re-running the HOSTED copy (HttpGet url,false busts Delta cache) ----
local HOSTED_URL = "https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/UmbraXDragon12.lua"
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
-- The game drives it as a CUSTOM HOLD prompt via prompt:InputHoldBegin()/InputHoldEnd() (dump:129088/129101). The hold
-- ring completes CLIENT-side, so we zero HoldDuration + open the radius + drop LOS, then complete the hold instantly.
local function findPrompt(m)
	local okP, pr = pcall(function()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ProximityPrompt") then return d end
		end
	end)
	if okP then return pr end
end
local function openPrompt(pr)
	if not pr then return end
	pcall(function()
		pr.Enabled = true
		pr.HoldDuration = 0
		pr.RequiresLineOfSight = false
		if (pr.MaxActivationDistance or 0) < 50 then pr.MaxActivationDistance = 50 end
	end)
end
-- instant collect: bypass the hold time entirely (begin -> tiny gap -> end with HoldDuration=0) + fireproximityprompt
local function instantCollect(pr)
	if not pr then return end
	openPrompt(pr)
	pcall(function() pr:InputHoldBegin() end)
	task.wait(0.05)
	pcall(function()
		if pr.InputHoldEnd then pr:InputHoldEnd() end
	end)
	pcall(function()
		if type(fireproximityprompt) == "function" then fireproximityprompt(pr) end
	end)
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

-- =================== WISH PHASE (Shenron) ===================
-- All-dump-confirmed flow:
--   Pedestal (tag "Pedestal", dump:145702) turn-in -> the SERVER spawns Shenron: it sets the client attribute
--   "Shenron" (13211/125878) and pushes ShowShenronWishes (136138). There is NO client "summon" remote, so the
--   summon is triggered the SAME proven way as a ball: fire the pedestal's ProximityPrompt (zero-hold instant).
--   Once wishOpen: net:FireServer("SelectWish", "ZenkaiBoost") (dump:136180, key 227550). Server RewardFunc bumps
--   Stats.ZenkaiBoost.Value (227660). Verify success from that value (server truth), not the UI.
local wishOpen = false
local wishLocked = false
pcall(function()
	net:BindEvents({
		["ShowShenronWishes"] = function() wishOpen = true end,
		["HideShenronWishes"] = function() wishOpen = false end,
	})
end)
local function zenkaiLevel()
	local out = -1
	pcall(function()
		local st = LP:FindFirstChild("Stats")
		local v = st and st:FindFirstChild("ZenkaiBoost")
		if v then out = tonumber(v.Value) or -1 end
	end)
	return out
end
-- can a ZenkaiBoost wish actually be granted right now? (dump: wish free below DragonBallZenkaiLimit, needs max
-- stats at/above it via RequestZenkaiBoostAsync, blocked at MaxZenkai). Returns ok, reason.
local function wishPossible()
	local z = zenkaiLevel()
	if z < 0 then return true end
	local dbLimit = (TRAIN and TRAIN.DragonBallZenkaiLimit) or 45
	local maxZ = (TRAIN and TRAIN.MaxZenkai) or 999
	if z >= maxZ then return false, "Already Max Zenkai (" .. z .. "/" .. maxZ .. ")" end
	if z < dbLimit then return true end
	local ok = false
	pcall(function() ok = (SU and SU:CanPlayerZenkai(LP, true)) == true end)
	if ok then return true end
	return false, "zenkai " .. z .. " >= DB limit " .. dbLimit .. " and stats not maxed"
end
local function findPedestal(hrp)
	local best, bestD, bestPos
	local function consider(m)
		if not (m and m.Parent) then return end
		local pos
		local c7 = m:FindFirstChild("7")
		if c7 then
			local pp = c7.PrimaryPart or c7:FindFirstChildOfClass("BasePart")
			if pp then pos = pp.Position end
		end
		if not pos then
			local okP
			okP, pos = pcall(function() return m:GetPivot().Position end)
			if not okP then pos = nil end
		end
		if pos then
			local d = (pos - hrp.Position).Magnitude
			if not bestD or d < bestD then best, bestD, bestPos = m, d, pos end
		end
	end
	pcall(function()
		for _, m in ipairs(CS:GetTagged("Pedestal")) do consider(m) end
	end)
	if not best then
		local map = workspace:FindFirstChild("Map")
		if map then
			for _, m in ipairs(map:GetDescendants()) do
				if m:IsA("Model") and m:FindFirstChild("7") and m:FindFirstChild("1") then consider(m) end
			end
		end
	end
	return best, bestD, bestPos
end
-- collect every ProximityPrompt under a model (the pedestal summon prompt + per-slot prompts, whichever exists)
local function allPrompts(m)
	local out = {}
	pcall(function()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ProximityPrompt") then out[#out + 1] = d end
		end
	end)
	return out
end
-- WIDE scan: every ProximityPrompt in the world within `radius` of `pos`, nearest first. The summon prompt is not
-- necessarily inside the tagged Pedestal model (could be a sibling / slot shrine), so we search the whole Map.
local function scanPrompts(pos, radius)
	local out = {}
	if not pos then return out end
	pcall(function()
		local map = workspace:FindFirstChild("Map")
		local roots = { map or workspace }
		if map and map ~= workspace then roots[2] = workspace end
		local seen = {}
		for _, root in ipairs(roots) do
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("ProximityPrompt") and not seen[d] then
					seen[d] = true
					local host = d.Parent
					local anchor
					if host then
						local bp = host:FindFirstChildOfClass("BasePart")
						if bp then anchor = bp.Position end
						if not anchor then
							local okP, pv = pcall(function() return host:GetPivot().Position end)
							if okP then anchor = pv end
						end
					end
					local dist = anchor and (anchor - pos).Magnitude or 99999
					if dist <= radius then
						out[#out + 1] = { pr = d, dist = dist, pos = anchor }
					end
				end
			end
		end
	end)
	table.sort(out, function(a, b) return a.dist < b.dist end)
	return out
end
local function promptPath(pr)
	local names = {}
	local n = pr
	for _ = 1, 5 do
		n = n and n.Parent
		if not n then break end
		table.insert(names, 1, n.Name)
	end
	return table.concat(names, "/")
end
-- a ProximityPrompt's real world anchor so we can stand IN range. The prompt's PARENT is usually an Attachment
-- (WorldPosition) or a BasePart; a ProximityPrompt has NO ".Attachment" member, so never index pr.Attachment.
local function anchorOf(pr)
	local a
	local host = pr.Parent
	if host then
		if host:IsA("Attachment") then
			local ok, w = pcall(function() return host.WorldPosition end)
			if ok then a = w end
		elseif host:IsA("BasePart") then
			a = host.Position
		else
			local bp = host:FindFirstChildOfClass("BasePart")
			if bp then a = bp.Position end
			if not a then
				local okP, pv = pcall(function() return host:GetPivot().Position end)
				if okP then a = pv end
			end
		end
	end
	return a
end
-- the REAL summon prompt (live recorder 2026-12-18): workspace.Map/Pedestal/Center/Attachment/ProximityPrompt,
-- ActionText "Interact", HoldDuration 0, MaxActivationDistance 12, key F. Triggering it sets Shenron=true + ShowShenronWishes.
local function findSummonPrompt()
	local map = workspace:FindFirstChild("Map")
	if not map then return nil end
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d:FindFirstAncestor("Pedestal") then
			return d, anchorOf(d)
		end
	end
end
-- returns true if the wish was GRANTED (server ZenkaiBoost.Value went up)
local function doWish(hrp)
	wishOpen = false
	local can, why = wishPossible()
	if not can then
		wishLocked = true
		print("WISH BLOCKED: " .. (why or "") .. " -> stopping auto-wish (keep the balls / wish another reward manually)")
		return false
	end
	local pr, a = findSummonPrompt()
	if not pr then
		print("have all 7 but no Pedestal summon prompt here -> hopping")
		return false
	end
	print(string.format("summon prompt: %s maxd=%s -> standing on it", promptPath(pr):sub(1, 50), tostring(pr.MaxActivationDistance)))
	-- stand inside its 12-stud radius, let the server see us there, then press the tap prompt
	for _ = 1, SUMMON_TRIES do
		if a then tpTo(hrp, a + Vector3.new(0, 1, 4)) end
		task.wait(0.4)
		instantCollect(pr)
		local deadline = os.clock() + (SUMMON_WAIT / SUMMON_TRIES)
		repeat
			if a then tpTo(hrp, a + Vector3.new(0, 1, 4)) end
			task.wait(0.15)
		until wishOpen or LP:GetAttribute("Shenron") or os.clock() >= deadline
		if wishOpen or LP:GetAttribute("Shenron") then break end
	end
	if not (wishOpen or LP:GetAttribute("Shenron")) then
		print("Pedestal summon prompt did not open the wish after " .. SUMMON_TRIES .. " tries -> hopping")
		return false
	end
	-- 2) WISH: fire SelectWish for ZenkaiBoost, verify via the server ZenkaiBoost value
	local before = zenkaiLevel()
	print("wish open -> SelectWish " .. WISH_KEY .. " (zenkai before=" .. before .. ")")
	for _ = 1, 3 do
		pcall(function() net:FireServer("SelectWish", WISH_KEY) end)
		local deadline = os.clock() + 4
		repeat task.wait(0.2) until (zenkaiLevel() > before) or os.clock() >= deadline
		if zenkaiLevel() > before then
			print(string.format("WISH GRANTED: ZenkaiBoost %d -> %d", before, zenkaiLevel()))
			wishOpen = false
			return true
		end
	end
	print("SelectWish sent but ZenkaiBoost value unchanged (max zenkai / blocked) -> canceling")
	pcall(function() net:FireServer("CancelShenron") end)
	wishOpen = false
	return false
end

-- =================== RUN ===================
print("=== UmbraXDragon v1 (cross-server dragon ball hunt) ===")
print("job=" .. tostring(game.JobId):sub(1, 8) .. " place=" .. tostring(game.PlaceId))
if not net then print("FATAL: no Network"); return "no net" end
if not DBU then print("WARN: no DragonBallUtils (owned read may fail)") end

-- scrape code-hub pages -> candidate tokens; then TEST every candidate via RedeemCode and log what failed (expired/claimed)
local function extractCodes(html)
	local out = {}
	if type(html) ~= "string" then return out end
	local txt = html:gsub("</?(li|tr|p|div|h[1-6]|td|th|code|strong|b|ul|table)[^>]*>", "\n")
	txt = txt:gsub("<br%s*/?>", "\n")
	txt = txt:gsub("<[^>]+>", " ")
	for line in txt:gmatch("[^\n]+") do
		-- "CODE : reward" / "CODE - reward" style rows
		local cand = line:match("^%s*([A-Za-z0-9_?!%-]{5,22})%s*[:%-%–=]")
		if cand and #cand >= 5 then out[#out + 1] = cand end
	end
	return out
end
local function gatherCodes()
	local seen, list = {}, {}
	local function push(c)
		if type(c) == "string" then
			local k = c:lower()
			if #c >= 5 and #c <= 22 and not seen[k] then
				seen[k] = true
				list[#list + 1] = c
			end
		end
	end
	for _, c in ipairs(CODES) do push(c) end
	for _, url in ipairs(CODE_PAGES) do
		local ok, body = pcall(function() return game:HttpGet(url, false) end)
		if ok and type(body) == "string" then
			local got = extractCodes(body)
			print("scrape " .. url:match("https?://([^/]+)") .. " -> " .. #got .. " candidates")
			for _, c in ipairs(got) do push(c) end
		else
			print("scrape FAILED (blocked/offline): " .. url:match("https?://([^/]+)"))
		end
	end
	return list
end
local function redeemAllCodes()
	if not REDEEM_ON_BOOT then return end
	local codes = gatherCodes()
	print("testing " .. #codes .. " candidate codes via RedeemCode...")
	local okList, failList = {}, {}
	for _, code in ipairs(codes) do
		local pok, res = pcall(function() return net:InvokeServer("RedeemCode", code) end)
		local good = pok and res ~= nil and res ~= false
		if good then
			okList[#okList + 1] = code .. " -> " .. tostring(res)
			print("REDEEMED: " .. code)
		else
			failList[#failList + 1] = code .. " -> " .. tostring(res)
			print("FAILED/EXPIRED: " .. code .. " (" .. tostring(res) .. ")")
		end
		task.wait(REDEEM_GAP)
	end
	local rpt = "=== DBR code test " .. os.date("!%Y-%m-%d %H:%M UTC") .. " ===\n"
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
	print(string.format("code test done: OK=%d FAIL=%d -> %s + clipboard", #okList, #failList, CODES_FILE))
end
redeemAllCodes()

local have = ownedDict()
print("owned: " .. ownedCount(have) .. "/7  [" .. ownedList(have) .. "]")
if allOwned(have) then
	if WISH_AFTER_FULL then
		print("already have all 7 -> going straight to Shenron")
	else
		print("already have all 7 - nothing to hunt")
		return "complete"
	end
end

local skipSet = skip[game.JobId] or {}
skip[game.JobId] = skipSet

local lastHop, lastLog = 0, 0

while LP.Character and LP.Character.Parent do
	local hrp = root()
	local now = os.clock()
	local wnow = os.time()
	if not hrp then
		task.wait(0.3)
	else
		have = ownedDict()
		if allOwned(have) then
			if not WISH_AFTER_FULL then
				print("ALL 7 DRAGON BALLS COLLECTED  [" .. ownedList(have) .. "] (wish off - stopping)")
				return "complete"
			end
			local granted = doWish(hrp)
			if wishLocked then
				return "wish locked (needs max stats)"
			end
			if granted then
				if not LOOP_AFTER_WISH then
					return "wish granted"
				end
				-- wish granted, balls consumed -> keep hunting the next set
				have = ownedDict()
				if not allOwned(have) then
					print("resuming hunt for the next set  [" .. ownedList(have) .. "]")
				end
			else
				-- couldn't summon/wish here -> mark this server so we hop and try one with a pedestal
				checked[game.JobId] = wnow
				saveChecked()
				task.wait(1)
			end
		end
		if now - lastLog >= 5 then
			lastLog = now
			print(string.format("have %d/7 [%s]  hunting on job %s", ownedCount(have), ownedList(have), tostring(game.JobId):sub(1, 8)))
		end

		local ball, dist, pos = findBall(hrp, have, skipSet)
		if ball then
			local pr = findPrompt(ball)
			local nm = ballStar(ball)
			local before = ownedCount(have)
			print(string.format("collecting ball %s%s dist=%d prompt=%s (instant)", tostring(ball.Name):sub(1, 10),
				(nm and (" star" .. nm) or " star?"), math.floor(dist or 0), pr and "YES" or "NONE"))
			local got = false
			for _ = 1, MAX_TRIES do
				perchOn(hrp, pos) -- stay inside the prompt radius
				if pr then
					instantCollect(pr)
				else
					-- no prompt on this model -> fall back to standing dead-center + fireproximityprompt-less touch
					tpTo(hrp, pos + Vector3.new(0, 1, 0))
				end
				task.wait(COLLECT_WAIT)
				have = ownedDict()
				if ownedCount(have) > before then
					got = true
					break
				end
			end
			if got then
				skipSet[ball.Name] = true
				saveSkip()
				print(string.format("GOT a star -> now %d/7 [%s]", ownedCount(have), ownedList(have)))
			else
				-- count never moved. Distinguish HONESTLY (no false "already own"):
				local starKnown = nm and have[nm] and have[nm] >= 1
				skipSet[ball.Name] = true
				saveSkip()
				if starKnown then
					print("dup ball (server says you already own star " .. tostring(nm) .. ") -> skipping")
				else
					print("prompt did NOT collect after " .. MAX_TRIES .. " instant tries -> skipping (prompt rejected)")
				end
			end
		else
			-- no wanted ball on this server -> hop to a fresh one
			if now - lastHop >= HOP_COOLDOWN then
				lastHop = now
				if #otherServers(game.PlaceId) == 0 then
					requestServerList()
					task.wait(1.2)
				end
				checked[game.JobId] = wnow
				saveChecked()
				local jid, count = pickFreshServer(game.PlaceId)
				if jid then
					print(string.format("no collectable ball here -> TeleportToServer job %s (%d listed)", tostring(jid):sub(1, 8), count or 0))
					hopToServer(game.PlaceId, jid)
					task.wait(HOP_WAIT) -- autoload re-runs on the new instance
				else
					print("no fresh server listed - worldHopping for any new instance")
					worldHop(game.PlaceId)
					task.wait(HOP_WAIT)
				end
			end
		end

		task.wait(0.05)
	end
end
return "done"
