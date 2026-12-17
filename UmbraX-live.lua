--[[
	UmbraX - interface v1.8
	Shell + Diagnostic (others' shots -> UILogs/file N.txt).

	Ultra instinct arms the dodge: instant perpendicular hops at closing
	blasts, plus kept clearance from beam lines. A hop lands its whole distance
	inside one frame and nothing gates the next one, so back-to-back shots are
	all answered. Every hop needs proof of a real threat first (closing motion,
	or a beam whose axis is lined up with a player who just charged, trusted
	only by the exact attribute name the capture learned), so scenery, auras
	and transformations never move us. Hops never shorten to stay inside a
	circle: past the armed spot the scoring only prefers the side that walks
	back, so he jinks around where he was instead of being dragged off.
	The Diagnostic captures protocol data (speed, colour, angle, perpendicular
	miss distance, remotes) so tuning rests on measurements instead of guesses.
]]

-- ============================================================================
-- AUTOLOAD KNOB (edit ONE line, then forget it): put the GitHub RAW link to this exact file here.
-- When set, UmbraX reloads itself on every server hop/rejoin by queueing
--   loadstring(game:HttpGet(URL))()
-- so it needs NO file on your phone and NO autoexec folder. Host UmbraX.lua in a repo, hit its Raw
-- button, paste that URL below. Leave "" to disable.
--   UMBRA_SCRIPT_URL = "https://raw.githubusercontent.com/YOURNAME/YOURREPO/main/UmbraX.lua"
UMBRA_SCRIPT_URL = UMBRA_SCRIPT_URL or "https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/UmbraX-live.lua"
-- ============================================================================

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

-- ============================================================================
-- AUTO REJOIN (PLACEHOLDER until the script URL is restored). Queues the loadstring fetch on every
-- teleport/rejoin, so the next server re-runs it on its own. Put the real raw URL in UMBRA_SCRIPT_URL
-- near the top of this file when the repo is back; until then it is a no-op placeholder.
local KeepInfYield = true
local TeleportCheck = false
local queueteleport_func = queueteleport or queue_on_teleport
	or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
	or (codex and codex.queue_on_teleport) or (delta and delta.queue_on_teleport)
-- boot bookkeeping + SINGLE-INSTANCE BURST GUARD. queue_on_teleport is CUMULATIVE: every toggle re-queues
-- a payload, so dozens/hundreds of identical payloads pile up and ALL fire in one landing VM. The bottom
-- dedupe watchdog only culls AFTER each copy has beeped, waited on load, and built its GUI - those
-- concurrent heavy boots spike memory and CRASH the game. So claim the slot HERE, synchronously, before
-- any heavy work: while an instance is building (or built <2s ago) in this VM, every extra boot in the
-- same burst returns instantly and silently. A genuine manual re-exec is seconds later and is still
-- handled by the bottom watchdog (bumps __umbraSeq -> older instance quits), so this never blocks replace.
do
	local g = (type(getgenv) == "function") and getgenv() or _G
	local now = os.clock()
	local claimAge = now - (g.__umbraClaimAt or -999)
	-- 30s = stale-claim safety valve so an instance that errored mid-boot can never wedge re-execs forever
	if g.__umbraBuilding == true and claimAge <= 30 then
		return
	end
	if g.__umbraSeq ~= nil and claimAge < 2 then
		return
	end
	g.__umbraClaimAt = now
	g.__umbraBuilding = true
	g.__umbraBootAt = now
	g.__umbraBootPlace = game.PlaceId
	-- a fresh boot means the user wants the tool running again: clear any "closed" cancel flag/epoch left
	-- in this VM by a previous panel close (or a stray re-exec), so hop-to-hop autoload works normally again
	g.__umbraClosed = nil
	g.__umbraClosedAt = nil
end
local UMBRA_RAW = "https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/UmbraX-live.lua"
-- transient resume markers, one self-destructing flat file per feature: armed ONLY when a hop is
-- actually pending, deleted on the boot that confirms the feature's worker came back running
UMBRA_RESUME_TRAIN = UMBRA_RESUME_TRAIN or "UmbraX_at.txt"
UMBRA_RESUME_CHARGE = UMBRA_RESUME_CHARGE or "UmbraX_ac.txt"
UMBRA_RESUME_ZENKAI = UMBRA_RESUME_ZENKAI or "UmbraX_az.txt"
-- The teleport re-exec does NOT reliably inherit getgenv or the disk file on this executor, so the
-- feature state is carried INSIDE the queued payload string itself. Every queue call overwrites
-- getgenv.__umbraAutoTrainWanted / __umbraAutoChargeWanted; a single deferred load reads the final
-- values after all queued payloads have run, so the newest state wins and we never double-build.
local function umbraBuildPayload()
	-- reads the GLOBAL Fight at CALL time (runtime), so it carries every toggle's last state across the
	-- hop. Each becomes a getgenv flag the landing server reads to resume - the exact same autoload path
	-- autoTrain/charge/zenkai already use, now applied to ALL buttons.
	local f = (type(Fight) == "table") and Fight or {}
	local function b(v)
		return v and "true" or "false"
	end
	-- EPOCH GATE: every payload carries the time it was built (__umbraBootAtGen); a close stamps
	-- (__umbraClosedAt). A loader on the landing server loads ONLY if no close is at-or-newer than
	-- the newest boot intent. This survives queue ordering (boot payload runs before the cancel) and
	-- stale in-flight payloads, because it compares times instead of a bare flag.
	local builtAt = math.floor(os.time())
	return table.concat({
		"getgenv().__umbraBootAtGen = " .. tostring(builtAt),
		-- a fresh boot means "run it": clear any stale close intent so an old __umbraClosedAt (e.g. a
		-- world-change that did NOT wipe getgenv) can never falsely print "hop after close skipped". Only a
		-- close payload queued AFTER this (a real X close) re-stamps __umbraClosedAt and blocks the reload.
		"getgenv().__umbraClosedAt = nil",
		"getgenv().__umbraClosed = nil",
		"getgenv().__umbraAutoTrainWanted = " .. b(f.autoTrainOn),
		"getgenv().__umbraAutoChargeWanted = " .. b(f.rechargeOn),
		"getgenv().__umbraAutoZenkaiWanted = " .. b(f.autoZenkaiOn),
		"getgenv().__umbraBlastWanted = " .. b(f.blastOn),
		"getgenv().__umbraPartyWanted = " .. b(f.partySpamOn),
		"getgenv().__umbraFormWanted = " .. b(f.trainFormOn),
		"getgenv().__umbraUltraWanted = " .. b(f.wantUltra),
		"getgenv().__umbraAvoidWanted = " .. b(f.wantAvoid),
		"if not getgenv().__umbraLoadPending then",
		"  getgenv().__umbraLoadPending = true",
		"  local dl = (task and task.delay) or spawn or task.spawn",
		"  dl(0.4, function()",
		"    local c, b2 = getgenv().__umbraClosedAt, getgenv().__umbraBootAtGen",
		"    if not (c and b2 and c >= b2) then",
		"      pcall(function() loadstring(game:HttpGet('" .. UMBRA_RAW .. "', false))() end)",
		"    else",
		"      print('[UmbraX] hop after close skipped (not reloading)')",
		"    end",
		"  end)",
		"end",
	}, "\n")
end
function UmbraQueueResume(state)
	if not queueteleport_func then
		return
	end
	local charge = (Fight and Fight.rechargeOn) and true or false
	pcall(function()
		queueteleport_func(umbraBuildPayload())
		print("[UmbraX] autoload payload re-queued (all toggles carried)")
	end)
end
local function umbraArmRejoin(lp)
	if not queueteleport_func then
		return
	end
	-- queue at boot with the CURRENT (restored) state, then re-arm on every teleport
	pcall(function()
		queueteleport_func(umbraBuildPayload())
		print("[UmbraX] autoload payload queued at boot")
	end)
	if not lp then
		return
	end
	pcall(function()
		UMBRA_REJOIN_CONN = lp.OnTeleport:Connect(function(_State)
			if KeepInfYield and (not TeleportCheck) then
				TeleportCheck = true
				pcall(function()
					queueteleport_func(umbraBuildPayload())
					-- a teleport is happening: arm the transient marker for each feature that is on, so
					-- the landing server resumes it (UmbraArmResume is defined later; it exists by now)
					if Fight and Fight.autoTrainOn and type(UmbraArmResume) == "function" then
						UmbraArmResume()
					end
					if Fight and Fight.rechargeOn and type(UmbraArmResume) == "function" then
						UmbraArmResume(UMBRA_RESUME_CHARGE)
					end
					if Fight and Fight.autoZenkaiOn and type(UmbraArmResume) == "function" then
						UmbraArmResume(UMBRA_RESUME_ZENKAI)
					end
					print("[UmbraX] autoload payload re-queued on OnTeleport")
				end)
			end
		end)
	end)
end
if queueteleport_func then
	if Players.LocalPlayer then
		umbraArmRejoin(Players.LocalPlayer)
	else
		Players.PlayerAdded:Connect(umbraArmRejoin)
	end
	print("[UmbraX] auto-rejoin ready (boot-queued, settings-driven)")
else
	print("[UmbraX] auto-rejoin: no queue_on_teleport on this executor")
end
-- PANEL CLOSED = AUTOLOAD CANCELLED. The payload queued at boot is still waiting for the next hop,
-- and getgenv dies on a hop, so a plain flag here would never reach the landing server. The cancel
-- must itself ride the queue and run BEFORE the deferred loader reads its flags: it disables every
-- wanted-state flag and sets __umbraClosed, which the loader checks before loading anything.
function UmbraQueueClose()
	if not queueteleport_func then
		return
	end
	pcall(function()
		queueteleport_func(table.concat({
			"getgenv().__umbraAutoTrainWanted = false",
			"getgenv().__umbraAutoChargeWanted = false",
			"getgenv().__umbraClosedAt = " .. tostring(math.floor(os.time())),
			"getgenv().__umbraClosed = true",
		}, "\n"))
		print("[UmbraX] autoload payload queued CLOSE (next hop will not reload)")
	end)
end
-- ============================================================================

-- Loading splash --------------------------------------------------------
-- The first exec (and any queue_on_teleport re-run) spends real seconds waiting for game:IsLoaded,
-- the local player and the character before anything is usable. So we paint a full-screen splash
-- IMMEDIATELY, before those waits, and drive a 0->100 bar from it while the rest of the chunk boots.
-- Deliberately self-contained (raw Instance.new, no dependency on new()/tw()/T which are defined
-- later) because it has to exist before the game has loaded. Every step is pcall-guarded: the splash
-- must never be the thing that breaks the tool, and it force-dismisses after a safety timeout.
local Splash = {
	target = 0,
	pct = 0,
	cap = 90,
	done = false,
	started = os.clock(),
	root = nil,
	gui = nil,
	alpha = 0,         -- fade-in progress (0 hidden -> 1 shown)
	gt = false,        -- GroupTransparency supported (probed at mount)
	label = "loading...",
	parts = {},      -- starfield dots (frame + motion state)
	fadeNodes = {},  -- everything to fade out on exit
	fade = nil,
	tipI = 0,
	tipT = 0,
}

local SPL_ACCENT = Color3.fromRGB(126, 104, 255)
local SPL_ACCENT2 = Color3.fromRGB(96, 200, 255)
local SPL_HOT = Color3.fromRGB(255, 92, 170)
local T_TEXT = Color3.fromRGB(238, 238, 244)
-- a longer reveal so the animation is actually seen (was a ~1ms flash on a warm client)
local SPL_MIN_SECS = 1.3
local SPL_TIPS = {
	"summoning the shadow...",
	"reading every remote...",
	"learning what hurts...",
	"arming the reflex...",
	"calibrating the dodge...",
	"entering the void...",
}

-- loader background: downloaded once into Delta's workspace and shown via getcustomasset (an
-- ImageLabel cannot reliably render a Roblox asset/decal id, but a local custom asset can)
local SPL_BG_URL = "https://files.catbox.moe/cwwlkm.png"
local SPL_BG_FILE = "umbrax_splash_bg.png"

-- raw prop setter: Splash runs before the shared new()/tw() helpers exist, so it must be self-contained
local function spl(class, props, parent)
	local obj = Instance.new(class)
	if props then
		for k, v in pairs(props) do
			pcall(function()
				obj[k] = v
			end)
		end
	end
	if parent then
		obj.Parent = parent
	end
	return obj
end

local function splashLabel(props, parent)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamMedium
	l.TextColor3 = Color3.fromRGB(238, 238, 244)
	l.TextSize = 14
	l.Text = ""
	l.TextWrapped = false
	for k, v in pairs(props) do
		pcall(function()
			l[k] = v
		end)
	end
	l.Parent = parent
	return l
end

-- fade helper: GroupTransparency fades the whole splash without touching each element's own look
function Splash.applyAlpha(t)
	if t < 0 then
		t = 0
	elseif t > 1 then
		t = 1
	end
	Splash._alpha = t
	-- fade every element by its OWN transparency (GroupTransparency is unreliable on executors):
	-- each entry has a designed target D; hidden (t=1) => 1, shown (t=0) => D
	pcall(function()
		for _, e in ipairs(Splash.anim or {}) do
			if e.n and e.n.Parent then
				e.n[e.k] = e.D + t * (1 - e.D)
			end
		end
	end)
end

function Splash.mount()
	if Splash.root then
		return
	end
	pcall(function()
		local gui = spl("ScreenGui", {
			Name = "UmbraX_Splash",
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			DisplayOrder = 9999,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		})
		pcall(function()
			gui.Parent = CoreGui
		end)
		if not gui.Parent then
			local pl = Players.LocalPlayer
			local pg = pl and pl:FindFirstChild("PlayerGui")
			gui.Parent = pg or game:GetService("CoreGui")
		end

		local root = spl("Frame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.fromRGB(3, 3, 7),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
		}, gui)
		Splash.gui = gui
		Splash.root = root
		-- fade support is probed, never assumed (older executors lack GroupTransparency)
		Splash.gt = pcall(function()
			root.GroupTransparency = 1
		end)

		-- background image: download Luiz's PNG once into Delta's workspace, render via getcustomasset
		local bgSrc = nil
		pcall(function()
			if getcustomasset and game and game.HttpGet then
				if not (isfile and isfile(SPL_BG_FILE)) then
					writefile(SPL_BG_FILE, game:HttpGet(SPL_BG_URL))
				end
				bgSrc = getcustomasset(SPL_BG_FILE)
			end
		end)
		Splash.bg = spl("ImageLabel", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			Image = bgSrc or "rbxassetid://74176109623064",
			ScaleType = Enum.ScaleType.Crop,
			BorderSizePixel = 0,
			ZIndex = 0,
		}, root)

		-- faint dark scrim so the text stays readable over the art
		spl("Frame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			ZIndex = 1,
		}, root)

		-- centered title (static gradient, no sweeping gimmicks)
		Splash.title = splashLabel({
			Text = "UMBRA X",
			Font = Enum.Font.GothamBold,
			TextSize = 34,
			TextColor3 = Color3.fromRGB(240, 240, 248),
			Size = UDim2.new(0, 340, 0, 44),
			Position = UDim2.new(0.5, -170, 0.5, -66),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, root)
		local tg = spl("UIGradient", { Rotation = 30 }, Splash.title)
		pcall(function()
			tg.Color = ColorSequence.new(SPL_ACCENT, SPL_ACCENT2)
		end)

		-- ONE clean progress bar: subtle track + accent fill, centered
		local track = spl("Frame", {
			Size = UDim2.new(0, 300, 0, 6),
			Position = UDim2.new(0.5, -150, 0.5, 6),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.86,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, root)
		spl("UICorner", { CornerRadius = UDim.new(0, 4) }, track)
		local fill = spl("Frame", {
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundColor3 = SPL_ACCENT,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, track)
		spl("UICorner", { CornerRadius = UDim.new(0, 4) }, fill)
		local fg = spl("UIGradient", { Rotation = 90 }, fill)
		pcall(function()
			fg.Color = ColorSequence.new(SPL_ACCENT, SPL_ACCENT2)
		end)
		Splash.fill = fill
		Splash.trackW = track

		-- status + percent on one line below the bar (never overlaps)
		Splash.statusLabel = splashLabel({
			Text = "loading...",
			Font = Enum.Font.Gotham,
			TextSize = 13,
			TextColor3 = Color3.fromRGB(184, 184, 200),
			Size = UDim2.new(0, 320, 0, 18),
			Position = UDim2.new(0.5, -160, 0.5, 22),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, root)

		-- register every visible element for the transparency fade (record its designed transparency)
		Splash.anim = {}
		for _, d in ipairs(root:GetDescendants()) do
			local kind = nil
			if d:IsA("ImageLabel") then
				kind = "ImageTransparency"
			elseif d:IsA("TextLabel") then
				kind = "TextTransparency"
			elseif d:IsA("Frame") then
				kind = "BackgroundTransparency"
			end
			if kind then
				table.insert(Splash.anim, { n = d, k = kind, D = d[kind] })
			end
		end

		-- realistic rising dust: small, faint, slow, with a gentle horizontal sway. Created AFTER the
		-- fade-registration so it is not in Splash.anim; its visibility is driven by Splash.alpha in tick.
		local dust = spl("Frame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, root)
		Splash.dust = {}
		for i = 1, 26 do
			local sz = 2 + (i % 2)
			local x = math.random()
			local y = math.random()
			local dot = spl("Frame", {
				Size = UDim2.fromOffset(sz, sz),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(x, 0, y, 0),
				BackgroundColor3 = Color3.fromRGB(220, 220, 235),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ZIndex = 2,
			}, dust)
			spl("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
			Splash.dust[i] = {
				f = dot, x = x, y = y,
				sp = 0.012 + math.random() * 0.03,
				sw = 0.4 + math.random() * 0.8,
				tw = 0.6 + math.random() * 1.4,
				ph = math.random() * 6.283,
				baseT = 0.72 + math.random() * 0.18,
			}
		end

		-- ambient loop while loading (create ONCE per exec - the splash can be rebuilt,
		-- and a second Sound would stack the loop on top of the first)
		pcall(function()
			local SS = game:GetService("SoundService")
			local existing = SS:FindFirstChild("UmbraXAmb")
			if existing and existing.Parent then
				Splash.amb = existing
				existing:Play()
			else
				local a = Instance.new("Sound")
				a.Name = "UmbraXAmb"
				a.SoundId = "rbxassetid://91117284777728"
				a.Looped = true
				a.Volume = 0.25
				a.Parent = SS
				a:Play()
				Splash.amb = a
			end
		end)

		Splash.alpha = 0
		Splash.applyAlpha(1)
	end)
end

-- smooth follower: eases the visible bar toward Splash.target every frame, drives the fade in/out,
-- and force-dismisses past a safety timeout.
function Splash.tick()
	if not Splash.root or not Splash.root.Parent then
		if Splash.tickConn then
			pcall(function()
				Splash.tickConn:Disconnect()
			end)
			Splash.tickConn = nil
		end
		return
	end
	local now = os.clock()
	local delta = now - (Splash.lastTick or now)
	if delta < 0 then
		delta = 0
	end
	Splash.lastTick = now

	-- fade in (ALWAYS, independent of done - a fast load must still reveal, not stay transparent)
	if (Splash.alpha or 0) < 1 then
		Splash.alpha = math.min(1, (Splash.alpha or 0) + delta / 0.22)
		Splash.applyAlpha(1 - Splash.alpha)
	end

	-- rising dust (faint; visibility scales with the fade-in alpha, plus a slow twinkle + sway)
	if Splash.dust then
		pcall(function()
			local vis = Splash.alpha or 0
			for _, d in ipairs(Splash.dust) do
				d.y = d.y - d.sp * delta
				if d.y < -0.02 then
					d.y = 1.02
					d.x = math.random()
				end
				local sway = math.sin(now * d.sw + d.ph) * 0.012
				d.f.Position = UDim2.new(d.x + sway, 0, d.y, 0)
				local base = d.baseT + 0.12 * math.sin(now * d.tw + d.ph)
				d.f.BackgroundTransparency = 1 - vis * (1 - base)
			end
		end)
	end

	-- progress
	local goal = Splash.done and 100 or Splash.target
	local rate = delta * 3.2
	if rate > 1 then
		rate = 1
	end
	Splash.pct = Splash.pct + (goal - Splash.pct) * rate
	if goal > Splash.pct and goal - Splash.pct < 0.4 then
		Splash.pct = goal
	end
	pcall(function()
		Splash.fill.Size = UDim2.new(Splash.pct / 100, 0, 1, 0)
		Splash.statusLabel.Text = (Splash.label or "loading...") .. "  " .. tostring(math.floor(Splash.pct + 0.5)) .. "%"
	end)

	-- fade out, then destroy (only once it is fully shown, full, and held)
	if Splash.done then
		local shown = (Splash.alpha or 0) >= 1
		local held = (now - Splash.started) >= SPL_MIN_SECS
		if not (shown and held and Splash.pct >= 99) then
			return
		end
		-- chime on EVERY load (owner wants to hear it): gated only per-splash, not per-session. The old
		-- getgenv __umbraDinged flag suppressed it across manual re-execs in the same Delta session.
		if not Splash.chimed then
			Splash.chimed = true
			pcall(function()
				local SS = game:GetService("SoundService")
				local old = SS:FindFirstChild("UmbraXDing")
				if old then
					old:Destroy()
				end
				local c = Instance.new("Sound")
				c.Name = "UmbraXDing"
				c.SoundId = "rbxassetid://4462044869"
				c.Volume = 1
				c.Parent = SS
				c:Play()
				task.delay(2, function()
					pcall(function()
						c:Destroy()
					end)
				end)
			end)
		end
		Splash.fade = (Splash.fade or 0) + delta / 0.4
		Splash.applyAlpha(Splash.fade)
		if Splash.fade >= 1 then
			local conn, gui = Splash.tickConn, Splash.gui
			pcall(function()
				if conn then
					conn:Disconnect()
				end
			end)
			Splash.tickConn = nil
			pcall(function()
				if Splash.amb then
					Splash.amb:Stop()
					Splash.amb:Destroy()
					Splash.amb = nil
				end
			end)
			pcall(function()
				if gui then
					gui:Destroy()
				end
			end)
			Splash.root = nil
			Splash.gui = nil
		end
		return
	end

	if Splash.pct < Splash.cap then
		if now - Splash.started > 6 and Splash.target < 8 then
			Splash.target = math.min(Splash.target + 0.02, 8)
		end
	end
	if now - Splash.started > 30 then
		Splash.finish()
	end
end

function Splash.step(pct, label)
	if not Splash.root then
		return
	end
	if pct > Splash.target then
		Splash.target = math.min(pct, 100)
		if pct < 100 and pct > Splash.cap then
			Splash.cap = pct
		end
	end
	if label then
		Splash.label = label
	end
end

function Splash.finish()
	if Splash.done then
		return
	end
	Splash.done = true
	Splash.target = 100
	Splash.fade = nil
end

function Splash.arm()
	Splash.mount()
	if not Splash.tickConn then
		Splash.tickConn = RunService.Heartbeat:Connect(Splash.tick)
	end
end

Splash.arm()

-- When this chunk is re-run by queue_on_teleport after a hop/rejoin it starts executing BEFORE the
-- game has finished loading, so Players.LocalPlayer and every workspace/ReplicatedStorage child can
-- still be nil. Block until the game is loaded and the local player exists before any top-level setup
-- below touches an instance - otherwise the very first scan or hook errors out on a nil and the panel
-- never builds. Bounded so a pathological load can't hang the chunk forever.
do
	local deadline = os.clock() + 40
	Splash.step(6, "waiting for the game to load...")
	pcall(function()
		while not game:IsLoaded() and os.clock() < deadline do
			Splash.step(6, "loading the world...")
			task.wait(0.2)
		end
	end)
	Splash.step(12, "locating you...")
	-- LocalPlayer can lag IsLoaded by a beat after a rejoin; poll for it, but never spin forever if this
	-- client never resolves it (fall through and let the first real access fail loudly instead of hanging).
	while Players.LocalPlayer == nil and os.clock() < deadline do
		task.wait(0.2)
	end
end
local LocalPlayer = Players.LocalPlayer
Splash.step(16, LocalPlayer and ("welcome, " .. tostring(LocalPlayer.Name)) or "ready")
task.wait(0.03)

local HAS_GROUP_TRANSPARENCY = pcall(function()
	local probe = Instance.new("Frame")
	probe.GroupTransparency = 0.5
	probe:Destroy()
end)

-- palette ---------------------------------------------------------------
local T = {
	bg = Color3.fromRGB(10, 10, 12),
	panel = Color3.fromRGB(17, 17, 20),
	panelHi = Color3.fromRGB(25, 25, 30),
	stroke = Color3.fromRGB(40, 40, 46),
	text = Color3.fromRGB(240, 240, 245),
	sub = Color3.fromRGB(132, 132, 142),
	ghost = Color3.fromRGB(72, 72, 80),
	white = Color3.fromRGB(236, 236, 242),
	black = Color3.fromRGB(10, 10, 12),
	-- theme slots (kept in sync by UMBRA_THEME.set; base values equal the build literals so the live
	-- value-substitution repaint matches them)
	surface = Color3.fromRGB(14, 14, 17),
	chrome = Color3.fromRGB(17, 17, 21),
	rail = Color3.fromRGB(9, 9, 12),
	tabActive = Color3.fromRGB(25, 25, 32),
	button = Color3.fromRGB(28, 28, 33),
	track = Color3.fromRGB(24, 24, 29),
	accent = Color3.fromRGB(126, 104, 255),
	gradTop = Color3.fromRGB(139, 123, 255),
	gradBot = Color3.fromRGB(91, 200, 255),
}

local FONT = Enum.Font.Gotham
local FONT_MED = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

-- ============================================================================
-- THEME ENGINE. A preset is a COORDINATED palette, not one flat color: the window/handle/rail/cards take
-- the hue's dark shades, button fills a mid shade, the tab accent + title gradient its bright form, and
-- TEXT + the switch stay neutral so nothing looks garish. Switching = a live value-substitution repaint of
-- the built window (no rebuild, no re-arming of any worker), persisted via settings.txt. Slot order MUST
-- match UMBRA_THEME.base (which equals the literals the panel is built with): surface, chrome, rail,
-- panel, panelHi, tabActive, stroke, button, accent, gradTop, gradBot, ghost, bg.
UMBRA_THEME = {
	current = 1,
	reg = {}, -- {obj, role} pairs pushed by new() at creation, so a theme change recolors them directly
	window = nil, -- main panel ScreenGui, set by the build
	themes = {
		{ name = "Umbra Purple", c = {
			{14,14,17},{17,17,21},{9,9,12},{17,17,20},{25,25,30},{25,25,32},{40,40,46},{28,28,33},
			{126,104,255},{139,123,255},{91,200,255},{72,72,80},{10,10,12},{24,24,29} } },
		{ name = "Crimson", c = {
			{48,18,26},{58,22,32},{44,16,24},{84,28,44},{108,36,56},{150,40,72},{160,70,92},{120,38,60},
			{244,80,104},{255,120,134},{255,70,128},{170,90,110},{34,13,19},{70,24,38} } },
		{ name = "Cyan", c = {
			{20,36,52},{26,46,66},{18,32,48},{30,58,84},{40,76,108},{46,104,150},{70,120,160},{46,82,116},
			{84,214,255},{136,236,255},{84,164,255},{90,140,170},{16,28,42},{26,52,74} } },
		{ name = "Emerald", c = {
			{20,44,36},{26,54,44},{18,38,30},{30,70,54},{42,90,68},{40,120,84},{70,130,100},{44,94,68},
			{84,236,156},{142,255,192},{84,255,214},{90,150,120},{16,34,26},{26,64,48} } },
		{ name = "Solar", c = {
			{48,36,18},{60,44,22},{44,32,16},{84,62,28},{110,80,38},{150,104,40},{160,120,60},{120,84,36},
			{255,186,78},{255,216,128},{255,156,66},{170,130,68},{34,26,14},{86,64,28} } },
	},
}
function UMBRA_THEME.nameOf(idx)
	local t = UMBRA_THEME.themes[idx]
	return t and t.name or "Umbra Purple"
end
local function umbraKey(c)
	return math.floor(c.R * 255 + 0.5) * 65536 + math.floor(c.G * 255 + 0.5) * 256 + math.floor(c.B * 255 + 0.5)
end
local function umbraRGB(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end
function UMBRA_THEME.set(idx)
	idx = math.floor(tonumber(idx) or 1)
	if idx < 1 then idx = 1 end
	if idx > #UMBRA_THEME.themes then idx = #UMBRA_THEME.themes end
	local fromP = UMBRA_THEME.themes[UMBRA_THEME.current]
	local toP = UMBRA_THEME.themes[idx]
	if not fromP or not toP then
		return idx
	end
	-- map: each FROM-preset slot color -> the same slot's TO-preset color (all distinct within a palette,
	-- so an on-screen color maps to exactly one target).
	local map = {}
	for i = 1, #toP.c do
		local fc, tc = fromP.c[i], toP.c[i]
		if fc and tc then
			map[umbraKey(umbraRGB(fc))] = umbraRGB(tc)
		end
	end
	-- align T FIRST so the role-based repaint below reads the new shades (text/sub/white stay constant)
	pcall(function()
		local c = toP.c
		T.surface = umbraRGB(c[1])
		T.chrome = umbraRGB(c[2])
		T.rail = umbraRGB(c[3])
		T.panel = umbraRGB(c[4])
		T.panelHi = umbraRGB(c[5])
		T.tabActive = umbraRGB(c[6])
		T.stroke = umbraRGB(c[7])
		T.button = umbraRGB(c[8])
		T.accent = umbraRGB(c[9])
		T.track = umbraRGB(c[14])
		T.gradTop = umbraRGB(c[10])
		T.gradBot = umbraRGB(c[11])
		T.ghost = umbraRGB(c[12])
		T.bg = umbraRGB(c[13])
		T.black = umbraRGB(c[13])
	end)
	-- repaint: (1) the creation registry, forced by ROLE (deterministic, no GetDescendants ordering, and a
	-- per-element pcall so one odd child can never abort the rest), then (2) a value-match pass over the
	-- window for anything untagged (the switch tracks, gradients). The old single-pcall walk aborted mid
	-- loop, which is why the window/rail painted but the deeper row cards never did.
	if UMBRA_THEME.reg then
		for _, e in ipairs(UMBRA_THEME.reg) do
			local obj = e[1]
			local col = T[e[2]]
			if obj and col then
				pcall(function()
					if obj.Parent then
						if obj:IsA("UIStroke") then
							obj.Color = col
						else
							obj.BackgroundColor3 = col
						end
					end
				end)
			end
		end
	end
	if UMBRA_THEME.window then
		for _, d in ipairs(UMBRA_THEME.window:GetDescendants()) do
			pcall(function()
				if d:GetAttribute("theme") then
					return
				end
				if d:IsA("GuiObject") then
					local m = map[umbraKey(d.BackgroundColor3)]
					if m then d.BackgroundColor3 = m end
				elseif d:IsA("UIStroke") then
					local m = map[umbraKey(d.Color)]
					if m then d.Color = m end
				elseif d:IsA("UIGradient") and d.Color then
					local ks = d.Color.Keypoints
					if ks and ks[1] and ks[#ks] then
						local m1 = map[umbraKey(ks[1].Color)]
						local m2 = map[umbraKey(ks[#ks].Color)]
						if m1 or m2 then
							d.Color = ColorSequence.new({
								ColorSequenceKeypoint.new(ks[1].Time, m1 or ks[1].Color),
								ColorSequenceKeypoint.new(ks[#ks].Time, m2 or ks[#ks].Color),
							})
						end
					end
				end
			end)
		end
	end
	-- deterministic re-skin of the tab rail + the title wordmark gradient
	if UMBRA_THEME.titleGrad then
		pcall(function()
			UMBRA_THEME.titleGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, T.gradTop),
				ColorSequenceKeypoint.new(1, T.gradBot),
			})
		end)
	end
	if UMBRA_THEME.restyle then
		pcall(UMBRA_THEME.restyle)
	end
	UMBRA_THEME.current = idx
	Fight.themeIdx = idx
	pcall(UmbraSave)
	return idx
end
local MONO = Enum.Font.Code

-- tuning ---------------------------------------------------------------
local FAST_SPEED = 48       -- studs/s: anything faster is a mover
local OWN_SPAWN_RADIUS = 6  -- studs: parts born this close to you are your own shots
local LOG_CAP = 2000000
local TARGET_NAME = "123lorenzzinho456"  -- fires the shots we want to explain
local TARGET_TRAIL = 60                  -- timeline lines dumped before each shot

-- helpers --------------------------------------------------------------
local WARN_SET = {}
local WARNINGS = {}

local function noteWarning(text)
	if not WARN_SET[text] then
		WARN_SET[text] = true
		WARNINGS[#WARNINGS + 1] = text
	end
end

local function new(class, props, parent, themeRole)
	local obj = Instance.new(class)
	if props then
		for key, value in pairs(props) do
			local ok = pcall(function()
				obj[key] = value
			end)
			if not ok then
				noteWarning(class .. "." .. tostring(key))
			end
		end
	end
	if parent then
		obj.Parent = parent
	end
	-- themeRole tags an element so a theme change recolors it DETERMINISTICALLY (by role, not by guessing
	-- from its current color). Without this, the value-match repaint can miss elements whose exact color
	-- drifted (hover, transparency), which is why the row cards stayed black.
	if themeRole then
		pcall(function()
			obj:SetAttribute("theme", themeRole)
		end)
		if UMBRA_THEME and UMBRA_THEME.reg then
			UMBRA_THEME.reg[#UMBRA_THEME.reg + 1] = { obj, themeRole }
		end
	end
	return obj
end

local function tw(obj, time, props, style, dir)
	local ok, result = pcall(function()
		local info = TweenInfo.new(time, style or Enum.EasingStyle.Quart, dir or Enum.EasingDirection.Out)
		local tweenObj = TweenService:Create(obj, info, props)
		tweenObj:Play()
		return tweenObj
	end)
	if not ok then
		noteWarning("tween on " .. tostring(obj.ClassName))
		return nil
	end
	return result
end

local function hover(btn, onProps, offProps)
	btn.MouseEnter:Connect(function()
		tw(btn, 0.12, onProps)
	end)
	btn.MouseLeave:Connect(function()
		tw(btn, 0.12, offProps)
	end)
end

-- taps fire on press as well as on click, so a swallowed click event
-- can never leave a button dead
-- set by attachDrag when a press actually moved the window, so the same surface can be draggable and
-- tappable without a drag ever counting as a click (weak keys: surfaces are Instances)
local SURF_DRAGGED = setmetatable({}, { __mode = "k" })

-- Global pointer-move tracker. A GuiScrollingFrame swallows the child button's InputChanged during a
-- scroll, so the per-button 11px guard never sees the finger move and a scroll fires the button. The
-- UIS sees EVERY touch regardless of GUI, so we flag the input object itself as dragged and onTap checks
-- that flag on release. Keyed by the Input instance (unique per touch), weak so it is collected.
local TOUCH_START = setmetatable({}, { __mode = "k" })
local DRAGGED_INPUT = setmetatable({}, { __mode = "k" })
-- summary of the last physical touch that ENDED: onTap consults it as a veto (a touch that was a
-- scroll/drag or a long hold can never count as a tap), never as the thing that arms a tap
UMBRA_LAST_TOUCH = nil
-- While auto-blast runs, the game injects synthetic mobile touches from our dispatcher taps. UMBRA_BLASTING
-- makes the global tracker IGNORE those so real taps on toggles/close are never mis-read as drags/scrolls.
UMBRA_BLASTING = false
-- registry of "repaint this switch from its live flag" closures. Every toggle row adds one; at boot-end
-- (after UmbraLoad + marker/genv resume + worker re-arms) we run them ALL, so the switches always show the
-- true restored state even if the panel painted before a late resume set a flag.
UMBRA_SYNC = {}
pcall(function()
	UIS.InputBegan:Connect(function(input)
		if UMBRA_BLASTING then
			return
		end
		local ut = input.UserInputType
		if ut == Enum.UserInputType.Touch or ut == Enum.UserInputType.MouseButton1 then
			TOUCH_START[input] = { X = input.Position.X, Y = input.Position.Y, t = os.clock() }
			DRAGGED_INPUT[input] = nil
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if UMBRA_BLASTING then
			return
		end
		local ut = input.UserInputType
		if ut ~= Enum.UserInputType.Touch and ut ~= Enum.UserInputType.MouseMovement then
			return
		end
		local st = TOUCH_START[input]
		if st then
			local dx, dy = input.Position.X - st.X, input.Position.Y - st.Y
			if (dx * dx + dy * dy) > 121 then
				DRAGGED_INPUT[input] = true
			end
		end
	end)
	UIS.InputEnded:Connect(function(input)
		local ut = input.UserInputType
		if ut ~= Enum.UserInputType.Touch and ut ~= Enum.UserInputType.MouseButton1 then
			TOUCH_START[input] = nil
			return
		end
		local st = TOUCH_START[input]
		if st and not UMBRA_BLASTING then
			local now = os.clock()
			UMBRA_LAST_TOUCH = {
				moved = DRAGGED_INPUT[input] == true,
				hold = now - (st.t or now),
				at = now,
			}
		end
		TOUCH_START[input] = nil
	end)
end)

local function onTap(btn, fn, maxHold, silent, noVeto)
	-- a row reacts to a TAP, never to the start of a scroll: the action waits for the release, and a
	-- finger that moved more than 11 px, stayed down longer than maxHold, or dragged the window is a
	-- drag, not a click. One shared debounce lets whichever pair this device reports fire once.
	-- noVeto: skip ONLY the cross-device global-touch veto, so a button stays live even while the
	-- auto-blast loop is hammering the global touch tracker. The per-button press/travel guards below
	-- still run, so a real scroll on the button is still rejected.
	local downAt, downPos, lastAt = nil, nil, -1e9
	local holdLimit = maxHold or 0.7
	local function fire(x, y)
		local now = os.clock()
		if now - lastAt < 0.3 then
			return
		end
		if SURF_DRAGGED[btn] then
			downAt, downPos = nil, nil
			return
		end
		-- SAFETY VETO (scroll/drag): if no press of our own was recorded, consult the global touch
		-- tracker - when the physical touch that just ended was a drag (> 11 px) or a long hold, this
		-- release is a scroll/drag ending over a button, never a tap. Purely a veto: if the tracker
		-- has no data the old click path still works exactly as before.
		if not noVeto and not UMBRA_BLASTING and not downAt then
			local lt = UMBRA_LAST_TOUCH
			if lt and (now - (lt.at or 0)) < 0.35 and (lt.moved or (lt.hold or 0) > holdLimit) then
				return
			end
		end
		if downAt then
			if now - downAt > holdLimit then
				downAt, downPos = nil, nil
				return
			end
			if x ~= nil and y ~= nil and downPos then
				local dx, dy = x - downPos.X, y - downPos.Y
				if (dx * dx + dy * dy) > 121 then
					downAt, downPos = nil, nil
					return
				end
			end
		end
		lastAt = now
		downAt, downPos = nil, nil
		if SfxGlobal and SfxGlobal.on and not silent then
			SfxGlobal.play("boop")
		end
		fn()
	end
	local function isPointer(input)
		local ut = input and input.UserInputType
		return ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.Touch
	end
	local pending = 0
	local function armPress(x, y)
		downAt = os.clock()
		lastAt = -1e9
		downPos = x and { X = x, Y = y } or nil
		SURF_DRAGGED[btn] = nil
		pending = pending + 1
	end
	pcall(function()
		btn.InputBegan:Connect(function(input)
			if not isPointer(input) then
				return
			end
			local p = input.Position
			armPress(p and p.X or 0, p and p.Y or 0)
		end)
		btn.InputChanged:Connect(function(input)
			local ut = input and input.UserInputType
			if ut ~= Enum.UserInputType.Touch and ut ~= Enum.UserInputType.MouseMovement then
				return
			end
			local p = input.Position
			if downPos and p then
				local dx, dy = p.X - downPos.X, p.Y - downPos.Y
				if (dx * dx + dy * dy) > 121 then
					pending = pending + 1
				end
			end
		end)
		btn.InputEnded:Connect(function(input)
			if not isPointer(input) then
				return
			end
			-- this finger moved (a scroll or drag) - never treat it as a click
			if DRAGGED_INPUT[input] then
				downAt, downPos = nil, nil
				pending = pending + 1
				return
			end
			pending = pending + 1
			local p = input.Position
			fire(p and p.X or 0, p and p.Y or 0)
		end)
		btn.MouseButton1Down:Connect(function(x, y)
			armPress(x, y)
		end)
		btn.MouseButton1Up:Connect(function(x, y)
			pending = pending + 1
			fire(x, y)
		end)
		btn.MouseButton1Click:Connect(function()
			pending = pending + 1
			fire(nil, nil)
		end)
	end)
end

-- Mobile-first, poison-immune tap REMOVED (v19.8): its single `pressInput` identity check let a synthetic
-- blast touch clobber the real finger's press, so the real InputEnded failed `input ~= pressInput` and the
-- tap was dropped. close + auto-blast now use the SAME onTap as every other toggle row; UMBRA_BLASTING
-- disables the global veto while blasting, and onTap overwrites downAt (no identity gate) so a stray
-- synthetic press can't wedge a real tap.

local function trunc(s, n)
	s = tostring(s)
	if #s > n then
		return s:sub(1, n - 3) .. "..."
	end
	return s
end

local function fmtVec(v)
	if not v then
		return "(?)"
	end
	return string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z)
end

local function fmtColor(c)
	if not c then
		return "?"
	end
	return string.format("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function count(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

local function getHRP()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		hrp = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	end
	return hrp
end

-- mounting: gethui first (executor layer that receives input), then
-- PlayerGui (touch-safe), then CoreGui -------------------------------------
local function mountGui(gui)
	local candidates = {}
	if type(gethui) == "function" then
		candidates[#candidates + 1] = function()
			return gethui()
		end
	end
	candidates[#candidates + 1] = function()
		return LocalPlayer and LocalPlayer:WaitForChild("PlayerGui", 5)
	end
	candidates[#candidates + 1] = function()
		return CoreGui
	end
	for _, get in ipairs(candidates) do
		local okGet, container = pcall(get)
		if okGet and container then
			local okSet = pcall(function()
				gui.Parent = container
			end)
			if okSet and gui.Parent then
				return true
			end
		end
	end
	return false
end

-- drag: TextButton surface over the handle (mouse + touch), delta-based so
-- the window never shifts when the drag starts (no anchor conversion)
local function attachDrag(win, surface)
	local dragging = false
	local activeInput = nil
	local lastPos = Vector2.new(0, 0)

	-- Unlimited drag: the panel can be moved anywhere. The ONLY guard is a rescue - if it gets thrown WAY
	-- off-screen (more than a full window beyond any edge) it snaps back to centre, so it can never be lost.
	local function clampToScreen()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local vp, sz, abs = cam.ViewportSize, win.AbsoluteSize, win.AbsolutePosition
		local offRight = abs.X - vp.X
		local offBottom = abs.Y - vp.Y
		local offLeft = -abs.X - sz.X
		local offTop = -abs.Y - sz.Y
		if offRight > sz.X or offBottom > sz.Y or offLeft > sz.X or offTop > sz.Y then
			win.Position = UDim2.new(0.5, 0, 0.5, 0)
		end
	end

	-- follow exactly ONE pointer. A second finger that lands mid-drag is ignored, so the window can
	-- never receive two conflicting deltas and jitter. Mouse is handled separately because its movement
	-- arrives as a different input object (MouseMovement) than the button press (MouseButton1).
	surface.InputBegan:Connect(function(input)
		local ut = input.UserInputType
		if ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch then
			return
		end
		if dragging then
			return
		end
		clampToScreen()
		dragging = true
		activeInput = input
		SURF_DRAGGED[surface] = nil
		lastPos = Vector2.new(input.Position.X, input.Position.Y)
	end)

	UIS.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local ut = input.UserInputType
		if ut == Enum.UserInputType.MouseMovement then
			if not (activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1) then
				return
			end
		elseif ut == Enum.UserInputType.Touch then
			if input ~= activeInput then
				return
			end
		else
			return
		end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local dx = pos.X - lastPos.X
		local dy = pos.Y - lastPos.Y
		lastPos = pos
		if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then
			return
		end
		local abs = win.AbsolutePosition
		win.Position = win.Position + UDim2.fromOffset(dx, dy)
		SURF_DRAGGED[surface] = true
		clampToScreen()
	end)

	UIS.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		local isMouse = activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1
		if input == activeInput or (isMouse and input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = false
			activeInput = nil
			clampToScreen()
		end
	end)

	-- rotating the phone can strand the panel outside the new frame
	pcall(function()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(clampToScreen)
		end
	end)
end

-- window factory ---------------------------------------------------------
-- Sound -------------------------------------------------------------------
-- A Roblox client cannot synthesise audio, so the only honest way to add sfx is to TEST which
-- built-in assets this client actually has and use the first that loads. Nothing is assumed: if none
-- load, Sfx stays silent and the log says so. Volume is deliberately low - these are boops, not alarms.
-- Click sound: Luiz's chosen asset (rbxassetid://17582213219). Used for button TAPS only (onTap ->
-- Sfx.play). The sliders use their own direct InputBegan/Changed path and never call onTap, so they
-- stay silent by construction. Sfx.probe() is kept as a fallback but no longer overrides this id.
local Sfx = { on = true, id = "rbxassetid://17582213219", pool = {}, n = 0 }
SfxGlobal = Sfx

local SFX_CANDIDATES = {
	"rbxasset://sounds/ui_button_click.wav",
	"rbxasset://sounds/navigatingmenus/Selectedt.wav",
	"rbxasset://sounds/FlipBookMedium.wav",
	"rbxasset://sounds/successtrack.wav",
	"rbxasset://sounds/Tap.wav",
	"rbxasset://sounds/buttonselection.wav",
}

function Sfx.probe()
	if Sfx.id then
		return true  -- Luiz set a fixed click asset; do not probe/overwrite it
	end
	local SoundService = game:GetService("SoundService")
	for _, id in ipairs(SFX_CANDIDATES) do
		local ok, loaded = pcall(function()
			local s = Instance.new("Sound")
			s.Name = "UmbraXProbe"
			s.SoundId = id
			s.Volume = 0.05
			s.Parent = SoundService
			s:Play()
			task.wait(0.35)
			local was = s.IsLoaded
			s:Stop()
			s:Destroy()
			return was
		end)
		if ok and loaded then
			Sfx.id = id
			return true
		end
	end
	return false
end

function Sfx.play(kind)
	if not Sfx.on or not Sfx.id then
		return
	end
	local vol, pitch = 0.22, 1
	if kind == "boop" then
		pitch = 0.95
	elseif kind == "tick" then
		pitch = 1.35
		vol = 0.16
	elseif kind == "whoosh" then
		pitch = 0.7
		vol = 0.18
	end
	pcall(function()
		local s = Instance.new("Sound")
		s.Name = "UmbraX" .. tostring(Sfx.n)
		Sfx.n = Sfx.n + 1
		s.SoundId = Sfx.id
		s.Volume = vol
		s.PlaybackSpeed = pitch
		s.Parent = game:GetService("SoundService")
		s:Play()
		s.Ended:Once(function()
			pcall(function()
				s:Destroy()
			end)
		end)
		task.delay(1.5, function()
			pcall(function()
				if s.Parent then
					s:Stop()
					s:Destroy()
				end
			end)
		end)
	end)
end

-- Relaunch across servers ---------------------------------------------------
-- Delta-only reality: the client cannot keep this script alive through a place change on its own.
-- Two doors are PROBED AND REPORTED on every exec, never assumed:
--   1) queue_on_teleport (the standard UNC global, referenced by its BARE NAME). If it exists and is
--      not temporarily disabled, we queue the script's OWN text - this is the only door a running
--      script can open by itself, so it is the primary mechanism. It can be nil, so it is never assumed.
--   2) Delta's autoexec folder is NOT reachable from inside: writefile is sandboxed to
--      Delta/workspace/ and traversal ("../") is blocked, so we cannot place a file in Delta/autoexec.
--      We still write a sandboxed copy he can move by hand in a file manager for fresh-join loading.
-- Settings persistence is the fallback that always works: one manual exec restores every knob.
local Relaunch = { installed = false, fn = nil, srcLen = 0 }

-- DELTA AUTOEXEC: THE SANDBOX TRUTH. writefile only reaches Delta/workspace/... and executors block
-- "../" traversal, so this script can NEVER drop a file into Delta/autoexec/ where the app actually
-- loads startup scripts. Writing "autoexec/UmbraX.lua" lands in the sandboxed workspace copy that
-- Delta does not scan - useful only as a file he can move by hand in a file manager, never as an
-- in-script autoload door. The ONLY programmatic reload is queue_on_teleport (see teleportQueueFn).
-- dir list kept so a manual move has a known target and the sandbox copy is still written.
local AUTOEXEC_DIRS = {
	"autoexec",
	"autoexec/",
	"workspace/autoexec",
	"autoexecute",
}

-- The loader Delta runs from autoexecute. It cannot assume the working directory survived the
-- teleport, so it searches candidate paths (including getworkspace-derived ones) and retries for 25 s
-- while the character and remotes come in. Only then does it run the script.
local LOADER = table.concat({
	"local names = { 'UmbraX.lua', 'UltraInstinct.lua', 'workspace/UmbraX.lua', 'workspace/UltraInstinct.lua',",
	"  'autoexec/UmbraX.lua', 'autoexec/UltraInstinct.lua' }",
	"local ok0, w = pcall(getworkspace)",
	"if ok0 and type(w) == 'string' then",
	"  names[#names + 1] = w .. '/UmbraX.lua'",
	"  names[#names + 1] = w .. '/UltraInstinct.lua'",
	"end",
	"local function grab()",
	"  for i = 1, #names do",
	"    local ok, src = pcall(readfile, names[i])",
	"    if ok and type(src) == 'string' and #src > 500 then return src end",
	"  end",
	"end",
	"pcall(function() local a = game:GetService('Players') "
	.. "repeat task.wait() until game:IsLoaded() and a.LocalPlayer end)",
	"task.wait(1)",
	"local lp = game:GetService('Players').LocalPlayer",
	"for _ = 1, 40 do if lp and lp.Character then break end task.wait(0.5) end",
	"local src = grab()",
	"for _ = 1, 25 do",
	"  if src then break end",
	"  task.wait(1)",
	"  src = grab()",
	"end",
	"if src then",
	"  local loader = loadstring or load",
	"  local f = loader and loader(src)",
	"  if f then",
	"    pcall(function() writefile('UmbraX/hop_proof.txt', tostring(os.time())) end)",
	"    pcall(f)",
	"  end",
	"end",
}, "\n")

-- The teleport queue is Delta's standard UNC global, referenced by its BARE NAME. It lives in the
-- executor environment, not literally in _G, so `_G["queue_on_teleport"]` can be nil while the bare
-- identifier resolves to a function - that false negative is the only reason a past build wrongly
-- declared auto-reload impossible. Do not use syn.queue_on_teleport (a Synapse-only namespace).
local function teleportQueueFn()
	local ok, fn = pcall(function()
		return queue_on_teleport
	end)
	if ok and type(fn) == "function" then
		return fn, "queue_on_teleport"
	end
	for _, n in ipairs({ "queueonteleport", "queueteleport" }) do
		local o2, f2 = pcall(function()
			return _G[n]
		end)
		if o2 and type(f2) == "function" then
			return f2, n
		end
	end
	return nil
end

function Relaunch.autoExec()
	local tried, wrote = {}, nil
	for _, dir in ipairs(AUTOEXEC_DIRS) do
		pcall(function()
			if makefolder then
				makefolder(dir)
			end
		end)
		-- this copy lands inside the workspace sandbox; it does NOT autoload, but writing it gives
		-- him a real file to move into Delta/autoexec by hand if he wants fresh-join loading.
		local okA = pcall(writefile, dir .. "/UmbraX.lua", LOADER)
		local okB = pcall(writefile, dir .. "/UmbraXAutoExecute.lua", LOADER)
		tried[#tried + 1] = dir .. "=" .. tostring(okA or okB)
		if okA or okB then
			local exists = true
			pcall(function()
				if isfile then
					exists = isfile(dir .. "/UmbraX.lua") and true or false
				end
			end)
			if exists then
				wrote = dir
				break
			end
		end
	end
	-- honest wording: this is a sandboxed copy, never proof that Delta will run it
	Fight.bootStatus = wrote and ("workspace copy only: " .. wrote)
		or "no writable copy dir"
	print(string.format("[UmbraX] AUTOEXEC sandbox copy only (writefile can't reach Delta/autoexec) - %s - tried %s",
		tostring(Fight.bootStatus), table.concat(tried, " "):sub(1, 90)))
	return wrote
end

function Relaunch.report()
	-- if UmbraX_hop.lua left a pending hop, then THIS run is the proof: the script came back on its own
	pcall(function()
		local ok, pending = pcall(readfile, "UmbraX/hop_pending.txt")
		if ok and type(pending) == "string" and #pending > 0 then
			local t0 = tonumber(pending:match("^(%d+)")) or 0
			local age = os.time() - t0
			writefile("UmbraX/hop_proof.txt", string.format("%d autoload by main script age=%d",
				os.time(), age))
			Fight.bootStatus = string.format("autoload WORKED (came back in %ds)", age)
			print(string.format("[UmbraX] AUTOLOAD confirmed - hop was %ds ago", age))
		end
	end)
	local found = {}
	local qFn, qName = teleportQueueFn()
	-- report it the way the resolver actually sees it: bare-name hit is what counts, _G can lie
	found[#found + 1] = "queue_on_teleport=" .. tostring(qFn ~= nil)
	if qFn and qName ~= "queue_on_teleport" then
		found[#found + 1] = qName .. "=true(via _G)"
	end
	-- URL MODE (the reliable one): if a GitHub raw link is set, queue a tiny FILELESS fetcher so a hop
	-- reloads the whole tool from the web with no file on the phone and no autoexec folder. The fetched
	-- script re-arms this on every load, so it chains across unlimited hops. This is exactly the shape
	-- that worked in the old test - queue the CODE, not a readfile - just here the code is an HttpGet.
	local url = (DODGE and DODGE.scriptUrl) or UMBRA_SCRIPT_URL or ""
	if url ~= "" and url:sub(1, 4) == "http" and qFn then
		Relaunch.fn = qName
		Relaunch.mode = "url"
		local payload = string.format(
			"repeat task.wait() until game:IsLoaded() "
			.. "local c,b=getgenv().__umbraClosedAt,getgenv().__umbraBootAtGen "
			.. "if not (c and b and c>=b) then "
			.. "local p=game:GetService('Players') repeat task.wait() until p.LocalPlayer "
			.. "local c2,s=pcall(function() return game:HttpGet(%q, false) end) "
			.. "if c2 and type(s)=='string' and #s>500 then local f=(loadstring or load)(s) if f then pcall(f) end end end",
			url)
		local ok = pcall(qFn, payload)
		Relaunch.installed = ok
		Fight.bootStatus = ok and ("hop autoload armed (GitHub fetch)") or "GitHub queue call failed"
		print(string.format("[UmbraX] RELAUNCH url-mode via %s (%s)", qName, ok and "ok" or "call failed"))
		pcall(function()
			writefile("UmbraX/boot.txt", string.format(
				"UmbraX autoload = GitHub fetch\nqueue_on_teleport=%s\nurl=%s\nqueued=%s\n",
				tostring(qFn ~= nil), url, tostring(ok)))
		end)
		return ok
	end
	-- RESOLVE the real on-disk path instead of assuming one name: report must read exactly the file the
	-- loader would re-run, and if nothing reads, that is the true reason a hop cannot reload - not a
	-- missing switch. Tries the override, the renamed file, the original name, and the workspace/autoexec
	-- copies, first one that reads like a real script wins.
	local candidates = {}
	if UMBRA_RELAUNCH_FILE then
		candidates[#candidates + 1] = UMBRA_RELAUNCH_FILE
	end
	candidates[#candidates + 1] = "UmbraX.lua"
	candidates[#candidates + 1] = "UltraInstinct.lua"
	candidates[#candidates + 1] = "workspace/UmbraX.lua"
	candidates[#candidates + 1] = "workspace/UltraInstinct.lua"
	candidates[#candidates + 1] = "autoexec/UmbraX.lua"
	local relaunchFile, src, srcOk = nil, nil, false
	if type(readfile) == "function" then
		for _, name in ipairs(candidates) do
			local ok, txt = pcall(readfile, name)
			if ok and type(txt) == "string" and #txt > 1000 then
				relaunchFile, src, srcOk = name, txt, true
				break
			end
		end
	end
	Relaunch.srcOnDisk = srcOk
	Relaunch.srcFile = relaunchFile
	Relaunch.srcLen = srcOk and #src or 0
	print(string.format("[UmbraX] RELAUNCH " .. table.concat(found, " ")
		.. " - on-disk=%s file=%s len=%d", tostring(srcOk), tostring(relaunchFile), Relaunch.srcLen))
	local wrote = Relaunch.autoExec()
	-- the log he can actually open: everything above, written next to the script
	pcall(function()
		writefile("UmbraX/boot.txt", string.format(
			"UmbraX boot %s\nqueues: %s\non-disk=%s file=%s len=%d\nworkspace-copy=%s\nnote=%s\n",
			tostring(os.date and os.date("%H:%M:%S") or ""), table.concat(found, " "),
			tostring(srcOk), tostring(relaunchFile), Relaunch.srcLen, tostring(wrote),
			srcOk and "script is readable, hop reload will work"
			or "SCRIPT NOT ON THIS DEVICE - save UmbraX.lua into Delta/autoexec for autoload"))
	end)
	if qFn then
		Relaunch.fn = qName
		local payload
		if srcOk then
			-- we can read our own source: queue the most faithful thing - re-read and run the file
			if Relaunch.srcLen > 300000 then
				payload = string.format(
					"local a=game:GetService('Players') repeat task.wait() until game:IsLoaded() "
					.. "and a.LocalPlayer local s=readfile(%q) local f=(loadstring or load)(s) if f then pcall(f) end",
					relaunchFile)
			else
				payload = "local a=game:GetService('Players') repeat task.wait() until game:IsLoaded() "
					.. "and a.LocalPlayer " .. src
			end
			Fight.bootStatus = "hop reload armed (file found on device)"
		else
			-- source is not on disk (he execs pasted text on his phone): queue the bootstrap loader as a
			-- fallback, but be honest - the loader also cannot read a file that is not there, so a hop
			-- only reloads once he saves UmbraX.lua into Delta/autoexec.
			payload = LOADER
			Fight.bootStatus = "queue armed, but script NOT on device - save UmbraX.lua to Delta/autoexec"
		end
		local ok = pcall(qFn, payload)
		Relaunch.installed = ok
		print(string.format("[UmbraX] RELAUNCH queued via %s payload=%d chars (%s)%s", qName,
			#payload, ok and "ok" or "call failed",
			srcOk and "" or " (fallback: loader, source not on disk)"))
		return ok
	end
	Fight.bootStatus = "no in-script reload: script "
		.. (srcOk and "found" or "NOT on device") .. " + queue_on_teleport "
		.. (qFn and "ok" or "unavailable")
	print("[UmbraX] RELAUNCH queue_on_teleport unavailable (nil or disabled this build) AND the script is "
		.. (srcOk and "" or "not on disk ")
		.. "- Delta's real autoexec is outside the writefile sandbox, so only a MANUAL copy of "
		.. "UmbraX.lua into Delta/autoexec (via ZArchiver) will load on join and server hop.")
	return false
end

-- Settings continuity. Delta will not re-run us after a hop, so the next best thing is that ONE exec
-- restores everything exactly: toggles, avoid distance, every knob he has touched. Saved on a 10 s
-- cadence only when something actually changed, and applied before the panel is built so the switches
-- are drawn in the state they are in - never a drawn-on, off-in-fact knob.
-- Panel button icons: each glyph is its OWN tiny PNG. A sprite sheet's ImageRect crop is ignored by some
-- executors (it showed all 8 symbols in every button), so per-file images are the only thing that reliably
-- renders ONE icon per button. Fetched into Delta's workspace and shown via getcustomasset - the same proven
-- path as the splash background. Only the names actually used are fetched, and each is cached by isfile so
-- the download happens once per device. Any file that fails just leaves that row text-only - never breaks.
local ICONS_BASE = "https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/assets/icons3/"
local ICON_NAMES = { "aura", "bolt", "shield", "orb", "noplayer", "swords", "umbra", "umbra2", "combat", "farm", "troll", "gear" }
local Icons = {}
pcall(function()
	if getcustomasset and game and game.HttpGet then
		for _, nm in ipairs(ICON_NAMES) do
			local file = "umbrax_icon4_" .. nm .. ".png"
			local ok = pcall(function()
				if not (isfile and isfile(file)) then
					writefile(file, game:HttpGet(ICONS_BASE .. nm .. ".png"))
				end
				Icons[nm] = getcustomasset(file)
			end)
			if not ok then
				Icons[nm] = nil
			end
		end
	end
end)
local function addRowIcon(row, name)
	local asset = Icons[name]
	if not asset then
		return
	end
	-- make room: nudge the left-aligned title/sub text clear of the icon
	for _, ch in ipairs(row:GetChildren()) do
		if ch:IsA("TextLabel") and ch.Position.X.Scale == 0
			and (ch.Position.X.Offset == 10 or ch.Position.X.Offset == 12) then
			ch.Position = UDim2.new(0, 32, 0, ch.Position.Y.Offset)
		end
	end
	new("ImageLabel", {
		Size = UDim2.fromOffset(20, 20),
		Position = UDim2.new(0, 8, 0, 7),
		BackgroundTransparency = 1,
		Image = asset,
		ImageColor3 = Color3.fromRGB(255, 255, 255),
		ScaleType = Enum.ScaleType.Fit,
	}, row)
end

-- Chunk-level tab system: a left rail of icon tabs that fade the tagged rows in/out. Kept OUTSIDE the
-- panel build function so it doesn't add to that function's local count (Luau 200-local limit).
-- Tab fade: animate ONLY the row card background, text, image and stroke. Never a label/icon's own
-- BackgroundTransparency (they are meant to stay transparent - making them opaque showed gray boxes).
local function tabHidden(row)
	row.BackgroundTransparency = 1
	for _, d in ipairs(row:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			d.TextTransparency = 1
		end
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			d.ImageTransparency = 1
		end
		if d:IsA("UIStroke") then
			d.Transparency = 1
		end
	end
end
local function tabFade(row, a, t)
	t = t or 0.16
	tw(row, t, { BackgroundTransparency = a })
	for _, d in ipairs(row:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			tw(d, t, { TextTransparency = a })
		end
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			tw(d, t, { ImageTransparency = a })
		end
		if d:IsA("UIStroke") then
			tw(d, t, { Transparency = a })
		end
	end
end
local function makeTabbed(frame, body, tabs)
	local RAILW = 98
	local rail = new("Frame", {
		Name = "TabRail",
		Size = UDim2.new(0, RAILW, 1, -36),
		Position = UDim2.new(0, 0, 0, 36),
		BackgroundColor3 = T.rail,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
	}, frame, "rail")
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, rail)
	-- rail/body divider: a child of the WINDOW (not the rail), so the rail's UICorner can't clip its ends
	-- and the tab buttons can't break it. Spans handle-bottom to the window bottom = one continuous line.
	local divider = new("Frame", {
		Name = "RailDivider",
		Size = UDim2.new(0, 1, 1, -32),
		Position = UDim2.new(0, RAILW - 1, 0, 32),
		BackgroundColor3 = T.stroke,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 10,
	}, frame, "stroke")
	if body then
		body.Position = UDim2.new(0, RAILW, 0, 32)
		body.Size = UDim2.new(1, -RAILW, 1, -36)
	end
	local btns = {}
	local accents = {}
	local labels = {}
	local rows = {}
	local current = nil
	local function styleBtn(nm, on)
		local b = btns[nm]
		if not b then
			return
		end
		b.BackgroundColor3 = on and T.tabActive or T.rail
		b.BackgroundTransparency = on and 0 or 1
		if accents[nm] then
			accents[nm].BackgroundColor3 = T.accent
			accents[nm].BackgroundTransparency = on and 0 or 1
		end
		if labels[nm] then
			labels[nm].TextColor3 = T.text
		end
	end
	-- SLIDE by moving the whole ScrollingFrame ("Scroll"), NOT the individual rows: the rows live under a
	-- UIListLayout, which re-writes their Position every layout tick, so a per-row Position tween is snapped
	-- back (that's why it was only fading). The Scroll frame itself is a plain child of body, so its Position
	-- tween holds. body has ClipsDescendants, so the block reads as sliding in from the left / out to the right.
	local SLIDE = 300
	local slideTok = 0
	local cont = body and body:FindFirstChild("Scroll") or nil
	local basePos = cont and cont.Position
	local function applyTab(name, instant)
		-- re-clicking the tab you're already on does nothing (his: "it wont work if i click on the tab i am
		-- already at"); instant = first build still lays the rows out.
		if current == name and not instant then
			return
		end
		-- the theme dropdown lives on the window (not in the tab layout), so it must be dismissed when the
		-- user leaves the Settings tab, or it floats over whatever tab they switch to
		if UMBRA_THEME.closeMenu then
			pcall(UMBRA_THEME.closeMenu)
		end
		local prev = current
		current = name
		for nm in pairs(btns) do
			styleBtn(nm, nm == name)
		end
		if instant or not prev or not cont then
			for _, r in ipairs(rows) do
				r.row.Visible = (r.tab == name)
			end
			return
		end
		slideTok = slideTok + 1
		local myTok = slideTok
		-- phase 1: slide the current block OUT to the right + fade
		pcall(function()
			tw(cont, 0.14, { Position = basePos + UDim2.fromOffset(SLIDE, 0) })
			for _, r in ipairs(rows) do
				if r.tab == prev and r.row.Visible then
					tabFade(r.row, 1, 0.14)
				end
			end
		end)
		-- phase 2: swap which tab is visible in ONE frame (both tabs never share the layout = no flicker),
		-- then snap the block to the LEFT edge (hidden) and slide it back to rest + fade IN, synced.
		task.delay(0.14, function()
			if myTok ~= slideTok then
				return
			end
			for _, r in ipairs(rows) do
				r.row.Visible = (r.tab == name)
				if r.row.Visible then
					tabHidden(r.row)
				end
			end
			pcall(function()
				cont.Position = basePos + UDim2.fromOffset(-SLIDE, 0)
				tw(cont, 0.18, { Position = basePos })
				for _, r in ipairs(rows) do
					if r.tab == name then
						tabFade(r.row, 0, 0.18)
					end
				end
			end)
		end)
	end
	for i, t in ipairs(tabs) do
		local b = new("TextButton", {
			Size = UDim2.new(1, -8, 0, 42),
			Position = UDim2.new(0, 4, 0, 8 + (i - 1) * 46),
			BackgroundColor3 = T.rail,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 3,
		}, rail)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
		local accent = new("Frame", {
			Size = UDim2.new(0, 3, 1, -14),
			Position = UDim2.new(0, 0, 0, 7),
			BackgroundColor3 = T.accent,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, b)
		new("UICorner", { CornerRadius = UDim.new(0, 2) }, accent)
		local ic = new("ImageLabel", {
			Size = UDim2.fromOffset(18, 18),
			Position = UDim2.new(0, 11, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Image = Icons[t.icon] or "",
			ImageColor3 = Color3.fromRGB(255, 255, 255),
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 4,
		}, b)
		local lbl = new("TextLabel", {
			Size = UDim2.new(1, -36, 1, 0),
			Position = UDim2.new(0, 34, 0, 0),
			BackgroundTransparency = 1,
			Text = t.label,
			Font = FONT_MED,
			TextSize = 12,
			TextColor3 = T.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		}, b)
		btns[t.name] = b
		accents[t.name] = accent
		labels[t.name] = lbl
		onTap(b, function()
			applyTab(t.name)
		end, nil, true)
	end
	local api = {}
	function api.tag(row, tab)
		rows[#rows + 1] = { row = row, tab = tab }
	end
	function api.show(name, instant)
		applyTab(name, instant)
	end
	-- deterministic re-skin of the rail from the live theme (T.*), so a theme change NEVER depends on a
	-- fragile exact-color match reaching these elements.
	function api.restyle()
		rail.BackgroundColor3 = T.rail
		for nm in pairs(btns) do
			styleBtn(nm, nm == current)
		end
	end
	-- tab-rail collapse toggle: lives in the handle bar (child of Handle, so setMin hides it with the
	-- whole header). Slides the rail off the left edge and reclaims its width for the body.
	local collapsed = false
	local handle = frame:FindFirstChild("Handle") or frame
	local tabToggle = new("TextButton", {
		Name = "TabToggle",
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.new(0, 6, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = T.button,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 3,
	}, handle, "button")
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, tabToggle)
	-- drawn 3-line hamburger icon (Gotham has no U+2630 glyph - the text version showed a hollow box)
	for i, dy in ipairs({ -4, 0, 4 }) do
		new("Frame", {
			Size = UDim2.new(0, 12, 0, 2),
			Position = UDim2.new(0.5, 0, 0.5, dy),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = T.text,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, tabToggle)
	end
	hover(tabToggle, { BackgroundTransparency = 0, TextColor3 = T.text }, { BackgroundTransparency = 0.35, TextColor3 = T.sub })
	local function setCollapsed(on)
		collapsed = on
		if on then
			tw(rail, 0.22, { Position = UDim2.new(0, -RAILW, 0, 36) })
			tw(divider, 0.22, { Position = UDim2.new(0, -1, 0, 32) })
			if body then
				tw(body, 0.22, { Position = UDim2.new(0, 0, 0, 32), Size = UDim2.new(1, 0, 1, -36) })
			end
		else
			tw(rail, 0.22, { Position = UDim2.new(0, 0, 0, 36) })
			tw(divider, 0.22, { Position = UDim2.new(0, RAILW - 1, 0, 32) })
			if body then
				tw(body, 0.22, { Position = UDim2.new(0, RAILW, 0, 32), Size = UDim2.new(1, -RAILW, 1, -36) })
			end
		end
	end
	onTap(tabToggle, function()
		setCollapsed(not collapsed)
	end, nil, true)
	function api.setCollapsed(on)
		setCollapsed(on and true or false)
	end
	return api
end

local function makeWindow(cfg)
	local width = cfg.size.X
	local height = cfg.size.Y

	local gui = new("ScreenGui", {
		Name = cfg.name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		Enabled = true,
		DisplayOrder = cfg.order or 50,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	mountGui(gui)

	local win = new("Frame", {
		Name = "Window",
		Size = UDim2.fromOffset(width, height),
		Position = UDim2.new(0.5, (cfg.offset and cfg.offset.X) or 0, 0.5, (cfg.offset and cfg.offset.Y) or 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(14, 14, 17),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
		ZIndex = 1,
	}, gui, "surface")
	local winCorner = new("UICorner", { CornerRadius = UDim.new(0, 12) }, win)
	local winStroke = new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.1 }, win, "stroke")
	-- no UIGradient and no translucent chrome: on Delta a gradient can fail and a 0.4 handle renders
	-- as a grey band behind the panel, which reads as a leftover shadow

	local handle = new("Frame", {
		Name = "Handle",
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = Color3.fromRGB(17, 17, 21),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 2,
	}, win, "chrome")
	-- the handle sits on top of the window, so without its own corner it paints square corners over
	-- the rounded ones (his screenshot: sharp top-left and top-right)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, handle)
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1),
		BackgroundColor3 = T.stroke,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, handle)

	-- full-handle drag surface; title and buttons are created after it and
	-- sit above it, so they keep receiving their own clicks
	local surface = new("TextButton", {
		Name = "DragSurface",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 2,
	}, handle)

	local dia = new("Frame", {
		Size = UDim2.fromOffset(9, 9),
		Position = UDim2.new(0, 36, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = T.text,
		Rotation = 45,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, handle)
	new("UICorner", { CornerRadius = UDim.new(0, 2) }, dia)

	local titleLbl = new("TextLabel", {
		Size = UDim2.new(0, 172, 0, 16),
		Position = UDim2.new(0, 54, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Font = FONT_BOLD,
		Text = cfg.title,
		TextSize = 12,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	}, handle)
	-- gradient wordmark, matching the Umbra Obfuscator app (violet -> cyan)
	pcall(function()
		local tg = Instance.new("UIGradient")
		tg.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, T.gradTop),
			ColorSequenceKeypoint.new(1, T.gradBot),
		})
		tg.Rotation = 0
		tg.Parent = titleLbl
		if UMBRA_THEME then
			UMBRA_THEME.titleGrad = tg
		end
	end)

	if cfg.version then
		new("TextLabel", {
			Size = UDim2.new(0, 50, 0, 12),
			Position = UDim2.new(0, 54 + 150, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Font = FONT_MED,
			Text = cfg.version,
			TextSize = 10,
			TextColor3 = T.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 3,
		}, handle)
	end

	local function iconBtn(glyph, rightOffset)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(26, 26),
			Position = UDim2.new(1, rightOffset, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = T.button,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Text = glyph,
			Font = FONT_BOLD,
			TextSize = 14,
			TextColor3 = T.text,
			AutoButtonColor = false,
			ZIndex = 3,
		}, handle, "button")
		new("UICorner", { CornerRadius = UDim.new(0, 7) }, b)
		hover(b, { BackgroundTransparency = 0, TextColor3 = T.text }, { BackgroundTransparency = 0.35, TextColor3 = T.text })
		return b
	end

	local minBtn = iconBtn("-", -64)
	local closeBtn = iconBtn("X", -34)

	local body = new("Frame", {
		Name = "Body",
		Position = UDim2.new(0, 0, 0, 32),
		Size = UDim2.new(1, 0, 1, -36),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 1,
	}, win)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 9),
		PaddingRight = UDim.new(0, 7),
	}, body)

	local scroll = nil
	if cfg.buildBody then
		cfg.buildBody(body, win)
	else
		scroll = new("ScrollingFrame", {
			Name = "Scroll",
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = T.ghost,
			ScrollBarImageTransparency = 0.3,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ClipsDescendants = true,
		}, body)
		new("UIPadding", {
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}, scroll)
		new("UIListLayout", {
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, scroll)
	end

	local scale = new("UIScale", { Scale = 0.86 }, win)
	if HAS_GROUP_TRANSPARENCY then
		win.GroupTransparency = 1
	end

	local expanded = UDim2.fromOffset(width, height)
	local isMin = false
	local BALL = 54
	local ballToken = 0
	local homePos = win.Position
	-- where the user last LEFT the ball. First minimize uses the fixed centre-left dock; after that we
	-- honour his spot (captured whenever he expands the ball), so re-minimizing never yanks it away.
	local ballPos = nil
	local ballBtn = new("TextButton", {
		Name = "BallTap",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 20,
	}, win)

	-- The ball's emblem is now an IMAGE (assets/icons/umbra.png loaded via getcustomasset), replacing the
	-- old hand-drawn crescent/reticle. ballArt is the container setMin shows/hides; if the icon didn't load
	-- the ball is just its plain dark circle. Static - no animation on the ball.
	local ballArt = new("Frame", {
		Name = "Sigil",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 21,
	}, win)
	local ballEmblem = Icons["umbra2"] or Icons["umbra"]
	if ballEmblem then
		local ballImg = new("ImageLabel", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			Image = ballEmblem,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 21,
		}, ballArt)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, ballImg)
	end

	-- minimised = a still, plain black ball docked centre-left that you can drag. No idle animation at
	-- all: nothing tweens after the minimise itself finishes. Tap restores the window, a drag does not.
	local function setMin(v)
		isMin = v
		minBtn.Text = v and "+" or "-"
		ballToken = ballToken + 1
		if v then
			homePos = win.Position
			body.Visible = false
			handle.Visible = false
			local railF = win:FindFirstChild("TabRail")
			if railF then
				railF.Visible = false
			end
			local divF = win:FindFirstChild("RailDivider")
			if divF then
				divF.Visible = false
			end
			local botF = win:FindFirstChild("BottomDrag")
			if botF then
				botF.Visible = false
			end
			ballBtn.Visible = true
			ballArt.Visible = true
			pcall(function()
				winCorner.CornerRadius = UDim.new(0, BALL / 2)
				win.BackgroundColor3 = Color3.fromRGB(6, 6, 7)
				winStroke.Transparency = 0.75
			end)
			tw(win, 0.28, {
				Size = UDim2.fromOffset(BALL, BALL),
				Position = ballPos or UDim2.new(0, 14 + BALL / 2, 0.5, 0),
			}, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		else
			-- remember where he parked the ball so the next minimize restores THIS spot, not the default
			ballPos = win.Position
			ballBtn.Visible = false
			ballArt.Visible = false
			handle.Visible = true
			local railR = win:FindFirstChild("TabRail")
			if railR then
				railR.Visible = true
			end
			local divR = win:FindFirstChild("RailDivider")
			if divR then
				divR.Visible = true
			end
			local botR = win:FindFirstChild("BottomDrag")
			if botR then
				botR.Visible = true
			end
			pcall(function()
				winCorner.CornerRadius = UDim.new(0, 12)
				win.BackgroundColor3 = T.surface
				winStroke.Transparency = 0.1
			end)
			tw(win, 0.34, { Size = expanded, Position = homePos },
				Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.delay(0.28, function()
				if not isMin then
					body.Visible = true
				end
			end)
		end
	end

	onTap(ballBtn, function()
		setMin(false)
	end, 0.5)
	attachDrag(win, ballBtn)

	local stopCalled = false
	local function close()
		-- recoverable guard: rely on the GUI actually being gone (Parent == nil), not a boolean that
		-- latches forever if a Destroy/tween is interrupted. cfg.onClose still runs only once.
		if not gui or gui.Parent == nil then
			return
		end
		if not stopCalled and cfg.onClose then
			stopCalled = true
			pcall(cfg.onClose)
		end
		-- clean fade-out: GroupTransparency is unreliable on executors, so fade EVERY element directly
		-- (bg + text + image + stroke) over a smooth Sine/Out with a tiny settle. destroy waits for the full
		-- fade; a 1s net force-kills it if a tween was interrupted so close can never lock.
		pcall(function()
			for _, d in ipairs(win:GetDescendants()) do
				if d:IsA("GuiObject") then
					tw(d, 0.22, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
				end
				if d:IsA("TextLabel") or d:IsA("TextButton") then
					tw(d, 0.22, { TextTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
				end
				if d:IsA("ImageLabel") or d:IsA("ImageButton") then
					tw(d, 0.22, { ImageTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
				end
				if d:IsA("UIStroke") then
					tw(d, 0.22, { Transparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
				end
			end
			if HAS_GROUP_TRANSPARENCY then
				tw(win, 0.22, { GroupTransparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
			end
			tw(scale, 0.22, { Scale = 0.95 }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		end)
		task.delay(0.24, function()
			pcall(function()
				gui:Destroy()
			end)
		end)
		-- safety net: if the fade/destroy was interrupted and the GUI is somehow still parented 1s later,
		-- force it down so close can never permanently lock.
		task.delay(1.0, function()
			if gui and gui.Parent then
				pcall(function()
					gui:Destroy()
				end)
			end
		end)
	end

	onTap(minBtn, function()
		setMin(not isMin)
	end, nil, true)
	-- SAFER CLOSE: fires only on RELEASE (InputEnded / MouseButton1Up), so a graze that doesn't complete a
	-- press-and-lift on the button can't act. Instead of closing straight away it fades in a confirm card:
	-- YES closes, NO or a tap on the dim backdrop cancels. YES/NO are both uncolored plain cards.
	local confirmShown = false
	local dismissConfirm
	local function showConfirm()
		if confirmShown then
			return
		end
		confirmShown = true
		local back = new("TextButton", {
			Name = "CloseConfirmBack",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			ZIndex = 50,
		}, gui)
		local card = new("Frame", {
			Size = UDim2.fromOffset(284, 132),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = T.panel,
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 51,
		}, gui)
		new("UICorner", { CornerRadius = UDim.new(0, 14) }, card)
		new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.1 }, card)
		new("TextLabel", {
			Size = UDim2.new(1, -28, 0, 52),
			Position = UDim2.new(0, 14, 0, 14),
			BackgroundTransparency = 1,
			Font = FONT_MED,
			Text = "Are you sure you want to close UmbraX?",
			TextWrapped = true,
			TextSize = 14,
			TextColor3 = T.text,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 52,
		}, card)
		local function confirmBtn(text, isLeft, cb)
			local b = new("TextButton", {
				Size = UDim2.new(0.5, -20, 0, 34),
				Position = UDim2.new(isLeft and 0 or 0.5, isLeft and 14 or 6, 1, -46),
				BackgroundColor3 = T.button,
				BorderSizePixel = 0,
				Text = text,
				Font = FONT_BOLD,
				TextSize = 13,
				TextColor3 = T.text,
				AutoButtonColor = false,
				ZIndex = 52,
			}, card)
			new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
			new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.3 }, b)
			hover(b, { BackgroundColor3 = T.panelHi }, { BackgroundColor3 = T.button })
			onTap(b, cb, nil, true)
			return b
		end
		confirmBtn("Yes", true, function()
			dismissConfirm()
			close()
		end)
		confirmBtn("No", false, function()
			dismissConfirm()
		end)
		-- pure opacity fade (no scale). CRITICAL grey-box rule (learned the hard way TWICE): animate
		-- BackgroundTransparency ONLY on objects that actually own a background (Frame / TextButton /
		-- ImageButton). NEVER on a TextLabel/ImageLabel - its BackgroundColor3 defaults to grey, so making
		-- its bg opaque paints a grey box behind the text (that was the "message is grey" bug). Text labels
		-- fade via TextTransparency; their bg stays transparent.
		local function bgOwner(d)
			return d:IsA("Frame") or d:IsA("TextButton") or d:IsA("ImageButton")
		end
		local function cset(a)
			card.BackgroundTransparency = a
			for _, d in ipairs(card:GetDescendants()) do
				if bgOwner(d) then
					d.BackgroundTransparency = a
				end
				if d:IsA("TextLabel") or d:IsA("TextButton") then
					d.TextTransparency = a
				end
				if d:IsA("ImageLabel") or d:IsA("ImageButton") then
					d.ImageTransparency = a
				end
				if d:IsA("UIStroke") then
					d.Transparency = a
				end
			end
		end
		local function cfade(a, dur)
			tw(card, dur, { BackgroundTransparency = a })
			for _, d in ipairs(card:GetDescendants()) do
				if bgOwner(d) then
					tw(d, dur, { BackgroundTransparency = a })
				end
				if d:IsA("TextLabel") or d:IsA("TextButton") then
					tw(d, dur, { TextTransparency = a })
				end
				if d:IsA("ImageLabel") or d:IsA("ImageButton") then
					tw(d, dur, { ImageTransparency = a })
				end
				if d:IsA("UIStroke") then
					tw(d, dur, { Transparency = a })
				end
			end
		end
		cset(1)
		dismissConfirm = function()
			if not confirmShown then
				return
			end
			confirmShown = false
			pcall(function()
				tw(back, 0.18, { BackgroundTransparency = 1 })
				cfade(1, 0.18)
			end)
			task.delay(0.2, function()
				pcall(function()
					card:Destroy()
					back:Destroy()
				end)
			end)
		end
		onTap(back, function()
			dismissConfirm()
		end, nil, true)
		task.defer(function()
			pcall(function()
				tw(back, 0.18, { BackgroundTransparency = 0.45 })
				cfade(0, 0.18)
			end)
		end)
	end
	pcall(function()
		closeBtn.InputEnded:Connect(function(input)
			local ut = input.UserInputType
			if ut == Enum.UserInputType.Touch or ut == Enum.UserInputType.MouseButton1 then
				showConfirm()
			end
		end)
		closeBtn.MouseButton1Up:Connect(showConfirm)
	end)
	attachDrag(win, surface)
	-- invisible bottom drag strip (same height as the top handle) so the panel can also be grabbed from its
	-- bottom edge. Fully transparent; hidden while minimized so it can't fight the ball's own drag.
	local bottomBar = new("TextButton", {
		Name = "BottomDrag",
		Size = UDim2.new(1, 0, 0, 32),
		Position = UDim2.new(0, 0, 1, -32),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		ZIndex = 2,
	}, win)
	attachDrag(win, bottomBar)

	-- entrance: hold the whole reveal until the splash is gone. The panel already sits in its hidden
	-- pre-state (Scale 0.86, GroupTransparency 1); if the tweens ran now they'd play invisible behind the
	-- splash and be finished by the time it fades. So park it hidden, wait for Splash.done (capped so a
	-- stuck splash can never freeze the reveal), then drop-in + scale-up + staggered rows.
	local origPos = win.Position
	win.Position = origPos + UDim2.fromOffset(0, 14)
	if HAS_GROUP_TRANSPARENCY then
		pcall(function()
			win.GroupTransparency = 1
		end)
	end
	local revealRows = {}
	pcall(function()
		for _, r in ipairs(win.scroll:GetChildren()) do
			if r.ClassName == "Frame" and r.LayoutOrder > 0 then
				r.BackgroundTransparency = 1
				revealRows[#revealRows + 1] = r
			end
		end
	end)
	task.spawn(function()
		local guard = 0
		while not Splash.done and guard < 200 do
			task.wait(0.05)
			guard = guard + 1
		end
		tw(win, 0.42, { Position = origPos }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		tw(scale, 0.42, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		if HAS_GROUP_TRANSPARENCY then
			tw(win, 0.34, { GroupTransparency = 0 })
		end
		local k = 0
		for _, r in ipairs(revealRows) do
			k = k + 1
			task.delay(0.16 + k * 0.055, function()
				if r and r.Parent then
					tw(r, 0.3, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quart)
				end
			end)
		end
	end)

	return {
		gui = gui,
		win = win,
		handle = handle,
		surface = surface,
		body = body,
		scroll = scroll,
		close = close,
		minimize = setMin,
		isMinimized = function()
			return isMin
		end,
	}
end

-- Diagnostic --------------------------------------------------------------
local Diag = {
	gui = nil,
	window = nil,
	recording = false,
	log = {},
	newParts = 0,
	peak = 0,
	fastParts = {},
	uniqueParts = {},
	remoteLines = 0,
	conns = {},
	knownRemotes = {},
	boundRemotes = {},
	ring = {},
	trailDumped = {},
	ev = {},
	evSample = {},
	castNames = {},
	hits = 0,
	dmg = 0,
	casts = 0,
	dodgeHops = 0,
	lastCast = nil,
	verbose = false,
	verboseBudget = 0,
	lastJumpPos = nil,
}

local function fullPath(obj, depth)
	local parts = {}
	local o = obj
	local guard = 0
	while o and guard < (depth or 5) do
		local ok, n = pcall(function()
			return o.Name
		end)
		local nm = ok and tostring(n) or "?"
		if nm == "" then
			nm = "<anon>"
		end
		parts[#parts + 1] = nm
		o = o.Parent
		guard = guard + 1
	end
	local rev = {}
	for i = #parts, 1, -1 do
		rev[#rev + 1] = parts[i]
	end
	return table.concat(rev, ".")
end

local function decodeBuffer(b)
	local n = buffer.len(b)
	local ev = string.format("0x%02x", buffer.readu8(b, 0))
	local strs = {}
	local cur = {}
	for i = 0, n - 1 do
		local byte = buffer.readu8(b, i)
		if byte >= 32 and byte <= 126 then
			cur[#cur + 1] = string.char(byte)
		else
			if #cur >= 4 then
				local s = table.concat(cur)
				if #s > 32 then
					s = s:sub(1, 32) .. ".."
				end
				strs[#strs + 1] = s
			end
			cur = {}
		end
		if #strs >= 6 then
			break
		end
	end
	if #cur >= 4 and #strs < 6 then
		local s = table.concat(cur)
		if #s > 32 then
			s = s:sub(1, 32) .. ".."
		end
		strs[#strs + 1] = s
	end
	local floats = {}
	for i = 0, n - 4 do
		local ok, v = pcall(buffer.readf32, b, i)
		if ok and v == v and math.abs(v) >= 1 and math.abs(v) < 20000 and math.abs(v - math.floor(v + 0.5)) > 0.0005 then
			floats[#floats + 1] = string.format("%.1f", v)
			if #floats >= 6 then
				break
			end
		end
	end
	local hex = {}
	for i = 0, math.min(n, 200) - 1 do
		hex[#hex + 1] = string.format("%02x", buffer.readu8(b, i))
	end
	local parts = { string.format("buffer[%d] ev=%s", n, ev) }
	if #strs > 0 then
		parts[#parts + 1] = "str=" .. table.concat(strs, "/")
	end
	if #floats > 0 then
		parts[#parts + 1] = "f=" .. table.concat(floats, ",")
	end
	parts[#parts + 1] = "hex=" .. table.concat(hex)
	return table.concat(parts, " ")
end

local function describeArg(val)
	if typeof and typeof(val) == "buffer" then
		local ok, text = pcall(decodeBuffer, val)
		if ok and text then
			return text
		end
		return "buffer"
	end
	if typeof and typeof(val) == "Instance" then
		return fullPath(val)
	end
	local t = type(val)
	if t == "string" then
		if #val > 240 then
			return string.format("%q...(%d)", val:sub(1, 240), #val)
		end
		return string.format("%q", val)
	elseif t == "number" or t == "boolean" then
		return tostring(val)
	elseif t == "nil" then
		return "nil"
	elseif t == "table" then
		return "table"
	end
	local ok, s = pcall(tostring, val)
	if ok then
		local str = tostring(s)
		if #str > 240 then
			str = str:sub(1, 240) .. "..."
		end
		return str
	end
	return "?"
end

function Diag.timeline(line)
	local ring = Diag.ring
	ring[#ring + 1] = line
	while #ring > 500 do
		table.remove(ring, 1)
	end
end

function Diag.rootOf(part)
	local root = part
	local guard = 0
	while root.Parent and root.Parent:IsA("BasePart") and guard < 8 do
		root = root.Parent
		guard = guard + 1
	end
	return root
end

function Diag.bindRemote(remote)
	if Diag.boundRemotes[remote] then
		return
	end
	Diag.boundRemotes[remote] = true
	if remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent") then
		pcall(function()
			Diag.conns[#Diag.conns + 1] = remote.OnClientEvent:Connect(function(...)
				if Diag.recording then
					Diag.logInbound(remote, ...)
				end
			end)
		end)
	end
end

local function noteEvent(prefix, val)
	if typeof and typeof(val) == "buffer" then
		local ok, id = pcall(function()
			return buffer.readu8(val, 0)
		end)
		if ok then
			local key = string.format("%s ev0x%02x", prefix, id)
			Diag.ev[key] = (Diag.ev[key] or 0) + 1
			if not Diag.evSample[key] then
				local okS, sample = pcall(decodeBuffer, val)
				if okS and type(sample) == "string" then
					Diag.evSample[key] = sample:gsub("^buffer%[%d+%] ev=0x%x+ ", ""):sub(1, 70)
				end
			end
			return id
		end
	end
	return nil
end

local function briefTable(t, limit)
	local out, n = {}, 0
	for k, v in pairs(t) do
		n = n + 1
		if n > (limit or 8) then
			out[#out + 1] = "..."
			break
		end
		local s
		if typeof and typeof(v) == "Instance" then
			s = fullPath(v)
		elseif type(v) == "table" then
			s = "table"
		else
			s = tostring(v)
		end
		out[#out + 1] = string.format("%s=%s", tostring(k), s)
	end
	table.sort(out)
	return table.concat(out, " ")
end

function Diag.logInbound(remote, ...)
	local n = select("#", ...)
	local args = {}
	local evId = nil
	for i = 1, math.min(n, 8) do
		local a = select(i, ...)
		local id = noteEvent("in", a)
		if id and not evId then
			evId = id
		end
		args[#args + 1] = describeArg(a)
	end
	if evId == 0x0a then
		Diag.casts = Diag.casts + 1
		Diag.lastCast = { t = os.clock(), text = table.concat(args, " ") }
		local key = trunc(args[1] or "?", 40)
		Diag.castNames[key] = (Diag.castNames[key] or 0) + 1
	end
	Diag.append(string.format("%s RPC< %s(%d)  %s", Diag.stamp(), fullPath(remote), n, table.concat(args, ", ")))
	Diag.timeline(string.format("%s in ev0x%02x %s", Diag.stamp(), evId or 0, trunc(args[1] or "", 60)))
	local first = n >= 1 and select(1, ...) or nil
	if type(first) == "string" and first:find("Vfx") then
		if first:find("TrainVfx") then
			-- the drill announcing itself is the only evidence we trust for "he is training"
			Fight.trainVfx = os.clock()
		end
		-- Capture 28: "DefenseTrainVfx" arrives with a table we never opened, and that table is the
		-- list of parts the drill makes - which is what makes them look like shots. Open it.
		for i = 2, math.min(n, 8) do
			local a = select(i, ...)
			if type(a) == "table" then
				Diag.append(string.format("%s VFX %s  %s", Diag.stamp(), trunc(first, 40), briefTable(a, 14)))
			end
		end
	end
end

function Diag.scanRemotes()
	Diag.knownRemotes = {}
	Diag.boundRemotes = {}
	local roots = {}
	pcall(function()
		roots[#roots + 1] = game:GetService("ReplicatedStorage")
	end)
	pcall(function()
		roots[#roots + 1] = game:GetService("ReplicatedFirst")
	end)
	roots[#roots + 1] = workspace
	local total, listed = 0, 0
	for _, root in ipairs(roots) do
		pcall(function()
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BindableEvent") then
					if not Diag.knownRemotes[d] then
						total = total + 1
						Diag.knownRemotes[d] = true
						if listed < 80 then
							listed = listed + 1
							Diag.append(string.format("%s INV %-18s %s", Diag.stamp(), d.ClassName, fullPath(d)))
						end
					end
					Diag.bindRemote(d)
				end
			end
		end)
	end
	Diag.append(string.format("%s INV done - %d remote object(s), inbound listeners bound", Diag.stamp(), total))
end

-- A heavy place has hundreds of thousands of instances; GetDescendants() builds
-- all of them into one table at once and Delta runs out of memory. This walks
-- breadth-first and stops at a fixed budget, so a capture can never crash the game.
local function scanList(root, maxDepth, budget)
	local out = {}
	local queue = { { root, 0 } }
	local i = 1
	while i <= #queue and #out < budget do
		local item = queue[i]
		queue[i] = nil
		i = i + 1
		local kids
		local ok = pcall(function()
			kids = item[1]:GetChildren()
		end)
		if ok and type(kids) == "table" then
			for _, c in ipairs(kids) do
				if #out >= budget then
					break
				end
				out[#out + 1] = c
				if item[2] < maxDepth then
					queue[#queue + 1] = { c, item[2] + 1 }
				end
			end
		end
	end
	return out
end

function Diag.append(line)	local log = Diag.log
	log[#log + 1] = line
	if #log > LOG_CAP then
		for _ = 1, 2000 do
			table.remove(log, 1)
		end
		log[1] = "( earlier lines trimmed )"
	end
end

function Diag.stamp()
	return string.format("[%6.2fs]", os.clock() - (Diag.t0 or os.clock()))
end

function Diag.setStatus(text)
	if Diag.statusLabel and Diag.statusLabel.Parent then
		Diag.statusLabel.Text = text
	end
end

function Diag.refreshStatus()
	if Diag.recording then
		Diag.setStatus(string.format("rec - %.0fs - %d shots - %d hits", os.clock() - (Diag.t0 or os.clock()), count(Diag.uniqueParts), Diag.hits or 0))
	elseif Diag.savedPath then
		Diag.setStatus("saved - " .. Diag.savedPath)
	else
		Diag.setStatus("idle - press Capture")
	end
	if Diag.clickBtn and Diag.clickBtn.Parent then
		Diag.clickBtn.Text = Diag.recording and "Stop" or "Capture"
	end
	if Diag.statsLabel and Diag.statsLabel.Parent then
		Diag.statsLabel.Text = string.format("casts %d - shots %d - hits %d - hops %d - rep %d - mir %d",
			Diag.casts or 0, count(Diag.uniqueParts), Diag.hits or 0, Diag.dodgeHops or 0, Diag.relaySends or 0, Diag.relayMirrors or 0)
	end
	if Diag.pathLabel and Diag.pathLabel.Parent then
		Diag.pathLabel.Text = Diag.savedPath or "not saved - press Save or Copy"
	end
	if Diag.tailLabel and Diag.tailLabel.Parent then
		local lines = {}
		local first = math.max(1, #Diag.ring - 5)
		for i = first, #Diag.ring do
			lines[#lines + 1] = Diag.ring[i]
		end
		Diag.tailLabel.Text = table.concat(lines, string.char(10))
	end
end

function Diag.skip(part)
	if part:IsA("Terrain") then
		return true
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and part:IsDescendantOf(char) then
			return true
		end
	end
	local parent = part.Parent
	if parent and parent:IsA("Camera") then
		return true
	end
	return false
end

-- which player owns this instance, by walking up to a character
function Diag.ownerOf(inst)
	local node = inst
	for _ = 1, 6 do
		node = node and node.Parent
		if not node then
			break
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character == node then
				return plr.Name
			end
		end
	end
	return nil
end

-- Attack models are named after the player who fired them (KamehamehaX10<name>-
-- <timestamp>Charge sits under PartStorage with no character ancestor at all), so
-- the name itself is the owner signal. Matched against the live player list, never
-- a fixed list of names.
function Diag.ownerInName(inst)
	local node = inst
	for _ = 1, 6 do
		if not node then
			break
		end
		local nm = tostring(node.Name)
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Name ~= "" and nm:find(plr.Name, 1, true) then
				return plr.Name
			end
		end
		node = node.Parent
	end
	return nil
end

function Diag.shooterOf(pos, maxDist)
	local best, bestDist = nil, maxDist or 20
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			if root then
				local d = (root.Position - pos).Magnitude
				if d < bestDist then
					best = plr.Name
					bestDist = d
				end
			end
		end
	end
	return best
end

function Diag.logNew(part)
	local cf = part.CFrame
	local look = cf.LookVector
	local head = math.deg(math.atan2(look.X, look.Z))
	local pitch = math.deg(math.asin(math.max(-1, math.min(1, look.Y))))
	local parentName = part.Parent and part.Parent.Name or "nil"
	local shooter = Diag.shooterOf(part.Position) or "?"
	local vel = Vector3.new(0, 0, 0)
	local okVel, v = pcall(function()
		return part.AssemblyLinearVelocity
	end)
	if okVel and v then
		vel = v
	end
	local mat = "?"
	pcall(function()
		mat = part.Material.Name
	end)
	Diag.append(string.format("%s NEW  %-20s %-9s by %-14s parent %s", Diag.stamp(), trunc(part.Name, 20), part.ClassName, trunc(shooter, 14), trunc(parentName, 24)))
	local hrpNow = getHRP()
	local distText = "?"
	if hrpNow then
		distText = string.format("%.1f", (part.Position - hrpNow.Position).Magnitude)
	end
	Diag.append(string.format(
		"        pos (%.1f, %.1f, %.1f) d %s  col %-11s size %.1fx%.1fx%.1f  anchored %s  transp %.2f  mat %s  head %.0fdeg pitch %.0fdeg  vel (%.1f, %.1f, %.1f)",
		part.Position.X, part.Position.Y, part.Position.Z, distText,
		fmtColor(part.Color), part.Size.X, part.Size.Y, part.Size.Z, tostring(part.Anchored),
		part.Transparency, trunc(mat, 12), head, pitch, vel.X, vel.Y, vel.Z
	))
end

function Diag.logRemote(obj, method, ...)
	local n = select("#", ...)
	local args = {}
	for i = 1, math.min(n, 8) do
		local a = select(i, ...)
		noteEvent("out", a)
		args[#args + 1] = describeArg(a)
	end
	local path = fullPath(obj)
	local known = Diag.knownRemotes[obj]
	Diag.append(string.format("%s REMOTE %s %s(%d)  %s%s", Diag.stamp(), method, path, n,
		table.concat(args, ", "), known and "" or "  !unknown"))
	if Diag.fightOn and Fight.active then
		Fight.noteRemote(obj, method, ...)
	end
	local evOut = nil
	local a1 = select(1, ...)
	if typeof and typeof(a1) == "buffer" then
		pcall(function()
			evOut = buffer.readu8(a1, 0)
		end)
	end
	Diag.timeline(string.format("%s out ev0x%02x %s", Diag.stamp(), evOut or 0, trunc(args[1] or "", 60)))
end

-- The client reports its position to the server through event 0x02 on the
-- game's own unreliable remote (~6 Hz). We keep the newest packet as a
-- template; after a hop we patch its float X/Y/Z and resend it, so the
-- server has the dodged position immediately instead of at the next tick.
local PosRelay = {
	remote = nil,
	bytes = nil,
	offsets = nil,
	sends = 0,
	mirrors = 0,
}

local function relayDetect(bytes)
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	local p = hrp.Position
	local okF, b = pcall(buffer.fromstring, bytes)
	if not okF or not b then
		return nil
	end
	local xOff, yOff, zOff
	local n = buffer.len(b)
	for off = 0, n - 4 do
		local ok, v = pcall(buffer.readf32, b, off)
		if ok and v == v then
			if not xOff and math.abs(v - p.X) <= 2.5 then
				xOff = off
			elseif not yOff and off ~= xOff and math.abs(v - p.Y) <= 2.5 then
				yOff = off
			elseif not zOff and off ~= xOff and off ~= yOff and math.abs(v - p.Z) <= 2.5 then
				zOff = off
			end
		end
	end
	if xOff and yOff and zOff then
		return { x = xOff, y = yOff, z = zOff }
	end
	return nil
end

function PosRelay.capture(remote, val)
	if not (typeof and typeof(val) == "buffer") then
		return
	end
	local okId, isPos = pcall(function()
		return buffer.readu8(val, 0) == 2
	end)
	if not okId or not isPos then
		return
	end
	local okBytes, bytes = pcall(buffer.tostring, val)
	if not okBytes or type(bytes) ~= "string" or #bytes < 12 then
		return
	end
	local offs = relayDetect(bytes)
	if offs then
		PosRelay.remote = remote
		PosRelay.bytes = bytes
		PosRelay.offsets = offs
	end
end

function PosRelay.mirror(pos)
	if not (PosRelay.remote and PosRelay.bytes and PosRelay.offsets) then
		return false
	end
	local now = os.clock()
	if now - (PosRelay.lastAt or 0) < 0.05 then
		return false
	end
	PosRelay.lastAt = now
	local ok = pcall(function()
		local b = buffer.fromstring(PosRelay.bytes)
		buffer.writef32(b, PosRelay.offsets.x, pos.X)
		buffer.writef32(b, PosRelay.offsets.y, pos.Y)
		buffer.writef32(b, PosRelay.offsets.z, pos.Z)
		PosRelay.remote:FireServer(b, nil)
	end)
	if ok then
		PosRelay.mirrors = PosRelay.mirrors + 1
		Diag.relayMirrors = (Diag.relayMirrors or 0) + 1
	end
	return ok
end

function PosRelay.send(pos)
	if not (PosRelay.remote and PosRelay.bytes and PosRelay.offsets) then
		return false
	end
	local ok = pcall(function()
		local b = buffer.fromstring(PosRelay.bytes)
		buffer.writef32(b, PosRelay.offsets.x, pos.X)
		buffer.writef32(b, PosRelay.offsets.y, pos.Y)
		buffer.writef32(b, PosRelay.offsets.z, pos.Z)
		PosRelay.remote:FireServer(b, nil)
	end)
	if ok then
		PosRelay.sends = PosRelay.sends + 1
		Diag.relaySends = (Diag.relaySends or 0) + 1
		if Diag.recording then
			Diag.append(string.format("%s POSREPLAY %s", Diag.stamp(), fmtVec(pos)))
		end
	end
	return ok
end

function Diag.hookRemotes()
	if Diag.oldNamecall then
		return
	end
	if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
		Diag.append(string.format("%s ! namecall hook unavailable - remote logs off", Diag.stamp()))
		return
	end
	local old
	local ok = pcall(function()
		old = hookmetamethod(game, "__namecall", function(self, ...)
			local m = getnamecallmethod()
			if m == "FireServer" then
				local a1 = select(1, ...)
				if type(a1) == "number" and select("#", ...) == 3 then
					local okComm = pcall(function()
						if self.Parent and self.Parent.Name == "Events" and self.Parent.Parent and self.Parent.Parent.Name == "Communication" then
							Diag.commRemote = self
							if Diag.recording then
								Diag.append(string.format("%s LEARNED transmission remote %s", Diag.stamp(), Diag.remoteTag(self)))
							end
							return true
						end
					end)
					okComm = okComm
				end
				PosRelay.capture(self, a1)
				if typeof and typeof(a1) == "buffer" and PosRelay.offsets then
					local patched = nil
					pcall(function()
						if buffer.readu8(a1, 0) == 2 then
							local hrp = getHRP()
							if hrp then
								local nb = buffer.fromstring(buffer.tostring(a1))
								buffer.writef32(nb, PosRelay.offsets.x, hrp.Position.X)
								buffer.writef32(nb, PosRelay.offsets.y, hrp.Position.Y)
								buffer.writef32(nb, PosRelay.offsets.z, hrp.Position.Z)
								patched = nb
							end
						end
					end)
					if patched then
						return old(self, patched, select(2, ...))
					end
				end
				-- Learning must not depend on how many log lines the capture has left. It used to:
				-- noteRemote sat in the ELSE branch of the 400-line test, so every call made
				-- during a capture was logged and nothing was ever learned.
				Fight.rememberAll(self, m, ...)
				Fight.remember(self, m, ...)
				if Diag.recording and Diag.remoteLines < 400 then
					Diag.remoteLines = Diag.remoteLines + 1
					Diag.logRemote(self, m, ...)
				end
				if Fight.active then
					Fight.noteRemote(self, m, ...)
				end
			elseif m == "InvokeServer" then
				Fight.rememberAll(self, m, ...)
				Fight.remember(self, m, ...)
				if Diag.recording and Diag.remoteLines < 400 then
					Diag.remoteLines = Diag.remoteLines + 1
					Diag.logRemote(self, m, ...)
				end
				if Fight.active then
					Fight.noteRemote(self, m, ...)
				end
			end
			return old(self, ...)
		end)
	end)
	if ok then
		Diag.oldNamecall = old
		Diag.append(string.format("%s namecall hook armed - FireServer/InvokeServer logged", Diag.stamp()))
	else
		Diag.append(string.format("%s ! namecall hook failed", Diag.stamp()))
	end
end

function Diag.unhookRemotes()
	if Diag.oldNamecall then
		pcall(function()
			hookmetamethod(game, "__namecall", Diag.oldNamecall)
		end)
		Diag.oldNamecall = nil
	end
end

function Diag.onFast(part, speed, delta, dt, hrpPos)
	local s = Diag.track[part]
	if s and s.own then
		return
	end
	local now = os.clock()
	if s and s.lastLog and now - s.lastLog < 0.4 then
		return
	end
	if s then
		s.lastLog = now
	end
	local dir = delta.Unit
	local rec = {
		part = part,
		name = part.Name,
		speed = speed,
		color = part.Color,
		dir = dir,
		shooter = s and s.shooter or nil,
	}
	if hrpPos then
		local rel = part.Position - hrpPos
		local along = rel:Dot(dir)
		rec.tca = -along / math.max(speed, 0.001)
		rec.perp = (rel + dir * (-along)).Magnitude
		local hrp = getHRP()
		if hrp then
			local look = hrp.CFrame.LookVector
			local incoming = rel.Unit
			rec.face = math.deg(math.acos(math.max(-1, math.min(1, incoming:Dot(look)))))
		end
	end
	Diag.fastParts[#Diag.fastParts + 1] = rec
	local shotRootPart = Diag.rootOf(part)
	Diag.uniqueParts[shotRootPart] = true
	if speed > Diag.peak then
		Diag.peak = speed
	end
	local root = shotRootPart
	if not Diag.trailDumped[root] then
		Diag.trailDumped[root] = true
		Diag.append(string.format("%s ---- PRE-BLAST TRAIL - root %s - last %d timeline events ----", Diag.stamp(), trunc(part.Name, 20), TARGET_TRAIL))
		local first = math.max(1, #Diag.ring - TARGET_TRAIL + 1)
		for i = first, #Diag.ring do
			Diag.append("    " .. Diag.ring[i])
		end
		Diag.append("        ---- trail end ----")
	end
	if Diag.lastCast and os.clock() - Diag.lastCast.t < 0.6 then
		Diag.append(string.format("        cast -%.2fs  %s", os.clock() - Diag.lastCast.t, trunc(Diag.lastCast.text, 70)))
	end
	Diag.append(string.format("%s FAST  %-18s by %-14s spd %6.1f  col %s",
		Diag.stamp(), trunc(part.Name, 18), trunc(rec.shooter or "?", 14), speed, fmtColor(part.Color)))
	Diag.append(string.format(
		"        dir (%.2f, %.2f, %.2f)  head %4.0fdeg  pitch %3.0fdeg  face %s  perp %s  tca %s  size %.1fx%.1fx%.1f  anchored %s",
		dir.X, dir.Y, dir.Z,
		math.deg(math.atan2(dir.X, dir.Z)),
		math.deg(math.asin(math.max(-1, math.min(1, dir.Y)))),
		rec.face and string.format("%4.0fdeg", rec.face) or "   ?",
		rec.perp and string.format("%5.1f", rec.perp) or "   n/a",
		rec.tca and string.format("%5.2f", rec.tca) or "   n/a",
		part.Size.X, part.Size.Y, part.Size.Z, tostring(part.Anchored)
	))
end

function Diag.step(dt)
	if not Diag.recording then
		return
	end
	if dt <= 0 then
		return
	end
	Diag.beatFrames = (Diag.beatFrames or 0) + 1
	local now = os.clock()
	Diag.selfStep()
	local hrp = getHRP()
	local hrpPos = hrp and hrp.Position or nil
	for part, s in pairs(Diag.track) do
		if part.Parent == nil then
			Diag.track[part] = nil
		else
			local pos = part.Position
			local delta = pos - s.pos
			local dist = delta.Magnitude
			s.pos = pos
			if dist > 0.05 then
				local speed = dist / dt
				if speed >= FAST_SPEED then
					Diag.onFast(part, speed, delta, dt, hrpPos)
				end
			end
		end
	end
	if now - (Diag.lastBeat or 0) >= 0.5 then
		local span = now - (Diag.lastBeat or now)
		local fps = math.floor((Diag.beatFrames or 0) / math.max(span, 0.001) + 0.5)
		local targetPos = nil
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Name == TARGET_NAME and plr.Character then
				local root = plr.Character:FindFirstChild("HumanoidRootPart")
				if root then
					targetPos = root.Position
				end
			end
		end
		local nearestEnemy = nil
		if hrpPos then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer and plr.Character then
					local root = plr.Character:FindFirstChild("HumanoidRootPart")
					if root then
						local d = (root.Position - hrpPos).Magnitude
						if not nearestEnemy or d < nearestEnemy then
							nearestEnemy = d
						end
					end
				end
			end
		end
		local tickMove = 0
		if Diag.lastTickPos and hrpPos then
			tickMove = (hrpPos - Diag.lastTickPos).Magnitude
		end
		Diag.lastTickPos = hrpPos
		Diag.append(string.format(
			"%s tick %.1fs %4.0fst - %d fps - %d pl - near %s - tracked %d - shots %d - casts %d - hits %d - hops %d - by %s - skip %d - hrp %s - target %s",
			Diag.stamp(), span, tickMove, fps, #Players:GetPlayers(),
			nearestEnemy and string.format("%.0f", nearestEnemy) or "-",
			count(Diag.track), count(Diag.uniqueParts), Diag.casts, Diag.hits, Diag.dodgeHops or 0,
			Diag.hopReasons and Diag.hopReasons() or "none", Diag.noiseSkips or 0,
			hrpPos and fmtVec(hrpPos) or "?", targetPos and fmtVec(targetPos) or "-"
		))
		Diag.lastBeat = now
		Diag.beatFrames = 0
		Diag.refreshStatus()
	end
end

function Diag.watchHealth()
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	Diag.hum = hum
	Diag.lastHp = hum.Health
	Diag.conns[#Diag.conns + 1] = hum.HealthChanged:Connect(function(hp)
		if not Diag.recording then
			return
		end
		local old = Diag.lastHp or hp
		Diag.lastHp = hp
		local dmg = old - hp
		if dmg > 0.001 then
			Diag.hits = Diag.hits + 1
			Diag.dmg = Diag.dmg + dmg
			local hrpNow = getHRP()
			Diag.append(string.format("%s HIT  -%.1f hp -> %.1f  hrp %s",
				Diag.stamp(), dmg, hp, hrpNow and fmtVec(hrpNow.Position) or "?"))
			local first = math.max(1, #Diag.ring - 25)
			for i = first, #Diag.ring do
				Diag.append("    " .. Diag.ring[i])
			end
			if Diag.onDamage then
				pcall(Diag.onDamage)
			end
		end
	end)
	Diag.conns[#Diag.conns + 1] = hum.Died:Connect(function()
		if Diag.recording then
			Diag.append(string.format("%s DIED", Diag.stamp()))
		end
	end)
end

function Diag.resetProbe()
	Fight.probePrev, Fight.probeAttr, Fight.probeN = nil, nil, 0
	Fight.wideCand = nil
	Diag.append(string.format("%s DIAG1 %s (%s) e %s/%s mkr=%s edges %d", Diag.stamp(),
		Fight.worldFP(), tostring(game.PlaceName or "?"), tostring(Fight.e), tostring(Fight.top),
		tostring(Fight.flagSeen), Fight.probeAllN or 0))
end

function Diag.start()
	if Diag.recording then
		return
	end
	if not (Diag.gui and Diag.gui.Parent) then
		if not Diag.ensureGui() then
			return
		end
	end
	Diag.recording = true
	Diag.t0 = os.clock()
	Diag.lastBeat = Diag.t0
	Diag.beatFrames = 0
	Diag.newParts = 0
	Diag.peak = 0
	Diag.fastParts = {}
	Diag.uniqueParts = {}
	Diag.remoteLines = 0
	Diag.ownIgnored = 0
	Diag.savedPath = nil
	Diag.track = {}
	Diag.ev = {}
	Diag.evSample = {}
	Diag.castNames = {}
	Diag.hits = 0
	Diag.dmg = 0
	Diag.casts = 0
	Diag.dodgeHops = 0
	Diag.noiseSkips = 0
	if Diag.resetReasons then
		Diag.resetReasons()
	end
	Diag.lastCast = nil
	Diag.verbose = false
	Diag.verboseBudget = 0
	Diag.lastJumpPos = nil
	Diag.relaySends = 0
	Diag.relayMirrors = 0
	Diag.lastHp = nil
	Diag.log = {}
	-- printed after the buffer is cleared, so it cannot be wiped: every capture states the condition
	-- it started in, and silence is never the only answer
	pcall(Diag.resetProbe)
	Fight.flagsT = 0
	if not Diag.keyConn then
		-- Which key he really pressed, next to the STATE flip and the REMOTE it caused. That is the
		-- cheap answer to "does the drill toggle through the keyboard at all, or only through a
		-- remote we could fire ourselves" - no virtual-key simulation is invented here.
		Diag.keyConn = UIS.InputBegan:Connect(function(input)
			if Diag.recording and input.UserInputType == Enum.UserInputType.Keyboard then
				Diag.append(string.format("%s KEY %s", Diag.stamp(), tostring(input.KeyCode)))
			end
		end)
	end
	if Diag.resetReasons then
		Diag.resetReasons()
	end

	Diag.append("-- WINDOW START - others' shots only - passive listen --")
	Diag.append(string.format("%s ARMED=%s - sim=%s - mover=INSTANT (0-frame) - blast %dst - beam %dst",
		Diag.stamp(), tostring(Diag.dodgeArmed), tostring(Diag.simOk), Diag.hopDist or 0, Diag.beamKeepDist or 0))
	local place = "?"
	pcall(function()
		place = tostring(game.PlaceId)
	end)
	Diag.append(string.format("%s place %s - threshold %d st/s", Diag.stamp(), place, FAST_SPEED))

	local hrp = getHRP()
	if hrp then
		Diag.append(string.format("%s HRP %s - facing %s", Diag.stamp(), fmtVec(hrp.Position), fmtVec(hrp.CFrame.LookVector)))
	end

	local ok = pcall(function()
		for _, d in ipairs(scanList(workspace, 3, 3000)) do
			if d:IsA("BasePart") and not Diag.skip(d) then
				Diag.track[d] = { pos = d.Position }
			end
		end
	end)
	if not ok then
		Diag.append(string.format("%s ! workspace snapshot failed (partial)", Diag.stamp()))
	end
	Diag.append(string.format("%s tracking %d parts", Diag.stamp(), count(Diag.track)))
	Diag.ring = {}
	Diag.trailDumped = {}
	local targetSeen = false
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Name == TARGET_NAME then
			targetSeen = true
		end
	end
	Diag.append(string.format("%s target %s - %s", Diag.stamp(), TARGET_NAME, targetSeen and "present" or "not in server"))

	Diag.scanRemotes()

	Diag.conns = {}
	Diag.watchHealth()
	Diag.watchState()
	if LocalPlayer then
		pcall(function()
			Diag.conns[#Diag.conns + 1] = LocalPlayer.CharacterAdded:Connect(function()
				if Diag.recording then
					Diag.lastHp = nil
					Diag.watchHealth()
				end
			end)
		end)
	end
	pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		Diag.conns[#Diag.conns + 1] = rs.DescendantAdded:Connect(function(d)
			if not Diag.recording then
				return
			end
			if d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BindableEvent") then
				Diag.knownRemotes[d] = true
				Diag.bindRemote(d)
				Diag.append(string.format("%s NEW REMOTE %s %s", Diag.stamp(), d.ClassName, fullPath(d)))
			end
		end)
	end)
	Diag.conns[#Diag.conns + 1] = workspace.DescendantAdded:Connect(function(d)
		if not Diag.recording then
			return
		end
		local okCls, cls = pcall(function()
			return d.ClassName
		end)
		local px = ""
		if d:IsA("BasePart") then
			pcall(function()
				px = string.format(" @ (%.0f, %.0f, %.0f)", d.Position.X, d.Position.Y, d.Position.Z)
			end)
		end
		Diag.timeline(string.format("%s SPAWN %-16s %s%s", Diag.stamp(), tostring(okCls and cls or "?"), fullPath(d), px))
		if cls == "Folder" and tostring(d.Name):sub(-6) == "Charge" then
			Diag.append(string.format("%s CHARGE %s", Diag.stamp(), fullPath(d, 4)))
			if Diag.onIntent then
				pcall(Diag.onIntent, Diag.ownerOf(d))
			end
		end
		if Diag.verbose and Diag.verboseBudget < 3000 then
			Diag.verboseBudget = Diag.verboseBudget + 1
			local tag = "SPAWN"
			if cls == "Tool" then
				tag = "TOOL "
			end
			Diag.append(string.format("%s %s %s %s%s", Diag.stamp(), tag, tostring(cls), fullPath(d), px))
		end
		if not d:IsA("BasePart") or Diag.skip(d) then
			return
		end
		local hrp = getHRP()
		local dist = hrp and (d.Position - hrp.Position).Magnitude or 999
		if dist < OWN_SPAWN_RADIUS then
			Diag.ownIgnored = Diag.ownIgnored + 1
			return
		end
		Diag.track[d] = { pos = d.Position, shooter = Diag.shooterOf(d.Position) }
		Diag.newParts = Diag.newParts + 1
		Diag.logNew(d)
		local longAxis = math.max(d.Size.X, d.Size.Y, d.Size.Z)
		if longAxis >= (Diag.beamMinSize or 8) then
			local hrpB = getHRP()
			local distB = hrpB and (d.Position - hrpB.Position).Magnitude or -1
			Diag.append(string.format("%s BEAM %-20s size %.1fx%.1fx%.1f  d %.0f  anchored %s  pos %s",
				Diag.stamp(), trunc(d.Name, 20), d.Size.X, d.Size.Y, d.Size.Z, distB, tostring(d.Anchored), fmtVec(d.Position)))
		end
	end)
	Diag.conns[#Diag.conns + 1] = RunService.Heartbeat:Connect(function(dt)
		Diag.step(dt)
	end)

	Diag.hookRemotes()
	Diag.refreshStatus()
end

local TAGMEMO = setmetatable({}, { __mode = "k" })

function Diag.remoteTag(inst)
	if inst == nil then
		return "nil"
	end
	local hit = nil
	pcall(function()
		hit = TAGMEMO[inst]
	end)
	if hit then
		return hit
	end
	local tag = fullPath(inst)
	if inst and inst.Parent then
		local idx = 0
		pcall(function()
			for i, ch in ipairs(inst.Parent:GetChildren()) do
				if ch == inst then
					idx = i
					break
				end
			end
		end)
		tag = tag .. "#" .. tostring(idx)
	end
	pcall(function()
		TAGMEMO[inst] = tag
	end)
	return tag
end

function Diag.findCommRemote()
	if Diag.commRemote and Diag.commRemote.Parent then
		return Diag.commRemote
	end
	local rs = game:GetService("ReplicatedStorage")
	local found = nil
	pcall(function()
		for _, d in ipairs(scanList(rs, 4, 3000)) do
			if d:IsA("RemoteEvent") and d.Parent and d.Parent.Name == "Events" and d.Parent.Parent and d.Parent.Parent.Name == "Communication" then
				found = d
				break
			end
		end
	end)
	if not Diag.commRemote then
		Diag.commRemote = found
	end
	return Diag.commRemote
end

function Diag.tpProbe()
	local remote = Diag.findCommRemote()
	if not remote then
		Diag.append(string.format("%s TPPROBE no Communication.Events remote found", Diag.stamp()))
		return false
	end
	local hrp = getHRP()
	if not hrp then
		return false
	end
	-- aim the request 40 studs away from the closest enemy, at our height
	local away = Vector3.new(1, 0, 0)
	local best = nil
	pcall(function()
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Character then
				local root = plr.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local d = (root.Position - hrp.Position).Magnitude
					if not best or d < best[1] then
						best = { d, root.Position }
					end
				end
			end
		end
	end)
	if best then
		local v = hrp.Position - best[2]
		v = Vector3.new(v.X, 0, v.Z)
		if v.Magnitude > 0.5 then
			away = v.Unit
		end
	end
	local target = hrp.Position + away * 40
	Diag.append(string.format("%s TPPROBE fire %s on %s", Diag.stamp(), fmtVec(target), Diag.remoteTag(remote)))
	local ok = pcall(function()
		remote:FireServer(target.X, target.Y, target.Z)
	end)
	Diag.append(string.format("%s TPPROBE fired=%s", Diag.stamp(), tostring(ok)))
	return ok
end

function Diag.watchState()
	pcall(function()
		Diag.conns[#Diag.conns + 1] = workspace.AttributeChanged:Connect(function(name)
			if Diag.recording then
				local ok, v = pcall(function()
					return workspace:GetAttribute(name)
				end)
				Diag.append(string.format("%s STATE ws.%s = %s", Diag.stamp(), tostring(name), tostring(ok and v or "?")))
			end
		end)
	end)
	pcall(function()
		local attrs = workspace:GetAttributes()
		for k, v in pairs(attrs) do
			Diag.append(string.format("%s STATE ws.%s = %s (initial)", Diag.stamp(), tostring(k), tostring(v)))
		end
	end)
	local watched = 0
	pcall(function()
		for _, ch in ipairs(workspace:GetChildren()) do
			local st = ch:FindFirstChild("State")
			if st then
				Diag.conns[#Diag.conns + 1] = st.AttributeChanged:Connect(function(name)
					if Diag.recording then
						local ok, v = pcall(function()
							return st:GetAttribute(name)
						end)
						Diag.append(string.format("%s STATE %s attr %s = %s", Diag.stamp(), fullPath(st, 4), tostring(name), tostring(ok and v or "?")))
						local mine = st.Parent ~= nil and LocalPlayer ~= nil and st.Parent.Name == LocalPlayer.Name
						if mine and tostring(name) == "Transmission" and v == true then
							local okClear = pcall(function()
								st:SetAttribute("Transmission", false)
							end)
							Diag.append(string.format("%s STATE cleared Transmission attr locally (ok=%s)", Diag.stamp(), tostring(okClear)))
						end
					end
				end)
				for _, b in ipairs(st:GetDescendants()) do
					if b:IsA("BoolValue") or b:IsA("NumberValue") or b:IsA("StringValue") then
						watched = watched + 1
						Diag.append(string.format("%s STATE %s.%s = %s (initial)", Diag.stamp(), fullPath(st, 4), tostring(b.Name), tostring(b.Value)))
						Diag.conns[#Diag.conns + 1] = b.Changed:Connect(function()
							if Diag.recording then
								Diag.append(string.format("%s STATE %s.%s = %s", Diag.stamp(), fullPath(st, 4), tostring(b.Name), tostring(b.Value)))
							end
							local mine = st.Parent ~= nil and LocalPlayer ~= nil and st.Parent.Name == LocalPlayer.Name
							if not mine and b.Value == true then
								local n = string.lower(tostring(b.Name))
								if n == "kiblast" or n == "charging" then
									if Diag.onIntent then
										pcall(Diag.onIntent, Diag.ownerOf(st))
									end
								end
							end
						end)
					end
				end
			end
		end
	end)
	Diag.append(string.format("%s STATE watching %d value objects", Diag.stamp(), watched))
end

function Diag.scanGame()
	Diag.append(string.format("%s SCAN transmission/cooldown traces", Diag.stamp()))
	local kw = { "transmission", "zanzoken", "teleport", "cooldown" }
	local function match(str)
		str = string.lower(tostring(str))
		for i = 1, #kw do
			if str:find(kw[i], 1, true) then
				return true
			end
		end
		return false
	end
	local seen, hits = 0, 0
	pcall(function()
		for _, d in ipairs(scanList(game, 3, 4000)) do
			seen = seen + 1
			if seen > 15000 or hits >= 40 then
				break
			end
			local okName, nm = pcall(function()
				return d.Name
			end)
			if okName and type(nm) == "string" and nm ~= "" and match(nm) then
				hits = hits + 1
				Diag.append(string.format("  OBJ  %-16s %s", d.ClassName, fullPath(d, 6)))
			end
			local okA, attrs = pcall(function()
				return d:GetAttributes()
			end)
			if okA and type(attrs) == "table" then
				for k, v in pairs(attrs) do
					if match(k) then
						hits = hits + 1
						Diag.append(string.format("  ATTR %s = %s on %-12s %s", tostring(k), tostring(v), d.ClassName, fullPath(d, 6)))
					end
				end
			end
		end
	end)
	Diag.append(string.format("%s SCAN objects %d - hits %d", Diag.stamp(), seen, hits))
	if type(getscriptbytecode) == "function" then
		local scripts, shits = 0, 0
		pcall(function()
			for _, d in ipairs(scanList(game, 3, 4000)) do
				if scripts >= 300 or shits >= 15 then
					break
				end
				if d:IsA("LuaSourceContainer") then
					scripts = scripts + 1
					local okB, code = pcall(getscriptbytecode, d)
					if okB and type(code) == "string" then
						local at = code:find("Transmission", 1, true) or code:find("Zanzoken", 1, true) or code:find("Cooldown", 1, true)
						if at then
							shits = shits + 1
							local snip = code:sub(math.max(1, at - 40), at + 60):gsub("[%c]", " ")
							Diag.append(string.format("  CODE %s  ...%s...", fullPath(d, 6), snip))
						end
					end
				end
			end
		end)
		Diag.append(string.format("%s SCAN scripts %d - hits %d", Diag.stamp(), scripts, shits))
	else
		Diag.append(string.format("%s SCAN script bytecode unavailable", Diag.stamp()))
	end
end

function Diag.burst()
	if Diag.recording then
		return
	end
	if not (Diag.gui and Diag.gui.Parent) then
		if not Diag.ensureGui() then
			return
		end
	end
	Diag.start()
	Diag.verbose = true
	Diag.verboseBudget = 0
	Diag.scanGame()
	Diag.append("-- BURST 5 s - verbose: every spawn, tool, jump and remote --")
	Diag.burstId = (Diag.burstId or 0) + 1
	local myBurst = Diag.burstId
	task.delay(5, function()
		if Diag.burstId == myBurst and Diag.recording then
			Diag.stop("burst 5s")
		end
	end)
end

-- AUTO FIGHT, STEP 1: before he can fight on his own we need to know what "I am
-- charging" looks like from inside. This opens a sharp window that logs every local
-- signal at once: remotes (already hooked), every key and touch the game sees, and a
-- 10 Hz diff of his own character -- attributes, values, animations, sounds, humanoid
-- state, velocity. Nothing is patched and nothing is filtered by name: whatever moves
-- in the window IS the evidence.
function Diag.logInput(dir, input, processed)
	if not Diag.recording then
		return
	end
	Diag.inputLines = (Diag.inputLines or 0) + 1
	if Diag.inputLines > 240 then
		return
	end
	local kind = "INPUT"
	local nm = "?"
	pcall(function()
		nm = tostring(input.UserInputType.Name)
	end)
	pcall(function()
		if input.KeyCode ~= nil and input.KeyCode.Name ~= "Unknown" then
			kind = "KEY"
			nm = tostring(input.KeyCode.Name)
		elseif input.UserInputType ~= nil then
			kind = "TOUCH"
		end
	end)
	local px = ""
	pcall(function()
		local p = input.Position
		px = string.format(" (%.0f,%.0f,%.0f)", p.X, p.Y, p.Z)
	end)
	-- GetFocusedInstance is empty on this executor, so ask the engine which buttons are
	-- physically under that point: the game's own mobile HUD is made of GuiButtons, and
	-- their names are the keybinds a keyboard user would press
	local focus = "-"
	pcall(function()
		local f = UIS:GetFocusedInstance()
		if f then
			focus = f.ClassName .. " " .. fullPath(f, 5)
		end
	end)
	if focus == "-" then
		pcall(function()
			local gs = game:GetService("GuiService")
			local p = input.Position
			local ix, iy = 0, 0
			pcall(function()
				local inset = gs:GetGuiInset()
				ix, iy = inset.X, inset.Y
			end)
			local under = gs:GetGuiObjectsAtPosition(p.X - ix, p.Y - iy)
			local picks = {}
			for i = 1, math.min(#under, 3) do
				local g = under[i]
				picks[#picks + 1] = g.ClassName .. " " .. fullPath(g, 4)
			end
			if #picks > 0 then
				focus = table.concat(picks, " | ")
			end
		end)
	end
	Diag.append(string.format("%s %s %s %s%s - button=%s - processed=%s",
		Diag.stamp(), kind, dir, nm, px, focus, tostring(processed)))
end

function Diag.watchInput()
	if Diag.inputArmed then
		return
	end
	Diag.inputArmed = true
	pcall(function()
		Diag.conns[#Diag.conns + 1] = UIS.InputBegan:Connect(function(i, gpe)
			Diag.logInput("DOWN", i, gpe)
		end)
		Diag.conns[#Diag.conns + 1] = UIS.InputEnded:Connect(function(i)
			Diag.logInput("UP", i, "-")
		end)
	end)
	pcall(function()
		Diag.append(string.format("%s INPUT kb=%s touch=%s pad=%s - focused=%s",
			Diag.stamp(), tostring(UIS.KeyboardEnabled), tostring(UIS.TouchEnabled),
			tostring(UIS.GamepadEnabled), tostring(UIS:GetFocusedInstance())))
	end)
end

-- One flat map of everything on him that can hold state. Keys are paths, values are
-- strings, so the diff is a plain table compare.
function Diag.selfTake()
	local snap = {}
	local char = LocalPlayer and LocalPlayer.Character
	local function attrs(inst, path)
		local okA, a = pcall(function()
			return inst:GetAttributes()
		end)
		if okA and type(a) == "table" then
			for k, v in pairs(a) do
				snap[path .. "@" .. tostring(k)] = tostring(v)
			end
		end
	end
	if LocalPlayer then
		attrs(LocalPlayer, "P")
	end
	if char then
		attrs(char, "C")
		local okD, ds = pcall(function()
			return char:GetDescendants()
		end)
		if okD then
			local n = 0
			for _, d in ipairs(ds) do
				n = n + 1
				if n > 400 then
					break
				end
				local cls = d.ClassName
				if cls == "NumberValue" or cls == "IntValue" or cls == "BoolValue" or cls == "StringValue" then
					snap["V " .. fullPath(d, 4)] = tostring(d.Value)
				elseif cls == "Sound" then
					local okP, pl = pcall(function()
						return d.IsPlaying
					end)
					snap["S " .. fullPath(d, 4)] = tostring(okP and pl)
				end
				if cls == "BasePart" or cls == "Humanoid" or cls == "Tool" then
					attrs(d, "P" .. n)
				end
			end
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function()
				snap["hum.walk"] = string.format("%.2f", hum.WalkSpeed)
				snap["hum.jump"] = string.format("%.2f", hum.JumpPower)
				snap["hum.hp"] = string.format("%.2f", hum.Health)
				snap["hum.state"] = tostring(hum:GetState())
			end)
			local okT, ts = pcall(function()
				return hum:GetPlayingAnimationTracks()
			end)
			if okT and type(ts) == "table" then
				for i = 1, #ts do
					local tr = ts[i]
					local nm = "t" .. i
					pcall(function()
						nm = tostring(tr.Name)
					end)
					pcall(function()
						snap["track " .. nm] = string.format("%.2f/%s", tr.Time, tostring(tr.IsPlaying))
					end)
				end
			end
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then
			pcall(function()
				local v = root.AssemblyLinearVelocity
				snap["vel"] = string.format("%.0f,%.0f,%.0f", v.X, v.Y, v.Z)
			end)
		end
	end
	return snap
end

function Diag.selfStep()
	if not Diag.fightOn or not Diag.recording then
		return
	end
	local now = os.clock()
	if now < (Diag.selfNext or 0) then
		return
	end
	Diag.selfNext = now + 0.1
	local snap = Diag.selfTake()
	local old = Diag.selfPrev
	local ev = {}
	if old then
		for k, v in pairs(snap) do
			local o = old[k]
			if o == nil then
				ev[#ev + 1] = "+" .. k .. "=" .. v
			elseif o ~= v then
				ev[#ev + 1] = k .. ": " .. o .. " -> " .. v
			end
		end
		for k in pairs(old) do
			if snap[k] == nil then
				ev[#ev + 1] = "-" .. k
			end
		end
	end
	Diag.selfPrev = snap
	Diag.selfPrevCount = count(snap)
	Fight.trackState(now, snap)
	if #ev == 0 then
		return
	end
	local n = math.min(#ev, 16)
	for i = 1, n do
		Diag.append(string.format("%s SELF  %s", Diag.stamp(), ev[i]))
	end
	if #ev > n then
		Diag.append(string.format("%s SELF  ... %d more", Diag.stamp(), #ev - n))
	end
	-- three or more of his own states moving inside one tenth of a second is what a
	-- charge looks like from in here. A count of signals, never a list of names.
	if #ev >= 3 then
		Diag.charges = (Diag.charges or 0) + 1
		Diag.append(string.format("%s CHARGE? %d own signals changed in 0.10s (#%d)",
			Diag.stamp(), #ev, Diag.charges))
	end
end

function Diag.fightScan(sec)
	if Diag.recording then
		Diag.setStatus("already recording")
		return false
	end
	if not (Diag.gui and Diag.gui.Parent) then
		if not Diag.ensureGui() then
			return false
		end
	end
	sec = sec or 5
	Diag.start()
	if not Diag.recording then
		return false
	end
	Diag.verbose = true
	Diag.fightOn = true
	Diag.inputLines = 0
	Diag.charges = 0
	Diag.selfPrev = nil
	Diag.selfNext = 0
	Diag.watchInput()
	local s0 = Diag.selfTake()
	Diag.selfPrev = s0
	Diag.selfPrevCount = count(s0)
	if not Fight.idle then
		Fight.idle = s0
		Diag.append(string.format("%s BASELINE %d snapshot keys taken as idle", Diag.stamp(), count(s0)))
	end
	Diag.append(string.format("%s FIGHT SCAN %.1fs :: charge signals + every remote + every key/touch --",
		Diag.stamp(), sec))
	Diag.setStatus(string.format("fight scan %.0fs - charge your ki now", sec))
	Diag.fightId = (Diag.fightId or 0) + 1
	local myId = Diag.fightId
	task.delay(sec, function()
		if Diag.fightId == myId and Diag.recording then
			Diag.stop(string.format("fight scan %.0fs", sec))
		end
	end)
	return true
end

-- AUTO FIGHT. Nothing is written down from outside the game: the state that means "I am
-- charging" is whatever differs from the idle snapshot taken when the scan starts, and a
-- press is whatever remote the client itself fires inside pressWin seconds of that flip.
-- The learned calls are what the fight loop will replay.
Fight = {
	pressWin = 0.25,
	learned = {},
	idle = nil,
	active = nil,
	onsets = 0,
	presses = 0,
	diff = 0,
	lastHold = 0,
}

function Fight.keyIsState(k)
	-- only attributes he carries and his own State bools; position, velocity, animation
	-- time and health move for reasons that have nothing to do with intent
	return (k:find("@", 1, true) ~= nil) or (k:find("V ", 1, true) == 1)
end

function Fight.stateDiff(snap)
	if not Fight.idle then
		return 0
	end
	local n = 0
	for k, v in pairs(snap) do
		if Fight.keyIsState(k) and Fight.idle[k] ~= nil and Fight.idle[k] ~= v then
			n = n + 1
		end
	end
	return n
end

function Fight.trackState(now, snap)
	local diff = Fight.stateDiff(snap)
	Fight.diff = diff
	if diff > 0 and not Fight.active then
		Fight.active = now
		Fight.onsets = Fight.onsets + 1
		Fight.presses = 0
		Diag.append(string.format("%s ONSET #%d his own state flipped -> watching %.2fs of his calls",
			Diag.stamp(), Fight.onsets, Fight.pressWin))
	elseif diff == 0 and Fight.active then
		Fight.lastHold = now - Fight.active
		Fight.active = nil
		Diag.append(string.format("%s RELEASE held %.2fs - %d calls inside the window",
			Diag.stamp(), Fight.lastHold, Fight.presses))
	end
end

function Fight.argText(a)
	local t = (typeof and typeof(a)) or type(a)
	if t == "Instance" then
		return "<" .. a.ClassName .. " " .. fullPath(a, 3) .. ">"
	elseif t == "buffer" then
		local len = 0
		pcall(function()
			len = buffer.len(a)
		end)
		return "<buffer " .. tostring(len) .. "B>"
	elseif t == "table" then
		return "<table>"
	elseif t == "Vector3" or t == "Vector2" then
		return string.format("(%.0f,%.0f,%.0f)", a.X or 0, a.Y or 0, a.Z or 0)
	end
	return tostring(a)
end

-- The remotes here are anonymous, so a path means nothing. Their identity is method + folder +
-- sibling index + arg count, and every log line and every saved recipe uses that.
function Fight.remoteId(obj)
	local kind, idx = nil, 0
	pcall(function()
		local par = obj.Parent
		local grand = par and par.Parent
		if grand and grand.Name == "Communication" then
			kind = par.Name
			local i = 0
			for _, ch in ipairs(par:GetChildren()) do
				i = i + 1
				if ch == obj then
					idx = i
					break
				end
			end
		end
	end)
	return kind, idx
end

function Fight.callKey(obj, method, n)
	local kind, idx = Fight.remoteId(obj)
	if kind then
		return string.format("%s %s#%d (%d arg)", method, kind, idx, n)
	end
	return string.format("%s %s (%d arg)", method, fullPath(obj), n)
end

-- RETROSPECTIVE LEARNING. The charge's ON call goes out once, at the instant his own State flag
-- flips; the bar only starts climbing several tenths of a second later. A window that opens on
-- the climb therefore misses the onset and records only the release - which is exactly "on0 off1,
-- won't recharge". So every call under Communication is kept in a short ring and fed backwards
-- into the learner the moment a window opens.
Fight.ring = {}

-- THE LAST INSTRUMENT. This ring records EVERY remote call the client makes - not only the ones under
-- Communication, which was the blind spot that let six charge edges pass with no call named.
function Fight.rememberAll(obj, method, ...)
	-- NOTHING in the namecall path may cost engine calls while no capture is running. Three IsA checks
	-- per remote call is exactly what froze his client at exec - so this recorder is inert until Capture
	-- is pressed, and then it only reads values it can already see.
	if not Diag.recording then
		return
	end
	if method ~= "FireServer" and method ~= "InvokeServer" then
		return
	end
	local now = os.clock()
	if now - (Fight.wideT or 0) >= 1 then
		Fight.wideT = now
		Fight.wideRate = 0
	end
	Fight.wideRate = (Fight.wideRate or 0) + 1
	Fight.wideN = (Fight.wideN or 0) + 1
	if (Fight.wideRate or 0) > 400 then
		return
	end
	local n = select("#", ...)
	local txt, boolv = {}, nil
	for i = 1, math.min(n, 6) do
		local v = select(i, ...)
		local tv = type(v)
		if tv == "boolean" or tv == "number" then
			txt[i] = tostring(v)
			if boolv == nil and tv == "boolean" then
				boolv = v
			end
		elseif tv == "string" then
			txt[i] = '"' .. (v:len() > 20 and v:sub(1, 20) or v) .. '"'
		else
			local okT, tn = pcall(function()
				return (typeof and typeof(v)) or tv
			end)
			txt[i] = tostring((okT and tn) or tv)
		end
	end
	local ring = Fight.wide
	local at = (Fight.wideAt or 0) + 1
	if at > 600 then
		at = 1
	end
	Fight.wideAt = at
	ring[at] = {
		t = now, method = method, tag = Diag.remoteTag(obj), obj = obj, txt = txt, n = n, bool = boolv,
	}
end

function Fight.remember(obj, method, ...)
	local par = obj.Parent
	local grand = par and par.Parent
	if not (grand and grand.Name == "Communication") then
		return
	end
	local n = select("#", ...)
	local a = {}
	for i = 1, math.min(n, 8) do
		a[i] = select(i, ...)
	end
	a[9] = nil
	table.insert(Fight.ring, { t = os.clock(), obj = obj, method = method, args = a, n = n })
	if #Fight.ring > 60 then
		table.remove(Fight.ring, 1)
	end
end

function Fight.noteRemote(obj, method, ...)
	if not Fight.active then
		return
	end
	local par = obj.Parent
	local grand = par and par.Parent
	if not (grand and grand.Name == "Communication") then
		-- Structure, not names. Anything outside Communication is the game's own UI and feature
		-- traffic: recording it means replaying it, and replaying UI remotes is what made the
		-- client stop answering clicks. Counted, so "it can't learn" names the channel instead.
		Fight.gateMiss = (Fight.gateMiss or 0) + 1
		local root = tostring((grand and grand.Name) or (par and par.Name) or obj.ClassName)
		Fight.rejected = Fight.rejected or {}
		Fight.rejected[root] = (Fight.rejected[root] or 0) + 1
		return
	end
	Fight.gateHit = (Fight.gateHit or 0) + 1
	local n = select("#", ...)
	local key = Fight.callKey(obj, method, n)
	if not Fight.learned[key] and Fight.countLearned() >= ((Fight.cfg or {}).recMaxCalls or 16) then
		return
	end
	local raw = {}
	local txt = {}
	local replayable = true
	local boolv = nil
	for i = 1, math.min(n, 8) do
		local a = select(i, ...)
		raw[i] = a
		txt[i] = Fight.argText(a)
		local t = (typeof and typeof(a)) or type(a)
		if t == "buffer" or t == "table" or t == "Instance" then
			-- only plain values are safe to fire again from our side
			replayable = false
		elseif boolv == nil and t == "boolean" then
			-- the client's own on/off flag says which end of the action this call is
			boolv = a
		end
	end
	local rec = Fight.learned[key]
	if not rec then
		rec = {
			obj = obj,
			method = method,
			raw = raw,
			txt = txt,
			n = n,
			seen = 0,
			bool = boolv,
			t = os.clock() - (Fight.active or os.clock()),
			replayable = replayable,
		}
		Fight.learned[key] = rec
		Diag.append(string.format("%s PRESS learned %s  args: %s%s", Diag.stamp(), key,
			table.concat(txt, ", "), replayable and "" or "  (not replayable)"))
	else
		rec.seen = rec.seen + 1
	end
	Fight.presses = Fight.presses + 1
end

function Fight.charging()
	return Fight.active ~= nil, Fight.diff
end

function Fight.summary()
	local lines = {}
	for k, rec in pairs(Fight.learned) do
		lines[#lines + 1] = string.format("%-4s %s x%d%s  %s",
			rec.bool == true and "ON" or (rec.bool == false and "OFF" or "?"), k, (rec.seen or 0) + 1,
			(rec.replayable and " [replay]" or " [watch]") .. (rec.stored and " [from disk]" or ""),
			table.concat(rec.txt, ", "))
	end
	table.sort(lines)
	return lines
end

-- ENERGY GOVERNOR. The bar and its ceiling are read, never timed: they are the IntValues
-- under his own character's State folder whose names end in "Energy" (a Max-prefixed twin is
-- the ceiling, otherwise the larger number is). A hold therefore lasts exactly as long as the
-- deficit needs instead of a guessed number of seconds.
-- Nothing is invented on the wire either: a hold only ever replays a call the client itself fired
-- with its own true flag - learned from his traffic this session, or read back from the recipe file.
-- starts OFF: he switches it on when he wants it, and nothing about charging happens until then
Fight.rechargeOn = false
Fight.blastOn = false
Fight.smashOn = false
Fight.trainKiOn = false     -- driven by Auto Train (was the old Train Ki toggle)
Fight.trainCombatOn = false -- driven by Auto Train (was the old Train Combat toggle)
Fight.autoTrainOn = false   -- Training > Auto Train (trains the lowest stat)
Fight.autoZenkaiOn = false  -- Training > Auto Zenkai (fires ZENKAI when all stats maxed)
Fight.trainFormOn = false   -- Best Form: auto-train first transforms into the owned mode with the
                            -- highest Training multiplier (ownership = children of Stats.Mode)
-- mirrors of the Dodge-local wanted-states, kept on the GLOBAL Fight so the autoload payload (built
-- before local Dodge is in scope) can carry ultra instinct + avoid across a hop like every other toggle
Fight.wantUltra = false
Fight.wantAvoid = false
Fight.blastNote = "auto blast off"
Fight.note = "not scanning"
Fight.wide = {}
Fight.wideAt = 0
Fight.c = {
	fired = {},
	scored = false,
	on = false,
	t0 = 0,
	e0 = 0,
	rate = 0,
	eta = 0,
	holds = 0,
	releases = 0,
	miss = 0,
	nextTry = 0,
	nextLearn = 0,
}

function Fight.say(msg)
	Fight.note = msg
	if Diag.recording then
		Diag.append(Diag.stamp() .. " " .. msg)
	end
end

-- Every place his OWN replicated values can live. Structure, not name lists: his character, the model
-- named after him directly under workspace, and the model named after him inside a container NAMED
-- "Workspace" - which is where his captures show it (Ugc.Workspace.<name>.State). One list on purpose:
-- two readers with different roots is exactly how file 35 could print STATE lines for a folder the
-- energy scan never looked in.
function Fight.myModels()
	local out = {}
	local nm = LocalPlayer and LocalPlayer.Name
	local ch = LocalPlayer and LocalPlayer.Character
	if ch then
		out[#out + 1] = ch
	end
	if not LocalPlayer then
		return out
	end
	local seen = {}
	local function add(m)
		if m and not seen[m] and m ~= ch then
			seen[m] = true
			out[#out + 1] = m
		end
	end
	-- his own Player object: some worlds keep the numbers under it (leaderstats), not under a model
	add(LocalPlayer)
	local byName = workspace:FindFirstChild(nm)
	add(byName)
	pcall(function()
		for _, c in ipairs(workspace:GetChildren()) do
			if c.Name == "Workspace" then
				add(c:FindFirstChild(nm))
				-- other worlds nest the map one level deeper: workspace.<map>.<name>
				for _, sub in ipairs(c:GetChildren()) do
					if sub ~= byName then
						local m2 = sub:FindFirstChild(nm)
						if m2 then
							add(m2)
						end
					end
				end
			end
		end
	end)
	-- nothing with a State folder yet: one bounded search, cached, then never again
	local hasState = false
	for _, m in ipairs(out) do
		if m:FindFirstChild("State") then
			hasState = true
			break
		end
	end
	if not hasState and (os.clock() - (Fight.modelSearched or 0)) > 15 then
		Fight.modelSearched = os.clock()
		pcall(function()
			for _, d in ipairs(scanList(workspace, 4, 1500)) do
				if d.Name == nm and d:FindFirstChild("State") then
					add(d)
					Fight.modelFound = true
					break
				end
			end
		end)
		Diag.append(string.format("%s MODELS searched workspace for %s: found %s", Diag.stamp(), tostring(nm),
			tostring(Fight.modelFound)))
	end
	return out
end

local function underMyModels(v)
	local ok, res = pcall(function()
		local roots = Fight.myModels()
		local p = v
		for _ = 1, 7 do
			p = p and p.Parent
			if p == nil then
				return false
			end
			for _, r in ipairs(roots) do
				if p == r then
					return true
				end
			end
		end
		return false
	end)
	return ok and res or false
end

function Fight.pairIdentity(v)
	local parts = {}
	local p = v
	pcall(function()
		for _ = 1, 5 do
			if p == nil then
				break
			end
			parts[#parts + 1] = tostring(p.Name)
			p = p.Parent
		end
	end)
	if #parts == 0 then
		return nil
	end
	return table.concat(parts, ".")
end

-- THE ENERGY READER. Four separate defects could each produce "it doesn't read energy correctly no
-- matter what", and all four are closed here:
--   * a cached pair was trusted while it had ANY parent - this game rebuilds the State folder, and the
--     old children stay parented, so alive-looking pointers read frozen numbers forever;
--   * with no Max twin, cur and mx became the SAME object and the ceiling was a high-water mark that
--     never resets - a ceiling learned on a 600 bar makes a 578 bar look nearly full for the rest of
--     the session, so it never recharges and never stops;
--   * with more than one *Energy / Max*Energy pair the choice depended on enumeration order and could
--     flip between samples;
--   * a failed scan left the panel showing the previous numbers, which look right and are not.
function Fight.energyVals()
	local cfg = Fight.cfg or {}
	local nowT = os.clock()
	local cur, mx = Fight.eCur, Fight.eMax
	if cur and mx then
		local okPair = true
		pcall(function()
			okPair = (type(mx.Value) == "number") and mx.Value > 0 and (type(cur.Value) == "number")
		end)
		if not (okPair and underMyModels(cur) and underMyModels(mx)) then
			Fight.eCur, Fight.eMax = nil, nil
		elseif nowT - (Fight.eChecked or 0) > (cfg.recRevalidate or 10) then
			Fight.eChecked = nowT
			if not underMyModels(cur) then
				Fight.eCur, Fight.eMax = nil, nil
			end
		end
		if Fight.eCur then
			return Fight.eCur, Fight.eMax, nil
		end
	end
	local gap = math.min(cfg.recScanMax or 8, 2 ^ math.min(Fight.eFails or 0, 3))
	if nowT - (Fight.eScan or 0) < gap then
		return nil
	end
	Fight.eScan = nowT
	Fight.eCur, Fight.eMax = nil, nil
	local found = {}
	for _, root in ipairs(Fight.myModels()) do
		pcall(function()
			local folder = root:FindFirstChild("State")
			if folder then
				for _, d in ipairs(folder:GetDescendants()) do
					if (d:IsA("IntValue") or d:IsA("NumberValue")) and d.Name:sub(-6) == "Energy" then
						found[#found + 1] = d
					end
				end
			end
		end)
	end
	if #found == 0 then
		Fight.eFails = (Fight.eFails or 0) + 1
		if Diag.recording and (Fight.eFails == 1 or Fight.eFails % 8 == 0) then
			Diag.append(string.format("%s ENERGY not found under State (3 roots tried, try %d)",
				Diag.stamp(), Fight.eFails))
		end
		return nil
	end
	-- The SAME bar can be reachable through two models (his character and the replicated model named
	-- after him). Pairing them as written produced two "pairs", and the refuse-to-guess rule below then
	-- refused to read energy at all - which is how the script got to "it just wont work". Pairs are
	-- keyed by the current value's NAME, first root wins; only genuinely different bars are ambiguity.
	local byName, pairsFound = {}, {}
	for _, a in ipairs(found) do
		for _, b in ipairs(found) do
			if a ~= b and a.Name == "Max" .. b.Name and not byName[b.Name] then
				byName[b.Name] = { cur = b, mx = a }
				pairsFound[#pairsFound + 1] = byName[b.Name]
			end
		end
	end
	table.sort(pairsFound, function(x, y)
		-- deterministic order so the ambiguity message and the learned-bar lookup are stable
		local xv, yv = 0, 0
		pcall(function()
			xv = x.mx.Value
			yv = y.mx.Value
		end)
		if xv ~= yv then
			-- biggest ceiling first: a half-empty bar on the real maximum is the one the governor
			-- can reason about; an inverted comparator here silently picks the smallest
			return xv > yv
		end
		return x.cur.Name < y.cur.Name
	end)
	local chosen, why = nil, nil
	if Fight.barKey then
		for _, pr in ipairs(pairsFound) do
			if Fight.pairIdentity(pr.cur) == Fight.barKey then
				chosen, why = pr, "learned-bar"
				break
			end
		end
	end
	if not chosen and #pairsFound == 1 then
		chosen, why = pairsFound[1], "only-pair"
	end
	if not chosen and #pairsFound > 1 then
		-- More than one *Energy pair and nothing learned yet. Any choice here is a guess, and a wrong
		-- guess is the bug he reports: the governor reasons about the wrong bar all session. So:
		-- refuse, say so, and wait for the one piece of evidence that settles it - which numeric
		-- climbs while his Charging flag is up. That identity is then saved and never guessed again.
		local names = {}
		for _, pr in ipairs(pairsFound) do
			names[#names + 1] = pr.cur.Name .. "=" .. tostring(pr.cur.Value) .. "/" .. tostring(pr.mx.Value)
		end
		if Diag.recording and (Fight.ambLog or 0) + 1 <= 3 then
			Fight.ambLog = (Fight.ambLog or 0) + 1
			Diag.append(string.format("%s ENERGY ambiguous: %d pairs (%s) - charge once by hand",
				Diag.stamp(), #pairsFound, table.concat(names, ", ")))
		end
		Fight.eFails = (Fight.eFails or 0) + 1
		return nil
	end
	if not chosen then
		Fight.eFails = (Fight.eFails or 0) + 1
		if Diag.recording then
			Diag.append(string.format("%s ENERGY %d value(s) named *Energy but no Max twin - ceiling unknown",
				Diag.stamp(), #found))
		end
		return nil, nil, found[1]
	end
	Fight.eCur, Fight.eMax = chosen.cur, chosen.mx
	Fight.eChecked = nowT
	local key = Fight.pairIdentity(chosen.cur)
	if key ~= Fight.barKeySeen then
		Fight.barKeySeen = key
		Diag.append(string.format("%s ENERGY pair (%s): %s=%s / %s=%s (%d pair(s), %d value(s))",
			Diag.stamp(), tostring(why), tostring(chosen.cur.Name), tostring(chosen.cur.Value),
			tostring(chosen.mx.Name), tostring(chosen.mx.Value), #pairsFound, #found))
	end
	return chosen.cur, chosen.mx, nil
end

function Fight.energy()
	local cur, mx, orphan = Fight.energyVals()
	if not cur and orphan then
		-- a value with no ceiling is not a bar: report it, never invent a ceiling for it
		local v = nil
		pcall(function()
			v = orphan.Value
		end)
		return v, nil
	end
	if not cur then
		return nil
	end
	local nowV, top
	local ok = pcall(function()
		nowV = cur.Value
		top = mx and mx.Value
	end)
	if not ok then
		Fight.eCur, Fight.eMax = nil, nil
		return nil
	end
	return nowV, top
end
function Fight.countPress(want)
	local n = 0
	for _, rec in pairs(Fight.learned) do
		if rec.replayable and rec.bool == want then
			n = n + 1
		end
	end
	return n
end

function Fight.countLearned()
	local n = 0
	for _ in pairs(Fight.learned) do
		n = n + 1
	end
	return n
end

function Fight.press(want, silent)
	-- TWO TIERS. PROVEN rows - seen around a charge edge, or shown to move the bar - are replayed
	-- together, which is what the client itself does. While nothing is proven yet, exactly ONE
	-- candidate goes out per round and the bar decides: the one that makes energy climb becomes the
	-- charge call and is saved; the others are dropped. That replaces the shape matcher, which could
	-- see six edges and still not recognise the call.
	local cfg = Fight.cfg or {}
	local keys, cands = {}, {}
	for k, rec in pairs(Fight.learned) do
		if rec.replayable and rec.bool == want then
			if rec.charge then
				keys[#keys + 1] = k
			elseif rec.cand then
				cands[#cands + 1] = k
			end
		end
	end
	table.sort(keys, function(a, b)
		local ra, rb = Fight.learned[a], Fight.learned[b]
		if (ra.n or 0) ~= (rb.n or 0) then
			return (ra.n or 0) < (rb.n or 0)
		end
		return tostring(a) < tostring(b)
	end)
	table.sort(cands, function(a, b)
		local ra, rb = Fight.learned[a], Fight.learned[b]
		if (ra.n or 0) ~= (rb.n or 0) then
			return (ra.n or 0) < (rb.n or 0)
		end
		return tostring(a) < tostring(b)
	end)
	if #keys == 0 and #cands > 0 and (Fight.blind or 0) < (cfg.blindMax or 12) then
		keys = { table.remove(cands, 1) }
		Fight.blind = (Fight.blind or 0) + 1
		Diag.append(string.format("%s CHARGETRY %d/%d %s", Diag.stamp(), Fight.blind,
			(cfg.blindMax or 12), tostring(keys[1])))
	end
	local fired = 0
	for _, k in ipairs(keys) do
		if fired >= ((Fight.cfg or {}).recMaxPress or 3) then
			break
		end
		local rec = Fight.learned[k]
		local args, txt = rec.raw, rec.txt
		Fight.c.fired = Fight.c.fired or {}
		Fight.c.fired[k] = true
		local n = math.min(rec.n, 8)
		local ok = pcall(function()
			if rec.method == "InvokeServer" then
				-- a function call waits for the server, so it must never run on our own beat
				coroutine.resume(coroutine.create(function()
					rec.obj:InvokeServer(table.unpack(args, 1, n))
				end))
			else
				rec.obj:FireServer(table.unpack(args, 1, n))
			end
		end)
		if ok then
			fired = fired + 1
			if not silent then
				Diag.append(string.format("%s PRESS replay %s  args: %s%s  energy %d/%d",
					Diag.stamp(), k, table.concat(txt, ", "), "",
					Fight.e or 0, Fight.top or 0))
			end
		end
	end
	return fired
end


-- THE RECIPE - exactly how the bar gets filled, read off the game and kept across execs, so from
-- the next exec on charging costs nothing. Identity (method + folder + sibling index + args) plus
-- the cadence that actually took it to the ceiling.
local RECIPE_FILE = "UmbraX/charge_calls.txt"
local RECIPE_FILE_OLD = "UltraInstinct/charge_calls.txt" -- pre-rename data, read once as a fallback

function Fight.argToken(a)
	local t = (typeof and typeof(a)) or type(a)
	if t == "boolean" then
		return tostring(a)
	elseif t == "number" then
		return string.format("%.6f", a)
	elseif t == "string" then
		return '"' .. a .. '"'
	end
	return nil
end

function Fight.tokenArg(tok)
	if tok == "true" then
		return true
	elseif tok == "false" then
		return false
	elseif tok:match("^-?%d+%.?%d*$") then
		return tonumber(tok)
	elseif tok:sub(1, 1) == '"' and tok:sub(-1) == '"' then
		return tok:sub(2, -2)
	end
	return nil
end

-- Hell, the Time Chamber and Yardrat are the SAME place id with DIFFERENT remote folders, so a recipe
-- keyed only by place was being replayed where its indices point at other actions. The fingerprint is
-- structural: how many remotes each channel holds here.
function Fight.worldFP()
	local ne, nf = 0, 0
	pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		local comm = rs and rs:FindFirstChild("Communication")
		local fe = comm and comm:FindFirstChild("Events")
		local ff = comm and comm:FindFirstChild("Functions")
		local le = fe and fe:GetChildren()
		local lf = ff and ff:GetChildren()
		ne, nf = le and #le or 0, lf and #lf or 0
	end)
	return string.format("%s:E%dF%d", tostring(game.PlaceId or 0), ne, nf)
end

function Fight.saveRecipe()
	if type(writefile) ~= "function" then
		return false
	end
	local lines = {}
	-- indices are per server: the file remembers which place it was earned in, and rows from another
	-- place are never fired (that is the "wrong remotes in hell" failure).
	lines[#lines + 1] = "PLACE " .. tostring(game.PlaceId or 0)
	lines[#lines + 1] = "WORLD " .. Fight.worldFP()
	-- indices move between servers even inside one world (Earth was Functions#9/Events#32 in file 37 and
	-- Functions#6/Events#52 in file 39), so a saved recipe is only trusted on the server that made it
	pcall(function()
		lines[#lines + 1] = "JOB " .. tostring(game.JobId or "")
	end)
	pcall(function()
		lines[#lines + 1] = "WORLDNAME " .. tostring(game.PlaceName or "?")
	end)
	if Fight.barKey then
		-- which numeric IS the bar, learned by watching it climb while Charging was up. Saved, so the
		-- next exec does not have to guess between two *Energy pairs (the "wrong bar all session" bug).
		lines[#lines + 1] = "BAR " .. Fight.barKey
	end
	for _, rec in pairs(Fight.learned) do
		if rec.replayable and rec.bool ~= nil then
			local kind, idx = Fight.remoteId(rec.obj)
			local toks, usable = {}, kind ~= nil
			for i = 1, rec.n do
				local t = Fight.argToken(rec.raw[i])
				if t == nil then
					usable = false
				end
				toks[#toks + 1] = t
			end
			if usable then
				lines[#lines + 1] = string.format("%s %s %d %s", rec.method, kind, idx, table.concat(toks, " "))
				if rec.charge then
					lines[#lines + 1] = string.format("PROVEN %s %s %d %d", rec.method, kind, idx, rec.n)
				end
			end
		end
	end
	if #lines == 0 then
		return false
	end
	pcall(function()
		if type(makefolder) == "function" then
			makefolder("UmbraX")
		end
		writefile(RECIPE_FILE, table.concat(lines, "\n") .. "\n")
	end)
	Fight.recipeN = #lines
	return true
end

function Fight.loadRecipe()
	if type(readfile) ~= "function" then
		return 0
	end
	local text = nil
	pcall(function()
		if type(isfile) ~= "function" or isfile(RECIPE_FILE) then
			text = readfile(RECIPE_FILE)
		end
		-- pre-rename data lived in UltraInstinct/; load it once so a fresh UmbraX build keeps learned calls
		if (not text or #text < 8) and (type(isfile) ~= "function" or isfile(RECIPE_FILE_OLD)) then
			text = readfile(RECIPE_FILE_OLD)
		end
	end)
	if not text then
		return 0
	end
	local comm = nil
	pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		comm = rs and rs:FindFirstChild("Communication")
	end)
	if not comm then
		return 0
	end
	local n, wrongPlace, seenPlace, seenWorld, curWorld = 0, 0, nil, nil, Fight.worldFP()
	local sameJob = true
	local proven = {}
	for line in text:gmatch("[^\n]+") do
		local pm, pk, pi, pn = line:match("^PROVEN%s+(%S+)%s+(%S+)%s+(%d+)%s+(%d+)")
		if pm then
			proven[string.format("%s %s#%d (%d arg)", pm, pk, tonumber(pi), tonumber(pn))] = true
		end
	end
	for line in text:gmatch("[^\n]+") do
		local pid = line:match("^PLACE%s+(%d+)")
		if pid then
			seenPlace = pid
		end
		local wl = line:match("^WORLD%s+(%S+)")
		if wl then
			seenWorld = wl
		end
		local jid = line:match("^JOB%s+(.*)$")
		if jid ~= nil then
			sameJob = (jid ~= "") and (jid == tostring(game.JobId or "")) or false
		end
		local barKey = line:match("^BAR%s+(.+)$")
		if barKey then
			Fight.barKey = barKey
		end
		local method, kind, idx, rest = line:match("^(%S+)%s+(%S+)%s+(%d+)%s*(.*)$")
		local folder = method and comm:FindFirstChild(kind)
		local obj = folder and folder:GetChildren()[tonumber(idx)]
		if obj and (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction"))
			and (method == "FireServer" or method == "InvokeServer") then
			local raw, txt, boolv, i, usable = {}, {}, nil, 0, true
			for tok in (rest .. " "):gmatch("(%S+)") do
				i = i + 1
				local v = Fight.tokenArg(tok)
				if v == nil then
					usable = false
				end
				raw[i] = v
				txt[i] = tostring(v)
				if boolv == nil and type(v) == "boolean" then
					boolv = v
				end
			end
			if (seenPlace and seenPlace ~= tostring(game.PlaceId or 0))
				or (seenWorld and seenWorld ~= curWorld) then
				wrongPlace = wrongPlace + 1
			elseif usable and boolv ~= nil and i > 0 then
				local key = string.format("%s %s#%d (%d arg)", method, kind, tonumber(idx), i)
				Fight.learned[key] = {
					obj = obj, method = method, raw = raw, txt = txt, n = i, seen = 0,
					bool = boolv, t = 0, replayable = true, stored = true,
					charge = (proven[key] and sameJob) or nil,
					cand = (proven[key] and not sameJob) or nil,
				}
				n = n + 1
			end
		end
	end
	Fight.recipeLoaded = n
	Fight.recipeWrongPlace = wrongPlace
	if sameJob == false then
		Diag.append(string.format("%s RECIPE from an earlier server - kept as candidates, verifying by result",
			Diag.stamp()))
	end
	if wrongPlace > 0 then
		Diag.append(string.format("%s RECIPE %d row(s) belong to another world (%s, this is %s) - not used",
			Diag.stamp(), wrongPlace, tostring(seenWorld), curWorld))
	end
	return n
end

function Fight.recipeLine()
	local cfg = Fight.cfg or {}
	return string.format("RECIPE %d call(s) - from disk %d - cadence %.2fs - holds %d to-full %d - +%.0f/s",
		Fight.countLearned(), Fight.recipeLoaded or 0, cfg.recPumpWait or 0.2,
		Fight.c.holds or 0, Fight.c.fulls or 0, Fight.c.rate or 0)
end

-- PASSIVE LEARNING. A manual Scan 5s every exec is a tax nobody should pay, and watching for
-- the bar to jump is a threshold nobody can set: so while the charge call is unknown, a private
-- tap on his FireServer/InvokeServer traffic stays open and records whatever he fires.
function Fight.hookTrain()
	-- The drill tell has to be available OUTSIDE a capture, or the training pause only works while
	-- he is recording. Listening is not talking: nothing here is replayed, and the callback does one
	-- string test. Bound once per client, across re-execs, through getgenv.
	local g = (type(getgenv) == "function") and getgenv() or nil
	if g and g.UI_TRAIN_HOOK then
		Fight.trainBound = true
		return true
	end
	local comm
	pcall(function()
		comm = game:GetService("ReplicatedStorage"):FindFirstChild("Communication")
	end)
	local ev = comm and comm:FindFirstChild("Events")
	if not ev then
		return false
	end
	local conns, n = {}, 0
	for _, d in ipairs(ev:GetChildren()) do
		if d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent") then
			local ok = pcall(function()
				conns[#conns + 1] = d.OnClientEvent:Connect(function(a1)
					if type(a1) == "string" and a1:find("TrainVfx") then
						Fight.trainVfx = os.clock()
					end
				end)
			end)
			if ok then
				n = n + 1
			end
		end
	end
	if n > 0 and g then
		g.UI_TRAIN_HOOK = conns
	end
	Fight.trainBound = n > 0
	return n > 0
end


function Fight.threat()
	return Fight.lastThreat and Fight.lastThreat() or 0
end


local function fmtTok(v)
	local tv = type(v)
	if tv == "boolean" then
		return tostring(v)
	elseif tv == "number" then
		return string.format("%.4g", v)
	elseif tv == "string" then
		return '"' .. (v:len() > 20 and v:sub(1, 20) or v) .. '"'
	end
	return tv
end

-- the charge edge, read inside the beat: the BoolValue mirror and the attribute the game actually
-- writes (file 36: UserSkill="ChargeState" moved while State.Charging never did). Nothing is fired
-- here; it only decides whether the marker changed.
local function probeEdge(now)
	local on = Fight.chargeFlag() == true
	local why = on and "State.Charging" or nil
	if not on then
		for _, root in ipairs(Fight.myModels()) do
			pcall(function()
				for k, v in pairs(root:GetAttributes()) do
					local tv = type(v)
					if (tv == "string" and v == "ChargeState")
						or (((tv == "boolean" and v == true) or (tv == "string" and v == "true"))
							and tostring(k):lower():find("charg") ~= nil) then
						on, why = true, tostring(k) .. "=" .. tostring(v)
							Fight.flagSeen = true
					end
				end
			end)
		end
	end
	return on, why
end

-- an edge happened: print the calls that surrounded it, newest context first, from the ring the
-- learner already keeps. Identity is folder + sibling index (the anonymous remotes have no names).
-- THE RECIPE, TAKEN FROM ONE EDGE. File 37 (2026-12-05, three independent charges, same server) is
-- unambiguous: the client opens charging with Functions#n ("", true) plus Events#m (true, true) about
-- 0.3 s BEFORE State.Charging flips, and closes it with Events#m (false) - one argument - about 0.3 s
-- BEFORE the flag falls. Same shapes in every capture, different indices, so identity is the SHAPE and
-- it is written down the moment it is seen. No per-exec learning, no guessed boolean flip.
function Fight.learnFromEdge(now, on)
	local got = 0
	for _, e in ipairs(Fight.ring) do
		local dt = e.t - now
		if dt >= -1.4 and dt <= 0.6 and e.method == "FireServer" then
			local kind = Fight.remoteId(e.obj)
			local a, want = e.args, false
			for i = 1, e.n do
				if type(a[i]) == "boolean" then
					want = true
				end
			end
			if want then
				local key = Fight.callKey(e.obj, e.method, e.n)
				local rec = Fight.learned[key]
				if not rec then
					local txt = {}
					for i = 1, e.n do
						txt[i] = tostring(Fight.argToken(e.args[i]) or type(e.args[i]))
					end
					rec = {
						obj = e.obj,
						method = e.method,
						raw = a,
						txt = txt,
						n = e.n,
						seen = 1,
						bool = (function()
							if type(a[1]) == "boolean" then
								return a[1]
							end
							return a[2]
						end)(),
						t = 0,
						replayable = true,
						cand = true,
						-- a real charge edge IS the proof: the row that carried the game's own start or
						-- stop is proven, so one press by him enables auto charge
						charge = (on and ((type(a[1]) == "boolean" and a[1] == true) or a[2] == true))
							or ((not on) and e.n == 1 and a[1] == false) or nil,
					}
					Fight.learned[key] = rec
				else
					rec.seen = (rec.seen or 0) + 1
					rec.cand = true
					if (on and ((type(a[1]) == "boolean" and a[1] == true) or a[2] == true))
						or ((not on) and e.n == 1 and a[1] == false) then
						rec.charge = true
					end
				end
				got = got + 1
			end
		end
	end
	-- Whatever else the client fired around the edge, anywhere in the game, is reported. Rows outside
	-- Communication are evidence only: firing UI remotes is what made the client stop answering
	-- clicks, so they never become pressable.
	local seenTag = {}
	for _, e in ipairs(Fight.wide) do
		local dt = e and e.t and (e.t - now) or nil
		if dt and dt >= -2.0 and dt <= 0.8 and e.bool ~= nil and not seenTag[e.tag] then
			seenTag[e.tag] = true
			local under = false
			pcall(function()
				local par = e.obj and e.obj.Parent
				under = (par and par.Parent and par.Parent.Name == "Communication") or false
			end)
			if under then
				local key = string.format("%s %s (%d arg)", e.method, e.tag, e.n)
				if not Fight.learned[key] then
					Fight.learned[key] = {
						obj = e.obj, method = e.method, raw = {}, txt = e.txt, n = e.n, seen = 1,
						bool = e.bool, t = 0, replayable = true, cand = true,
					}
					got = got + 1
				else
					Fight.learned[key].cand = true
				end
			else
				Fight.wideCand = Fight.wideCand or {}
				Fight.wideCand[#Fight.wideCand + 1] = {
					dt = dt, line = string.format("%s %s (%d arg)  %s", e.method, e.tag, e.n,
						table.concat(e.txt, ", ")),
				}
			end
		end
	end
	if got > 0 then
		Fight.recipeSaved = nil
		local saved = Fight.saveRecipe()
		Diag.append(string.format("%s CHARGERECIPE %d call(s) taken from the edge - saved %s - on %d off %d",
			Diag.stamp(), got, tostring(saved), Fight.countPress(true), Fight.countPress(false)))
	end
	return got
end

function Diag.chargeBlock(prev, on, why, now, n)
	Diag.append(string.format("%s ==== CHARGE #%d %s -> %s (%s) ====", Diag.stamp(), n,
		tostring(prev), tostring(on), tostring(why or "marker")))
	local rows, shown = {}, 0
	for _, e in ipairs(Fight.ring) do
		local dt = e.t - now
		if dt >= -1.4 and dt <= 0.6 then
			rows[#rows + 1] = { dt = dt, e = e }
		end
	end
	table.sort(rows, function(a, b)
		return a.e.t < b.e.t
	end)
	for _, r in ipairs(rows) do
		if shown >= 30 then
			Diag.append(string.format("      ... %d more call(s) in the window", #rows - shown))
			break
		end
		shown = shown + 1
		local e = r.e
		local toks = {}
		for i = 1, math.min(e.n, 6) do
			toks[i] = fmtTok(e.args[i])
		end
		local kind, idx = Fight.remoteId(e.obj)
		Diag.append(string.format("      %+.3fs %s %s#%d (%d arg)  %s", r.dt, tostring(e.method),
			tostring(kind or "?"), idx or 0, e.n, table.concat(toks, ", ")))
	end
	if shown == 0 then
		Diag.append("      no Communication call within 1.4s - written by replication, or unrecorded")
	end
	if Fight.wideCand then
		local rows = {}
		for _, c in ipairs(Fight.wideCand) do
			rows[#rows + 1] = c
		end
		table.sort(rows, function(a, b)
			return a.dt < b.dt
		end)
		Diag.append(string.format("      anywhere in the game, %d remote call(s) in the window:", #rows))
		local printed, last = 0, nil
		for _, c in ipairs(rows) do
			if c.line ~= last then
				printed = printed + 1
				if printed > 20 then
					Diag.append("      ... more rows counted, not printed")
					break
				end
				Diag.append(string.format("      W %+.3fs %s", c.dt, c.line))
				last = c.line
			end
		end
		Fight.wideCand = nil
	end
	Diag.append(string.format("      energy %s/%s - pair %s - ring %d call(s) kept",
		tostring(Fight.e), tostring(Fight.top), tostring(Fight.barKey or "not learned"), #Fight.ring))
	Fight.learnFromEdge(now, on)
end

function Fight.chargeFlag()
	-- His own State/Charging BoolValue - the same State folder the Energy numbers come from, and
	-- the flag the STATE watcher prints for every player in a capture.
	local roots = Fight.myModels()
	local flag = nil
	for _, root in ipairs(roots) do
		pcall(function()
			local folder = root:FindFirstChild("State")
			local v = folder and folder:FindFirstChild("Charging")
			-- typeof is not guaranteed on every executor; an unguarded call made this reader return
			-- nil silently, which is indistinguishable from "not charging"
			if v and (((typeof and typeof(v.Value)) or type(v.Value)) == "boolean") then
				flag = v
			end
		end)
		if flag then
			return flag.Value
		end
	end
	return nil
end

function Fight.trueFlags(maxAge)
	-- Which of his own State BoolValues are ON right now, by name, cached. Nothing here claims to
	-- know which one means "training": the capture prints the list against every dodge and every
	-- charge, and whichever name shows up only while the drill runs IS the tell. Read at most once
	-- per maxAge seconds, so a burst of hops costs one scan.
	local now = os.clock()
	if Fight.flagsT and now - Fight.flagsT < (maxAge or 0.5) then
		return Fight.flagsS or ""
	end
	Fight.flagsT = now
	local roots = {}
	local ch = LocalPlayer and LocalPlayer.Character
	if ch then
		roots[#roots + 1] = ch
	end
	if LocalPlayer then
		local byName = workspace:FindFirstChild(LocalPlayer.Name)
		if byName and byName ~= ch then
			roots[#roots + 1] = byName
		end
	end
	local names = {}
	for _, root in ipairs(roots) do
		pcall(function()
			local folder = root:FindFirstChild("State")
			if folder then
				for _, d in ipairs(folder:GetChildren()) do
					if d:IsA("BoolValue") and d.Value == true then
						names[#names + 1] = d.Name
					end
				end
			end
		end)
	end
	table.sort(names)
	Fight.flagsS = table.concat(names, ",")
	return Fight.flagsS
end

function Fight.training()
	-- THE DRILL TELL, measured not guessed. Capture 28 (place 15669378828): at 14.18s the inbound
	-- payload "DefenseTrainVfx" arrives in the SAME frame that a player's State/Defense flips true,
	-- and it is still true at the next capture start. So his own State/<trainFlag> BoolValue says
	-- whether he is standing in the trainer - no keyboard, no simulated R, no remote replay.
	local cfg = Fight.cfg or {}
	local name = cfg.trainFlag
	if not name or name == "" then
		return false
	end
	local now = os.clock()
	if Fight.trainT and now - Fight.trainT < 0.25 then
		return Fight.trainOn
	end
	Fight.trainT = now
	local ch = LocalPlayer and LocalPlayer.Character
	local roots = {}
	if ch then
		roots[#roots + 1] = ch
	end
	if LocalPlayer then
		local byName = workspace:FindFirstChild(LocalPlayer.Name)
		if byName and byName ~= ch then
			roots[#roots + 1] = byName
		end
	end
	local on = false
	for _, root in ipairs(roots) do
		pcall(function()
			local folder = root:FindFirstChild("State")
			local v = folder and folder:FindFirstChild(name)
			if v and typeof(v.Value) == "boolean" and v.Value == true then
				on = true
			end
		end)
	end
	local drillAge = Fight.trainVfx and now - Fight.trainVfx or nil
	if on then
		-- A bare flag is NOT proof. Capture 28 shows another player sitting in the server with his
		-- State.Defense already true from the first frame, so pausing on the flag alone would blind
		-- the dodge and stop Auto Charge for no reason. Training counts only while the drill itself
		-- is announcing: a *TrainVfx payload seen in the last trainVfxWindow seconds.
		on = drillAge ~= nil and drillAge < (cfg.trainVfxWindow or 20)
	end
	local prev = Fight.trainOn
	Fight.trainOn = on
	if prev ~= nil and prev ~= on then
		Fight.trainN = (Fight.trainN or 0) + 1
		Diag.append(string.format("%s TRAIN %s - State.%s flag - drill %s - hops skipped %d",
			Diag.stamp(), on and "ON" or "off", name,
			(drillAge and string.format("%.1fs ago", drillAge) or "never seen"), Dodge.trainSkips or 0))
	end
	return on
end

-- THE CHARGE LOOP - the standalone's proven shape, run in its OWN coroutine. The GUI version was dead
-- for one reason: this work ran inside the Heartbeat, and task.wait yields a heartbeat thread, so the
-- state machine never advanced. The beat now only samples; nothing in it sleeps or sends.
-- THE GAME'S OWN CHARGE BUTTON. He found it: PlayerGui.MobileInterface.Buttons.PowerUp, and the game's
-- own notification says "Hold ... to charge". Holding that control is the honest way to charge - no
-- remote indices, nothing to learn, and it works in every world and on every server, because it is the
-- press a player makes.
local BTN_NAMES = { "PowerUp", "Powerup", "Charge" }
local btnRef, btnHeld = nil, nil

function Fight.findBtn()
	if btnRef then
		return btnRef
	end
	local roots = {}
	pcall(function()
		roots = { LocalPlayer:FindFirstChild("PlayerGui"), game:GetService("CoreGui") }
	end)
	for _, root in ipairs(roots) do
		if root then
			local queue, n = { { root, 0 } }, 0
			while n < 1200 and #queue > 0 do
				n = n + 1
				local it = table.remove(queue, 1)
				local obj, d = it[1], it[2]
				local kids
				pcall(function()
					kids = obj:GetChildren()
				end)
				if type(kids) == "table" and d < 6 then
					for _, c in ipairs(kids) do
						local cls
						pcall(function()
							cls = c.ClassName
						end)
						if cls == "TextButton" or cls == "ImageButton" then
							for _, want in ipairs(BTN_NAMES) do
								if tostring(c.Name) == want then
									btnRef = c
									return btnRef
								end
							end
						end
						queue[#queue + 1] = { c, d + 1 }
					end
				end
			end
		end
	end
	return nil
end

local function btnFire(obj, ev, arg)
	pcall(function()
		local sig = obj[ev]
		if sig and sig.Fire then
			sig:Fire(arg)
		end
	end)
end

-- CHARGE BY KEY: ControlList says PowerUp = C HOLD, and the dispatcher is the door the ki blast just
-- proved works in this client. Holding that key through handleInput charges without a recipe file,
-- without per-server remote indices and without searching - so it works in every world.
function Fight.dispHold()
	local key = Fight.controlKey("PowerUp")
	local f, s = Fight.dispatcher()
	if not f or key == nil then
		return false
	end
	local ok = pcall(function()
		f(s, nil, false, {
			KeyCode = key,
			IsMobile = true,
			UserInputState = Enum.UserInputState.Begin,
		})
	end)
	if ok then
		Fight.dispKey = key
	end
	return ok
end

function Fight.dispRelease()
	local f, s = Fight.dispFn, Fight.dispSelf
	local key = Fight.dispKey
	if not f or key == nil then
		return false
	end
	pcall(function()
		f(s, nil, false, {
			KeyCode = key,
			IsMobile = true,
			UserInputState = Enum.UserInputState.End,
		})
	end)
	Fight.dispKey = nil
	return true
end

function Fight.btnPress()
	local b = btnRef or Fight.findBtn()
	if not b then
		return false
	end
	btnRef = b
	if btnHeld then
		return true
	end
	btnFire(b, "InputBegan", { UserInputType = Enum.UserInputType.Touch })
	btnFire(b, "MouseButton1Down", Vector2.new(0, 0))
	btnHeld = { t = os.clock() }
	return true
end

function Fight.btnRelease(why)
	if not btnHeld then
		return false
	end
	btnHeld = nil
	btnFire(btnRef, "MouseButton1Up", Vector2.new(0, 0))
	btnFire(btnRef, "InputEnded", { UserInputType = Enum.UserInputType.Touch })
	Diag.append(string.format("%s BTN released (%s)", Diag.stamp(), tostring(why)))
	return true
end

-- verified once per session: hold it and watch the game's own answer
function Fight.btnTest()
	local before = Fight.e or 0
	if not Fight.btnPress() then
		return false
	end
	local t0 = os.clock()
	while os.clock() - t0 < 1.6 do
		if Fight.chargeFlag() == true then
			return true
		end
		local ev = Fight.energy()
		if ev and ev > before + 1 then
			return true
		end
		task.wait(0.15)
	end
	Fight.btnRelease("no charging seen")
	return false
end

Fight.ac = {
	st = "idle",
	t0 = 0,
	nextKeep = 0,
	nextTry = 0,
	lastVal = 0,
	lastRise = 0,
	tries = 0,
	onRows = nil,
	offRows = nil,
	useBtn = nil,
	btnTried = false,
}

function Fight.acStep(now)
	local cfg = Fight.cfg or {}
	local ac = Fight.ac
	if not ac.onRows or #ac.onRows == 0 then
		ac.onRows = Fight.acRows(true)
	end
	local e, top = Fight.energy()
	top = top or Fight.maxSeen
	if not e or not top or top <= 0 then
		Fight.note = "energy unreadable"
		task.wait(0.5)
		return
	end
	Fight.e, Fight.top = e, top
	if Fight.training() then
		if ac.st == "hold" then
			Fight.stopCharge("training")
		end
		Fight.note = "training - charge paused"
		task.wait(0.4)
		return
	end
	if ac.st == "hold" then
		local ceiling = top
		if now - ac.t0 > (cfg.acHoldMax or 25) then
			Fight.stopCharge("time cap")
			return
		end
		if e >= ceiling * (cfg.acStopPct or 90) / 100 then
			Fight.stopCharge("full")
			return
		end
		if now >= ac.nextKeep then
			ac.nextKeep = now + (cfg.acKeep or 0.2)
			if ac.useDisp then
				-- the key is already held: re-pressing every tick is a pulse, not a hold. Send Begin
				-- again only if the bar actually stopped moving.
				if now - ac.lastRise > (cfg.acRepress or 1.0) then
					Fight.dispHold()
				end
			elseif ac.useBtn then
				Fight.btnPress()
			else
				Fight.acSend(ac.onRows)
			end
		end
		if e > ac.lastVal then
			ac.lastVal = e
			ac.lastRise = now
		elseif now - ac.lastRise > (cfg.acStall or 6) then
			Fight.stopCharge("stalled")
			ac.nextTry = now + 3
			return
		end
		Fight.note = string.format("charging %d/%d", e, ceiling)
		task.wait(cfg.acSample or 0.15)
		return
	end
	if e > top * (cfg.acStartPct or 10) / 100 then
		Fight.note = string.format("idle %d/%d", e, top)
		task.wait(0.4)
		return
	end
	if now < ac.nextTry then
		task.wait(0.2)
		return
	end
	-- THE KEY FIRST: the dispatcher is proven (the blast uses it), the button press is not (sig.Fire is
	-- blocked on this executor), and remotes are per-server. Order = key, button, recipe/search.
	if not ac.btnTried then
		ac.btnTried = true
		if Fight.dispHold() then
			ac.useDisp = true
			Fight.dispRelease()
			Diag.append(string.format("%s CHARGEKEY PowerUp hold works - no recipe needed", Diag.stamp()))
		else
			ac.useDisp = false
			ac.useBtn = Fight.btnTest()
			Diag.append(string.format("%s BTN %s", Diag.stamp(),
				ac.useBtn and "holds the game's PowerUp button" or "button unusable - using remotes"))
		end
	end
	if not ac.useDisp and not ac.useBtn and #ac.onRows == 0 then
		Fight.note = "finding call..."
		if not Fight.acSearch(now) then
			ac.nextTry = now + 20
			Fight.note = "press charge once"
			return
		end
	end
	ac.st = "hold"
	ac.t0 = now
	ac.lastVal = e
	ac.lastRise = now
	ac.nextKeep = now + (cfg.acKeep or 0.2)
	Fight.c.on = true
	Fight.c.t0 = now
	Fight.c.e0 = e
	if ac.useDisp then
		Fight.dispHold()
	elseif ac.useBtn then
		Fight.btnPress()
	else
		Fight.acSend(ac.onRows)
	end
	Fight.say(string.format("charging %d/%d (under %d%%)", e, top, cfg.acStartPct or 10))
end

function Fight.acStart()
	Fight.acToken = (Fight.acToken or 0) + 1
	local my = Fight.acToken
	Fight.ac.st = "idle"
	Fight.ac.nextTry = 0
	Fight.ac.tries = 0
	task.spawn(function()
		while Fight.acToken == my do
			if Fight.rechargeOn then
				local ok, err = pcall(Fight.acStep, os.clock())
				if not ok then
					Diag.append(string.format("%s AC ERROR %s", Diag.stamp(), tostring(err)))
					task.wait(1)
				end
			else
				if Fight.ac.st == "hold" then
					Fight.stopCharge("toggle off")
				end
				Fight.note = "auto charge off"
				task.wait(0.3)
			end
		end
	end)
end

function Fight.acRows(want)
	local rows = {}
	for _, rec in pairs(Fight.learned) do
		if rec.replayable and rec.charge and rec.bool == want then
			rows[#rows + 1] = { r = rec.obj, m = rec.method, a = rec.raw, n = rec.n }
		end
	end
	return rows
end

function Fight.acSend(rows)
	local n = 0
	for _, c in ipairs(rows or {}) do
		if c.m == "keepaliveOf" then
			-- pairing hint only: the real keepalive is learned by acLearnKeepalive
		else
		local ok = pcall(function()
			if c.m == "InvokeServer" then
				coroutine.resume(coroutine.create(function()
					c.r:InvokeServer(table.unpack(c.a, 1, c.n or #c.a))
				end))
			else
				c.r:FireServer(table.unpack(c.a, 1, c.n or #c.a))
			end
		end)
		if ok then
			n = n + 1
			Fight.acSends = (Fight.acSends or 0) + 1
		end
		end
	end
	return n
end

function Fight.acRelease(now)
	local cfg = Fight.cfg or {}
	if not Fight.ac.offRows or #Fight.ac.offRows == 0 then
		Fight.ac.offRows = Fight.acRows(false)
	end
	if #Fight.ac.offRows > 0 then
		Fight.acSent = Fight.acSend(Fight.ac.offRows)
		return Fight.acSent
	end
	-- unknown here: find the release by the flag, not by the bar. At the ceiling every call would look
	-- like a release, and probing before charging would end the charge being measured.
	local comm = nil
	pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		comm = rs and rs:FindFirstChild("Communication")
	end)
	local folder = comm and comm:FindFirstChild("Events")
	local list = folder and folder:GetChildren() or {}
	local tries = 0
	for i = 1, math.min(#list, cfg.acMaxTries or 14) do
		if tries >= (cfg.acMaxTries or 14) then
			break
		end
		tries = tries + 1
		Fight.acSends = (Fight.acSends or 0) + 1
		pcall(function()
			list[i]:FireServer(false)
		end)
		local t1 = os.clock()
		local off = false
		while os.clock() - t1 < 0.8 do
			if Fight.chargeFlag() ~= true then
				off = true
				break
			end
			task.wait(0.1)
		end
		if off then
			Fight.ac.offRows = { { r = list[i], m = "FireServer", a = { false }, n = 1 } }
			local key = string.format("FireServer Events#%d (1 arg)", i)
			local rec = Fight.learned[key]
			if rec then
				rec.charge = true
				rec.bool = false
			else
				Fight.learned[key] = {
					obj = list[i], method = "FireServer", raw = { false }, txt = { "false" }, n = 1,
					seen = 1, bool = false, t = 0, replayable = true, charge = true,
				}
			end
			Fight.saveRecipe()
			Diag.append(string.format("%s ACRELEASE found %s - saved", Diag.stamp(), key))
			break
		end
	end
	return Fight.acSent or 0
end

function Fight.acSearch(now)
	local cfg = Fight.cfg or {}
	local comm = nil
	pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		comm = rs and rs:FindFirstChild("Communication")
	end)
	if not comm then
		return false
	end
	local ff = comm:FindFirstChild("Functions")
	local fe = comm:FindFirstChild("Events")
	local lf = ff and ff:GetChildren() or {}
	-- charging starts with a FUNCTIONS call ("", true) AND an EVENTS keepalive (true, ...). Firing one
	-- alone does nothing, which is why a per-call search "found nothing" while the game was never asked.
	for i = 1, math.min(#lf, cfg.acMaxTries or 14) do
		local before = Fight.e or 0
		local flagBefore = Fight.chargeFlag()
		Fight.acSend({
			{ r = lf[i], m = "FireServer", a = { "", true }, n = 2 },
			{ r = fe, m = "keepaliveOf", a = { i }, n = 1 },
		})
		local t1 = os.clock()
		local hit = false
		while os.clock() - t1 < 1.0 do
			local ev = Fight.energy()
			if Fight.chargeFlag() == true or (ev and ev > before + 1) then
				hit = true
				break
			end
			task.wait(0.1)
		end
		if hit then
			Fight.ac.tries = (Fight.ac.tries or 0) + 1
			local onsetKey = string.format("FireServer Functions#%d (2 arg)", i)
			Fight.learned[onsetKey] = Fight.learned[onsetKey] or {
				obj = lf[i], method = "FireServer", raw = { "", true }, txt = { '""', "true" }, n = 2,
				seen = 1, bool = true, t = 0, replayable = true,
			}
			Fight.learned[onsetKey].charge = true
			Fight.learned[onsetKey].obj = lf[i]
			-- the keepalive is the Events index two before the release, per four of his five worlds;
			-- confirm it by the flag before trusting it
			local ka = Fight.acLearnKeepalive(i)
			Fight.ac.onRows = { Fight.learned[onsetKey] and { r = lf[i], m = "FireServer", a = { "", true }, n = 2 } }
			if ka then
				Fight.ac.onRows[#Fight.ac.onRows + 1] = ka
			end
			Fight.saveRecipe()
			Diag.append(string.format("%s ACFOUND onset %s%s - charging state confirmed", Diag.stamp(), onsetKey,
				(ka and (" + " .. tostring(ka.tag))) or " (no keepalive identified)"))
			return true
		end
		Fight.ac.tries = (Fight.ac.tries or 0) + 1
		task.wait(cfg.acTryGap or 0.45)
		if (Fight.ac.tries or 0) >= (cfg.acMaxTries or 14) then
			break
		end
	end
	Diag.append(string.format("%s ACFAILED nothing started charging in %d tries", Diag.stamp(),
		Fight.ac.tries or 0))
	return false
end

-- the events channel that keeps charging alive: candidate = release index - 2, verified by the flag
function Fight.acLearnKeepalive(onsetIdx)
	local cfg = Fight.cfg or {}
	local comm = nil
	pcall(function()
		comm = game:GetService("ReplicatedStorage"):FindFirstChild("Communication")
	end)
	local fe = comm and comm:FindFirstChild("Events")
	local le = fe and fe:GetChildren() or {}
	if #le == 0 then
		return nil
	end
	-- find the release first: whichever Events(i):FireServer(false) drops the charging flag
	local relIdx = nil
	for i = 1, math.min(#le, cfg.acMaxTries or 14) do
		local before = Fight.chargeFlag()
		Fight.acSends = (Fight.acSends or 0) + 1
		pcall(function()
			le[i]:FireServer(false)
		end)
		local t1 = os.clock()
		while os.clock() - t1 < 0.6 do
			if before == true and Fight.chargeFlag() ~= true then
				relIdx = i
				break
			end
			task.wait(0.1)
		end
		if relIdx then
			local key = string.format("FireServer Events#%d (1 arg)", relIdx)
			Fight.learned[key] = {
				obj = le[relIdx], method = "FireServer", raw = { false }, txt = { "false" }, n = 1,
				seen = 1, bool = false, t = 0, replayable = true, charge = true,
			}
			break
		end
		task.wait(0.12)
	end
	if not relIdx then
		return nil
	end
	local guess = relIdx - 2
	if guess < 1 or guess > #le then
		return nil
	end
	local key = string.format("FireServer Events#%d (2 arg)", guess)
	Fight.learned[key] = {
		obj = le[guess], method = "FireServer", raw = { true, true }, txt = { "true", "true" }, n = 2,
		seen = 1, bool = true, t = 0, replayable = true, charge = true,
	}
	return { r = le[guess], m = "FireServer", a = { true, true }, n = 2, tag = key }
end
function Fight.stopCharge(reason)
	local now = os.clock()
	if Fight.ac.useDisp then
		Fight.dispRelease()
	else
		Fight.btnRelease(reason)
	end
	if Fight.ac.st == "hold" then
		local n = Fight.ac.useDisp and 0 or Fight.acRelease(now)
		Fight.ac.st = "idle"
		Fight.ac.nextTry = now + 1.5
		Fight.c.on = false
		Fight.say(string.format("charge off (%s) released with %d call(s) at %d/%d", reason, n,
			Fight.e or 0, Fight.top or 0))
	end
end

function Fight.recharge(now)
	local cfg = Fight.cfg or {}
	local e, top = Fight.energy()
	if top and top > 0 then
		Fight.maxSeen = top
	end
	-- a world that hides the ceiling for a moment still gets a decision: use the last max it saw
	top = top or Fight.maxSeen
	Fight.e, Fight.top = e, top
	if e and top and Fight.chargeFlag() == true and Fight.eCur and e > (Fight.ePrev or e) then
		local bk = Fight.pairIdentity(Fight.eCur)
		if bk and bk ~= Fight.barKey then
			Fight.barKey = bk
			Fight.recipeSaved = nil
			Diag.append(string.format("%s BAR learned: %s", Diag.stamp(), tostring(bk)))
		end
	end
	Fight.ePrev = e
	-- the beat only samples; the machine itself lives in Fight.acStart
	if Fight.acToken == nil then
		Fight.acStart()
	end
	if Fight.ac.st == "hold" then
		Fight.c.on = true
	else
		Fight.c.on = false
	end
end

function Fight.paint()
	local lbl = Fight.uiLabel
	if not lbl or not lbl.Parent then
		return
	end
	-- a number that is unknown must print as ?, never as the last value we happened to have
	local function nn(v)
		return (type(v) == "number" and v == v) and tostring(math.floor(v + 0.5)) or "?"
	end
	local txt
	-- ONE authority: the ac machine. The old governor's Fight.c.on used to print a rate and an eta for
	-- a hold that was not running, which read as "+0/s - 0.0s left" while the real charger was idle.
	local ac = Fight.ac or {}
	local holding = ac.st == "hold"
	if holding then
		local rate = 0
		if Fight.e and Fight.ePrev and Fight.c.t0 then
			rate = (Fight.e - (Fight.c.e0 or Fight.e)) / math.max(0.2, os.clock() - (Fight.c.t0 or os.clock()))
		end
		local since = os.clock() - (ac.lastRise or 0)
		txt = string.format("energy %s/%s - %+.0f/s - %s", nn(Fight.e), nn(Fight.top), rate,
			since < 2.5 and "rising" or (since > 5 and "NO RISE" or "waiting"))
	else
		local state
		if not Fight.rechargeOn then
			state = "off"
		elseif Fight.giveUp then
			state = "paused - calls never moved energy"
		else
			-- short reason only: the panel is read on a phone
			local why = tostring(Fight.note or "")
			why = why:gsub("^auto charge ON - ", ""):gsub("%.%.%.$", ""):gsub("^charging ", "hold ")
			if #why > 26 then
				why = why:sub(1, 26)
			end
			state = (#why > 0) and why or "waiting"
		end
		txt = string.format("energy %s/%s - %s", nn(Fight.e), nn(Fight.top), state)
	end
	lbl.Text = txt
	lbl.TextColor3 = Fight.c.on and T.text or T.sub
end

function Diag.save()
	if type(writefile) ~= "function" then
		Diag.append("! writefile unavailable - use Copy")
		return nil
	end
	pcall(function()
		if type(makefolder) == "function" then
			makefolder("UILogs")
		end
	end)
	local idx = 1
	if type(isfile) == "function" then
		while idx < 999 and isfile("UILogs/file " .. idx .. ".txt") do
			idx = idx + 1
		end
	end
	local path = "UILogs/file " .. idx .. ".txt"
	local ok = pcall(writefile, path, table.concat(Diag.log, "\n") .. "\n")
	if ok then
		Diag.savedPath = path
		Diag.append("SAVED: " .. path)
		return path
	end
	Diag.append("! writefile failed - use Copy")
	return nil
end

function Diag.copy()
	if #Diag.log == 0 then
		Diag.setStatus("nothing to copy")
		return
	end
	if type(setclipboard) ~= "function" then
		Diag.setStatus("setclipboard unavailable")
		return
	end
	setclipboard(table.concat(Diag.log, "\n"))
	Diag.setStatus(string.format("copied %d lines", #Diag.log))
end

function Diag.stop(reason)
	if not Diag.recording then
		return
	end
	Diag.recording = false
	Diag.burstId = (Diag.burstId or 0) + 1
	for i = 1, #Diag.conns do
		pcall(function()
			Diag.conns[i]:Disconnect()
		end)
	end
	Diag.conns = {}
	Diag.verbose = false
	Diag.fightOn = false
	Diag.inputArmed = false
	Diag.selfPrev = nil
	Diag.append(string.format("%s FIGHT  charge windows %d - inputs %d - self keys %d",
		Diag.stamp(), Diag.charges or 0, Diag.inputLines or 0,
		Diag.selfPrevCount or 0))
	local fl = Fight.summary and Fight.summary() or {}
	if #fl > 0 then
		Diag.append("FIGHT PRESS TABLE (what the client fires while his state is flipped):")
		for i = 1, #fl do
			Diag.append("      " .. fl[i])
		end
	end
	Diag.append(string.format("%s FIGHT  onsets %d - last hold %.2fs", Diag.stamp(),
		Fight.onsets or 0, Fight.lastHold or 0))
	Diag.append(string.format("%s FIGHT  energy %s/%s - holds %d - releases %d - +%.0f/s - on-calls %d off-calls %d - tap %s saw %d - %s",
		Diag.stamp(), tostring(Fight.e), tostring(Fight.top), Fight.c.holds or 0, Fight.c.releases or 0,
		Fight.c.rate or 0, Fight.countPress(true), Fight.countPress(false),
		Fight.tapHooked and "hooked" or "NOT HOOKED", Fight.tapSeen or 0,
		Fight.rechargeOn and "auto charge ON" or "auto charge off"))
	Diag.append(string.format("%s %s - ring %d in %d out %d", Diag.stamp(), Fight.recipeLine(),
		#(Fight.ring or {}), Fight.gateHit or 0, Fight.gateMiss or 0))

	local dur = os.clock() - Diag.t0
	local events = Diag.fastParts
	local unique = count(Diag.uniqueParts)
	local wouldHit = 0
	for _, rec in ipairs(events) do
		if rec.perp and rec.perp < 10 and rec.tca and rec.tca > -0.05 then
			wouldHit = wouldHit + 1
		end
	end

	Diag.append(string.format("-- WINDOW END - %s - %.2fs --", reason or "stop", dur))
	Diag.append(string.format("ANALYSIS  casts %d - shots %d - hits %d (%.0f hp) - hops %d - replay %d - mirror %d",
		Diag.casts or 0, count(Diag.uniqueParts), Diag.hits or 0, Diag.dmg or 0,
		Diag.dodgeHops or 0, Diag.relaySends or 0, Diag.relayMirrors or 0))
	Diag.append(string.format("CAUSES  %s - noise-skips %d",
		Diag.hopReasons and Diag.hopReasons() or "none", Diag.noiseSkips or 0))
	local hops = Diag.hopLogLines and Diag.hopLogLines() or {}
	if #hops > 0 then
		Diag.append("HOPS (newest last, what moved him):")
		for _, line in ipairs(hops) do
			Diag.append("      " .. line)
		end
	end
	local castKeys = {}
	for k in pairs(Diag.castNames) do
		castKeys[#castKeys + 1] = k
	end
	if #castKeys > 0 then
		table.sort(castKeys, function(a, b)
			return Diag.castNames[a] > Diag.castNames[b]
		end)
		local cc = {}
		for i = 1, math.min(#castKeys, 5) do
			cc[#cc + 1] = castKeys[i] .. " x" .. Diag.castNames[castKeys[i]]
		end
		Diag.append("CASTS    " .. table.concat(cc, " | "))
	end
	local evKeys = {}
	for k in pairs(Diag.ev) do
		evKeys[#evKeys + 1] = k
	end
	if #evKeys == 0 then
		Diag.append(string.format("EVENTS  none (no buffer args seen) - posreplay %d - posmirror %d", Diag.relaySends or 0, Diag.relayMirrors or 0))
	else
		table.sort(evKeys, function(a, b)
			return Diag.ev[a] > Diag.ev[b]
		end)
		local chunk = {}
		for i = 1, math.min(#evKeys, 10) do
			local sample = Diag.evSample[evKeys[i]]
			chunk[#chunk + 1] = evKeys[i] .. " x" .. Diag.ev[evKeys[i]] .. (sample and (" [" .. sample .. "]") or "")
		end
		Diag.append(string.format("EVENTS  %s - posreplay %d - posmirror %d", table.concat(chunk, " | "), Diag.relaySends or 0, Diag.relayMirrors or 0))
	end
	Diag.append(string.format("         own shots ignored: %d (spawned within %d st of you)", Diag.ownIgnored or 0, OWN_SPAWN_RADIUS))

	local top = {}
	for _, rec in ipairs(events) do
		local idx = #top + 1
		for i = 1, #top do
			if rec.speed > top[i].speed then
				idx = i
				break
			end
		end
		if idx <= 5 then
			table.insert(top, idx, rec)
			if #top > 5 then
				table.remove(top)
			end
		end
	end

	if #events == 0 then
		Diag.append("VERDICT  no mover >= " .. FAST_SPEED .. " st/s in window")
		Diag.append("         -> nothing shot at you? stand still, don't fire, let someone attack")
	else
		local seen, colors = {}, {}
		for _, rec in ipairs(events) do
			local c = fmtColor(rec.color)
			if not seen[c] then
				seen[c] = true
				colors[#colors + 1] = c
				if #colors >= 5 then
					break
				end
			end
		end
		Diag.append(string.format(
			"VERDICT  %d fast events - %d part(s) - peak %.0f st/s - %d would-hit (perp<10, tca>0)",
			#events, unique, Diag.peak, wouldHit
		))
		Diag.append("         colors " .. table.concat(colors, " | "))
		for i, rec in ipairs(top) do
			Diag.append(string.format(
				"  #%d %-20s %6.0f st/s col %-11s perp %5s tca %5s dir %s",
				i, trunc(rec.name, 20), rec.speed, fmtColor(rec.color),
				rec.perp and string.format("%.1f", rec.perp) or "n/a",
				rec.tca and string.format("%.2f", rec.tca) or "n/a",
				fmtVec(rec.dir)
			))
		end
		local best = top[1]
		local closest = nil
		for _, rec in ipairs(events) do
			if rec.perp and rec.tca and rec.tca > -0.05 then
				if not closest or rec.perp < closest.perp then
					closest = rec
				end
			end
		end
		if closest then
			Diag.append(string.format("CLOSEST  %s - perp %.1f - tca %.2fs - dir %s",
				trunc(closest.name, 20), closest.perp, closest.tca, fmtVec(closest.dir)))
		end
		local ref = closest or best
		if ref and ref.perp then
			local d = ref.dir
			local ax = Vector3.new(-d.Z, 0, d.X)
			if ax.Magnitude < 0.05 then
				ax = Vector3.new(1, 0, 0)
			end
			ax = ax.Unit * 10
			Diag.append("HYPOTHESIS  gate perp<6 & tca<0.25 -> HRP.CFrame += " .. fmtVec(ax) .. " (or mirrored)")
		end
	end

	Diag.append("-- capture stopped - press Save or Copy --")
	Diag.setStatus("stopped - Save or Copy")
	Diag.refreshStatus()
end

function Diag.buildGui()
	local winInfo = makeWindow({
		name = "UmbraX_Diag",
		title = "DIAGNOSTIC",
		size = Vector2.new(330, 250),
		offset = Vector2.new(170, 0),
		order = 9995,
		onClose = function()
			Diag.teardown()
		end,
		buildBody = function(body)
			local start = new("TextButton", {
				Size = UDim2.fromOffset(112, 34),
				Position = UDim2.fromOffset(0, 0),
				BackgroundColor3 = Color3.fromRGB(233, 233, 240),
				BorderSizePixel = 0,
				Text = "Capture",
				Font = FONT_BOLD,
				TextSize = 11,
				TextColor3 = T.black,
				AutoButtonColor = false,
				ZIndex = 2,
			}, body)
			new("UICorner", { CornerRadius = UDim.new(0, 8) }, start)
			hover(start, { BackgroundColor3 = T.white }, { BackgroundColor3 = Color3.fromRGB(233, 233, 240) })
			onTap(start, function()
				if Diag.recording then
					Diag.stop("manual stop")
				else
					Diag.start()
				end
			end)

			local copy = new("TextButton", {
				Size = UDim2.fromOffset(56, 34),
				Position = UDim2.fromOffset(120, 0),
				BackgroundColor3 = T.panel,
				BorderSizePixel = 0,
				Text = "Copy",
				Font = FONT_MED,
				TextSize = 11,
				TextColor3 = T.sub,
				AutoButtonColor = false,
				ZIndex = 2,
			}, body)
			new("UICorner", { CornerRadius = UDim.new(0, 8) }, copy)
			new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, copy)
			hover(copy, { BackgroundColor3 = T.panelHi, TextColor3 = T.text }, { BackgroundColor3 = T.panel, TextColor3 = T.sub })
			onTap(copy, function()
				Diag.copy()
			end)

			local save = new("TextButton", {
				Size = UDim2.fromOffset(56, 34),
				Position = UDim2.fromOffset(184, 0),
				BackgroundColor3 = T.panel,
				BorderSizePixel = 0,
				Text = "Save",
				Font = FONT_MED,
				TextSize = 11,
				TextColor3 = T.sub,
				AutoButtonColor = false,
				ZIndex = 2,
			}, body)
			new("UICorner", { CornerRadius = UDim.new(0, 8) }, save)
			new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, save)
			hover(save, { BackgroundColor3 = T.panelHi, TextColor3 = T.text }, { BackgroundColor3 = T.panel, TextColor3 = T.sub })
			onTap(save, function()
				if Diag.save() then
					Diag.refreshStatus()
				end
			end)

			local fight = new("TextButton", {
				Size = UDim2.fromOffset(56, 34),
				Position = UDim2.fromOffset(248, 0),
				BackgroundColor3 = T.panel,
				BorderSizePixel = 0,
				Text = "Scan 5s",
				Font = FONT_MED,
				TextSize = 10,
				TextColor3 = T.sub,
				AutoButtonColor = false,
				ZIndex = 2,
			}, body)
			new("UICorner", { CornerRadius = UDim.new(0, 8) }, fight)
			new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, fight)
			hover(fight, { BackgroundColor3 = T.panelHi, TextColor3 = T.text }, { BackgroundColor3 = T.panel, TextColor3 = T.sub })
			onTap(fight, function()
				if Diag.fightScan(5) then
					fight.Text = "Recording"
					task.delay(5.2, function()
						if fight and fight.Parent and not Diag.recording then
							fight.Text = "Scan 5s"
						end
					end)
				end
			end)

			local status = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 14),
				Position = UDim2.fromOffset(0, 44),
				BackgroundTransparency = 1,
				Text = "idle - press Capture",
				Font = MONO,
				TextSize = 10,
				TextColor3 = T.text,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, body)

			local stats = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 12),
				Position = UDim2.fromOffset(0, 62),
				BackgroundTransparency = 1,
				Text = "casts 0 - shots 0 - hits 0 - hops 0",
				Font = MONO,
				TextSize = 9,
				TextColor3 = T.sub,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, body)

			local pathLbl = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 12),
				Position = UDim2.fromOffset(0, 78),
				BackgroundTransparency = 1,
				Text = "saves to UILogs/file N.txt",
				Font = MONO,
				TextSize = 9,
				TextColor3 = T.ghost,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, body)

			local tailBox = new("Frame", {
				Size = UDim2.new(1, 0, 1, -96),
				Position = UDim2.fromOffset(0, 96),
				BackgroundColor3 = Color3.fromRGB(13, 13, 16),
				BorderSizePixel = 0,
				ClipsDescendants = true,
			}, body)
			new("UICorner", { CornerRadius = UDim.new(0, 8) }, tailBox)
			new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.55 }, tailBox)
			new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, tailBox)
			local tail = new("TextLabel", {
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
				Font = MONO,
				TextSize = 8,
				TextColor3 = Color3.fromRGB(150, 150, 160),
				Text = "",
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextWrapped = true,
			}, tailBox)

			Diag.clickBtn = start
			Diag.copyBtn = copy
			Diag.statusLabel = status
			Diag.statsLabel = stats
			Diag.pathLabel = pathLbl
			Diag.tailLabel = tail
		end,
	})

	Diag.window = winInfo
	Diag.gui = winInfo.gui
end

function Diag.ensureGui()
	if Diag.gui and Diag.gui.Parent then
		return true
	end
	local ok, err = pcall(Diag.buildGui)
	if not ok then
		if Diag.gui then
			pcall(function()
				Diag.gui:Destroy()
			end)
		end
		Diag.gui = nil
		Diag.window = nil
		Diag.append("! diag build error: " .. tostring(err))
		if type(writefile) == "function" then
			pcall(writefile, "UmbraX/build_error.txt", table.concat(Diag.log, "\n") .. "\n" .. tostring(err))
		end
		return false
	end
	return true
end

function Diag.teardown()
	if Diag.recording then
		Diag.stop("window closed")
	end
	if Diag.updater then
		pcall(function()
			Diag.updater:Disconnect()
		end)
		Diag.updater = nil
	end
	Diag.gui = nil
	Diag.window = nil
	Diag.clickBtn = nil
	Diag.copyBtn = nil
	Diag.statusLabel = nil
	Diag.statsLabel = nil
	Diag.pathLabel = nil
	Diag.tailLabel = nil
end

function Diag.open()
	if Diag.gui and Diag.gui.Parent then
		if Diag.window and Diag.window.isMinimized() then
			Diag.window.minimize(false)
		end
		return true
	end
	Diag.ensureGui()
	return Diag.gui ~= nil
end

-- dodge core ---------------------------------------------------------------
-- Zero-delay reflex with two layers:
--  1. real direction: part is moving toward you and the line passes within
--     `radius` -> hop on that frame;
--  2. preemptive: a projectile spawned next to an enemy is aimed at you
--     before its velocity has even replicated -> hop on the spawn frame,
--     assuming aim at your position. Only close shooters (preemptRange),
--     because far shots still give real-direction warning in time.
-- No interpolation: the mover lands the whole step in the frame it is called.
local DODGE = {
	radius = 8,          -- st: perpendicular miss distance that counts as a hit
	offset = 10,         -- st: teleport distance
	preemptRange = 30,   -- st: spawn this close to an enemy = shot aimed at you
	maxSize = 8,         -- st: size magnitude cap for a projectile-shaped spawn
	aoeStart = 12,       -- st: assumed AoE radius, learns upward from hits
	aoeMax = 80,
	dangerLife = 2.5,    -- s: remembered damage zones
	useEmergency = true, -- real Transmission tool once per 21 s when a cast is imminent
	avoidDist = 160,     -- st: min distance kept from any player when Avoid is on (was 80)
	hpTrail = 6,       -- s: their HP fell this recently = we are fighting them
	avoidWalk = 1.0,     -- s: how long he may walk away before the window escalates to a teleport
	avoidRun = 42,       -- st/s: Humanoid walk speed borrowed while avoiding, restored when clear
	dodgeDist = 15,      -- st: per-dodge step (1.5x the old 10)
	blastKeep = 45,      -- st: lateral distance to keep from every incoming beam
	minSpeed = 35,       -- st/s: slow travel is still a threat once it closes on us
	keepMaxRange = 70,  -- st: never keep from a beam farther than this
	keepBudget = 150,   -- st: total keep steps one shot may buy (locking beams ran 1300)
	strafeTime = 0.45, -- s: how long he keeps moving sideways after a hop
	strafeStep = 5,    -- st/frame: medium speed, not a second teleport
	runOutStep = 10,   -- st/frame: the ground-eating run once a hop's budget is open
	runOutDist = 140,  -- st: how far ONE dodge has to put him from the shot line
	runOutFar = 400,   -- st: a barrage keeps raising the target, up to this
	runOutTime = 1.2,  -- s: a hop must refresh the run inside this or it laps
	beamMinSize = 8,    -- st: longest axis that counts as a beam (Kamehameha etc)
	beamDist = 40,     -- st: lateral clearance from beam lines (greater than blasts)
	beamRange = 150,   -- st: beam segments only matter inside this distance
	segDist = 40,      -- st: clearance kept from anchored Neon beam segments
	homeRadius = 45,     -- st: past this from the armed spot a dodge prefers walking back
	intentLife = 3.0,   -- s: how long a caster's charge/cast flag proves a beam
	threatRange = 300,    -- st: nothing farther from us than this may move him
	hostileRange = 50,  -- st: how far a beam part may sit from the caster that proves it
	segBurst = 3,       -- aligned segments needed before a beam part is believed
	segBurstWin = 0.35, -- s: window those segments must fall inside
	segCd = 0,          -- no time gate: a fresh segment may hop on its own frame
	segMaxSize = 16,    -- st: bigger than this is scenery, not a beam segment
	segTravel = 6,      -- st: an anchored segment must have moved this far to count as travelling
	segAlign = 4,       -- st: how close to the shared axis a segment must sit
	beamHoldMax = 110,   -- st: leash: how far from where he armed one beam may take him
	beamKeep = 200,      -- st: how far off the PATH of a beam he wants to be
	beamHop = 40,        -- st: instant perpendicular hop, one per beam-head move
	headMove = 3,        -- st: how far the head must travel to count as "it moved"
	jitterStep = 34,     -- st: one fake, instant, always on his own side
	jitterGap = 0.09,    -- s: how often a fake may land
	jitterMax = 90,      -- st: the fakes never carry him further than this
	-- the fake ladder: { lateral, along } fractions of jitterMax. Lateral is always
	-- positive, so a fake swings him 10-22 st off the line without ever crossing it.
	jitterPat = {
		{ 0.95, 0.20 }, { 0.45, 0.65 }, { 1.00, -0.30 }, { 0.60, 0.80 },
		{ 0.85, -0.65 }, { 0.50, 0.30 }, { 1.00, 0.05 }, { 0.70, -0.50 },
	},
	segTrack = 2.5,     -- s: how long a beam part is re-tried for
	aimDot = 0.6,       -- cos of the cone a close shooter must face us inside
	segSpan = 12,       -- st: how far along that axis the cluster must reach
	beamMaxLen = 220,   -- st: longer than this is map geometry, not a beam body
	beamAspect = 4,     -- longest/shortest axis ratio a beam body must show
	ttiWindow = 0.15,  -- s: he answers contact time, not distance: hop inside this
	latency = 0.20,    -- s: bought back for ping, so the hop lands BEFORE contact
	blindSpeed = 600,  -- st/s: assumed speed until a shot (or its caster) is measured
	headPad = 25,      -- st: how far past the beam HEAD he may sit and still be "on it"
	chargeLead = 1.6,  -- s: a charge model stays this fresh for the reposition
	chargeLook = 260,  -- st: how far off a charging caster he still repositions for
	chargeStep = 45,   -- st: the deliberate step off the aim line, taken ONCE
	chargeJump = 500,  -- st: a charging Kamehameha is answered instantly, this far out
	sweepTurn = 0.12,  -- chord (~7 deg): how far a beam axis must swing = "it moved"
	returnStep = 16,   -- st/frame: walking back to the spot he left
	returnMelee = 25,  -- st: never finish the walk-up inside someone's reach
	returnGap = 0.35,  -- s: he only walks home while nothing has threatened him
	frameMax = 0.004,  -- s: above this frame time the scans slow down, not the dodges
	humSpeed = 300,    -- st/s: the humanoid run PAIRED with every teleport
	humPick = 0.22,    -- s: how often the run takes a brand new heading
	humLife = 1.0,     -- s: HARD cap on one extra dodge. One blast buys exactly this and no other blast may lengthen or restart it
	acStartPct = 10, -- : start charging at or below this percent of the current max
	acStopPct = 90,  -- : release at this percent of the current max
	acKeep = 0.2,     -- : s between hold checks (remote route re-sends the keepalive here)
	acRepress = 1.0,  -- : s of a still bar before the held key is pressed again
	acHoldMax = 25,  -- : hard cap, s, on one charge
	acStall = 6,     -- : s without a climb before letting go
	acTryGap = 0.45, -- : s between search attempts
	acMaxTries = 14, -- : attempts per run, hard cap
	acSample = 0.15, -- : s between reads inside the charge loop
	recLowPct = 10,
	blastEvery = 0.08,   -- : s between ki blasts (capture 35: manual fire was ~0.06-0.15s apart)
	blastDiskScan = 0.20,    -- s: incoming-disk rescan cadence
	blastDiskGrab = 150,     -- st: track disk-like projectiles inside this radius
	blastHostileRange = 175,     -- st: no active threat but a live player this close -> blast them
	blastDiskPattern = "disk",-- name substring marking a destructo-disk-type projectile
	blastSmart = true,   -- : only fire while someone is threatening him (false = fire always)
	blastFireAlways = false,-- : true = shoot even with no fight (the old always-on behaviour)
	smashEvery = 0.3,    -- s between Defense Smash presses while the toggle is on
	autoRelaunch = false, -- : the top-of-file AUTO REJOIN block now owns queue_on_teleport; keep this off so it is never queued twice
	relaunchFile = "UmbraX.lua", -- : file the bootstrap re-reads after the teleport (loader also tries UltraInstinct.lua)
	-- Put your GitHub RAW link to UmbraX.lua here (or set global UMBRA_SCRIPT_URL). When set, the script
	-- autoloads across every server hop with NO file on the phone: it queues loadstring(game:HttpGet(URL)).
	scriptUrl = UMBRA_SCRIPT_URL or "",
	smashHold = 0.08,    -- s the R key is held (Begin -> End)
	trainKiEvery = 0.08, -- : s between Train Ki presses (nonstop Q)
	combatEvery = 0.08,  -- : s between Train Combat presses (nonstop E) - faster spam, own worker
	combatHold = 0.04,   -- : s the E key is held (Begin -> End)
	autoTrainEvery = 0.4, -- s between Auto Train re-evaluations of the lowest stat
	teleportEvery = 15,   -- s minimum between Auto Train world teleports
	zenkaiEvery = 3,      -- s cooldown between Auto Zenkai presses
	blastTurn = true,    -- : rotate his aim toward the threat (never moves him, skipped mid-hop)
	blastNeedTarget = false,-- : legacy gate by distance only; the smart tell replaces it
	blastRange = 420,    -- : st: how far a threat counts as worth ki
	lockHold = 0.3,      -- s X is held to lock on (lockon.lua proved X hold grows the lock HUD)
	lockGiveUpSecs = 60, -- s on one target before judging whether he is worth ki
	lockGiveUpPct = 5,   -- %: less HP taken than this in that minute = too strong, dodge only
	giveUpRest = 180,    -- s we refuse to re-lock a target we gave up on
	blastEngage = 140,   -- st: anyone this close is a fight whether they cast or not
	blastMaxPerMin = 900,-- : rate ceiling per minute (must not veto the cadence above)
	blastMode = "tap",   -- : "tap" = fast press+release (what a finger does) - "hold" = let the game repeat - "key" = our own keystroke
	blastHoldFor = 0.35, -- : s Q is held in hold mode
	flagRead = 0.1,      -- : s cache for the cast flag (never hammer the model scan the charge shares)
	actHold = 0.04,      -- : s the dispatcher press is held in tap mode (Begin -> End)
	actRetry = 20,       -- : s before re-finding the dispatcher after it fails
	actTick = 0.05,      -- : s between blast checks (how fast it decides)
	blastGateFlag = true,-- : wait for State.KiBlast to fall, then fire (game's own max rate)
	recCriticalPct = 25, -- : below this percent of the ceiling, charging proceeds even while shots are live    -- : charge whenever his bar is under this PERCENT of the live ceiling
	trainFlag = "Defense", -- : his own State/<name> BoolValue that means "in the training drill" ("" = feature off)
	trainVfxWindow = 20, -- : s, how recently the drill must have announced "*TrainVfx" for that flag to count as training
	recMargin = 2,     -- : within this many points of the ceiling the bar counts as full
	recStopPct = 3,    -- : ALSO stop this PERCENT below the ceiling - waiting for the exact number is what made it never stop
	recQuiet = 1.2,    -- : nothing may have threatened him for this long before or during a hold
	recHoldMax = 30,   -- : hard cap on one charge hold
	recPumpWait = 0.2, -- : how often a running hold re-sends his own ON call (a finger holds, it doesn't tap)
	recProbe = 1.2,    -- : energy must move this fast or the learned calls were the wrong ones
	recSample = 0.1,   -- : how often the energy numbers are read
	recLearnGap = 5,   -- : pause after a tap window that learned nothing
	recMaxCalls = 16,  -- : most distinct remotes ever stored, and the only ones under Communication
	recMaxPress = 3,   -- : most calls fired per press, so a wrong learn can never flood the server
	recBackfill = 1.0, -- : how far back into the call ring a learn window looks for the onset
	blastLockOnlyUI = false, -- : v18.98: Auto Blast is FREE-STANDING (its old gate read Dodge.enabled,
	                           --   false until arm() ran -> the feature silently self-stopped; true = old lock-era rule)
	camAimTime = 0.12,       -- s: camera snap-tween onto the target before locking
	camAimRefresh = 10,      -- st: how far the target moves to re-issue the snap tween
	reLockDeg = 25,          -- deg: camera off-target by this while locked = the game dropped the lock
	reLockWait = 0.5,        -- s: how long it must stay off-target before we re-press X
	lockGrace = 0.9,         -- s: after a fresh lock, don't judge it lost this soon
	returnSnapDist = 25,     -- st: owing a spot farther than this = TELEPORT straight home (instant)
	homeBias = 2.5,          -- : how strongly a dodge prefers the side that walks back to the pinned spot
	uiQuietSec = 1.2,        -- s: no threat this long = a fresh engagement, re-pin home
	uiReturnSec = 0.6,       -- s: no threat this long = begin returning home (then snap if far)
}

Diag.beamMinSize = DODGE.beamMinSize
Diag.hopDist = DODGE.dodgeDist
Diag.beamKeepDist = DODGE.beamDist

local Dodge = {
	enabled = false,
	watch = {},
	conns = {},
	hitFrame = {},
	ghosted = {},
	dangers = {},
	kite = false,
	avoidEnabled = false,
	lastAvoid = 0,
	lastRetreat = 0,
	threatRadius = 40,
	lastHopFrame = -1,
	frame = 0,
	mirrors = 0,
	triggers = 0,
	prof = {},
	strafe = nil,
	charge = nil,
	beamAxis = {},
	beamTurn = 0,
	returnTo = nil,
	returnT = 0,
	fp = 0,
	fn = 0,
	intent = {},
	intentAny = 0,
	segLog = {},
	lastSeg = 0,
	reasons = {},
	senseConns = {},
	sensed = {},
	flags = {},
}

function Dodge.reason(name)
	Dodge.reasons[name] = (Dodge.reasons[name] or 0) + 1
end

function Dodge.reasonText()
	local order = { "blast", "charge", "strafe", "keep", "beam", "beamseg", "return", "avoid", "far", "early", "desync" }
	local out = {}
	for _, k in ipairs(order) do
		if (Dodge.reasons[k] or 0) > 0 then
			out[#out + 1] = string.format("%s %d", k, Dodge.reasons[k])
		end
	end
	if #out == 0 then
		return string.format("none | miss %d hit %d", Dodge.fp or 0, Dodge.fn or 0)
	end
	return string.format("%s | miss %d hit %d live %d", table.concat(out, " "),
		Dodge.fp or 0, Dodge.fn or 0, Dodge.barrage or 0)
end

local function describePart(d)
	if not d or not d.Parent then
		return "no-part"
	end
	local owner = "?"
	pcall(function()
		if Diag.ownerOf then
			owner = tostring(Diag.ownerOf(d))
		end
		if (owner == "nil" or owner == "?") and Diag.shooterOf then
			owner = tostring(Diag.shooterOf(d.Position, 200))
		end
	end)
	if owner == "nil" then
		owner = "world"
	end
	local shape, mat, vel, dist = "?", "", 0, 0
	pcall(function()
		shape = string.format("%.0fx%.0fx%.0f", d.Size.X, d.Size.Y, d.Size.Z)
		mat = d.Material and d.Material.Name or ""
		vel = d.AssemblyLinearVelocity.Magnitude
		local hrp = getHRP()
		if hrp then
			dist = (d.Position - hrp.Position).Magnitude
		end
	end)
	return string.format("%s[%s] %s%s v%.0f d%.0f", trunc(d.Name, 13), owner, shape,
		mat ~= "" and (" " .. mat) or "", vel, dist)
end

-- Every hop names its own culprit: reason, the object, who owns it, its shape,
-- speed and distance, and which proof let it through. A twitch is no longer a
-- guess - the panel line and the capture both say what moved him.
function Dodge.trace(name, part, note)
	Dodge.reason(name)
	Dodge.lastCauseN = (Dodge.lastCauseN or 0) + 1
	local line = name .. " " .. (part and describePart(part) or "")
	if note and note ~= "" then
		line = line .. " " .. note
	end
	Dodge.lastCause = string.format("#%d %s", Dodge.lastCauseN, trunc(line, 52))
	Dodge.causeLog = Dodge.causeLog or {}
	-- the flags ride only on the file line: Dodge.lastCause is the panel text and has to stay short
	local tail = ""
	if Diag.recording then
		local okF, flagsF = pcall(Fight.trueFlags)
		if okF and flagsF and flagsF ~= "" then
			tail = " flags:" .. flagsF
		end
	end
	Dodge.causeLog[#Dodge.causeLog + 1] = Diag.stamp() .. " " .. Dodge.lastCause .. tail
	if #Dodge.causeLog > 60 then
		table.remove(Dodge.causeLog, 1)
	end
	pcall(function()
		if Dodge.hopLabel and Dodge.hopLabel.Parent then
			Dodge.hopLabel.Text = "armed - " .. Dodge.lastCause
		end
	end)
	if Diag.recording and Diag.append then
		Diag.append(string.format("%s HOP %s", Diag.stamp(), Dodge.lastCause))
	end
end

-- A beam part is only a threat when a real cast backs it: the game sets a
-- per-skill flag on the attacker's State folder ~1.9 s before the beam and
-- spawns its charge folder at the same moment. Ambient VFX has no such flag,
-- so anything without a fresh cast flag is scenery, not something to dodge.
function Dodge.noteIntent(name, pos)
	local now = os.clock()
	if LocalPlayer and name == LocalPlayer.Name then
		-- our own state flags (transformations, auras) are never a cast signal
		return
	end
	if not name and pos then
		name = Diag.shooterOf(pos)
	end
	Dodge.intentAny = now
	if name then
		Dodge.intent[name] = now
		Dodge.predict(name, pos, now)
	end
end

-- PREDICTION: what their learned style implies for the next shot. This never STARTS
-- movement -- a flag flip alone must not move him, that rule is tested -- it steers the run
-- a real hop already began, and never lengthens it: the second belongs to the blast that
-- triggered it. So the walking is already sideways by the time their own measured travel
-- time would put the blast on him.
function Dodge.predict(name, pos, nowT)
	local now = nowT or os.clock()
	local pf = Dodge.prof[name]
	if not pf or (pf.shots or 0) < 2 then
		return
	end
	local r = Dodge.run
	if not r then
		return
	end
	local hrp = getHRP()
	if not hrp then
		return
	end
	local cp = pos or Dodge.casterPos(name)
	if not cp then
		return
	end
	local rel = hrp.Position - cp
	if rel.Magnitude > DODGE.threatRange then
		return
	end
	r.rel = cp - hrp.Position
	if rel.Magnitude > 0.05 then
		r.avoid = rel.Unit
	end
	local spd = math.max(pf.speed or 0, DODGE.blindSpeed)
	local tEnd = now + math.min(DODGE.humLife, (rel.Magnitude / spd) + 0.45)
	if not r.tEnd or now >= r.tEnd then
		-- starts the next second, never lengthens the one already running
		r.tEnd = tEnd
	end
	r.rate = pf.rate or 0
	Dodge.lastPredict = now
end

-- Only EXACT attribute names that this capture-learned table holds count as a
-- cast. A transformation aura flips its own flags (god form, super saiyan,
-- "...blast aura...") and none of those mean a shot is coming, so a name is trusted
-- only after a real projectile followed it from the same player.
Dodge.castNames = Dodge.castNames or { KamehamehaX10 = true }

function Dodge.noteFlag(owner, name)
	if not owner or owner == (LocalPlayer and LocalPlayer.Name) then
		return
	end
	Dodge.flags[owner] = { name = name, t = os.clock() }
end

function Dodge.learnFlag(owner)
	local f = owner and Dodge.flags[owner]
	if f and os.clock() - f.t <= 2 and not Dodge.castNames[f.name] then
		Dodge.castNames[f.name] = true
		if Diag.recording then
			Diag.append(string.format("%s CASTNAME %s learned from %s shot", Diag.stamp(), f.name, owner))
		end
	end
end

function Dodge.intentFor(pos)
	local now = os.clock()
	if Diag.shooterOf then
		local owner = Diag.shooterOf(pos)
		if owner and Dodge.intent[owner] and now - Dodge.intent[owner] < DODGE.intentLife then
			return true, owner
		end
	end
	return now - Dodge.intentAny < DODGE.intentLife * 0.7, nil
end

function Dodge.casterPos(name)
	if not name then
		return nil
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Name == name and plr ~= LocalPlayer and plr.Character then
			local r = nil
			pcall(function()
				r = plr.Character:FindFirstChild("HumanoidRootPart")
			end)
			if r then
				return r.Position
			end
		end
	end
	return nil
end

-- Trace the beam line: a hostile beam has a player standing on its axis.
-- Scenery and auras have nobody lined up with them, so this is the check that
-- separates "someone fired at me" from "a glowing thing exists near me".
function Dodge.launchedFrom(pos, look)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local root = nil
			pcall(function()
				root = plr.Character:FindFirstChild("HumanoidRootPart")
			end)
			if root then
				local rel = root.Position - pos
				local along = rel:Dot(look)
				local lateral = (rel + look * (-along)).Magnitude
				if lateral < DODGE.hostileRange and math.abs(along) <= DODGE.beamRange + 80 then
					return true, root.Position
				end
			end
		end
	end
	return false, nil
end

-- Real beams flood: dozens of small anchored Neon segments along one line in a
-- few hundred milliseconds. Effects trickle. Counting the line's own recent
-- neighbours is the structural proof that a beam exists.
function Dodge.segCluster(pos, look)
	local now = os.clock()
	local log = Dodge.segLog
	local n = 0
	local minA, maxA = 0, 0
	for i = #log, 1, -1 do
		if now - log[i].t > DODGE.segBurstWin then
			table.remove(log, i)
		else
			local rel = log[i].pos - pos
			local a = rel:Dot(look)
			local lateral = (rel + look * (-a)).Magnitude
			local par = math.abs(log[i].look:Dot(look))
			if lateral <= DODGE.segAlign and par > 0.95 then
				n = n + 1
				if a < minA then
					minA = a
				end
				if a > maxA then
					maxA = a
				end
			end
		end
	end
	log[#log + 1] = { pos = pos, look = look, t = now }
	if #log > 60 then
		table.remove(log, 1)
	end
	return n + 1, maxA - minA
end

-- one shot ships as a root part plus child parts moving in lockstep;
-- dedupe is keyed on the root so a shot costs exactly one hop
local function shotRoot(part)
	local root = part
	local guard = 0
	while root.Parent and root.Parent:IsA("BasePart") and guard < 8 do
		root = root.Parent
		guard = guard + 1
	end
	return root
end

-- score 8 candidate destinations (10 st around you) against every live
-- blast line and every remembered damage zone; take the safest one. Tie
-- break leans to the side away from the shot, so it does not oscillate.
local function pickAxis(hrp, fallbackUnit, extraPos, extraDir)
	if not hrp then
		return nil
	end
	local origin = hrp.Position
	local now = os.clock()
	local live = {}
	local latest = nil
	for _, s in pairs(Dodge.watch) do
		if s.dir and s.t and now - s.t < 0.5 and s.pos then
			live[#live + 1] = s
			if #live >= 14 then
				break
			end
			if not latest or s.t > latest.t then
				latest = s
			end
		end
	end
	if extraDir and extraPos then
		live[#live + 1] = { pos = extraPos, dir = extraDir, t = now }
	end
	local baseDist = latest and (origin - latest.pos).Magnitude or 0
	local enemies = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			if root then
				enemies[#enemies + 1] = root.Position
			end
		end
	end
	local function nearestEnemy(pos)
		local best = 1000
		for i = 1, #enemies do
			local d = (pos - enemies[i]).Magnitude
			if d < best then
				best = d
			end
		end
		return best
	end
	local enemyDistOrigin = nearestEnemy(origin)
	-- "stay in the area" is a preference, not a wall: past the armed radius the
	-- scoring starts favouring the candidate that walks back, so the next keep-step
	-- crosses to the far side of the beam instead of marching one more beam-width out.
	local homePos = Dodge.home
	local function homeCost(cand)
		if not homePos then
			return 0
		end
		local off = (cand - homePos).Magnitude
		if off <= DODGE.homeRadius then
			return 0
		end
		return (off - DODGE.homeRadius) * (DODGE.homeBias or 2.5)
	end
	local function clearanceAt(cand, withFallback)
		local clear = 1000
		for _, s in ipairs(live) do
			local rel = cand - s.pos
			local along = rel:Dot(s.dir)
			-- count shots that have not already passed us (approaching or near)
			if along > -8 then
				local perp = (rel + s.dir * (-along)).Magnitude
				clear = math.min(clear, perp)
			end
		end
		for _, d in ipairs(Dodge.dangers) do
			clear = math.min(clear, (cand - d.pos).Magnitude - d.r)
		end
		local safe = clear
		if latest then
			safe = safe + ((cand - latest.pos).Magnitude - baseDist) * 0.2
		end
		-- never hop toward an enemy: melee-range AoE is the hit source
		local enemyDelta = nearestEnemy(cand) - enemyDistOrigin
		if enemyDelta > 5 then
			enemyDelta = 5
		elseif enemyDelta < -5 then
			enemyDelta = -5
		end
		safe = safe + enemyDelta
		safe = safe - homeCost(cand)
		if withFallback then
			safe = safe + (cand - origin).Unit:Dot(fallbackUnit) * 0.5
		end
		return clear, safe
	end
	local originClear = clearanceAt(origin, false)
	local bestAxis, bestClear, bestSafe = nil, -math.huge, -math.huge
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local unit = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local clear, safe = clearanceAt(origin + unit * DODGE.offset, true)
		-- clearance first (real safety), tie-breakers only when comparable
		local better = false
		if clear > bestClear + 0.5 then
			better = true
		elseif clear >= bestClear - 0.5 and safe > bestSafe then
			better = true
		end
		if better then
			bestSafe = safe
			bestClear = clear
			bestAxis = unit * DODGE.offset
		end
	end
	return bestAxis, bestClear, originClear
end

local function getHumanoid(hrp)
	local char = hrp and hrp.Parent
	if not char then
		return nil
	end
	return char:FindFirstChildOfClass("Humanoid")
end

-- After a hop the character goes back to normal physics: velocity zeroed so a
-- teleport does not read as momentum, walk speed restored.
local function desyncCleanup()
	local hrp = Dodge.lastHrp
	if hrp then
		local hum = getHumanoid(hrp)
		if hum then
			pcall(function()
				hum:ChangeState(Enum.HumanoidStateType.Freefall)
				hum:Move(Vector3.new(0, 0, 0), false)
				if Dodge.baseWalk then
					hum.WalkSpeed = Dodge.baseWalk
				end
			end)
		end
		pcall(function()
			hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end)
	end
	Dodge.baseWalk = nil
	Dodge.lastHrp = nil
end

local function slide(hrp, unit, studs, hold, wantAnchor, exempt, noFlip)
	-- never end closer to an enemy
	local enemy = nil
	pcall(function()
		local best = nil
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Character then
				local root = plr.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local d = (root.Position - hrp.Position).Magnitude
					if not best or d < best then
						best = d
						enemy = root.Position
					end
				end
			end
		end
	end)
	local target = hrp.Position + unit * studs
	if enemy and not noFlip and (target - enemy).Magnitude < (hrp.Position - enemy).Magnitude then
		unit = -unit
		target = hrp.Position + unit * studs
	end
	Dodge.lastHrp = hrp
	-- INSTANT MOVER: the full distance lands inside this frame. Nothing is
	-- interpolated over later frames, so the server never gets a fast-motion
	-- stream to smooth back over us.
	local flat = Vector3.new(0, 0, -1)
	pcall(function()
		local l = hrp.CFrame.LookVector
		local v = Vector3.new(l.X, 0, l.Z)
		if v.Magnitude > 0.05 then
			flat = v.Unit
		end
	end)
	pcall(function()
		hrp.CFrame = CFrame.new(target, target + flat)
	end)
	pcall(function()
		hrp.Position = target
		hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end)
	-- announce the destination before physics reports it, so the server copy
	-- is already ahead when its own replication lands
	PosRelay.send(target)
	PosRelay.send(target)
	Dodge.relayPos = target
	Dodge.lastSlide = os.clock()
	local hum = getHumanoid(hrp)
	if hum then
		pcall(function()
			if Dodge.baseWalk == nil then
				Dodge.baseWalk = hum.WalkSpeed
			end
		end)
	end
end

local function slideStop()
	desyncCleanup()
end

-- THE PAIRED MOVER. A teleport is what gets him out of the shot's way in one frame and
-- stays the primary dodge; this is the half that makes the shot impossible to aim. The
-- Humanoid walks him at humSpeed studs/s, re-picking a brand new heading every humPick
-- seconds, always growing the gap to the line instead of shrinking it. Never a
-- replacement for the hop: it rides alongside it for a hard second per blast.
function Dodge.humPickDir(r)
	local av = r.avoid
	local d = nil
	if av and av.Magnitude > 0.05 then
		local s = Vector3.new(-av.Z, 0, av.X)
		if s.Magnitude < 0.05 then
			s = Vector3.new(1, 0, 0)
		end
		s = s.Unit
		-- The side is LATCHED for the whole run. Re-deriving it from the current rel
		-- mirrored the heading whenever the shot moved across him, and two mirrored
		-- picks walk the same segment back and forth through each other forever.
		if not r.side then
			r.side = (r.rel and s:Dot(r.rel) < 0) and -1 or 1
		end
		s = s * r.side
		-- the hop owns the along-beam axis; the run may only add a small along term
		-- and pays it back at once, or a random walk carries him down the beam
		local at = math.random() * 0.2 - 0.1 - (r.along or 0) * 0.12
		if at > 0.1 then
			at = 0.1
		elseif at < -0.1 then
			at = -0.1
		end
		d = s + av.Unit * at
	else
		local a = math.random() * 6.2831853
		d = Vector3.new(math.cos(a), 0, math.sin(a))
	end
	if d.Magnitude < 0.05 then
		d = Vector3.new(1, 0, 0)
	end
	d = d.Unit
	-- He keeps turning the way he was already going. A fresh random heading every
	-- pick puts him back on the spot he just left; a latched curl draws a wide arc.
	if not r.curl then
		r.curl = (math.random() < 0.5) and -1 or 1
	elseif math.random() < 0.2 then
		r.curl = -r.curl
	end
	local ca = r.curl * (math.random() * 0.7)
	local cs, sn = math.cos(ca), math.sin(ca)
	d = Vector3.new(d.X * cs - d.Z * sn, 0, d.X * sn + d.Z * cs)
	if d.Magnitude > 0.05 then
		d = d.Unit
	end
	-- The run is noise around the hop, not a second retreat, so past the armed spot
	-- he curves back -- by killing the outward part of the heading, never by
	-- reversing it, which is exactly what makes a two-point loop.
	local anchor = Dodge.home or r.origin
	local hrp = getHRP()
	if anchor and hrp then
		local off = hrp.Position - anchor
		off = Vector3.new(off.X, 0, off.Z)
		local rad = DODGE.homeRadius
		if type(rad) ~= "number" or rad < 20 then
			rad = 45
		end
		if off.Magnitude > 0.5 then
			local out = d:Dot(off.Unit)
			if out > 0 then
				d = d - off.Unit * (out + ((off.Magnitude > rad) and 0.9 or 0.35))
				if d.Magnitude < 0.05 then
					d = Vector3.new(-off.Z, 0, off.X) * (r.side or 1)
				end
				d = d.Unit
			end
		end
	end
	r.dir = d
	r.pick = os.clock()
end

function Dodge.humStart(dir, why, rel, av)
	local hrp = getHRP()
	if not hrp then
		return
	end
	local now = os.clock()
	local r = Dodge.run
	local fresh = (not r) or now >= (r.tEnd or 0)
	if not r then
		r = {}
		Dodge.run = r
		r.t0 = now
	end
	-- every hop re-anchors the walk on the spot it just landed on: the leash is the
	-- jitter around THIS shot, not a pin to wherever the last one put him
	r.origin = hrp.Position
	r.along = 0
	-- the latched side belongs to the shot that is now dead: the next pick re-reads
	-- it from this one, then holds it for the whole run
	r.side = nil
	if why then
		r.why = why
	end
	if rel then
		r.rel = rel
	end
	if av then
		r.avoid = av
	elseif dir and dir.Magnitude > 0.05 then
		-- only the escape side is known here, so the line he must not walk is the
		-- perpendicular of it -- feeding the escape vector in as the axis would
		-- make the run stride along the beam it is supposed to be stepping off
		r.avoid = Vector3.new(-dir.Z, 0, dir.X)
	end
	if fresh then
		-- ONE BLAST = ONE HARD SECOND, UNSTACKABLE. A blast that lands while that second is still
		-- running neither extends nor restarts it; the extra dodge waits for the NEXT blast after
		-- the current one expires. (It used to be refreshed by every hop, so a barrage made the
		-- humanoid run effectively indefinite.)
		r.tEnd = now + DODGE.humLife
		if Diag.recording then
			Diag.append(string.format("%s RUN %.0fms - %s - stacks refused %d", Diag.stamp(),
				(DODGE.humLife or 1) * 1000, tostring(why or ""), Dodge.runStack or 0))
		end
	else
		Dodge.runStack = (Dodge.runStack or 0) + 1
	end
	if not r.dir or now - (r.pick or 0) >= DODGE.humPick then
		Dodge.humPickDir(r)
	end
end

function Dodge.humStop()
	Dodge.run = nil
	local hrp = getHRP()
	if not hrp then
		return
	end
	local hum = getHumanoid(hrp)
	if hum then
		pcall(function()
			hum:Move(Vector3.new(0, 0, 0), false)
			if Dodge.baseWalk then
				hum.WalkSpeed = Dodge.baseWalk
			end
		end)
	end
	Dodge.baseWalk = nil
end

function Dodge.humStep(dt, now, hrp, hrpPos)
	local r = Dodge.run
	if not r then
		return
	end
	-- HARD CAP: the walk ends when its own second is up, whether shots are still live or not.
	-- Nothing here may extend it - that is what made the extra dodge stackable.
	if now >= (r.tEnd or 0) then
		Dodge.humStop()
		return
	end
	if now - (r.pick or 0) >= DODGE.humPick then
		Dodge.humPickDir(r)
		Dodge.runDir = r.dir
	end
	local hum = getHumanoid(hrp)
	if hum then
		pcall(function()
			if Dodge.baseWalk == nil then
				Dodge.baseWalk = hum.WalkSpeed
			end
			hum.WalkSpeed = DODGE.humSpeed
			local d = r.dir or Vector3.new(1, 0, 0)
			hum:Move(Vector3.new(d.X, 0, d.Z), false)
		end)
		Dodge.runSpeed = hum.WalkSpeed
	end
	r.t = now
	local disp = hrp.Position - hrpPos
	Dodge.runDist = disp.Magnitude
	if r.avoid and r.avoid.Magnitude > 0.05 then
		r.along = (r.along or 0) + disp:Dot(r.avoid.Unit)
	end
	-- the walk moves him too, so the relay copy must follow every frame or the
	-- desync sampler reads our own legwork as a server disagreement
	Dodge.relayPos = hrp.Position
	PosRelay.send(hrp.Position)
end


local function dodgeTeleport(dir, rel, force, srcPart)
	local hrp = getHRP()
	if not hrp then
		return
	end
	local side = Vector3.new(-dir.Z, 0, dir.X)
	if side.Magnitude < 0.05 then
		side = Vector3.new(1, 0, 0)
	end
	side = side.Unit
	if rel:Dot(side) < 0 then
		side = -side
	end
	Dodge.lastReason = "threat"
	Dodge.lastThreat = os.clock()
	Dodge.trace("blast", srcPart, force and "forced" or "closing")
	slide(hrp, side, DODGE.dodgeDist, nil, true)
	PosRelay.send(hrp.Position)
	Dodge.triggers = Dodge.triggers + 1
	-- one hop is enough: from here he keeps sliding sideways until that shot
	-- dies. His own blasts only get muted, never a glide.
	local mine = false
	pcall(function()
		mine = srcPart ~= nil and srcPart:GetNetworkOwner() == LocalPlayer
	end)
	if mine then
		Dodge.strafe = nil
	else
		-- ONE answer per blast. The hop is the dodge and the glide behind it is capped
		-- at 0.12 s (three frames, ~15 st more) by back-dating t0 against the expiry
		-- that already exists, so one shot can never read as a run across the map.
		-- Nothing else is touched: the charge tell, the walk home and the fake anchor
		-- belong to the Kamehameha and must survive a blast answering.
		local nowT = os.clock()
		Dodge.strafe = { t0 = nowT - DODGE.strafeTime + 0.16, part = srcPart, dir = side }
		Dodge.blastUntil = nowT + 0.6
		-- paired with the hop: the Humanoid takes over the moment the teleport lands
		Dodge.humStart(side, "blast", rel, dir)
	end
end

function Dodge.mute(part)
	local ok, owner = pcall(function()
		return part:GetNetworkOwner()
	end)
	if not ok or owner ~= LocalPlayer then
		return false
	end
	pcall(function()
		part.CanTouch = false
		part.CanQuery = false
	end)
	return true
end

function Dodge.ghostOn()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then
		return
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			pcall(function()
				if d.CanQuery ~= false then
					Dodge.ghosted[d] = true
					d.CanQuery = false
				end
				d.CanTouch = false
			end)
		end
	end
end

function Dodge.ghostOff()
	for part in pairs(Dodge.ghosted) do
		pcall(function()
			part.CanQuery = true
			part.CanTouch = true
		end)
	end
	Dodge.ghosted = {}
end

function Dodge.deflectOwned(root)
	local ok, owner = pcall(function()
		return root:GetNetworkOwner()
	end)
	if ok and owner == LocalPlayer then
		pcall(function()
			root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			root.CFrame = root.CFrame + Vector3.new(0, -80, 0)
		end)
		if Diag.recording then
			Diag.append(string.format("%s DEFLECT owned %s", Diag.stamp(), trunc(root.Name, 20)))
		end
		return true
	end
	return false
end

function Dodge.hop(part, dir, pos, hrpPos, force)
	-- STANDING IN THE DRILL IS THE EXERCISE. While his own training flag is up the dodge holds:
	-- capture 28 shows the trainer's Neon shards (col 245,115,0, 1.2x1.2x1.2, moving 58-199 st/s)
	-- arriving exactly like real blasts, and every hop takes him out of the hitbox he is there for.
	-- One gate, at the single choke point every dodge path goes through.
	local dcfg = Fight.cfg or DODGE
	if dcfg.trainFlag and dcfg.trainFlag ~= "" and Fight.training() then
		Dodge.trainSkips = (Dodge.trainSkips or 0) + 1
		Dodge.reason("training")
		return
	end
	-- a cast on the other side of the map is not a threat to us: 300 st at the
	-- slowest real blast speed is still ~1 s of warning, and everything in the
	-- capture that moved him for no reason sat 3900-6200 st away
	-- a reconciliation fight only suppresses ordinary hops; a forced one is an
	-- incoming shot at a caster we can see, and standing still there is a death.
	-- The decision is deferred to the impact window computed below.
	local desynced = not force and os.clock() < (Dodge.desyncUntil or 0)
	local reach = pos - hrpPos
	local dist = reach.Magnitude
	if dist > DODGE.threatRange then
		Dodge.reason("far")
		return
	end
	if not part or part.Parent == nil then
		return
	end
	-- TIME TO IMPACT, not distance: a shot moves him only once contact is inside
	-- the lead window. Every "dodged the air / dodged before it launched" case sat
	-- outside it. The lead is speed x (ttiWindow + latency), and a shot that has
	-- already learned a faster speed from damage uses that.
	local spd = 0
	local ws = Dodge.watch[part]
	pcall(function()
		local v = part.AssemblyLinearVelocity
		if v then
			spd = v.Magnitude
		end
	end)
	if ws and ws.speed and ws.speed > spd then
		spd = ws.speed
	end
	local shooter = Diag.shooterOf(pos, DODGE.hostileRange)
	local pf = shooter and Dodge.prof[shooter] or nil
	if pf and (pf.speed or 0) > spd then
		spd = pf.speed
	end
	local lead = math.max(spd, DODGE.blindSpeed) * (DODGE.ttiWindow + DODGE.latency)
	if desynced and dist > lead then
		Dodge.reason("desync")
		return
	end
	if dist > lead and dist > DODGE.radius + DODGE.dodgeDist then
		Dodge.reason("early")
		return
	end
	local root = shotRoot(part)
	if Dodge.hitFrame[root] == Dodge.frame then
		return
	end
	-- ONE dodge per blast, full stop. The lock is keyed on the shot PART itself, so
	-- one projectile can never move him twice, but a second, different blast gets its
	-- own answer on its own frame. Weak keys: dead shots stop costing memory.
	Dodge.hopAt = Dodge.hopAt or setmetatable({}, { __mode = "k" })
	local nowH = os.clock()
	if (Dodge.hopAt[part] or 0) > nowH - DODGE.strafeTime then
		Dodge.reason("early")
		return
	end
	Dodge.hopAt[part] = nowH
	-- one blast gets ONE teleport per frame at most; a second answer on the same
	-- shot only happens when the server has already pulled him back onto its line
	Dodge.hitFrame[root] = Dodge.frame
	Dodge.lastHopFrame = Dodge.frame
	Dodge.deflectOwned(root)
	Dodge.learnFlag(shooter)
	if shooter then
		-- STYLE LEARNING: how fast their shots really are, how often they fire, how
		-- far off they stand and how fast they themselves move. Every number here is
		-- measured from their own shots, never from a name list.
		local nowP = os.clock()
		local pfo = Dodge.prof[shooter] or { speed = spd, t = nowP }
		pfo.speed = math.max(pfo.speed or 0, spd)
		pfo.shots = (pfo.shots or 0) + 1
		local gap = pfo.last and nowP - pfo.last or nil
		if gap and gap > 0.05 and gap < 6 then
			pfo.rate = ((pfo.rate or gap) * 0.6) + gap * 0.4
		end
		pfo.last = nowP
		pfo.t = nowP
		local cp = Dodge.casterPos(shooter)
		if cp then
			local rr = (pos - cp).Magnitude
			pfo.range = ((pfo.range or rr) * 0.6) + rr * 0.4
			if pfo.cpos then
				local el = math.max(nowP - (pfo.lastC or nowP), 1 / 60)
				pfo.drift = (pfo.drift or 0) * 0.6 + ((cp - pfo.cpos).Magnitude / el) * 0.4
			else
				pfo.drift = pfo.drift or 0
			end
			pfo.cpos = cp
			pfo.lastC = nowP
		end
		Dodge.prof[shooter] = pfo
	end
	Diag.dodgeHops = (Diag.dodgeHops or 0) + 1
	-- Hold the LAST stable position (his ask: the pre-dodge spot matters more than wherever the last hop
	-- put him). The first dodge of a fresh engagement pins home to where he stood; the home bias and the
	-- settle-home return then keep pulling him back to that spot instead of drifting off it.
	if not Dodge.home or (os.clock() - (Dodge.lastThreat or 0)) > (DODGE.uiQuietSec or 1.2) then
		Dodge.home = Vector3.new(hrpPos.X, hrpPos.Y, hrpPos.Z)
	end
	Dodge.mute(part)
	dodgeTeleport(dir, pos - hrpPos, force, part)
end

-- a hit means the danger radius we assumed was too small: grow it to the
-- measured distance of the nearest live threat and remember this spot
function Dodge.noteDamage()
	local hrp = getHRP()
	if not hrp then
		return
	end
	local p = hrp.Position
	local nearest = nil
	for _, s in pairs(Dodge.watch) do
		if s.pos then
			local d = (s.pos - p).Magnitude
			if not nearest or d < nearest then
				nearest = d
			end
		end
	end
	if nearest and nearest < DODGE.aoeMax then
		Dodge.threatRadius = math.max(Dodge.threatRadius, nearest + 2)
	end
	-- damage we did not predict = false negative; it also writes the per-caster
	-- row (how fast their shots really travel, how wide they really hit)
	if not nearest or nearest > Dodge.threatRadius + 6 then
		Dodge.fn = Dodge.fn + 1
	end
	local blame = Diag.shooterOf(p, DODGE.aoeMax)
	if blame then
		local pf = Dodge.prof[blame] or {}
		pf.aoe = math.max(pf.aoe or 0, nearest or 0)
		pf.t = os.clock()
		Dodge.prof[blame] = pf
	end
	Dodge.dangers[#Dodge.dangers + 1] = { pos = p, t = os.clock(), r = Dodge.threatRadius }
	Diag.append(string.format("%s DANGER zone r%.0f at %s", Diag.stamp(), Dodge.threatRadius, fmtVec(p)))
end

function Dodge.checkThreat(part, dir, pos, hrpPos, force)
	Dodge.hopName = part and part.Name or "?"
	local rel = pos - hrpPos
	local along = rel:Dot(dir)
	if along >= 0 then
		return
	end
	local perp = (rel + dir * (-along)).Magnitude
	if perp > DODGE.radius then
		return
	end
	Dodge.hop(part, dir, pos, hrpPos, force)
end

function Dodge.nearEnemy(pos)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - pos).Magnitude <= DODGE.preemptRange then
				return true
			end
		end
	end
	return false
end

function Dodge.beamish(d)
	local longAxis = 0
	local matName = ""
	pcall(function()
		longAxis = math.max(d.Size.X, d.Size.Y, d.Size.Z)
		matName = d.Material and d.Material.Name or ""
	end)
	return matName == "Neon" or longAxis >= DODGE.beamMinSize
end

-- A beam sweeps: the part that was 60 st off our line a moment ago is on it
-- now, and a spawn-only check never notices. Keep the promising ones and
-- re-test their geometry every frame until they die.
function Dodge.remember(d, dodged)
	-- remembered whether or not it already moved us: the hop is one frame, the
	-- beam is seconds, and the holding is what keeps him alive through it
	if not Dodge.beamish(d) then
		return
	end
	Dodge.segWatch = Dodge.segWatch or {}
	Dodge.segWatch[d] = os.clock()
	local n = 0
	for _ in pairs(Dodge.segWatch) do
		n = n + 1
	end
	if n > 60 then
		local oldest, oldestT = nil, math.huge
		local now = os.clock()
		for k, t in pairs(Dodge.segWatch) do
			if now - t < oldestT then
				oldest, oldestT = k, t
			end
		end
		if oldest then
			Dodge.segWatch[oldest] = nil
		end
	end
end

-- facing us is structural proof that a part appearing beside this player is
-- meant for us, and it costs no frames the way a flag-learned signal can
function Dodge.shooterAimsAt(pos, hrpPos)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - pos).Magnitude <= DODGE.hostileRange then
				local toUs = hrpPos - root.Position
				local flat = Vector3.new(toUs.X, 0, toUs.Z)
				if flat.Magnitude > 0.5 then
					local look = root.CFrame.LookVector
					local flatLook = Vector3.new(look.X, 0, look.Z)
					if flatLook.Magnitude > 0.2 and flatLook.Unit:Dot(flat.Unit) >= DODGE.aimDot then
						return true, root.Position
					end
				end
			end
		end
	end
	return false, nil
end

-- While a proven beam exists, hold the lateral clearance from its line: step
-- again every frame it is still inside beamDist, so a beam that arrives after
-- the first hop is answered as many times as it takes.
-- How far from the axis he has to be: the beam's own thickness counts, because
-- a 52x52x52 body measured to its centre line leaves him inside the glow.
function Dodge.beamNeed(d)
	local thick = math.min(d.Size.X, d.Size.Y, d.Size.Z)
	return DODGE.beamDist + math.min(30, thick * 0.5)
end

function Dodge.beamHold(d, hrp, hrpPos)
	local now = os.clock()
	-- One dodge per shot: while a blast answer is still the thing moving him, a part
	-- that also reads as a beam must not spend a second teleport on the same shot.
	if now < (Dodge.blastUntil or 0) then
		return false
	end
	local sx, sy, sz = d.Size.X, d.Size.Y, d.Size.Z
	local longAxis = math.max(sx, sy, sz)
	if longAxis < DODGE.beamMinSize or longAxis > DODGE.beamMaxLen then
		return false
	end
	local dir = nil
	pcall(function()
		dir = d.CFrame.LookVector
	end)
	if not dir or dir.Magnitude < 0.1 then
		return false
	end
	dir = dir.Unit
	-- The HEAD of the beam is the clock: while it stands still nothing moves him,
	-- the frame it travels he takes one instant perpendicular hop.
	Dodge.beamHead = Dodge.beamHead or {}
	local hsgn = (hrpPos - d.Position):Dot(dir) >= 0 and 1 or -1
	local headNow = d.Position + dir * (longAxis * 0.5 * hsgn)
	local headWas = Dodge.beamHead[d]
	Dodge.beamHead[d] = headNow
	local headMoved = headWas ~= nil and (headNow - headWas).Magnitude >= DODGE.headMove
	Dodge.beamAxis = Dodge.beamAxis or {}
	local prevAxis = Dodge.beamAxis[d]
	Dodge.beamAxis[d] = dir
	if prevAxis and (prevAxis - dir).Magnitude > DODGE.sweepTurn then
		-- the beam TURNED: that is the sweep. He answers the new axis from this
		-- frame on and starts walking back to the spot he left, instead of running
		-- with it across the map.
		Dodge.beamTurn = now
		if Dodge.returnTo == nil then
			local ch = Dodge.charge
			Dodge.returnTo = (ch and ch.moved and ch.from) or Dodge.home
			Dodge.returnT = now
		end
		Dodge.bnote(d, "turn", string.format(" swing%.2f", (prevAxis - dir).Magnitude))
	end
	local rel = d.Position - hrpPos
	if rel.Magnitude > DODGE.beamRange then
		Dodge.bnote(d, "range", string.format(" d%.0f", rel.Magnitude))
		return false
	end
	local homeP = Dodge.home
	local need = Dodge.beamNeed(d)
	-- Inside the glow nothing may keep him parked. Capture 23: a 68 -> 100 st Neon
	-- ball grew around him (d0, lat 0.0) and he stood still for a full second
	-- because the armed anchor had gone stale at +678 st.
	local inside = rel.Magnitude < need * 0.25
	-- The leash caps how far ONE beam may drag him; it may never veto an escape
	-- from a volume already centred on him.
	if homeP and (hrpPos - homeP).Magnitude > math.max(DODGE.beamHoldMax, DODGE.beamKeep) and not inside then
		Dodge.bnote(d, "leash", string.format(" armed+%.0f d%.0f", (hrpPos - homeP).Magnitude, rel.Magnitude))
		return false
	end
	local along = rel:Dot(dir)
	-- the HEAD is the danger, not the infinite line through the beam: a part whose
	-- own span does not reach him has not arrived yet. A 1x1x1 head must be inside
	-- headPad; a 400 st body counts from its centre out to both ends.
	if math.abs(along) > longAxis * 0.5 + DODGE.headPad then
		Dodge.bnote(d, "head", string.format(" along%.0f win%.0f d%.0f", along, longAxis * 0.5 + DODGE.headPad, rel.Magnitude))
		return false
	end
	local lateral = (rel + dir * (-along)).Magnitude
	if Dodge.holdDist == nil then
		Dodge.holdDist = {}
	end
	-- the per-part budget is refilled ONLY when that part genuinely stopped being
	-- a danger. Resetting it whenever another part was looked at last let a locking
	-- beam re-arm its whole 110 st every frame (measured: 153 -> 373 st of drift).
	if Dodge.holdPart ~= d then
		Dodge.holdPart = d
		if Dodge.beamOrigin == nil then
			-- the spot he held before this beam existed; he is owed it back
			Dodge.beamOrigin = Vector3.new(hrpPos.X, hrpPos.Y, hrpPos.Z)
		end
	end
	if lateral >= DODGE.beamKeep or (lateral >= need and (Dodge.holdDist[d] or 0) == 0) then
		-- A beam that FOLLOWS him is briefly off-line every frame while rel stays
		-- tiny, so refilling here re-armed the whole 110-st budget every 0.1 s and
		-- the locking-beam drift tripled (153 -> 373 st). Only a part that has
		-- actually left the neighbourhood gets its budget back.
		if (Dodge.holdDist[d] or 0) == 0 or rel.Magnitude > need then
			Dodge.holdDist[d] = 0
			if Dodge.holdSide then Dodge.holdSide[d] = nil end
		end
		return false
	end
	local proof = Dodge.intentFor(d.Position)
	local lined, fromPos = Dodge.launchedFrom(d.Position, dir)
	local between = lined
	if between and fromPos then
		between = (hrpPos - d.Position):Dot(dir) * (fromPos - d.Position):Dot(dir) <= 0
	end
	if not (proof or (lined and (between or not fromPos))) then
		Dodge.bnote(d, "believe", string.format(" lat%.1f need%.0f lined=%s bet=%s", lateral, need, tostring(lined), tostring(between)))
		return false
	end
	-- Inside the glow the escape is always the PERPENDICULAR of the beam's axis -
	-- running along it, which is what a home bias picks, never leaves a long part.
	local side = Vector3.new(-dir.Z, 0, dir.X)
	if side.Magnitude < 0.05 then
		side = Vector3.new(1, 0, 0)
	end
	side = side.Unit
	-- step away from the line, not toward it: rel points at the beam. Pick the
	-- side ONCE per beam; near the axis rel is ~0 so the sign flips every frame
	-- and the whole budget is spent walking back and forth across the glow.
	Dodge.holdSide = Dodge.holdSide or {}
	local outside = false
	if homeP then
		outside = (hrpPos - homeP).Magnitude > DODGE.homeRadius
	end
	local fixed = Dodge.holdSide[d]
	if inside then
		if not fixed then
			-- still away from the line, never toward it: a latch that points at a
			-- tracking beam makes him chase it across the map
			if rel:Dot(side) > 0 then
				side = -side
			end
			Dodge.holdSide[d] = side
		end
		if fixed then
			side = fixed
		end
	elseif fixed and not outside then
		side = fixed
	elseif homeP and outside then
		-- the beam is dragging him off: walk the side that points back home
		local toHome = homeP - hrpPos
		if toHome.Magnitude > 0.5 and side:Dot(toHome) < 0 then
			side = -side
		end
		Dodge.holdSide[d] = side
	else
		if not inside and rel:Dot(side) > 0 then
			side = -side
		end
		Dodge.holdSide[d] = side
	end
	Dodge.holdDist = Dodge.holdDist or {}
	local spent = Dodge.holdDist[d] or 0
	Dodge.holdAt = Dodge.holdAt or {}
	if spent >= DODGE.beamKeep or (not headMoved and now - (Dodge.holdAt[d] or 0) < 0.1) then
		return false
	end
	-- one instant 40-st perpendicular hop per head move, until he is off the path
	local step = math.min(150, math.max(DODGE.beamHop, need - lateral + 12), DODGE.beamKeep - spent)
	if step < 8 then
		return false
	end
	Dodge.holdAt[d] = now
	Dodge.lastHold = now
	Dodge.lastReason = "beam"
	Dodge.lastThreat = os.clock()
	Dodge.trace("beam", d, string.format("hold %.0f/%.0f st%s", lateral, spent + step, inside and " inside" or ""))
	slide(hrp, side, step, nil, true)
	Dodge.holdDist[d] = spent + step
	Dodge.holdTravel = (Dodge.holdTravel or 0) + step
	PosRelay.send(hrp.Position)
	Dodge.triggers = Dodge.triggers + 1
	return true
end

function Dodge.recheckBeams(hrp, hrpPos, now)
	if Dodge.segWatch and next(Dodge.segWatch) ~= nil then
		for part, t in pairs(Dodge.segWatch) do
			local rel = part.Position - hrpPos
			if part.Parent == nil or (now - t > DODGE.segTrack and rel.Magnitude > DODGE.beamRange) then
				Dodge.segWatch[part] = nil
			else
				local lateralOK = true
				if rel.Magnitude <= DODGE.beamRange then
					Dodge.segWatch[part] = now
					if not Dodge.beamHold(part, hrp, hrpPos) then
						if not Dodge.segDodge(part) then
							Dodge.beamDodge(part)
						end
					end
				end
				if lateralOK and rel.Magnitude > DODGE.beamRange then
					Dodge.segWatch[part] = nil
				end
			end
		end
	end
	if Dodge.confirm and next(Dodge.confirm) ~= nil then
		for part, c in pairs(Dodge.confirm) do
			if part.Parent == nil or now - c.t > 0.25 then
				Dodge.confirm[part] = nil
			else
				local pos = part.Position
				local delta = pos - c.pos
				if delta.Magnitude > 0.4 then
					local rel = pos - hrpPos
					local closing = rel:Dot(delta) < 0
					local perp = rel.Magnitude
					if closing and perp <= DODGE.radius + math.max(part.Size.X, part.Size.Y, part.Size.Z) then
						Dodge.confirm[part] = nil
						Dodge.hop(part, delta.Unit, pos, hrpPos, true)
					else
						Dodge.confirm[part] = nil
					end
				end
			end
		end
	end
end

-- Why did he stand still inside a Kamehameha? These two writers answer that
-- from the capture alone: bnote prints every gate that refused a beam, and
-- beamAudit prints the whole beam-shaped world ~6x/s while recording.
function Dodge.bnote(d, why, extra)
	if not Diag.recording or not d then
		return
	end
	Dodge.bnoteT = Dodge.bnoteT or {}
	local t = os.clock()
	if (Dodge.bnoteT[d] or 0) > t - 0.4 then
		return
	end
	Dodge.bnoteT[d] = t
	Diag.append(string.format("%s BEAMSKIP %s why=%s%s", Diag.stamp(), describePart(d), why, extra or ""))
end

function Diag.beamAudit(hrpPos)
	local t = os.clock()
	if (Diag.beamAuditT or 0) > t - 0.15 then
		return
	end
	Diag.beamAuditT = t
	if not Diag.auditBanner then
		Diag.auditBanner = true
		Diag.append(string.format("%s BEAMAUDIT on: every 0.15 s every beam-shaped part in workspace, its head/axis geometry against him, and every gate that refused it (BEAMSKIP).", Diag.stamp()))
	end
	local parts = scanList(workspace, 3, 2500)
	local beamish, shown, near = 0, 0, nil
	for _, d in ipairs(parts) do
		pcall(function()
			if not d:IsA("BasePart") then
				return
			end
			local s = d.Size
			local la = math.max(s.X, s.Y, s.Z)
			local neon = d.Material and d.Material.Name == "Neon"
			if la < DODGE.beamMinSize and not neon then
				return
			end
			beamish = beamish + 1
			local rel = d.Position - hrpPos
			local dd = rel.Magnitude
			if not near or dd < near then
				near = dd
			end
			if shown >= 10 or dd > DODGE.beamRange + 120 then
				return
			end
			shown = shown + 1
			local look = Vector3.new(0, 0, -1)
			pcall(function()
				look = d.CFrame.LookVector
			end)
			local along = rel:Dot(look)
			local lat = (rel + look * (-along)).Magnitude
			local v = 0
			pcall(function()
				v = d.AssemblyLinearVelocity.Magnitude
			end)
			Diag.append(string.format("%s BEAMPART %s d%.0f along%.0f lat%.1f win%.0f v%.0f sz%.0fx%.0fx%.0f%s",
				Diag.stamp(), describePart(d), dd, along, lat, la * 0.5 + DODGE.headPad, v, s.X, s.Y, s.Z,
				d.Anchored and " anch" or ""))
		end)
	end
	Diag.append(string.format("%s BEAMWORLD scan=%d beamish=%d nearest=%s he=%s gates: need=%.0f headPad=%.0f leash=%.0f believed=%d",
		Diag.stamp(), #parts, beamish, near and string.format("%.0f st", near) or "-", fmtVec(hrpPos),
		DODGE.beamDist, DODGE.headPad, DODGE.beamHoldMax, (function()
			local n = 0
			for _ in pairs(Dodge.segWatch or {}) do
				n = n + 1
			end
			return n
		end)()))
end

function Dodge.step(dt)
	if not Dodge.enabled and not Dodge.avoidEnabled then
		if Dodge.run then
			Dodge.humStop()
		end
		return
	end
	local hrp = getHRP()
	if not hrp then
		return
	end
	Dodge.frame = Dodge.frame + 1
	local hrpPos = hrp.Position
	local now = os.clock()
	-- server-truth sampler: if the position we relayed and the one the engine
	-- settled on disagree for a few frames running, the client is not
	-- authoritative right now, so blast hops stand down for 2 s instead of
	-- fighting the reconciliation (one-frame jumps are not a disagreement).
	-- While a glide is in flight the disagreement IS the teleport settling, so the
	-- sampler waits instead of muting the next shot that is already closing.
	if Dodge.relayPos and now - (Dodge.lastSlide or 0) <= 0.5 and not Dodge.strafe then
		local gap = (hrpPos - Dodge.relayPos).Magnitude
		if gap > 12 then
			Dodge.desyncN = (Dodge.desyncN or 0) + 1
			if Dodge.desyncN >= 3 then
				Dodge.desyncUntil = now + 2
				Dodge.desyncN = 0
				Dodge.relayPos = nil
			end
		elseif gap < 4 then
			Dodge.relayPos = nil
			Dodge.desyncN = 0
		end
	end
	-- frame-budget governor: slow frames cost scan depth, never dodge timing
	if (dt or 0) > DODGE.frameMax then
		Dodge.slowFrames = (Dodge.slowFrames or 0) + 1
	elseif (Dodge.slowFrames or 0) > 0 then
		Dodge.slowFrames = Dodge.slowFrames - 1
	end
	-- The armed anchor goes stale: he dies, respawns, flies or gets knocked back
	-- hundreds of studs away, and every distance-to-home rule then reads "budget
	-- spent" forever. Roll it at most once a second so a beam can still not drag
	-- him across the map, but a stale anchor can never paralyse him. (capture 23:
	-- armed+678 while a 100-st Neon ball grew around him)
	if Dodge.home and now - (Dodge.anchorSet or 0) > 0.5 then
		Dodge.anchorSet = now
		-- Re-anchor only when the drift was NOT made of his own holds: a beam that
		-- genuinely chases him across the map must stay leashed, but a respawn or a
		-- knockback (drift with no holds behind it) must not disable him forever.
		if (hrpPos - Dodge.home).Magnitude - (Dodge.holdTravel or 0) > DODGE.beamHoldMax
			and now - (Dodge.lastThreat or 0) > 1.5 then
			Dodge.home = hrpPos
			Dodge.holdTravel = 0
			Dodge.anchorRolls = (Dodge.anchorRolls or 0) + 1
		end
	end
	if Diag.recording and Dodge.frame % 4 == 0 then
		Diag.beamAudit(hrpPos)
	end
	for part, s in pairs(Dodge.watch) do
		if part.Parent == nil or now - s.t0 > 3 then
			Dodge.watch[part] = nil
		else
			local pos = part.Position
			local delta = pos - s.pos
			if delta.Magnitude > 0 then
				local speedNow = delta.Magnitude / math.max(dt or (1 / 60), 1e-3)
				s.pos = pos
				s.dir = delta.Unit
				s.speed = speedNow
				local relB = pos - hrpPos
				local alongB = relB:Dot(s.dir)
				local sideB = relB + s.dir * (-alongB)
				local lateralB = sideB.Magnitude
				local keepB = math.max(DODGE.blastKeep, (Dodge.threatRadius or 0) + 5)
				if now < (Dodge.kiteBoostUntil or 0) then
					keepB = keepB + 20
				end
				if alongB < 0 then
					s.closing = true
				elseif s.closing then
					s.closing = nil
					-- it crossed us and never landed: a false positive, counted
					if lateralB > DODGE.radius then
						Dodge.fp = Dodge.fp + 1
					end
				end
				if speedNow >= DODGE.minSpeed and alongB < 0 and lateralB < keepB then
					if not Dodge.keepPart or lateralB < (Dodge.keepLateral or 1e9) then
						Dodge.keepPart = part
						Dodge.keepDist = relB.Magnitude
						Dodge.keepLateral = lateralB
						Dodge.keepDir = s.dir
						Dodge.keepRel = relB
						Dodge.keepT = now
					end
				end
				s.t = now
				if speedNow >= DODGE.minSpeed then
					Dodge.checkThreat(part, delta.Unit, pos, hrpPos)
				end
			end
		end
	end
	Dodge.recheckBeams(hrp, hrpPos, now)
	if Dodge.frame % 120 == 0 then
		for root, f in pairs(Dodge.hitFrame) do
			if root.Parent == nil or Dodge.frame - f > 240 then
				Dodge.hitFrame[root] = nil
			if Dodge.segDone then
				Dodge.segDone[root] = nil
			end
			end
		end
		local nowT = os.clock()
		for i = #Dodge.dangers, 1, -1 do
			if nowT - Dodge.dangers[i].t > DODGE.dangerLife then
				table.remove(Dodge.dangers, i)
			end
		end
	end
	-- stay outside the cast radius of every enemy: hits are decided at cast
	-- time against the server position, so being far BEFORE the cast is the
	-- only defense that works
	if Dodge.kite then
		local nowR = os.clock()
		do
			local nearestD, nearestP = nil, nil
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer and plr.Character then
					local rootP = plr.Character:FindFirstChild("HumanoidRootPart")
					if rootP then
						local d = (rootP.Position - hrpPos).Magnitude
						if not nearestD or d < nearestD then
							nearestD = d
							nearestP = rootP.Position
						end
					end
				end
			end
			Dodge.nearestEnemyDist = nearestD
			local zoneR = Dodge.threatRadius + 5
			if os.clock() < (Dodge.kiteBoostUntil or 0) then
				zoneR = Dodge.threatRadius + 25
			end
			local inZone = nearestD and nearestP and nearestD < zoneR

			local keepMoving = nearestD and nearestP and nearestD < Dodge.threatRadius + 15
			if not keepMoving and Dodge.kiteMoving then
				Dodge.kiteMoving = false
				slideStop()
			end
			if inZone and DODGE.useEmergency and nearestD and nearestD < 30 then
				Dodge.tryTransmission()
			end
			if inZone then
				local away = hrpPos - nearestP
				away = Vector3.new(away.X, 0, away.Z)
				if away.Magnitude > 0.5 then
					Dodge.lastRetreat = nowR
					Dodge.kiteMoving = true
					local axis = pickAxis(hrp, away.Unit)
					if not axis then
						axis = away.Unit * DODGE.offset
					end
					slide(hrp, axis.Unit, DODGE.offset, true, true)
					PosRelay.send(hrp.Position)
					Dodge.triggers = Dodge.triggers + 1
					Diag.dodgeHops = (Diag.dodgeHops or 0) + 1
				end
			end
		end
	end
	-- a blast travels a straight line: after the hop he keeps moving sideways
	-- (orbiting the shooter when we know where they stand) until that shot dies,
	-- instead of freezing on a new dime mark for the rest of its flight
	-- A charge model just appeared beside a player, so the beam is 1.4-1.8 s away
	-- (capture 23: charge at 27.83 s, first stream part at 29.67 s, 253-303 st out -
	-- beyond beamRange). He does not wait to read it: ONE deliberate step off the
	-- aim line decides where the Kamehameha has to go, and he walks back afterwards.
	if Dodge.charge then
		local ch = Dodge.charge
		if now - ch.t > DODGE.chargeLead then
			Dodge.charge = nil
		elseif not ch.moved then
			local cpos = Dodge.casterPos(ch.name)
			if cpos and (cpos - hrpPos).Magnitude <= DODGE.beamRange + DODGE.chargeLook then
				ch.moved = true
				ch.from = hrpPos
				local away = hrpPos - cpos
				local side = Vector3.new(-away.Z, 0, away.X)
				if side.Magnitude < 0.05 then
					side = Vector3.new(1, 0, 0)
				end
				side = side.Unit
				if Dodge.home then
					-- take the side that keeps him nearer the area he is holding
					local a = (hrpPos + side * DODGE.chargeStep - Dodge.home).Magnitude
					local b = (hrpPos - side * DODGE.chargeStep - Dodge.home).Magnitude
					if a > b then
						side = -side
					end
				end
				Dodge.lastReason = "charge"
				Dodge.trace("charge", nil, "jump off line")
				-- INSTANT, and exactly chargeJump from the caster: he leaves along the
				-- perpendicular, so the distance is sqrt(d^2 + step^2) and the step that
				-- solves it puts him 500 st away without standing him on the beam path.
				local step = DODGE.chargeStep
				local d2 = away.X * away.X + away.Y * away.Y + away.Z * away.Z
				if d2 < DODGE.chargeJump * DODGE.chargeJump then
					step = math.sqrt(DODGE.chargeJump * DODGE.chargeJump - d2)
				else
					step = 0
				end
				if step > 0.5 then
					slide(hrp, side, step, nil, true)
					PosRelay.send(hrp.Position)
					Dodge.triggers = Dodge.triggers + 1
				end
			end
		end
	end
	-- Kamehameha fakes: while it charges and while it fires, he never sits still on
	-- one point. He keeps the side of the line he is already on and walks a short
	-- ladder that runs ALONG the beam, so every fake is a new position and none of
	-- them pass back through the Kamehameha. Net travel stays capped, so no leash
	-- maths reads it as a run -- but nothing can be aimed at him.
	local jitWhy = nil
	local chJ = Dodge.charge
	if chJ and now - (chJ.t or 0) <= DODGE.chargeLead then
		jitWhy = "charge"
	elseif Dodge.holdPart and Dodge.holdPart.Parent ~= nil and now - (Dodge.lastHold or 0) < 0.5 then
		jitWhy = "fire"
	end
	if jitWhy and not Dodge.strafe
		and now - (Dodge.lastFake or 0) >= DODGE.jitterGap
		and now - (Dodge.lastSlide or 0) > 0.12 then
		local anchor = Dodge.jitAnchor
		if not anchor or now - (Dodge.jitSet or 0) > 1 or now - (Dodge.lastSlide or 0) < 0.05 then
			anchor = Vector3.new(hrpPos.X, hrpPos.Y, hrpPos.Z)
			Dodge.jitAnchor = anchor
			Dodge.jitSet = now
			Dodge.jitSign = nil
			Dodge.jitPhase = 0
		end
		local ax = nil
		local hp = Dodge.holdPart
		if hp and hp.Parent and Dodge.beamAxis then
			ax = Dodge.beamAxis[hp]
		end
		if (not ax or ax.Magnitude < 0.05) and (chJ or hp) then
			local cp = Dodge.casterPos((chJ and chJ.name) or nil)
			if cp then
				ax = Vector3.new(hrpPos.X - cp.X, 0, hrpPos.Z - cp.Z)
			end
		end
		local side = Vector3.new(1, 0, 0)
		if ax and ax.Magnitude > 0.05 then
			side = Vector3.new(-ax.Unit.Z, 0, ax.Unit.X)
			if side.Magnitude < 0.05 then
				side = Vector3.new(1, 0, 0)
			end
			side = side.Unit
		end
		-- a fake may never land him back on a live beam line: only jitter once the
		-- clearance already covers a whole fake step
		local clearOK = true
		if hp and hp.Parent and ax and ax.Magnitude > 0.05 then
			local rel = hp.Position - hrpPos
			local al = rel:Dot(ax.Unit)
			clearOK = (rel + ax.Unit * (-al)).Magnitude >= (Dodge.beamNeed(hp) or 60) + DODGE.jitterStep
		end
		if clearOK then
			local u = nil
			if ax and ax.Magnitude > 0.05 then
				u = ax.Unit
				local ref = (hp and hp.Parent and hp.Position) or hrpPos
				local rel = Vector3.new(hrpPos.X - ref.X, 0, hrpPos.Z - ref.Z)
				local lat = rel + u * (-rel:Dot(u))
				-- whichever side he is on becomes his side for the rest of this beam
				if lat.Magnitude > 1 then
					Dodge.jitSign = (lat:Dot(side) >= 0) and 1 or -1
				end
			end
			-- A fake is a NEW POINT on a ladder of eight, and every rung is on his own
			-- side: the lateral distance swings 10-22 st so the jitter is perpendicular
			-- and hard to aim, but the sign never flips, so he cannot cross the beam.
			Dodge.jitPhase = (Dodge.jitPhase or 0) % #DODGE.jitterPat + 1
			local p = DODGE.jitterPat[Dodge.jitPhase]
			local sgn = Dodge.jitSign or 1
			local want = anchor + side * (sgn * p[1] * DODGE.jitterMax)
			if u then
				want = want + u * (p[2] * DODGE.jitterMax)
			end
			local to = Vector3.new(want.X - hrpPos.X, 0, want.Z - hrpPos.Z)
			if to.Magnitude > 1 then
				Dodge.lastFake = now
				Dodge.lastReason = "fake"
				slide(hrp, to.Unit, math.min(DODGE.jitterStep, to.Magnitude), true, false, nil, true)
				PosRelay.send(hrp.Position)
				Dodge.triggers = Dodge.triggers + 1
			end
		end
	end
	-- The beam is gone: he is owed the spot he held before it appeared.
	if Dodge.beamOrigin and (Dodge.holdPart == nil or Dodge.holdPart.Parent == nil) then
		Dodge.returnTo = Dodge.beamOrigin
		Dodge.returnT = now
		Dodge.beamOrigin = nil
	end
	-- Settle-home REMOVED per Luiz: with live threats it ping-pongs (dodge out, return
	-- back, every 0.6s) and reads as uncontrollable side-to-side teleporting. Only the
	-- beam-origin return above remains: if the beam DRAGGED him, he gets his spot back
	-- once it dies. Nothing else pulls him anywhere.
	-- Back to the spot he was holding. If it is far, take bigger bounded steps so the return finishes
	-- inside the window instead of timing out; never land in melee. The window is 6 s (not 2.5) so a
	-- long beam pull still has time to walk him home once the danger clears.
	if Dodge.returnTo then
		local off = (hrpPos - Dodge.returnTo).Magnitude
		if off <= 10 or now - Dodge.returnT > 6 then
			Dodge.returnTo = nil
		elseif now - (Dodge.lastThreat or 0) > DODGE.returnGap and not Dodge.keepDir then
			local to = Vector3.new(Dodge.returnTo.X - hrpPos.X, 0, Dodge.returnTo.Z - hrpPos.Z)
			if to.Magnitude > 0.5 then
				local far = off > (DODGE.returnSnapDist or 25)
				local step = far and off or math.min(DODGE.returnStep, off)
				local land = hrpPos + to.Unit * step
				local open = true
				pcall(function()
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= LocalPlayer and plr.Character then
							local root = plr.Character:FindFirstChild("HumanoidRootPart")
							if root and (root.Position - land).Magnitude < DODGE.returnMelee then
								open = false
							end
						end
					end
				end)
				if open then
					Dodge.reason("return")
					Dodge.lastReason = "return"
					slide(hrp, to.Unit, step, true, false, nil, true)
					PosRelay.send(hrp.Position)
					Dodge.triggers = Dodge.triggers + 1
					if far then
						Dodge.returnTo = nil
					end
				end
			end
		end
	end
	-- Live travelling parts are the only honest barrage counter: 2+ means one event
	-- still in flight, so every mover below keeps paying distance until they die.
	local liveN = 0
	for d, w in pairs(Dodge.watch) do
		if w.t0 > now - 1 and d.Parent ~= nil then
			liveN = liveN + 1
		end
	end
	if liveN >= 1 and now - (Dodge.lastThreat or 0) < 0.6 then
		liveN = liveN + 1
	end
	Dodge.barrage = liveN
	-- The paired humanoid run is stepped once per frame: it rides with every hop,
	-- keeps re-picking its own headings and stops on its own clock.
	local rr = Dodge.run
	if rr and Dodge.keepPart and Dodge.keepPart.Parent ~= nil and Dodge.keepDir then
		rr.avoid = Dodge.keepDir
		rr.rel = Dodge.keepRel
	end
	Dodge.humStep(dt, now, hrp, hrpPos)
	if Dodge.strafe then
		local st = Dodge.strafe
		if now - st.t0 > DODGE.strafeTime or (st.part and st.part.Parent == nil) then
			Dodge.strafe = nil
		else
			-- straight side-steps: circling can bring him back through the spot he
			-- just left, which is exactly where the shot still is. A remembered keep
			-- direction must not veto this: the keep flag is refreshed later in the
			-- same frame, so vetoing here cancelled the glide on every blast.
			if not st.traced then
				st.traced = true
				Dodge.trace("strafe", st.part, "side")
			else
				Dodge.reason("strafe")
			end
			Dodge.lastReason = "strafe"
			local stopG = false
			local tgt = hrpPos + st.dir * DODGE.strafeStep
			pcall(function()
				for _, plr in ipairs(Players:GetPlayers()) do
					if plr ~= LocalPlayer and plr.Character then
						local r = plr.Character:FindFirstChild("HumanoidRootPart")
						if r and (tgt - r.Position).Magnitude < (hrpPos - r.Position).Magnitude - 0.5 then
							stopG = true
						end
					end
				end
			end)
			if stopG then
				Dodge.strafe = nil
			else
				slide(hrp, st.dir, DODGE.strafeStep, true, false)
				PosRelay.send(hrp.Position)
				Dodge.triggers = Dodge.triggers + 1
			end
		end
	end
	-- a keep step only runs while that shot is alive and still closing; a
	-- remembered direction must never move us on its own
	if Dodge.keepPart == nil or Dodge.keepPart.Parent == nil or Dodge.keepLateral == nil
		or now - (Dodge.keepT or 0) > 0.6 or (Dodge.keepDist or 0) > DODGE.keepMaxRange then
		Dodge.keepDir = nil
		Dodge.keepRel = nil
		Dodge.keepDist = nil
		Dodge.keepPart = nil
	end
	if Dodge.keepDir and not Dodge.avoidEnabled and os.clock() - (Dodge.lastKeep or 0) > 0.05 then
		local keepNow = math.max(DODGE.blastKeep, (Dodge.threatRadius or 0) + 5)
		local budgetK = DODGE.keepBudget
		-- No distance escalation for anything tracked here: 45 st of lateral pull and
		-- a 150 st budget per shot, the same as before. Only the beam HEAD path is
		-- allowed to take him far, so a ki blast volley can never drag him 200 st.
		local barrage = false
		if now < (Dodge.kiteBoostUntil or 0) then
			keepNow = keepNow + 20
		end
		local deficit = keepNow - (Dodge.keepLateral or 0)
		Dodge.keepCounts = Dodge.keepCounts or {}
		Dodge.keepFails = Dodge.keepFails or {}
		Dodge.keepLat = Dodge.keepLat or {}
		Dodge.keepSpent = Dodge.keepSpent or {}
		local rootK = Dodge.keepPart
		local stepsN = Dodge.keepCounts[rootK] or 0
		local prevLat = Dodge.keepLat[rootK]
		local failsN = Dodge.keepFails[rootK] or 0
		local spentK = Dodge.keepSpent[rootK] or 0
		if prevLat and (Dodge.keepLateral or 0) > prevLat - 1.5 then
			failsN = failsN + 1
		else
			failsN = 0
		end
		Dodge.keepLat[rootK] = Dodge.keepLateral
		Dodge.keepFails[rootK] = failsN
		Dodge.keepCounts[rootK] = stepsN + 1
		local clearK = deficit <= 0
		if (failsN >= 6)
			or ((Dodge.keepDist or 0) > (barrage and DODGE.threatRange or DODGE.keepMaxRange))
			or (spentK >= budgetK) then
			deficit = 0
		end
		if clearK then
			-- he is clear of this shot: forget what it cost him, so the next pass
			-- gets a fresh budget instead of being refused
			Dodge.keepSpent[rootK] = nil
		end
		if deficit > 0 then
			local d0 = Dodge.keepDir
			local side = Vector3.new(-d0.Z, 0, d0.X)
			if side.Magnitude < 0.05 then
				side = Vector3.new(1, 0, 0)
			end
			side = side.Unit
			if (Dodge.keepRel or Vector3.new(0, 0, 0)):Dot(side) < 0 then
				side = -side
			end
			Dodge.lastKeep = os.clock()
			local axis = pickAxis(hrp, side)
			if axis then
				side = axis.Unit
			end
			local stepDist = math.min(80, budgetK - spentK, math.max(DODGE.offset, deficit + 6))
			Dodge.lastReason = "keep"
			Dodge.lastThreat = os.clock()
			Dodge.trace("keep", rootK, string.format("deficit%.0f steps%.0f spend%.0f", deficit, stepsN, spentK + stepDist))
			slide(hrp, side, stepDist, true, false)
			Dodge.keepSpent[rootK] = spentK + stepDist
			Dodge.kiteMoving = true
			Diag.dodgeHops = (Diag.dodgeHops or 0) + 1
		end
	end

	Dodge.keepRel = nil
	Dodge.keepLateral = nil
	if Dodge.avoidEnabled and os.clock() - (Dodge.lastAvoid or 0) > 0.05 then
		local bestD, bestP, bestName = nil, nil, nil
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Character then
				local root = plr.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local d = (root.Position - hrpPos).Magnitude
					if not bestD or d < bestD then
						bestD, bestP = d, root.Position
						bestName = plr.Name
					end
				end
			end
		end
		if bestD and bestP and bestD < DODGE.avoidDist then
			local away = hrpPos - bestP
			away = Vector3.new(away.X, 0, away.Z)
			if away.Magnitude > 0.5 then
				local nowA = os.clock()
				Dodge.lastAvoid = nowA
				Dodge.kiteMoving = true
				Dodge.avoidIn = Dodge.avoidIn or 0
				local insideFor = Dodge.avoidIn > 0 and (nowA - Dodge.avoidIn) or 0
				if Dodge.avoidIn == 0 then
					Dodge.avoidIn = nowA
				end
				local deficit = DODGE.avoidDist - bestD
				-- is he charging? walking cannot clear 160 st before the shot lands
				Dodge.castMemo = Dodge.castMemo or {}
				local mk = bestName or "?"
				local mc = Dodge.castMemo[mk]
				if not mc or nowA - mc.t > 0.5 then
					mc = { t = nowA, v = false }
					pcall(function()
						local m = workspace:FindFirstChild(mk)
						local st = m and m:FindFirstChild("State")
						local ch = st and st:FindFirstChild("Charging")
						mc.v = (ch and ch.Value == true) or false
					end)
					Dodge.castMemo[mk] = mc
				end
				local casting = mc.v == true
				if casting or insideFor > (DODGE.avoidWalk or 1.0) then
					local stepDist = math.min(90, math.max(DODGE.offset, deficit + 8))
					slide(hrp, away.Unit, stepDist, true, false, true)
					Dodge.avoidIn = 0
					Diag.dodgeHops = (Diag.dodgeHops or 0) + 1
					Dodge.trace("avoid", nil, string.format("TP %s d%.0f %s", bestName or "?", bestD,
						casting and "charging" or "inside>1s"))
				else
					-- smooth: his own Humanoid walks the missing distance, speed borrowed for 1.2 s
					local hum = nil
					pcall(function()
						hum = hrp.Parent and hrp.Parent:FindFirstChildOfClass("Humanoid")
					end)
					if hum then
						local want = math.min(60, math.max(12, deficit * 0.6))
						if not Dodge.avoidSpeed or Dodge.avoidSetAt == nil
							or nowA - Dodge.avoidSetAt > 1.2 then
							Dodge.avoidSpeed = hum.WalkSpeed
							hum.WalkSpeed = DODGE.avoidRun or 42
							Dodge.avoidSetAt = nowA
						end
						pcall(function()
							hum:MoveTo(hrp.Position + away.Unit * want)
						end)
						Dodge.trace("avoid", nil, string.format("walk %s d%.0f", bestName or "?", bestD))
					else
						local stepDist = math.min(90, math.max(DODGE.offset, deficit + 8))
						slide(hrp, away.Unit, stepDist, true, false, true)
						Dodge.avoidIn = 0
					end
				end
			end
		else
			Dodge.avoidIn = 0
			if Dodge.avoidSpeed then
				pcall(function()
					local h = hrp and hrp.Parent and hrp.Parent:FindFirstChildOfClass("Humanoid")
					if h and h.WalkSpeed > Dodge.avoidSpeed then
						h.WalkSpeed = Dodge.avoidSpeed
					end
				end)
				Dodge.avoidSpeed = nil
			end
		end
	end
	if Dodge.lastHopFrame ~= Dodge.frame then
		if PosRelay.mirror(hrpPos) then
			Dodge.mirrors = Dodge.mirrors + 1
		end
	end
end

function Dodge.onIntent(name)
	if not Dodge.enabled then
		return
	end
	Dodge.noteIntent(name, nil)
	Dodge.kiteBoostUntil = os.clock() + 0.8
	-- A cast flag widens the keep radius; it never moves us by itself. Whoever
	-- is charging may be aiming at somebody else, and acting on that guess is
	-- what made the character dodge thin air.
end

function Dodge.tryTransmission()
	local now = os.clock()
	if Dodge.lastTp and now - Dodge.lastTp < 21 then
		return
	end
	local char = LocalPlayer and LocalPlayer.Character
	local pack = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
	local tool = nil
	for _, cont in ipairs({ char, pack }) do
		if cont then
			pcall(function()
				for _, c in ipairs(cont:GetChildren()) do
					if c:IsA("Tool") and string.find(string.lower(c.Name), "transmission", 1, true) then
						tool = c
					end
				end
			end)
		end
	end
	if not tool then
		return
	end
	Dodge.lastTp = now
	pcall(function()
		if tool.Parent ~= char then
			tool.Parent = char
		end
		tool:Activate()
	end)
	if Diag.recording then
		Diag.append(string.format("%s TP emergency via tool", Diag.stamp()))
	end
end

function Dodge.disarm()
	Dodge.enabled = false
	Diag.dodgeArmed = false
	for i = 1, #Dodge.conns do
		pcall(function()
			Dodge.conns[i]:Disconnect()
		end)
	end
	Dodge.conns = {}
	Dodge.watch = {}
	Dodge.hitFrame = {}
	Dodge.segLog = {}
	slideStop()
	Dodge.senseStop()
	Dodge.ghostOff()
	pcall(Fight.hzStop)
end

function Dodge.segDodge(d)
	if not d.Anchored then
		return false
	end
	local matOk, matName = pcall(function()
		return d.Material and d.Material.Name or ""
	end)
	if not matOk or matName ~= "Neon" then
		return false
	end
	local hrp = getHRP()
	if not hrp then
		return false
	end
	local sizeOk, sizeMag = pcall(function()
		return d.Size.Magnitude
	end)
	if not sizeOk or (sizeMag or 0) > DODGE.segMaxSize then
		return false
	end
	local look = d.CFrame.LookVector
	local rel = d.Position - hrp.Position
	if rel.Magnitude > DODGE.beamRange then
		return false
	end
	local along = rel:Dot(look)
	local lateral = (rel + look * (-along)).Magnitude
	if lateral > DODGE.segDist then
		return false
	end
	local cluster, cspan = Dodge.segCluster(d.Position, look)
	local proof = Dodge.intentFor(d.Position)
	local lined, fromPos = Dodge.launchedFrom(d.Position, look)
	-- the segment must sit between us and the player on its axis: that is what
	-- makes it a beam crossing our area instead of a glow beside one
	local between = lined
	if between and fromPos then
		between = (hrp.Position - d.Position):Dot(look) * (fromPos - d.Position):Dot(look) <= 0
	end
	-- a fist-sized glow beside a charging player proves nothing: segments are
	-- only believed as a beam when enough of them share one long axis
	-- an anchored part can still travel: the game walks its beam segments along
	-- the line frame by frame, while a transformation aura sits on the caster.
	-- Movement is what separates a segment in flight from a glow.
	Dodge.posSeen = Dodge.posSeen or {}
	local seen = Dodge.posSeen[d]
	if not seen then
		Dodge.posSeen[d] = { p0 = d.Position, moved = 0 }
		seen = Dodge.posSeen[d]
	else
		local off = (d.Position - seen.p0).Magnitude
		if off > seen.moved then
			seen.moved = off
		end
	end
	-- the real kamehameha is a stream of 1x1x1 Neon parts, so three of them are
	-- rarely side by side; a live cast flag plus a segment that has actually
	-- travelled is the proof, and the cluster only substitutes for it
	if not ((cluster >= DODGE.segBurst and cspan >= DODGE.segSpan) or (proof and seen.moved >= DODGE.segTravel)) or not (lined and between) then
		Diag.noiseSkips = (Diag.noiseSkips or 0) + 1
		if Diag.recording and Diag.noiseSkips % 12 == 1 then
			Diag.append(string.format("%s NOISE-SKIP %s neon lateral %.0f burst %d span %.0f intent %s launch %s",
				Diag.stamp(), trunc(d.Name, 14), lateral, cluster, cspan, tostring(proof), tostring(lined)))
		end
		return false
	end
	local nowG = os.clock()
	if Dodge.hitFrame[d] == Dodge.frame or (Dodge.segDone and Dodge.segDone[d]) == true then
		return true
	end
	Dodge.segDone = Dodge.segDone or {}
	Dodge.segDone[d] = true
	Dodge.lastSeg = nowG
	local side = Vector3.new(-look.Z, 0, look.X)
	if side.Magnitude < 0.05 then
		side = Vector3.new(1, 0, 0)
	end
	side = side.Unit
	if rel:Dot(side) < 0 then
		side = -side
	end
	Dodge.lastReason = "beamseg"
	Dodge.lastThreat = nowG
	Dodge.trace("beamseg", d, string.format("burst%d span%.0f intent%s", cluster, cspan, tostring(proof ~= nil)))
	slide(hrp, side, math.min(60, DODGE.segDist - lateral + 6), nil, true)
	PosRelay.send(hrp.Position)
	Dodge.triggers = Dodge.triggers + 1
	if Diag.recording then
		Diag.append(string.format("%s BEAMSEG-DODGE %s lateral %.0f burst %d intent %s -> %s",
			Diag.stamp(), trunc(d.Name, 16), lateral, cluster, tostring(proof), fmtVec(hrp.Position)))
	end
	return true
end

function Dodge.beamDodge(d)
	local sx, sy, sz = d.Size.X, d.Size.Y, d.Size.Z
	local longAxis = math.max(sx, sy, sz)
	local shortAxis = math.min(sx, sy, sz)
	if longAxis < DODGE.beamMinSize or longAxis > DODGE.beamMaxLen then
		return false
	end
	if longAxis < (shortAxis < 0.1 and 0.1 or shortAxis) * DODGE.beamAspect then
		return false
	end
	local anchored = d.Anchored
	local matName = ""
	pcall(function()
		matName = d.Material and d.Material.Name or ""
	end)
	if anchored and matName ~= "Neon" then
		return false
	end
	local hrp = getHRP()
	if not hrp then
		return false
	end
	local dist = (d.Position - hrp.Position).Magnitude
	if dist > DODGE.beamRange then
		Dodge.bnote(d, "range", string.format(" d%.0f win%.0f", dist, DODGE.beamRange))
		return false
	end
	local dir = d.CFrame.LookVector
	if dir.Magnitude < 0.1 then
		dir = (d.Position - hrp.Position)
	end
	if dir.Magnitude < 0.1 then
		return false
	end
	dir = dir.Unit
	local rel = d.Position - hrp.Position
	local along = rel:Dot(dir)
	local lateral = (rel + dir * (-along)).Magnitude
	if lateral > Dodge.beamNeed(d) then
		Dodge.bnote(d, "clear", string.format(" lat%.0f need%.0f along%.0f", lateral, Dodge.beamNeed(d), along))
		return false
	end
	local cluster, cspan = Dodge.segCluster(d.Position, dir)
	local proof = Dodge.intentFor(d.Position)
	local lined, fromPos = Dodge.launchedFrom(d.Position, dir)
	local between = lined
	if between and fromPos then
		between = (hrp.Position - d.Position):Dot(dir) * (fromPos - d.Position):Dot(dir) <= 0
	end
	if not ((proof or (cluster >= DODGE.segBurst and cspan >= DODGE.segSpan)) and lined and between) then
		Diag.noiseSkips = (Diag.noiseSkips or 0) + 1
		Dodge.bnote(d, "believe", string.format(" burst%d span%.0f line%s %s between%s intent%s", cluster,
			cspan, tostring(lined), fromPos and string.format("from%.0f", (fromPos - hrp.Position).Magnitude) or "no",
			tostring(between), tostring(proof)))
		if Diag.recording and Diag.noiseSkips % 12 == 1 then
			Diag.append(string.format("%s NOISE-SKIP %s long %.0fx%.0fx%.0f lateral %.0f burst %d intent %s",
				Diag.stamp(), trunc(d.Name, 14), sx, sy, sz, lateral, cluster, tostring(proof)))
		end
		return false
	end
	-- the hold owns the movement so a beam that KEEPS tracking him cannot spend
	-- more than beamHoldMax studs on it; sliding here directly moved him 43 st
	-- every single frame and walked him 1300 st across the map.
	return Dodge.beamHold(d, hrp, hrp.Position)
end

function Dodge.enlist(d)
	if not d:IsA("BasePart") or Diag.skip(d) then
		return
	end
	if d.Anchored then
		local hit = Dodge.segDodge(d)
		if not hit then
			hit = Dodge.beamDodge(d)
		end
		Dodge.remember(d, hit)
		return
	end
	local beamHit = Dodge.beamDodge(d)
	Dodge.remember(d, beamHit)
	local hrp = getHRP()
	if not hrp then
		return
	end
	local pos = d.Position
	local hrpPos = hrp.Position
	local spawnDist = (pos - hrpPos).Magnitude
	if spawnDist < OWN_SPAWN_RADIUS then
		return
	end
	-- owned projectile: muting it removes the server-side contact entirely
	Dodge.mute(d)
	local isChild = d.Parent ~= nil and d.Parent:IsA("BasePart")
	local dir = nil
	pcall(function()
		local vel = d.AssemblyLinearVelocity
		if vel and vel.Magnitude > 1 then
			dir = vel.Unit
		end
	end)
	if dir then
		Dodge.checkThreat(d, dir, pos, hrpPos, true)
	elseif not isChild then
		local sz = 0
		pcall(function()
			sz = d.Size.Magnitude
		end)
		if sz <= DODGE.maxSize and Dodge.nearEnemy(pos) and (Dodge.intentFor(pos) or Dodge.shooterAimsAt(pos, hrpPos)) then
			-- velocity not replicated yet, but this player is mid-cast and the
			-- part appeared beside them: assume the shot is aimed at us and hop
			-- on the spawn frame. Without a cast flag the same part is an
			-- explosion spark or streamed-in scenery, so it is only watched.
			local aim = hrpPos - pos
			if aim.Magnitude > 0.05 then
				Dodge.hop(d, aim.Unit, pos, hrpPos, true)
			end
		elseif sz <= DODGE.maxSize and Dodge.nearEnemy(pos) then
			-- cannot tell yet: confirm on the very next frame from the motion
			Dodge.confirm = Dodge.confirm or {}
			Dodge.confirm[d] = { pos = pos, t = os.clock() }
		end
	end
	Dodge.watch[d] = { pos = pos, t0 = os.clock() }
end

function Dodge.takeSim()
	Dodge.simTried = true
	local lpp = LocalPlayer
	if not lpp then
		return
	end
	local okAny = false
	if type(sethiddenproperty) == "function" then
		for _, prop in ipairs({ "MaximumSimulationRadius", "SimulationRadius", "MaxSimulationRadius" }) do
			local ok = pcall(sethiddenproperty, lpp, prop, 1e9)
			if ok then
				okAny = true
			end
		end
	end
	if type(setfflag) == "function" then
		for _, flag in ipairs({ "DFIntMaxSimulationRadius", "DFIntSimulationRadius", "FFlagSimulationRadius" }) do
			pcall(setfflag, flag, "100000")
		end
		for _, flag in ipairs({ "DFIntS2PhysicsSenderRate", "DFIntPhysicsSenderRate", "DFIntClientPhysicsSenderRate" }) do
			pcall(setfflag, flag, "60")
		end
	end
	Dodge.simOk = okAny
	Diag.simOk = okAny
	if Diag.recording then
		Diag.append(string.format("%s SIM radius boost ok=%s", Diag.stamp(), tostring(okAny)))
	end
end

-- The dodge needs the cast flag on its own, not only while the diagnostic is
-- recording: a State attribute flipping true on an attacker is the earliest
-- proof that a beam is coming, ~1.9 s before any beam part exists.
function Dodge.attachState(st)
	if not st or Dodge.sensed[st] then
		return
	end
	Dodge.sensed[st] = true
	local owner = Diag.ownerOf(st)
	if owner and LocalPlayer and owner == LocalPlayer.Name then
		return
	end
	pcall(function()
		Dodge.senseConns[#Dodge.senseConns + 1] = st.AttributeChanged:Connect(function(name)
			local ok, v = pcall(function()
				return st:GetAttribute(name)
			end)
			if not ok or v ~= true then
				return
			end
			local key = tostring(name)
			if Dodge.castNames[key] then
				Dodge.noteIntent(owner, nil)
				if Diag.recording then
					Diag.append(string.format("%s INTENT %s.%s", Diag.stamp(), tostring(owner or "?"), key))
				end
			else
				-- unproven flag: remember it, and only believe it if a real
				-- shot from this player follows within two seconds
				Dodge.noteFlag(owner, key)
			end
		end)
	end)
end

function Dodge.sense()
	pcall(function()
		for _, ch in ipairs(workspace:GetChildren()) do
			local st = ch:FindFirstChild("State")
			if st then
				Dodge.attachState(st)
			end
		end
	end)
end

function Dodge.senseStop()
	for i = 1, #Dodge.senseConns do
		pcall(function()
			Dodge.senseConns[i]:Disconnect()
		end)
	end
	Dodge.senseConns = {}
	Dodge.sensed = {}
	Dodge.intent = {}
end

function Dodge.arm()
	if Dodge.enabled then
		-- arming again only moves the anchor: home must be where he stands now
		pcall(function()
			local r = LocalPlayer and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			if r then
				Dodge.home = r.Position
			end
		end)
		return
	end
	Dodge.enabled = true
	Diag.dodgeArmed = true
	Dodge.watch = {}
	Dodge.hitFrame = {}
	Dodge.conns = {}
	Dodge.segLog = {}
	Dodge.segWatch = {}
	Dodge.holdDist = {}
	Dodge.holdSide = {}
	Dodge.holdAt = {}
	Dodge.holdTravel = 0
	Dodge.charge = nil
	Dodge.beamAxis = {}
	Dodge.beamTurn = 0
	Dodge.returnTo = nil
	Dodge.returnT = 0
	Dodge.keepSpent = {}
	Dodge.fp = 0
	Dodge.fn = 0
	Dodge.relayPos = nil
	Dodge.desyncUntil = 0
	Dodge.desyncN = 0
	Dodge.strafe = nil
	-- hands the walk back properly: nil-ing the run alone would leave the Humanoid
	-- still keyed to 300 st/s with no record of what his speed was before
	Dodge.humStop()
	Dodge.confirm = {}
	Dodge.segDone = {}
	Dodge.senseStop()
	Dodge.sense()
	pcall(function()
		local root = LocalPlayer and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root then
			Dodge.home = root.Position
		end
	end)
	Dodge.takeSim()
	Dodge.ghostOn()
	pcall(Fight.hzStart)
	if LocalPlayer then
		pcall(function()
			Dodge.conns[#Dodge.conns + 1] = LocalPlayer.CharacterAdded:Connect(function()
				if Dodge.enabled then
					Dodge.ghostOn()
					Dodge.sense()
				end
			end)
		end)
	end
	task.spawn(function()
		while Dodge.enabled do
			Dodge.ghostOn()
			Dodge.sense()
			task.wait((Dodge.slowFrames or 0) > 6 and 1 or 0.5)
		end
	end)
	pcall(function()
		for _, d in ipairs(scanList(workspace, 3, 3000)) do
			local vel = nil
			pcall(function()
				vel = d:IsA("BasePart") and d.AssemblyLinearVelocity or nil
			end)
			if vel and vel.Magnitude > 1 then
				Dodge.enlist(d)
			end
		end
	end)
	Dodge.conns[#Dodge.conns + 1] = workspace.DescendantAdded:Connect(function(d)
		if not Dodge.enabled then
			return
		end
		local okCls, cls = pcall(function()
			return d.ClassName
		end)
		if okCls and cls == "Folder" then
			local nm = tostring(d.Name)
			if nm == "State" then
				Dodge.attachState(d)
			elseif nm:sub(-6) == "Charge" then
				local own = Diag.ownerOf(d) or Diag.ownerInName(d)
				if own and (not LocalPlayer or own ~= LocalPlayer.Name) then
					Dodge.noteIntent(own, nil)
					Dodge.charge = { name = own, t = os.clock() }
				end
			end
		end
		Dodge.enlist(d)
		if Diag.recording then
			pcall(function()
				if d:IsA("BasePart") and Dodge.beamish(d) then
					Diag.append(string.format("%s BEAMNEW %s parent=%s", Diag.stamp(), describePart(d),
						d.Parent and tostring(d.Parent.Name) or "-"))
				end
			end)
		end
	end)
end

-- build-error surface ------------------------------------------------------
local showBuildError

Dodge.stepConn = RunService.RenderStepped:Connect(function(dt)
	Dodge.step(dt)
end)

-- The energy governor sits above the tables it reads, so the links are made here:
-- the one tuning block and the dodge's own threat clock.
Fight.cfg = DODGE
Fight.lastThreat = function()
	return Dodge.lastThreat or 0
end
-- EFFORTLESS, MEANS ACROSS EXECS: a recipe saved by a hold that reached the ceiling is loaded back
-- here, so the very next exec can charge without learning anything first.
-- HINT FROM THE PUBLIC DRAGON BALL RAGE SCRIPTS (Scribd doc 414427635, keyphrases list the remotes
-- `Charge` - invoked - and `ChargeFinish` - fired - and the DBZ combat localscript loops the hold at
-- 0.15 s). Those games name their remotes; this one leaves them blank, so this is only a SEARCH: if a
-- charge-named remote exists here it becomes a CANDIDATE like any other, and the bar still decides.
function Fight.huntNamed()
	local comm = nil
	pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		comm = rs and rs:FindFirstChild("Communication")
	end)
	if not comm then
		return 0
	end
	local found = 0
	for _, folderName in ipairs({ "Events", "Functions" }) do
		pcall(function()
			local folder = comm:FindFirstChild(folderName)
			if folder then
				for _, r in ipairs(folder:GetChildren()) do
					local nm = tostring(r.Name):lower()
					if (nm:find("charg") or nm:find("ki")) ~= nil
						and (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then
						local method = r:IsA("RemoteFunction") and "InvokeServer" or "FireServer"
						for i = 0, 3 do
							local k = string.format("%s %s#named (%d arg)", method, folderName, i)
							local raw, txt, boolv = {}, {}, nil
							for j = 1, i do
								raw[j] = (j == 1)
								txt[j] = tostring(raw[j])
								if boolv == nil then
									boolv = raw[j]
								end
							end
							Fight.learned[k] = {
								obj = r, method = method, raw = raw, txt = txt, n = i, seen = 0,
								bool = boolv, t = 0, replayable = true, cand = true, named = r.Name,
							}
							found = found + 1
						end
				end
			end
		end
	end)
	end
	Fight.namedN = found
	if found > 0 then
		Diag.append(string.format("%s CHARGENAMES %d named charge candidate(s) found on this server",
			Diag.stamp(), found))
	end
	return found
end

pcall(Fight.loadRecipe)
pcall(Fight.huntNamed)
-- the training pause needs its listener even when he never opens a capture
Fight.trainWant = (Fight.cfg or DODGE).trainFlag
if Fight.trainWant and Fight.trainWant ~= "" then
	pcall(Fight.hookTrain)
end
if (Fight.recipeLoaded or 0) > 0 then
	Fight.note = string.format("recipe %d call(s) from disk", Fight.recipeLoaded)
	Diag.append(string.format("%s %s", Diag.stamp(), Fight.recipeLine()))
end
-- CHARGE PROBE, inside the tool: no second window, no new hook, no new loop. The learner already keeps
-- the last 60 Communication calls, so this only asks ten times a second whether his own charge marker
-- moved - and when it does, prints the calls that surrounded that instant.
function Fight.probe(now)
	local flag = Fight.chargeFlag()
	local on, why = false, nil
	if flag == true then
		on, why = true, "State.Charging"
	end
	-- "not charging" and "the marker is unreadable" look identical unless this is recorded
	Fight.flagSeen = (flag ~= nil)
	if not on then
		for _, root in ipairs(Fight.myModels()) do
			pcall(function()
				for k, v in pairs(root:GetAttributes()) do
					local tv = type(v)
					if (tv == "string" and v == "ChargeState")
						or (((tv == "boolean" and v == true) or (tv == "string" and v == "true"))
							and tostring(k):lower():find("charg") ~= nil) then
						on, why = true, tostring(k) .. "=" .. tostring(v)
							Fight.flagSeen = true
					end
				end
			end)
		end
	end
	local prev = Fight.probePrev
	if prev == nil then
		Fight.probePrev, Fight.probeAttr = on, why
		return
	end
	if on == prev and why == Fight.probeAttr then
		return
	end
	Fight.probePrev, Fight.probeAttr = on, why
	Fight.probeN = (Fight.probeN or 0) + 1
	Fight.probeAllN = (Fight.probeAllN or 0) + 1
	-- THE POINT: an edge is recorded whether or not a capture is running. The calls around it become
	-- candidates; the bar decides which one is the charge, so nothing must be recognised by shape.
	local got = Fight.learnFromEdge(now, on)
	if got > 0 then
		Fight.candN = (Fight.candN or 0) + got
	end
	if Diag.recording then
		Diag.chargeBlock(prev, on, why, now, Fight.probeN)
	end
	if got > 0 then
		Fight.say(string.format("charge calls learned from the edge (%s -> %s, %d call(s))",
			tostring(prev), tostring(on), got))
		Diag.append(string.format("%s CHARGE #%d %s -> %s learned from the edge, %d call(s)",
			Diag.stamp(), Fight.probeN, tostring(prev), tostring(on), got))
	end
end

Fight.beatConn = RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local cfg = Fight.cfg or {}
	if now - (Fight.lastBeat or 0) < (cfg.recSample or 0.1) then
		return
	end
	Fight.lastBeat = now
	-- a blast loop that died quietly is indistinguishable from a feature that stopped: if the switch is
	-- on and the loop has not ticked for 3 s, start a fresh one and count the revival
	-- Auto Blast lives here now: the beat is the only scheduler this client is known to keep running
	-- AUTO BLAST moved to its own spawned worker (Fight.startBlastLoop): on the raw callback thread the
	-- player/state reads threw "lacking capability Plugin" inside pcall = the feature detected nobody.
	if Fight.smashOn then
		pcall(Fight.smashBeat, now)
	end
	if Fight.trainKiOn then
		pcall(Fight.trainKiBeat, now)
	end
	-- Train Combat no longer beats here: it runs on its own spawned worker (Fight.startCombatLoop) so the
	-- E spam isn't capped by this shared 0.1s gate. combatBeat is called from that loop only.
	-- AUTO ZENKAI no longer beats here: the callback thread runs at low identity on Delta, where
	-- instance reads and InvokeServer throw "lacking capability Plugin" inside pcall = silent death.
	-- It has its own spawned worker loop now (Fight.startZenkaiLoop), started on toggle and at boot.
	-- save settings only when they actually moved, and only every 10 s
	if now - (Fight.settingsNext or 0) >= 10 then
		Fight.settingsNext = now
		local sig = table.concat({
			tostring(Dodge.avoidEnabled), tostring(DODGE.avoidDist),
			tostring(Fight.rechargeOn), tostring(Fight.blastOn),
			tostring(Fight.autoTrainOn), tostring(Fight.autoZenkaiOn),
			tostring(Fight.cfg and Fight.cfg.blastEvery),
			tostring(Fight.cfg and Fight.cfg.smashEvery),
			tostring(Fight.cfg and Fight.cfg.blastSmart),
		}, "|")
		if sig ~= Fight.settingsSig then
			Fight.settingsSig = sig
			local okSave, errSave = pcall(UmbraSave)
			if not okSave then
				print("[UmbraX] SAVE ERROR: " .. tostring(errSave))
			end
		end
	end
	-- recharge ran inside pcall, so any error in it was silent and the governor just looked dead
	local okRe, errRe = true, nil
	if Fight.rechargeOn then
		-- the switch gates the whole governor, not just the sending: while it is off nothing is
		-- sampled, learned or pumped
		okRe, errRe = pcall(Fight.recharge, now)
	end
	if not okRe and os.clock() - (Fight.recErrT or 0) > 5 then
		Fight.recErrT = os.clock()
		Diag.append(string.format("%s RECHARGE ERROR %s", Diag.stamp(), tostring(errRe)))
	end
	pcall(Fight.probe, now)
	pcall(Fight.paint)
end)

Diag.onIntent = function(name)
	if Dodge.enabled then
		Dodge.onIntent(name)
	end
end

Diag.hopReasons = Dodge.reasonText
Diag.resetReasons = function()
	Dodge.reasons = {}
	Dodge.segLog = {}
	Dodge.lastSeg = 0
	Dodge.causeLog = {}
	Dodge.lastCauseN = 0
	Dodge.lastCause = nil
end

Diag.hopLogLines = function()
	local out = {}
	local log = Dodge.causeLog or {}
	for i = math.max(1, #log - 19), #log do
		out[#out + 1] = tostring(log[i])
	end
	return out
end

Diag.onDamage = function()
	if Dodge.enabled then
		Dodge.noteDamage()
	end
end

local SETTINGS_FILE = "UmbraX/settings.txt"
local SETTINGS_FILE2 = "UmbraX_settings.txt"
-- TRANSIENT resume markers (train = UmbraX_at.txt, charge = UmbraX_ac.txt): created ONLY when a hop is
-- pending, DELETED the moment a reloaded instance confirms the feature's worker came back running.
-- One flat file each, self-destructs, never piles up.
function UmbraArmResume(file)
	pcall(function()
		writefile(file or UMBRA_RESUME_TRAIN, "1")
	end)
end
function UmbraClearResume(file)
	local path = file or UMBRA_RESUME_TRAIN
	pcall(function()
		if delfile and isfile and isfile(path) then
			delfile(path)
		end
	end)
	-- if delfile is unavailable, neutralize so a stale marker can never wrongly resume
	pcall(function()
		if isfile and isfile(path) then
			writefile(path, "0")
		end
	end)
end
function UmbraReadResume(file)
	local ok, t = pcall(readfile, file or UMBRA_RESUME_TRAIN)
	return ok and t == "1"
end

function UmbraSave()
	local lines = {
		string.format("avoid=%s", tostring(Dodge.avoidEnabled and true or false)),
		string.format("avoidDist=%d", math.floor(DODGE.avoidDist or 160)),
		string.format("charge=%s", tostring(Fight.rechargeOn and true or false)),
		string.format("blast=%s", tostring(Fight.blastOn and true or false)),
		string.format("autotrain=%s", tostring(Fight.autoTrainOn and true or false)),
		string.format("autozenkai=%s", tostring(Fight.autoZenkaiOn and true or false)),
		string.format("trainform=%s", tostring(Fight.trainFormOn and true or false)),
		string.format("partyspam=%s", tostring(Fight.partySpamOn and true or false)),
		string.format("ultra=%s", tostring(Dodge.enabled and true or false)),
		string.format("theme=%d", math.floor(Fight.themeIdx or UMBRA_THEME.current or 1)),
	}
	for k, v in pairs(Fight.cfg or {}) do
		if type(v) ~= "table" and type(v) ~= "function" then
			lines[#lines + 1] = string.format("cfg_%s=%s", tostring(k), tostring(v))
		end
	end
	pcall(function()
		makefolder("UmbraX")
	end)
	local txt2 = table.concat(lines, "\n")
	local wrote = false
	pcall(function()
		writefile(SETTINGS_FILE, txt2)
		wrote = true
	end)
	if not wrote then
		pcall(function()
			writefile(SETTINGS_FILE2, txt2)
			wrote = true
		end)
	end
	Fight.saveOk = wrote
	return txt2
end

function UmbraLoad()
	local ok, txt = pcall(readfile, SETTINGS_FILE)
	local src = SETTINGS_FILE
	if not ok or type(txt) ~= "string" or #txt < 10 then
		local ok2, txt2 = pcall(readfile, SETTINGS_FILE2)
		if ok2 and type(txt2) == "string" and #txt2 >= 10 then
			txt = txt2
			src = SETTINGS_FILE2
		else
			print("[UmbraX] settings: no saved file found (first run)")
			return false
		end
	end
	local nums = {}
	for _, line in ipairs((txt .. "\n"):gmatch("([^\n]*)\n")) do
		local k, v = line:match("^(%w+)=(.+)$")
		if k and v then
			nums[k] = v
		end
	end
	if nums.avoid == "true" then
		Dodge.avoidEnabled = true
	end
	if nums.charge ~= nil then
		Fight.chargeSaved = (nums.charge == "true")
	end
	if nums.charge == "true" then
		Fight.rechargeOn = true
	end
	if nums.blast ~= nil then
		Fight.blastSaved = (nums.blast == "true")
	end
	if nums.blast == "true" then
		Fight.blastOn = true
	end
	if nums.autotrain ~= nil then
		Fight.autoTrainSaved = (nums.autotrain == "true")
	end
	if nums.autotrain == "true" then
		Fight.autoTrainOn = true
	end
	if nums.autozenkai ~= nil then
		Fight.zenkaiSaved = (nums.autozenkai == "true")
	end
	if nums.autozenkai == "true" then
		Fight.autoZenkaiOn = true
	end
	if nums.trainform == "true" then
		Fight.trainFormOn = true
	end
	if nums.partyspam == "true" then
		Fight.partySpamOn = true
	end
	if nums.ultra == "true" then
		-- Dodge.arm() needs the world ready: only record the intent here, arm at build-end
		Dodge.wantOn = true
	end
	local d = tonumber(nums.avoidDist)
	if d and d >= 20 and d <= 300 then
		DODGE.avoidDist = d
	end
	if nums.theme then
		local ti = math.floor(tonumber(nums.theme) or 1)
		if ti >= 1 and ti <= 5 then
			Fight.themeIdx = ti
		end
	end
	for k, v in pairs(nums) do
		if k:sub(1, 4) == "cfg_" then
			local key = k:sub(5)
			if v == "true" then
				Fight.cfg[key] = true
			elseif v == "false" then
				Fight.cfg[key] = false
			else
				local n = tonumber(v)
				Fight.cfg[key] = (n ~= nil) and n or v
			end
		end
	end
	Fight.settingsLoaded = true
	print(string.format("[UmbraX] settings restored from %s: autotrain=%s autozenkai=%s avoid=%s",
		tostring(src), tostring(Fight.autoTrainOn), tostring(Fight.autoZenkaiOn), tostring(Dodge.avoidEnabled)))
	return true
end


-- main window -------------------------------------------------------------
local genv = type(getgenv) == "function" and getgenv() or _G

local function purgePrevious()
	local prev = genv.UltraInstinct or genv.UmbraX
	if prev then
		pcall(function()
			prev.destroy()
		end)
	end
	local containers = {}
	local okHost, host = pcall(function()
		return type(gethui) == "function" and gethui() or nil
	end)
	if okHost and host then
		containers[#containers + 1] = host
	end
	if LocalPlayer then
		local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
		if playerGui then
			containers[#containers + 1] = playerGui
		end
	end
	containers[#containers + 1] = CoreGui
	for _, container in ipairs(containers) do
		pcall(function()
			for _, child in ipairs(container:GetChildren()) do
				-- never purge the loading splash: it is mounted before this runs and tears itself
				-- down in Splash.finish(); destroying it here is the 0.5ms flash bug
				if child:IsA("ScreenGui") and child.Name ~= "UmbraX_Splash"
					and (tostring(child.Name):sub(1, 6) == "UmbraX" or tostring(child.Name):sub(1, 13) == "UltraInstinct") then
					child:Destroy()
				end
			end
		end)
	end
end

Splash.step(26, "clearing the old interface")
task.wait(0.03)
purgePrevious()

Splash.step(42, "connecting to the game")
task.wait(0.03)
pcall(Diag.hookRemotes)

-- restore his last session's settings BEFORE the panel is built, so every switch is drawn in the state
-- it actually loads in
Splash.step(54, "restoring your settings")
task.wait(0.03)
pcall(UmbraLoad)
-- RESUME: the HOPTEST proved getgenv is wiped across a DBR hop but a flat DISK file survives it. So the
-- transient marker file is the primary signal; the payload-set getgenv flag is only a same-VM backup.
-- We do NOT delete the marker here - only after the worker is confirmed running (build-end), so a crash
-- mid-load can't lose the resume.
pcall(function()
	-- The SAVED settings file is the user's last explicit choice and survives the hop on disk. If it says
	-- OFF, that is FINAL - it outranks any stale resume marker or in-flight payload that autoTrainWork
	-- armed right before a world-hop. This is what makes "turn off" actually stick across hops.
	if Fight.autoTrainSaved == false then
		Fight.autoTrainOn = false
		UmbraClearResume()
		Fight.bootPersist = "false (saved off)"
		print("[AT] resume: saved OFF -> staying off, marker cleared")
		return
	end
	-- The newest queued payload carries the user's LAST intent as getgenv.__umbraAutoTrainWanted. If it is
	-- explicitly FALSE, that OVERRIDES any stale disk marker (the marker can be left armed by an in-flight
	-- world-hop that fired before the toggle went off). Only when the signal is not an explicit OFF do we
	-- honour the marker / same-VM backup.
	local okG, g = pcall(function() return getgenv() end)
	local gv = okG and type(g) == "table" and g.__umbraAutoTrainWanted
	if gv == false then
		Fight.autoTrainOn = false
		UmbraClearResume()
		Fight.bootPersist = "false (explicit off)"
		print("[AT] resume: genv OFF -> staying off, stale marker cleared")
		return
	end
	if UmbraReadResume() or gv == true then
		Fight.autoTrainOn = true
		Fight.autoTrainNext = 0
		Fight.bootPersist = "true (resume)"
		print("[AT] resuming autoTrain, marker=" .. tostring(UmbraReadResume()) .. " genv=" .. tostring(gv))
		return
	end
	Fight.bootPersist = tostring(Fight.autoTrainOn) .. " (settings file)"
end)
-- AUTO CHARGE resume: same transient-marker-first logic as Auto Train (marker survives the hop, the
-- getgenv payload flag is only a same-VM backup). Cleared at build-end once the ac worker is running.
pcall(function()
	local resumed = false
	if Fight.chargeSaved == false then
		Fight.rechargeOn = false
		UmbraClearResume(UMBRA_RESUME_CHARGE)
		Fight.bootChargePersist = "false (saved off)"
		return
	end
	if UmbraReadResume(UMBRA_RESUME_CHARGE) then
		Fight.rechargeOn = true
		resumed = true
		print("[UmbraX] resume marker found -> autocharge=true (will clear once loop runs)")
	end
	if not resumed then
		local okG, g = pcall(function() return getgenv() end)
		if okG and type(g) == "table" and g.__umbraAutoChargeWanted == true then
			Fight.rechargeOn = true
			resumed = true
			print("[UmbraX] resume signal found -> autocharge=true")
		end
	end
	Fight.bootChargePersist = resumed and "true" or tostring(Fight.rechargeOn)
end)
-- AUTO ZENKAI resume: same contract as the other two. The settings file already restores the flag, but
-- the transient marker + payload flag make it survive even if the settings write lagged behind the hop.
pcall(function()
	local resumed = false
	if Fight.zenkaiSaved == false then
		Fight.autoZenkaiOn = false
		UmbraClearResume(UMBRA_RESUME_ZENKAI)
		Fight.bootZenkaiPersist = "false (saved off)"
		return
	end
	if UmbraReadResume(UMBRA_RESUME_ZENKAI) then
		Fight.autoZenkaiOn = true
		resumed = true
		print("[UmbraX] resume marker found -> autozenkai=true (will clear once loop runs)")
	end
	if not resumed then
		local okG, g = pcall(function() return getgenv() end)
		if okG and type(g) == "table" and g.__umbraAutoZenkaiWanted == true then
			Fight.autoZenkaiOn = true
			resumed = true
			print("[UmbraX] resume signal found -> autozenkai=true")
		end
	end
	Fight.bootZenkaiPersist = resumed and "true" or tostring(Fight.autoZenkaiOn)
end)
-- EVERY remaining toggle resumes through the SAME autoload path: the queued payload set these getgenv
-- flags on the landing server; if one is true, force the state ON (settings file already restored most,
-- this is the cross-hop backup). Workers re-arm later in the boot-end resume block.
pcall(function()
	local okG, g = pcall(function() return getgenv() end)
	if not (okG and type(g) == "table") then
		return
	end
	if g.__umbraBlastWanted == true and Fight.blastSaved ~= false then
		Fight.blastOn = true
	end
	if g.__umbraPartyWanted == true then
		Fight.partySpamOn = true
	end
	if g.__umbraFormWanted == true then
		Fight.trainFormOn = true
	end
	if g.__umbraUltraWanted == true then
		Dodge.wantOn = true
	end
	if g.__umbraAvoidWanted == true then
		Dodge.avoidEnabled = true
	end
end)

-- sound + cross-server relaunch: both are probed, never assumed, and both say what they found
Splash.step(64, "probing sound + auto-reload")
pcall(function()
	local found = Sfx.probe()
	print(string.format("[UmbraX] SFX %s", found and ("ready - " .. tostring(Sfx.id)) or
		"no client sound loaded - staying silent"))
end)
task.wait(0.03)
pcall(function()
	if (DODGE.autoRelaunch ~= false) then
		Relaunch.report()
	end
end)

local mainWin = nil
local api = nil

Splash.step(76, "building the interface")
task.wait(0.03)
local buildOk, buildErr = pcall(function()
	local win = makeWindow({
		name = "UmbraX",
		title = "UmbraX",
		version = "v20.49",
		size = Vector2.new(440, 324),
		offset = Vector2.new(0, 0),
		order = 9990,
		onClose = function()
			Dodge.disarm()
			-- CLOSING THE PANEL MEANS STOPPING EVERYTHING: destroy() kills every worker, disconnects
			-- the teleport re-arm, clears resume markers, cancels the queued autoload AND persists all
			-- automation OFF, so neither a later server hop nor a reload can resume anything.
			if api and api.destroy then
				pcall(api.destroy, { closed = true })
			end
		end,
	})
	mainWin = win

	local list = win.scroll
	UMBRA_THEME.window = win.gui
	-- left icon-tab rail; rows are tagged with their tab and faded on switch
	local tabs = makeTabbed(win.win, win.body, {
		{ name = "combat", label = "Combat", icon = "combat" },
		{ name = "farm", label = "Farm", icon = "farm" },
		{ name = "troll", label = "Troll", icon = "troll" },
		{ name = "settings", label = "Settings", icon = "gear" },
	})
	UMBRA_THEME.restyle = tabs.restyle
	local toggleState = { on = false }

	local function rowBase(order)
		local r = new("Frame", {
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundColor3 = T.panel,
			BorderSizePixel = 0,
			LayoutOrder = order,
		}, list, "panel")
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, r)
		new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, r, "stroke")
		return r
	end

	-- toggle row
	local toggleRow = rowBase(1)
	tabs.tag(toggleRow, "combat")
	new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 13),
		Position = UDim2.new(0, 10, 0, 6),
		BackgroundTransparency = 1,
		Font = FONT_MED,
		Text = "Ultra instinct",
		TextSize = 13,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, toggleRow)
	local toggleSub = new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 10),
		Position = UDim2.new(0, 10, 0, 19),
		BackgroundTransparency = 1,
		Font = FONT,
		Text = "Dodges attacks for you.",
		TextSize = 10,
		TextColor3 = T.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, toggleRow)
	Dodge.hopLabel = nil  -- keep the in-panel line a plain description, not a live hop trace
	addRowIcon(toggleRow, "aura")

	local track = new("Frame", {
		Size = UDim2.fromOffset(38, 20),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = T.track,
		BorderSizePixel = 0,
	}, toggleRow)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, track)
	local trackStroke = new("UIStroke", { Color = T.ghost, Thickness = 1, Transparency = 0.4 }, track)
	local knob = new("Frame", {
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(0, 3, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = T.text,
		BorderSizePixel = 0,
	}, track)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, knob)

	local toggleClick = new("TextButton", {
		Size = UDim2.fromOffset(54, 30),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 3,
	}, toggleRow)
	toggleClick.MouseEnter:Connect(function()
		tw(toggleRow, 0.2, { BackgroundColor3 = T.panelHi })
	end)
	toggleClick.MouseLeave:Connect(function()
		tw(toggleRow, 0.2, { BackgroundColor3 = T.panel })
	end)
	onTap(toggleClick, function()
		toggleState.on = not toggleState.on
		local on = toggleState.on
		Fight.wantUltra = on
		Dodge.wantOn = on
		if on then
			Dodge.arm()
		else
			Dodge.disarm()
		end
		tw(knob, 0.16, {
			Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or T.text,
		})
		tw(track, 0.16, { BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or T.track })
		tw(trackStroke, 0.16, { Transparency = on and 0.9 or 0.4, Color = on and T.white or T.ghost })
		toggleSub.Text = on and "On: dodges attacks" or "Off"
		if not on then
			Dodge.lastCause = nil
		end
		toggleSub.TextColor3 = on and T.text or T.sub
		pcall(UmbraSave)
	end)
	-- remember across reloads/hops: restored ON means the switch paints on AND the dodge is armed
	if Dodge.wantOn then
		toggleState.on = true
		pcall(Dodge.arm)
		knob.Position = UDim2.new(1, -17, 0.5, 0)
		knob.BackgroundColor3 = Color3.fromRGB(12, 12, 14)
		track.BackgroundColor3 = Color3.fromRGB(238, 238, 244)
		trackStroke.Transparency = 0.9
		toggleSub.Text = "On: dodges attacks"
		toggleSub.TextColor3 = T.text
	end
	UMBRA_SYNC[#UMBRA_SYNC + 1] = function()
		local on = toggleState.on and true or false
		knob.Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		knob.BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or T.text
		track.BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or T.track
		trackStroke.Transparency = on and 0.9 or 0.4
		toggleSub.Text = on and "On: dodges attacks" or "Off"
		toggleSub.TextColor3 = on and T.text or T.sub
	end

	-- avoid players row (toggle + distance slider)
	local avoidRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 76),
		BackgroundColor3 = T.panel,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	}, list)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, avoidRow)
	new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, avoidRow)
	tabs.tag(avoidRow, "combat")
	new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 13),
		Position = UDim2.new(0, 12, 0, 10),
		BackgroundTransparency = 1,
		Font = FONT_MED,
		Text = "Avoid players",
		TextSize = 13,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, avoidRow)
	local avoidSub = new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 10),
		Position = UDim2.new(0, 12, 0, 28),
		BackgroundTransparency = 1,
		Font = FONT,
		Text = "min distance - " .. DODGE.avoidDist .. " st",
		TextSize = 10,
		TextColor3 = T.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, avoidRow)
	addRowIcon(avoidRow, "noplayer")
	local avoidTrack = new("Frame", {
		Size = UDim2.fromOffset(38, 20),
		Position = UDim2.new(1, -12, 0, 14),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = T.track,
		BorderSizePixel = 0,
	}, avoidRow)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, avoidTrack)
	local avoidStroke = new("UIStroke", { Color = T.ghost, Thickness = 1, Transparency = 0.4 }, avoidTrack)
	local avoidKnob = new("Frame", {
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(0, 3, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = T.text,
		BorderSizePixel = 0,
	}, avoidTrack)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, avoidKnob)
	local avoidClick = new("TextButton", {
		Size = UDim2.new(0, 60, 0, 36),
		Position = UDim2.new(1, -60, 0, 6),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
	}, avoidRow)
	onTap(avoidClick, function()
		Dodge.avoidEnabled = not Dodge.avoidEnabled
		local on = Dodge.avoidEnabled
		Fight.wantAvoid = on
		tw(avoidKnob, 0.16, {
			Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or T.text,
		})
		tw(avoidTrack, 0.16, { BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or T.track })
		tw(avoidStroke, 0.16, { Transparency = on and 0.9 or 0.4, Color = on and T.white or T.ghost })
		avoidSub.TextColor3 = on and T.text or T.sub
		pcall(UmbraSave)
	end)
	-- remember across reloads/hops: paint the restored state immediately
	if Dodge.avoidEnabled then
		avoidKnob.Position = UDim2.new(1, -17, 0.5, 0)
		avoidKnob.BackgroundColor3 = Color3.fromRGB(12, 12, 14)
		avoidTrack.BackgroundColor3 = Color3.fromRGB(238, 238, 244)
		avoidStroke.Transparency = 0.9
		avoidSub.TextColor3 = T.text
	end
	UMBRA_SYNC[#UMBRA_SYNC + 1] = function()
		local on = Dodge.avoidEnabled and true or false
		avoidKnob.Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		avoidKnob.BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or T.text
		avoidTrack.BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or T.track
		avoidStroke.Transparency = on and 0.9 or 0.4
		avoidSub.TextColor3 = on and T.text or T.sub
	end

	local slider = new("Frame", {
		Size = UDim2.new(1, -24, 0, 4),
		Position = UDim2.fromOffset(12, 58),
		BackgroundColor3 = Color3.fromRGB(44, 44, 50),
		BorderSizePixel = 0,
	}, avoidRow)
	new("UICorner", { CornerRadius = UDim.new(0, 2) }, slider)
	local sliderFill = new("Frame", {
		Size = UDim2.new((DODGE.avoidDist - 20) / 280, 0, 1, 0),
		BackgroundColor3 = T.text,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, slider)
	local sliderKnob = new("Frame", {
		Size = UDim2.fromOffset(11, 11),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new((DODGE.avoidDist - 20) / 280, 0, 0.5, 0),
		BackgroundColor3 = T.white,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, slider)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, sliderKnob)
	local sliderHit = new("TextButton", {
		Size = UDim2.new(1, 20, 0, 28),
		Position = UDim2.fromOffset(-10, -12),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 4,
	}, slider)
	local sliderDragging = false
	local function setAvoidFromInput(input)
		local abs = slider.AbsolutePosition
		local w = math.max(1, slider.AbsoluteSize.X)
		local frac = math.clamp((input.Position.X - abs.X) / w, 0, 1)
		local val = math.floor(20 + frac * 280 + 0.5)
		DODGE.avoidDist = val
		sliderFill.Size = UDim2.new(frac, 0, 1, 0)
		sliderKnob.Position = UDim2.new(frac, 0, 0.5, 0)
		if avoidSub.Text:find("min distance") then
			avoidSub.Text = "min distance - " .. val .. " st"
		end
	end
	sliderHit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliderDragging = true
			setAvoidFromInput(input)
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliderDragging = false
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if not sliderHit then
			return
		end
		local abs = slider.AbsolutePosition
		local w = math.max(1, slider.AbsoluteSize.X)
		if sliderDragging then
			setAvoidFromInput(input)
		end
	end)

	-- (diagnostic row removed: no GUI entry to the capture tool)

-- AUTO BLAST - not a press. The game routes EVERY mobile button through one dispatcher:
-- PlayerInputHandler:126-147 binds each button as
--	handleInput(nil, false, { KeyCode = <ControlList key>, IsMobile = true, UserInputState = ... })
-- and IsMobile = true is the flag that skips the input-mode gate, which is why the Q key never worked
-- on a phone. Proven 2026-12-06: calling it flipped State.KiBlast and fell Energy 526 -> 516, twice.
-- The GUI button stays only as a fallback.

-- the keyboard Enum for a control name, straight from the game's own table: KiBlast -> Q
function Fight.controlKey(name)
	Fight.keys = Fight.keys or {}
	local k = Fight.keys[name]
	if k ~= nil then
		return k
	end
	local ok, cl = pcall(function()
		return require(game:GetService("ReplicatedStorage").Modules.Client.Input.ControlList)
	end)
	if ok and type(cl) == "table" then
		local row = cl[name]
		local ins = type(row) == "table" and row.Inputs
		local kb = type(ins) == "table" and ins.Keyboard
		if type(kb) == "table" and kb.Input1 ~= nil then
			kb = kb.Input1
		end
		if kb ~= nil then
			Fight.keys[name] = kb
			return kb
		end
	end
	-- fall back to the known ControlList keys if the module path differs on this client
	local FALLBACK_KEYS = {
		KiBlast = Enum.KeyCode.Q,
		PowerUp = Enum.KeyCode.C,
		LockOn = Enum.KeyCode.X,
		DefenseSmash = Enum.KeyCode.R,
		Combat = Enum.KeyCode.E,
		Guard = Enum.KeyCode.F,
	}
	local fb = FALLBACK_KEYS[name]
	if fb ~= nil then
		Fight.keys[name] = fb
		return fb
	end
	return nil
end

-- resolve PlayerInputHandler.handleInput once per retry window (no new chunk locals: this file is
-- close to Luau's 200-local limit, so all state lives on Fight)
function Fight.dispatcher()
	if Fight.dispFn then
		return Fight.dispFn, Fight.dispSelf
	end
	local now = os.clock()
	if Fight.dispTried and now - Fight.dispTried < (Fight.cfg.actRetry or 20) then
		return nil
	end
	Fight.dispTried = now
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage").Client.Input.PlayerInputHandler)
	end)
	if not ok or type(mod) ~= "table" then
		return nil
	end
	local function hunt(t, depth)
		if type(t) ~= "table" or depth > 2 then
			return nil
		end
		local okg, g = pcall(rawget, t, "handleInput")
		if okg and type(g) == "function" then
			return g, t
		end
		local okp, it = pcall(pairs, t)
		if not okp then
			return nil
		end
		for _, v in it do
			if type(v) == "table" then
				local f2, o2 = hunt(v, depth + 1)
				if f2 then
					return f2, o2
				end
			end
		end
		return nil
	end
	local f, owner = hunt(mod, 0)
	if f then
		Fight.dispFn, Fight.dispSelf = f, owner
		return f, owner
	end
	return nil
end



-- AUTO BLAST: the standalone's call, driven by the Heartbeat beat instead of a spawned coroutine.
-- The beat is proven to run (auto charge and the panel both live on it); the loop stalled after its
-- first press, which is the "every 6.19s" he saw. No task.wait, no token, no watchdog, nothing that
-- can die quietly: one press per beat, Begin then the End on the next beat.
function Fight.blastStart()
	Fight.blastKey = Fight.controlKey("KiBlast")
	Fight.blastFn, Fight.blastSelf = Fight.dispatcher()
	Fight.blastSent = 0
	Fight.blastTickN = 0
	Fight.blastLastFire = 0
	Fight.blastWantEnd = nil
	if not Fight.blastFn or Fight.blastKey == nil then
		Fight.blastNote = "no dispatcher here"
		return false
	end
	Fight.blastNote = "armed"
	pcall(Fight.installBlastAim)
	return true
end

-- INTELLIGENT TARGET, two ways to qualify (blastaim v2's flag tell, plus the dodge's own aim math):
--   "shot"    - the dodge is reacting to a live shot right now and we can name who fired it. That is
--               literally "ki blasts are coming at me", and it works even if the caster never flips a
--               state flag.
--   "cast"    - they are casting THIS instant (Combat / Charging / KiBlast true) AND their root faces
--               us, which is Dodge.shooterAimsAt's own dot test, not a new guess.
-- State folders are cached per life so this is a few lookups per tick, never a workspace walk.
local function facesUs(root, hrpPos)
	local ok, res = pcall(function()
		local toUs = hrpPos - root.Position
		local flat = Vector3.new(toUs.X, 0, toUs.Z)
		if flat.Magnitude < 0.5 then
			return true
		end
		local look = root.CFrame.LookVector
		local fl = Vector3.new(look.X, 0, look.Z)
		if fl.Magnitude < 0.2 then
			return false
		end
		return fl.Unit:Dot(flat.Unit) >= 0.55
	end)
	return ok and res or false
end

function Fight.threatNow()
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	local cfgB = Fight.cfg or {}
	local range = cfgB.blastRange or 420
	local verityPos = hrp.Position
	-- 1. a shot the dodge is already answering
	if Dodge.strafe and Dodge.strafe.part and Dodge.strafe.part.Parent then
		local p = Dodge.strafe.part.Position
		local owner = nil
		pcall(function()
			if Diag.shooterOf then
				owner = Diag.shooterOf(p, DODGE.hostileRange or 50)
			end
		end)
		if owner and owner ~= "nil" and owner ~= "?" then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.Name == owner and plr ~= LocalPlayer and plr.Character then
					local r = plr.Character:FindFirstChild("HumanoidRootPart")
					if r then
						return {
							name = owner, pos = r.Position, d = (r.Position - verityPos).Magnitude,
							why = "shot",
						}
					end
				end
			end
		end
	end
	-- 2. casting right now and looking at us
	Fight.stateCache = Fight.stateCache or {}
	Fight.stateAged = Fight.stateAged or 0
	local now = os.clock()
	if now - Fight.stateAged > 2 then
		Fight.stateCache = {}
		Fight.stateAged = now
	end
	local best = nil
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local r = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			if r and hum and hum.Health > 0 then
				local d = (r.Position - verityPos).Magnitude
				local hp = hum.Health
				-- HIS OWN damage is a threat signal: if their HP just fell, we are fighting them,
				-- whether or not they ever cast anything back
				Fight.hpMemo = Fight.hpMemo or {}
				Fight.hpHit = Fight.hpHit or {}
				local prev = Fight.hpMemo[plr.Name]
				Fight.hpMemo[plr.Name] = hp
				if prev and hp < prev - 0.5 then
					Fight.hpHit[plr.Name] = now
				end
				local hurtRecently = (now - (Fight.hpHit[plr.Name] or 0)) < (DODGE.hpTrail or 6)
				local closeEnough = d <= (cfgB.blastEngage or 140)
				if d <= range and (not best or d < best.d) then
					local st = Fight.stateCache[plr.Name]
					if st == nil then
						local cands = { workspace:FindFirstChild(plr.Name) }
						local nest = workspace:FindFirstChild("Workspace")
						if nest then
							cands[#cands + 1] = nest:FindFirstChild(plr.Name)
							for _, sub in ipairs(nest:GetChildren()) do
								cands[#cands + 1] = sub:FindFirstChild(plr.Name)
							end
						end
						st = false
						for _, m in ipairs(cands) do
							local s2 = m and m:FindFirstChild("State")
							if s2 then
								st = s2
								break
							end
						end
						Fight.stateCache[plr.Name] = st
					end
					local flag = nil
					if st and facesUs(r, verityPos) then
						for _, f in ipairs({ "Combat", "Charging", "KiBlast" }) do
							local v = st:FindFirstChild(f)
							if v and v.Value == true then
								flag = f
								break
							end
						end
					end
					-- standing near me is not a fight: they must also be looking at me, or be the one
					-- the dodge is already answering
					local looking = facesUs(r, verityPos)
					-- a real enemy is anyone in the fight: casting at us, damaged by us, standing in melee
					-- range, or facing us. Picking the nearest of these means it always finds a target when
					-- someone is actually engaging, but never fires at a bystander with no signal at all.
					-- a real enemy is someone IN the fight: casting at us, damaged by us, or in melee
					-- range. Merely facing us from across the map is NOT a threat (that was locking onto
					-- some bystander training), so `looking` alone no longer qualifies.
					if flag or hurtRecently or closeEnough then
						-- 20-degree firing cone: reject if their aim direction is not pointing at us
						local toVerity = (verityPos - r.Position).Unit
						local shooterLook = r.CFrame.LookVector
						local angle = math.deg(math.acos(math.clamp(shooterLook:Dot(toVerity), -1, 1)))
						if angle <= (cfgB.blastConeDeg or 20) then
							-- same-team check: reject if shooter is on Verity's team
							local sameTeam = false
							pcall(function()
								if LocalPlayer.Team and plr.Team and LocalPlayer.Team == plr.Team then
									sameTeam = true
								end
							end)
							-- recent-fire window: an enemy actively casting at us (Combat/Charging/KiBlast
							-- flag lit right now) or one we just traded damage with is a live threat; a
							-- passive bystander merely standing in range with no cast and no damage is not
							local recentFire = true
							if cfgB.blastRecentFire ~= false then
								local firedRecently = (flag ~= nil)
								pcall(function()
									if st then
										local ki = st:FindFirstChild("KiBlast")
										if ki and ki.Value == true then
											firedRecently = true
										end
									end
								end)
								if not firedRecently and not hurtRecently then
									recentFire = false
								end
							end
							if not sameTeam and recentFire then
								best = {
									name = plr.Name, pos = r.Position, d = d, hp = hp,
									why = flag or (hurtRecently and "hurt") or "close",
								}
							end
						end
					end
				end
			end
		end
	end
	return best
end


-- LOCK ON. lockon.lua proved the game locks with the CAMERA (X hold grew LockedOnInterface/Reticle and
-- flipped aura attrs), so this writes camera rotation only - never his root. Ultra Instinct owns
-- movement, Auto Blast owns aim, they cannot collide.
function Fight.camAimAt(pos)
	local cam = workspace.CurrentCamera
	if not cam or not pos then
		return false
	end
	local ok = pcall(function()
		cam.CFrame = CFrame.new(cam.CFrame.Position, Vector3.new(pos.X, pos.Y, pos.Z))
	end)
	return ok
end

-- Smooth aim: rotate the camera only a fraction of the way toward the target each beat, so it glides
-- onto the locked enemy instead of snapping (the snap every frame is what felt like the camera fighting
-- him). Never touches his root - rotation only.
function Fight.camAimSmooth(pos, frac)
	local cam = workspace.CurrentCamera
	if not cam or not pos then
		return false
	end
	local ok = pcall(function()
		local cf = cam.CFrame
		local want = CFrame.new(cf.Position, Vector3.new(pos.X, pos.Y, pos.Z))
		cam.CFrame = cf:Lerp(want, frac or 0.28)
	end)
	return ok
end

-- Is the camera already pointed at the target within `deg`? Used to decide when the pre-lock
-- aim sweep is finished so we press X only once the reticle is actually on them.
function Fight.camOnTarget(pos, deg)
	local cam = workspace.CurrentCamera
	if not cam or not pos then
		return false
	end
	local ok, res = pcall(function()
		local to = pos - cam.CFrame.Position
		if to.Magnitude < 0.5 then
			return true
		end
		local d = cam.CFrame.LookVector:Dot(to.Unit)
		return d >= math.cos(math.rad(deg or 12))
	end)
	return ok and res or false
end

-- Fast camera aim: a short TweenService tween that snaps the view onto the target. The per-beat lerp
-- felt slow, and left running it fought the game's own lock. The caller MUST camAimStop before handing
-- the camera to the built-in lock so the tween never overwrites the game's camera afterward.
function Fight.camAimTween(pos, seconds)
	local cam = workspace.CurrentCamera
	if not cam or not pos then
		return nil
	end
	local t = nil
	pcall(function()
		local want = CFrame.new(cam.CFrame.Position, Vector3.new(pos.X, pos.Y, pos.Z))
		local info = TweenInfo.new(seconds or 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		t = TweenService:Create(cam, info, { CFrame = want })
		t:Play()
	end)
	return t
end

function Fight.camAimStop(t)
	if t then
		pcall(function()
			t:Cancel()
		end)
	end
end

-- Release the lock-on X and drop the lock, for when Auto Blast is switched off (nothing should stay
-- locked/frozen on a target the instant the toggle drops).
function Fight.stopLock()
	local f, s = Fight.blastFn, Fight.blastSelf
	if not f then
		f, s = Fight.dispatcher()
	end
	if Fight.lock and Fight.lock.st == "press" then
		local xkey = Fight.controlKey("LockOn")
		if xkey ~= nil and f then
			pcall(function()
				f(s, nil, false, {
					KeyCode = xkey,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
	end
	Fight.lock = nil
	Fight.blastLocked = nil
end

function Fight.targetHP(name)
	if not name then
		return nil
	end
	local hp = nil
	pcall(function()
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Name == name and plr.Character then
				local h = plr.Character:FindFirstChildOfClass("Humanoid")
				if h then
					hp = h.Health
				end
			end
		end
	end)
	return hp
end

-- has this target proven they are too strong to fight? 5% of HP in a minute or we stop wasting ki
function Fight.giveUp(name, now)
	local g = Fight.givenUp
	return g and g[name] and (now - g[name] < (Fight.cfg.giveUpRest or 180))
end

function Fight.markGiveUp(name, now, why)
	Fight.givenUp = Fight.givenUp or {}
	Fight.givenUp[name] = now
	Fight.lock = nil
	Fight.say(string.format("giving up on %s (%s) - dodging only for %ds", name, why,
		Fight.cfg.giveUpRest or 180))
end

-- IMMEDIATE STOP on toggle-off. Blast and smash each hold a key between their Begin and the End the
-- NEXT beat sends, and a lock-on X is held between its press and release beats. If the toggle flips off
-- inside that gap the beat stops calling the loop and the key is never released - the game keeps
-- firing/locking/smashing after you switch it off. These fire the matching End NOW and drop the pending
-- state, so turning a feature off kills it on the same tap (no lingering action).
function Fight.stopBlast()
	local f, s = Fight.blastFn, Fight.blastSelf
	if not f then
		f, s = Fight.dispatcher()
	end
	local function endKey(k)
		if k ~= nil and f then
			pcall(function()
				f(s, nil, false, {
					KeyCode = k,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
	end
	if Fight.blastWantEnd then
		endKey(Fight.blastKey)
		Fight.blastWantEnd = nil
	end
	if Fight.lock and Fight.lock.st == "press" then
		endKey(Fight.controlKey("LockOn"))
	end
	Fight.lock = nil
	Fight.blastLocked = nil
	Fight.blastNote = "auto blast off"
end

function Fight.stopSmash()
	local f, s = Fight.dispatcher()
	if Fight.smashWantEnd then
		local k = Fight.smashWantEnd.key
		Fight.smashWantEnd = nil
		if k ~= nil and f then
			pcall(function()
				f(s, nil, false, {
					KeyCode = k,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
	end
	Fight.smashNote = "smash off"
end

-- release any held Q from Train Ki when it is switched off (immediate stop, same rule as the others)
function Fight.stopTrainKi()
	if Fight.trainKiWantEnd then
		local key = Fight.controlKey("KiBlast")
		local f, s = Fight.dispatcher()
		Fight.trainKiWantEnd = nil
		if key ~= nil and f then
			pcall(function()
				f(s, nil, false, {
					KeyCode = key,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
	end
	Fight.trainKiNote = "off"
end

-- release any held E from Train Combat when switched off
function Fight.stopCombat()
	Fight.trainCombatOn = false
	Fight.combatLoop = false
	if Fight.combatWantEnd then
		local k = Fight.combatWantEnd.key
		Fight.combatWantEnd = nil
		local f, s = Fight.dispatcher()
		if k ~= nil and f then
			pcall(function()
				f(s, nil, false, {
					KeyCode = k,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
	end
	Fight.combatNote = "off"
end

-- DEFENSE SMASH: the same rail as the blast - one dispatcher press of R (ControlList DefenseSmash),
-- wait-free, with its own pending release so it can never block the ki blasts. Auto Charge outranks
-- it: while a charge is held, nothing else presses.
function Fight.smashBeat(now)
	local cfgB = Fight.cfg or {}
	if not Fight.smashOn then
		return
	end
	if Fight.rechargeOn and Fight.ac.st == "hold" then
		Fight.smashNote = "paused - charging"
		if Fight.smashLabel and Fight.smashLabel.Parent then
			Fight.smashLabel.Text = Fight.smashNote
		end
		return
	end
	if Fight.smashWantEnd and now >= Fight.smashWantEnd.at then
		local k = Fight.smashWantEnd.key
		Fight.smashWantEnd = nil
		local f2, s2 = Fight.dispatcher()
		if f2 then
			pcall(function()
				f2(s2, nil, false, {
					KeyCode = k,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
		return
	end
	if now - (Fight.smashLast or 0) < (cfgB.smashEvery or 0.3) then
		return
	end
	local key = Fight.controlKey("DefenseSmash")
	local f, s = Fight.dispatcher()
	if not f or key == nil then
		Fight.smashNote = "no dispatcher"
		return
	end
	Fight.smashLast = now
	Fight.smashTickN = (Fight.smashTickN or 0) + 1
	local ok = pcall(function()
		f(s, nil, false, {
			KeyCode = key,
			IsMobile = true,
			UserInputState = Enum.UserInputState.Begin,
		})
	end)
	if ok then
		Fight.smashWantEnd = { key = key, at = now + (cfgB.smashHold or 0.08) }
		Fight.smashCount = (Fight.smashCount or 0) + 1
		Fight.smashNote = string.format("training - %d smashes - t%d", Fight.smashCount,
			Fight.smashTickN)
	else
		Fight.smashNote = "press errored"
	end
	if Fight.smashLabel and Fight.smashLabel.Parent then
		Fight.smashLabel.Text = Fight.smashNote
	end
end

-- TRAINING beats (Training section). None of these depend on Ultra Instinct - they are manual drills.
-- Train Ki = auto blast but NONSTOP (no threat/lock logic), and it PAUSES while Auto Charge is holding.
function Fight.trainKiBeat(now)
	local cfgB = Fight.cfg or {}
	if not Fight.trainKiOn then
		return
	end
	local key = Fight.controlKey("KiBlast")
	local f, s = Fight.dispatcher()
	-- respect auto charge: release any held Q and skip while a charge hold runs
	if Fight.rechargeOn and Fight.ac.st == "hold" then
		if Fight.trainKiWantEnd then
			Fight.trainKiWantEnd = nil
			if f and key ~= nil then
				pcall(function()
					f(s, nil, false, {
						KeyCode = key,
						IsMobile = true,
						UserInputState = Enum.UserInputState.End,
					})
				end)
			end
		end
		return
	end
	if Fight.trainKiWantEnd and now >= Fight.trainKiWantEnd then
		Fight.trainKiWantEnd = nil
		if f and key ~= nil then
			pcall(function()
				f(s, nil, false, {
					KeyCode = key,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
		return
	end
	if now - (Fight.trainKiLast or 0) < (cfgB.trainKiEvery or cfgB.blastEvery or 0.08) then
		return
	end
	if not f or key == nil then
		Fight.trainKiNote = "no dispatcher"
		return
	end
	Fight.trainKiLast = now
	local ok = pcall(function()
		f(s, nil, false, {
			KeyCode = key,
			IsMobile = true,
			UserInputState = Enum.UserInputState.Begin,
		})
	end)
	if ok then
		Fight.trainKiWantEnd = now + (cfgB.actHold or 0.04)
		Fight.trainKiNote = "firing"
	end
end

-- Train Combat = presses Combat (E) nonstop, independent of auto charge (his "combat which doesnt need
-- auto charge").
function Fight.combatBeat(now)
	local cfgB = Fight.cfg or {}
	if not Fight.trainCombatOn then
		return
	end
	local key = Fight.controlKey("Combat")
	local f, s = Fight.dispatcher()
	if Fight.combatWantEnd and now >= Fight.combatWantEnd.at then
		local k = Fight.combatWantEnd.key
		Fight.combatWantEnd = nil
		if f then
			pcall(function()
				f(s, nil, false, {
					KeyCode = k,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
		return
	end
	if now - (Fight.combatLast or 0) < (cfgB.combatEvery or 0.25) then
		return
	end
	if not f or key == nil then
		Fight.combatNote = "no combat key"
		return
	end
	-- speed tracking: measure the ACTUAL gap between presses. If the smoothed gap drifts well above the
	-- target, the spam is slowing (lag / animation lock / energy), so we flag it and re-assert the press.
	local prev = Fight.combatLast or now
	local gap = now - prev
	Fight.combatLast = now
	local ok = pcall(function()
		f(s, nil, false, {
			KeyCode = key,
			IsMobile = true,
			UserInputState = Enum.UserInputState.Begin,
		})
	end)
	if ok then
		Fight.combatWantEnd = { key = key, at = now + (cfgB.combatHold or 0.05) }
		local target = cfgB.combatEvery or 0.1
		Fight.combatGapEMA = (Fight.combatGapEMA or target) * 0.7 + gap * 0.3
		Fight.combatRate = Fight.combatGapEMA > 0.01 and (1 / Fight.combatGapEMA) or 0
		Fight.combatSlowing = Fight.combatGapEMA > target * 1.8
		Fight.combatNote = string.format("E spam %.1f/s%s", Fight.combatRate,
			Fight.combatSlowing and " - SLOWING" or "")
	end
end
-- dedicated spawned worker for Train Combat so the E spam is NOT capped by the shared 0.1s heartbeat
-- gate - it presses at cfg.combatEvery directly. Same spawned-loop pattern as auto-train/zenkai.
function Fight.startCombatLoop()
	if Fight.combatLoop then
		return
	end
	Fight.combatLoop = true
	task.spawn(function()
		while Fight.trainCombatOn do
			local ok, err = pcall(Fight.combatBeat, os.clock())
			if not ok and os.clock() - (Fight.combatLoopErrAt or 0) > 3 then
				Fight.combatLoopErrAt = os.clock()
				print("[UmbraX] combat loop err: " .. tostring(err))
			end
			task.wait(math.max(0.03, math.min(0.04, (Fight.cfg and Fight.cfg.combatEvery) or 0.08)))
		end
		Fight.combatLoop = false
	end)
end

-- ===== AUTO TRAIN + AUTO ZENKAI (merged training) =====
-- Stats live in Players.<you>.Stats as IntValues: Attack(=Strength), Agility, Defense, Ki.
-- Action mapping: Ki -> Q (ki blast), Defense -> R (smash), Agility & Strength -> E (combat).
-- Auto Train just picks the LOWEST stat (ties -> random) and runs that action; a stat that's
-- maxed stops being the lowest, so it naturally "moves on to the others". Auto Zenkai needs the
-- cap: read live from the profile "Amount" labels ("81.5M / 90M"), formula fallback 5M*(boost+1).
local function umbraStatsFolder()
	return LocalPlayer and LocalPlayer:FindFirstChild("Stats")
end
local function umbraStatVal(nm)
	local st = umbraStatsFolder()
	local v = st and st:FindFirstChild(nm)
	return v and tonumber(v.Value)
end
local function umbraMainMenu()
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local pi = pg and pg:FindFirstChild("PlayerInterface")
	local ce = pi and pi:FindFirstChild("Center")
	local sub = ce and ce:FindFirstChild("Sub")
	return sub and sub:FindFirstChild("MainMenu")
end
local function umbraCapFromUI()
	local m = umbraMainMenu()
	if not m then
		return nil
	end
	local best
	local ok, d = pcall(function()
		return m:GetDescendants()
	end)
	if not ok then
		return nil
	end
	for _, x in ipairs(d) do
		if x:IsA("TextLabel") and x.Name == "Amount" then
			local mx = string.match(x.Text or "", "/%s*(%d+%.?%d*)M")
			if mx then
				local v = tonumber(mx) * 1000000
				if v and (not best or v > best) then
					best = v
				end
			end
		end
	end
	return best
end
function Fight.zenkaiCap()
	local ui = umbraCapFromUI()
	if ui then
		return ui, "UI"
	end
	-- the game's OWN rule (proven in Modules.Shared.StatUtils): requirement for the
	-- next zenkai = Zenkai[ZenkaiBoost + 1], and every stat must reach it.
	local okRule, req = pcall(function()
		local SU = require(game:GetService("ReplicatedStorage").Modules.Shared.StatUtils)
		local stats = LocalPlayer and LocalPlayer:FindFirstChild("Stats")
		if not (SU and SU.Zenkai and stats) then
			return nil
		end
		local zb = stats:FindFirstChild("ZenkaiBoost")
		if not zb then
			return nil
		end
		return SU.Zenkai[zb.Value + 1]
	end)
	if okRule and type(req) == "number" then
		return req, "StatUtils"
	end
	local b = umbraStatVal("ZenkaiBoost")
	if b then
		return 5000000 * (b + 1), "formula"
	end
	return nil, "none"
end
-- World-based training: each world trains ONE stat. Auto Train stays on the current world while that
-- world's stat is below the cap; when it's MAXED it teleports to the next world whose stat is still
-- below the cap. Agility is never a target (it rises alongside combat) but is tracked + shown.
--   Gravity Chamber -> Strength(Attack) -> E (combat)
--   Beerus          -> Ki               -> Q (ki blast)
--   Hell            -> Defense          -> R (smash)
local STAT_PLACE = {
	Attack = 3371469539,   -- Gravity Chamber
	Ki = 3336119605,       -- Beerus
	Defense = 15669378828, -- Hell
}
local TRAINABLE = { "Attack", "Defense", "Ki" }
local function placeToStat(placeId)
	for st, p in pairs(STAT_PLACE) do
		if p == placeId then
			return st
		end
	end
	return nil
end
local function worldStat()
	return placeToStat(game.PlaceId)
end
local function lowestTrainableBelowCap(cap)
	local bestName, bestV
	for _, nm in ipairs(TRAINABLE) do
		local v = umbraStatVal(nm)
		if v and (not cap or v < cap) then
			if not bestV or v < bestV then
				bestV, bestName = v, nm
			end
		end
	end
	return bestName
end
-- world keyword used to find the in-game WORLDS-menu button for each trainable stat
local STAT_WORLD_WORD = { Attack = "gravity", Ki = "beerus", Defense = "hell" }
local function playerInterface()
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	return pg and pg:FindFirstChild("PlayerInterface")
end
-- first GuiButton under PlayerInterface whose Name or Text contains `word`
local function findButtonByWord(word)
	local pi = playerInterface()
	if not pi then
		return nil
	end
	local ok, d = pcall(function()
		return pi:GetDescendants()
	end)
	if not ok then
		return nil
	end
	local n = 0
	for _, x in ipairs(d) do
		n = n + 1
		if n > 2500 then
			break
		end
		if x:IsA("GuiButton") then
			local t
			pcall(function()
				t = x.Text
			end)
			if string.find(string.lower(x.Name or ""), word, 1, true)
				or string.find(string.lower(t or ""), word, 1, true) then
				return x
			end
		end
	end
	return nil
end
local function fireButton(b)
	if not b then
		return false
	end
	local ok = pcall(function()
		b.MouseButton1Click:Fire()
	end)
	return ok
end
-- find a clickable for `word` even when the BUTTON is unlabeled: match any element's Name or Text,
-- then climb to the nearest GuiButton ancestor (the tile button that wraps the world's name label).
local function findClickableByWord(word)
	local pi = playerInterface()
	if not pi then
		return nil
	end
	local ok, d = pcall(function()
		return pi:GetDescendants()
	end)
	if not ok then
		return nil
	end
	local n = 0
	for _, x in ipairs(d) do
		n = n + 1
		if n > 3000 then
			break
		end
		local t
		pcall(function()
			if x:IsA("GuiText") or x:IsA("ImageButton") then
				t = x.Text
			end
		end)
		local hay = string.lower((x.Name or "") .. " " .. (t or ""))
		if string.find(hay, word, 1, true) then
			if x:IsA("GuiButton") then
				return x
			end
			local a = x.Parent
			while a and a ~= pi do
				if a:IsA("GuiButton") then
					return a
				end
				a = a.Parent
			end
			return x
		end
	end
	return nil
end
-- list the GuiButton names once, so if a label doesn't match our keyword we learn the real one
local function dumpButtonsOnce(tag)
	if Fight["dumped_" .. tag] then
		return
	end
	Fight["dumped_" .. tag] = true
	local pi = playerInterface()
	if not pi then
		return
	end
	local names = {}
	local ok, d = pcall(function()
		return pi:GetDescendants()
	end)
	if ok then
		local n = 0
		for _, x in ipairs(d) do
			n = n + 1
			if n > 2500 then
				break
			end
			if x:IsA("GuiButton") then
				local t
				pcall(function()
					t = x.Text
				end)
				if type(t) == "string" and t ~= "" then
					names[#names + 1] = t
				else
					names[#names + 1] = x.Name
				end
			end
		end
	end
	print("[auto-train] BUTTONS(" .. tag .. "): " .. table.concat(names, " | "))
end
-- turn on exactly the action for `target`, the rest off; the flags are what the beats actually read
function Fight.applyAutoTrainTarget(target)
	local wantKi = (target == "Ki")
	local wantDef = (target == "Defense")
	local wantE = (target == "Attack")
	if wantKi ~= (Fight.trainKiOn and true or false) then
		Fight.trainKiOn = wantKi
		if wantKi then
			Fight.trainKiLast = 0
		else
			pcall(Fight.stopTrainKi)
		end
	end
	if wantDef ~= (Fight.smashOn and true or false) then
		Fight.smashOn = wantDef
		if wantDef then
			Fight.smashLast = 0
		else
			pcall(Fight.stopSmash)
		end
	end
	if wantE ~= (Fight.trainCombatOn and true or false) then
		Fight.trainCombatOn = wantE
		if wantE then
			Fight.combatLast = 0
			Fight.combatGapEMA = nil
			Fight.startCombatLoop()
		else
			pcall(Fight.stopCombat)
		end
	end
end
-- the game's WORLDS + ZENKAI buttons live inside MainMenu, which only exists while the main menu is
-- OPEN. Open it (click the menu toggle) so those buttons become reachable, then return whether it's up.
function Fight.ensureMainMenu()
	if umbraMainMenu() then
		return true
	end
	local mb = findButtonByWord("menu") or findButtonByWord("open")
	if mb then
		fireButton(mb)
	end
	return umbraMainMenu() ~= nil
end
function Fight.autoTrainWork(now)
	local cfgB = Fight.cfg or {}
	if not Fight.autoTrainOn then
		return
	end
	-- DECIDE (target + hop) only every ~0.5s; the worker loop ticks fast so we PRESS every tick.
	if now - (Fight.autoTrainDecidedAt or 0) >= (cfgB.autoTrainEvery or 0.5) then
	Fight.autoTrainDecidedAt = now
	local cap = Fight.zenkaiCap()
	local ws = worldStat()
	local target
	if ws and (not cap or (umbraStatVal(ws) or 0) < cap) then
		-- on a training world and its stat not maxed -> stay and train it
		target = ws
	else
		-- move to the world that trains the lowest trainable stat below cap, by replaying
		-- the game's own travel call, proven by the travel-diag capture.
		target = lowestTrainableBelowCap(cap)
		if target then
			local wantPlace = STAT_PLACE[target]
			if wantPlace and game.PlaceId ~= wantPlace then
				if now - (Fight.autoTrainTeleportNext or 0) >= (cfgB.teleportEvery or 15) then
					Fight.autoTrainTeleportNext = now
					-- re-arm the queued teleport payload with ON right before the hop, so the
					-- instance that lands this place knows to keep training
					if type(UmbraQueueResume) == "function" then
						UmbraQueueResume(true)
					end
					-- create the transient resume marker ONLY now (a hop is actually pending); it is
					-- deleted on the next boot once the worker is confirmed running
					UmbraArmResume()
					if Fight.rechargeOn then
						UmbraArmResume(UMBRA_RESUME_CHARGE)
					end
					print(string.format("[auto-train] TELEPORT %s -> place %s", tostring(target), tostring(wantPlace)))
					task.spawn(function()
						-- PROVEN by the decompiled UI.Menus.Worlds module: the game travels with
						-- require(ReplicatedStorage.Modules.Library.Network)
						--   :InvokeServer("TeleportToWorld", placeId)
						-- The Network lib is the ByteNet router over ByteNetReliable - firing
						-- the library itself IS the game's own path, named-command and validated.
						local okI, resI = pcall(function()
							local net = require(game:GetService("ReplicatedStorage").Modules.Library.Network)
							return net:InvokeServer("TeleportToWorld", wantPlace)
						end)
						print(string.format("[auto-train] TeleportToWorld(%s) -> %s%s",
							tostring(wantPlace), okI and ("returned " .. tostring(resI)) or "ERROR", okI and "" or " (" .. tostring(resI) .. ")"))
					end)
				end
				return -- wait for the teleport to land before training again
			end
		end
	end
	-- print only when the decision actually changes (kills the 5s spam)
	local sig = tostring(target) .. "|" .. tostring(cap) .. "|" .. tostring(ws)
	if sig ~= Fight.autoTrainLastSig then
		Fight.autoTrainLastSig = sig
		print(string.format("[auto-train] place=%s ws=%s cap=%s target=%s",
			tostring(game.PlaceId), tostring(ws), tostring(cap), tostring(target)))
	end
	Fight.autoTrainTarget = target
	end -- end DECIDE block
	-- PRESS every loop tick at the fast cadence (this was throttled to 0.4s and felt slow)
	local target = Fight.autoTrainTarget
	Fight.autoTrainCur = target
	local formReady = true
	if target then
		local okF, res, wanted = pcall(Fight.trainingFormGate)
		if okF then
			formReady = res ~= false
			wanted = wanted or res
		else
			Fight.autoTrainNote = "form gate error: " .. tostring(res)
		end
		if formReady then
			Fight.autoTrainPress(target)
		end
	end
	-- the sub-line stays the short static description set at build; no live status/log text under the button
end
-- AUTO BEST TRAINING FORM: which owned mode trains fastest. The weights are the max mastery "Training"
-- multiplier per mode, read out of the decompiled Skills.Definitions.Mode table (game_dumps/Mode_full).
-- Ownership = children of Player.Stats.Mode (the game's SkillsRevamp UI builds OwnedSkills exactly
-- that way). Zenkai wipes stat walls, so owned modes are the only valid criterion.
local TRAIN_FORMS = {
	Berserk = 1.08,
	OrangeNamekian = 1.08,
	LBSSJ4 = 1.05,
	SSJGod = 1.05,
	FarmerInstinct = 1.02,
	LSSJ3 = 1.02,
}
-- returns (ready, wantedBest). ready=false means: transform requested, not landed yet -> auto-train
-- pauses its presses, it never stops. no-best/errored both count as ready (train in whatever form).
function Fight.trainingFormGate()
	if not Fight.trainFormOn then
		Fight.atFormEquipped = nil
		return true, nil
	end
	local best, bestWall
	local ok, err = pcall(function()
		local mf = Players.LocalPlayer:FindFirstChild("Stats")
		mf = mf and mf:FindFirstChild("Mode")
		if mf then
			for _, c in ipairs(mf:GetChildren()) do
				local w = TRAIN_FORMS[c.Name]
				if w and (not bestWall or w > bestWall) then
					best, bestWall = c.Name, w
				end
			end
		end
	end)
	if not ok then
		Fight.autoTrainNote = "form scan error: " .. tostring(err)
		return true, nil
	end
	Fight.trainFormWant = best
	if not best then
		Fight.autoTrainNote = "no boosted form owned"
		return true, nil
	end
	-- the game's own ActiveMode tell: Character.State.ActiveMode (nil until a mode lands)
	local active
	pcall(function()
		local ch = Players.LocalPlayer.Character
		local sf = ch and ch:FindFirstChild("State")
		local am = sf and sf:FindFirstChild("ActiveMode")
		active = am and am.Value or nil
	end)
	-- transform = tap the game's Transform key (B) through the dispatcher
	local function tapTransform()
		local f, s = Fight.dispatcher()
		local key = Fight.controlKey("Transform")
		if f and key ~= nil then
			pcall(function()
				f(s, nil, false, {
					KeyCode = key,
					IsMobile = true,
					UserInputState = Enum.UserInputState.Begin,
				})
			end)
			task.delay(0.06, function()
				pcall(function()
					f(s, nil, false, {
						KeyCode = key,
						IsMobile = true,
						UserInputState = Enum.UserInputState.End,
					})
				end)
			end)
		end
	end
	-- ALREADY SELECTED: just transform (tap B). Never equip/unequip here.
	if active == best then
		Fight.atFormEquipped = best
		local now = os.clock()
		if not Fight.atFormAt or now - Fight.atFormAt >= 4 then
			Fight.atFormAt = now
			task.spawn(tapTransform)
		end
		return true, best
	end
	-- NOT SELECTED: equip the target (DBR's Equip swaps the active mode = unselect current + equip best),
	-- then transform. Throttled to every 4 s so we never re-equip an already-equipped mode (that toggle-off
	-- delay). When the toggle is OFF we returned above and never reach any Equip.
	local now = os.clock()
	if not Fight.atFormAt or now - Fight.atFormAt >= 4 then
		Fight.atFormAt = now
		Fight.atFormEquipped = best
		task.spawn(function()
			pcall(function()
				require(game:GetService("ReplicatedStorage").Modules.Library.Network):InvokeServer("Equip", best)
			end)
			task.wait(0.5)
			tapTransform()
		end)
	end
	return false, best
end
-- DIRECT training press: fire the target stat's action through the game's own dispatcher, right here in
-- the worker's spawned thread. The old method set flags and let the Heartbeat beats press them - those
-- beats ran on the low-identity callback thread and died with "lacking capability Plugin". This does not.
function Fight.autoTrainPress(target)
	local cfgB = Fight.cfg or {}
	local action = (target == "Ki") and "KiBlast" or (target == "Defense") and "DefenseSmash" or "Combat"
	local key = Fight.controlKey(action)
	local f, s = Fight.dispatcher()
	if not f or key == nil then
		Fight.autoTrainNote = "no dispatcher/key for " .. action
		return
	end
	local ok = pcall(function()
		f(s, nil, false, {
			KeyCode = key,
			IsMobile = true,
			UserInputState = Enum.UserInputState.Begin,
		})
	end)
	if ok then
		Fight.autoTrainNote = "pressed " .. action
		-- track the held key so stopAutoTrain can release it if the toggle goes off mid-press
		Fight.atHoldKey = key
		Fight.atHoldF = f
		Fight.atHoldS = s
		task.delay(cfgB.actHold or 0.05, function()
			pcall(function()
				f(s, nil, false, {
					KeyCode = key,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
			if Fight.atHoldKey == key then
				Fight.atHoldKey = nil
			end
		end)
	else
		Fight.autoTrainNote = "press errored"
	end
end
-- DEDICATED worker loop: one long-lived coroutine at the injected script's identity, independent of the
-- Heartbeat scheduler. Owns auto-train end to end (decide -> hop or press) so nothing depends on the
-- callback thread's capability.
function Fight.startAutoTrainLoop()
	if Fight.autoTrainLoop then
		return
	end
	Fight.autoTrainLoop = true
	-- CRASH FIX: on a fresh VM (reload after a hop) autoTrainTeleportNext is nil, so the old code
	-- teleported the FIRST tick -> land -> reload -> teleport again -> infinite hop storm -> game crash
	-- (memory climbed past 1.3 GB). Arm the cooldown at boot so the first hop waits teleportEvery.
	Fight.autoTrainTeleportNext = os.clock()
	task.spawn(function()
		while Fight.autoTrainOn do
			local ok, err = pcall(Fight.autoTrainWork, os.clock())
			if not ok and os.clock() - (Fight.autoTrainErrAt or 0) > 3 then
				Fight.autoTrainErrAt = os.clock()
				print("[UmbraX] AUTO-TRAIN ERROR: " .. tostring(err))
			end
			task.wait((Fight.cfg and (Fight.cfg.autoTrainPressEvery or Fight.cfg.trainKiEvery or Fight.cfg.blastEvery)) or 0.1)
		end
		Fight.autoTrainLoop = false
	end)
end
-- ANTI-AFK BYPASS: the game's AfkHandler resets its idle clock on any UserInputService InputBegan/
-- InputChanged, then at 900s idle fires AfkTeleportRequest (server-hops you out of training). Instead of
-- hooking (which crashes on Delta), we simulate a real tap every ~120s so the idle clock never crosses
-- 300/890/900. touchinterest is Delta's mobile touch simulator; VirtualUser is the fallback.
function Fight.afkTap()
	local b = Fight._afkTap
	if b and b.Parent and type(touchinterest) == "function" then
		pcall(function()
			touchinterest(b, nil, 0)
			task.wait(0.05)
			touchinterest(b, nil, 1)
		end)
		return true
	end
	local ok = pcall(function()
		local vu = game:GetService("VirtualUser")
		vu:CaptureFocus()
		vu:Button1Down(Vector2.new(1, 1))
		task.wait(0.05)
		vu:Button1Up(Vector2.new(1, 1))
		vu:ReleaseFocus()
	end)
	return ok
end
function Fight.startAfkKeepAlive()
	if Fight.afkKeepAlive then
		return
	end
	Fight.afkKeepAlive = true
	task.spawn(function()
		while Fight.afkKeepAlive do
			Fight.afkTap()
			task.wait((Fight.cfg and Fight.cfg.afkKeepEvery) or 120)
		end
	end)
end
-- PARTY SPAM: keeps re-inviting every player in the server who isn't already in our party, on a toggle.
-- Uses the game's own InvitePlayer command (which itself rate-limits ~5s/player). Off by default; intended
-- for private/friend servers. Recipients still Accept/Decline - this just keeps the prompt coming.
function Fight.partySpamOnce()
	local net = require(game:GetService("ReplicatedStorage").Modules.Library.Network)
	local me = Players.LocalPlayer
	local myParty = me:GetAttribute("PartyId")
	local invited = 0
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= me then
			local pid = pl:GetAttribute("PartyId")
			if not (pid and myParty and pid == myParty) then
				local ok = pcall(function()
					net:FireServer("InvitePlayer", pl.Name)
				end)
				if ok then
					invited = invited + 1
				end
			end
		end
	end
	return invited
end
function Fight.setAutoPartySpam(on)
	on = on and true or false
	Fight.partySpamOn = on
	if on then
		-- make sure we own a party to invite into (harmless if already owner)
		pcall(function()
			require(game:GetService("ReplicatedStorage").Modules.Library.Network):FireServer("CreateParty")
		end)
		Fight.startPartySpamLoop()
	end
end
function Fight.startPartySpamLoop()
	if Fight.partySpamLoop then
		return
	end
	Fight.partySpamLoop = true
	task.spawn(function()
		while Fight.partySpamOn do
			pcall(Fight.partySpamOnce)
			task.wait((Fight.cfg and Fight.cfg.partySpamEvery) or 1)
		end
		Fight.partySpamLoop = false
	end)
end
function Fight.stopAutoTrain()
	Fight.autoTrainOn = false
	-- kill EVERY sub-press path, not just the loop: stopTrainKi/stopSmash only release keys, they do NOT
	-- clear the flags, so the heartbeat beats kept pressing Ki/R (and the combat worker kept pressing E)
	-- after the toggle went off. Clearing the flags here is what actually stops it internally.
	Fight.trainKiOn = false
	Fight.smashOn = false
	Fight.trainCombatOn = false
	Fight.combatLoop = false
	Fight.autoTrainCur = nil
	Fight.autoTrainTarget = nil
	Fight.travelStage = nil
	-- release any input the worker left held, so nothing keeps "training" after the toggle is off
	if Fight.atHoldKey ~= nil then
		local k = Fight.atHoldKey
		local f = Fight.atHoldF
		local s = Fight.atHoldS
		Fight.atHoldKey = nil
		if f then
			pcall(function()
				f(s, nil, false, {
					KeyCode = k,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
	end
	pcall(Fight.stopTrainKi)
	pcall(Fight.stopSmash)
	pcall(Fight.stopCombat)
	Fight.applyAutoTrainTarget(nil)
end
function Fight.setAutoTrain(on)
	on = on and true or false
	Fight.autoTrainOn = on
	print("[AT] setAutoTrain -> " .. tostring(on) .. " (loop=" .. tostring(Fight.autoTrainLoop) .. ")")
	if on then
		Fight.autoTrainNext = 0
		Fight.startAutoTrainLoop()
	else
		Fight.stopAutoTrain()
		UmbraClearResume()
	end
	-- getgenv is a same-VM backup only (HOPTEST proved it is wiped across a real hop); the transient
	-- DISK marker (armed right before each teleport) is the reliable cross-hop signal.
	pcall(function()
		local gg = (type(getgenv) == "function") and getgenv() or _G
		if on then
			gg.__umbraAutoTrainWanted = true
		else
			gg.__umbraAutoTrainWanted = nil
		end
	end)
	if type(UmbraQueueResume) == "function" then
		UmbraQueueResume(on)
	end
	local okSave, errSave = pcall(UmbraSave)
	print(string.format("[UmbraX] autotrain=%s saved=%s writeOk=%s err=%s",
		tostring(on), tostring(okSave), tostring(Fight.saveOk), tostring(errSave)))
end
-- ONE authority for the Auto Charge switch: state, worker, resume marker, queued payload and settings
-- all move together here, so the toggle tap can never leave them disagreeing.
function Fight.setAutoCharge(on)
	on = on and true or false
	Fight.rechargeOn = on
	if on then
		-- his tap IS the intent: clearing the internal give-up is the only way back in
		Fight.giveUp = nil
		Fight.c.nextTry = 0
		-- start the machine from THIS (full-identity) thread so the worker is not born on the
		-- low-identity heartbeat callback thread
		pcall(Fight.acStart)
	else
		pcall(Fight.stopCharge, "toggle off")
		-- turning off means "do not resume it on the next server": drop the marker now so a stale
		-- armed file can never revive the charge against the user's last choice
		pcall(UmbraClearResume, UMBRA_RESUME_CHARGE)
	end
	-- getgenv is a same-VM backup only (the hop wipes it); the transient DISK marker, armed right
	-- before each teleport, is the reliable cross-hop signal - same contract as Auto Train.
	pcall(function()
		local gg = (type(getgenv) == "function") and getgenv() or _G
		gg.__umbraAutoChargeWanted = on or nil
	end)
	if type(UmbraQueueResume) == "function" then
		UmbraQueueResume(Fight.autoTrainOn)
	end
	local okSave, errSave = pcall(UmbraSave)
	print(string.format("[UmbraX] autocharge=%s saved=%s writeOk=%s err=%s",
		tostring(on), tostring(okSave), tostring(Fight.saveOk), tostring(errSave)))
end
function Fight.findZenkaiButton()
	local m = umbraMainMenu()
	return m and m:FindFirstChild("ZenkaiButton")
end
function Fight.autoZenkaiBeat(now)
	local cfgB = Fight.cfg or {}
	if not Fight.autoZenkaiOn then
		return
	end
	if now - (Fight.zenkaiNext or 0) < (cfgB.zenkaiEvery or 3) then
		return
	end
	local cap = Fight.zenkaiCap()
	local a, ag, de, ki = umbraStatVal("Attack"), umbraStatVal("Agility"), umbraStatVal("Defense"), umbraStatVal("Ki")
	if not (cap and a and ag and de and ki) then
		return
	end
	if a >= cap and ag >= cap and de >= cap and ki >= cap then
		Fight.zenkaiNext = now
		-- PRIMARY = the game's own zenkai command, proven by the decompiled
		-- MainMenu.ZenkaiButton OnClick: Network:InvokeServer("RequestZenkaiBoost").
		local okC, resC = pcall(function()
			local net = require(game:GetService("ReplicatedStorage").Modules.Library.Network)
			return net:InvokeServer("RequestZenkaiBoost")
		end)
		print(string.format("[auto-zenkai] RequestZenkaiBoost -> %s%s (cap %s)",
			okC and ("returned " .. tostring(resC)) or "ERROR", okC and "" or " (" .. tostring(resC) .. ")", tostring(cap)))
		Fight.zenkaiNote = okC and "command sent" or "command errored"
		-- VERIFY: +2s, if stats are still capped the server declined - fall back to the
		-- UI button press once (client gate + product prompt live inside the button).
		if not Fight.zenkaiCheck then
			Fight.zenkaiCheck = { at = now + 2, a = a, ag = ag, de = de, ki = ki }
		end
	end
end
function Fight.zenkaiVerify(now)
	local c = Fight.zenkaiCheck
	if not c or now < c.at then
		return
	end
	Fight.zenkaiCheck = nil
	local a, ag, de, ki = umbraStatVal("Attack"), umbraStatVal("Agility"), umbraStatVal("Defense"), umbraStatVal("Ki")
	if not (a and ag and de and ki) then
		return
	end
	-- any stat fell below the pre-press value -> the press worked, nothing more needed
	if a < c.a or ag < c.ag or de < c.de or ki < c.ki then
		print("[auto-zenkai] verified: stats dropped, press landed")
		Fight.zenkaiNote = "zenkai landed"
		return
	end
	-- still capped -> the command was declined; press the UI button once as fallback
	-- (the button's OnClick runs the client gate + zenkai logic itself)
	local pressed = false
	if Fight.ensureMainMenu() then
		local b = Fight.findZenkaiButton()
		if b then
			pressed = pcall(function()
				b.MouseButton1Click:Fire()
			end)
		end
	end
	print(string.format("[auto-zenkai] command declined, button fallback %s", pressed and "pressed" or "failed"))
	Fight.zenkaiNote = pressed and "button fired (command declined)" or "both failed"
end
-- DEDICATED zenkai worker: one long-lived coroutine at this script's identity. Both the stat reads and
-- RequestZenkaiBoost need full identity - on the Heartbeat thread they threw inside pcall and the
-- feature looked simply dead. Self-exits when the flag goes off (destroy/close included).
function Fight.startZenkaiLoop()
	if Fight.zenkaiLoop then
		return
	end
	Fight.zenkaiLoop = true
	task.spawn(function()
		while Fight.autoZenkaiOn do
			local now = os.clock()
			local ok, err = pcall(Fight.autoZenkaiBeat, now)
			if not ok then
				Fight.zenkaiNote = "beat error: " .. tostring(err)
			end
			pcall(Fight.zenkaiVerify, now)
			task.wait(0.5)
		end
		Fight.zenkaiLoop = false
	end)
end
function Fight.setAutoZenkai(on)
	on = on and true or false
	Fight.autoZenkaiOn = on
	Fight.zenkaiNext = 0
	-- turning off cancels any pending verify so the backup path can't fire later
	Fight.zenkaiCheck = nil
	if on then
		Fight.startZenkaiLoop()
	end
end

-- v18.97 BLAST AIM: the kiblast wire takes a target COORDINATE and the server flies the blast there
-- (game_dumps/KiBlast_full.lua:162). So aim = choosing a point, nothing else. These helpers own the
-- point: incoming-disk scan -> priority (disk first), and ONE class patch on KiBlastState.launch
-- that hands the game's own launch a light fake lock-target ({FindFirstChild, Position} - the ONLY
-- two reads it makes). The game then builds+signs+sends its own normal packet at our coordinate.
-- No lock-on key, no camera, no hand-made packets (the raw-struct send throws on Delta).
function Fight.blastDiskScan(now)
	local cfgB = Fight.cfg or {}
	Fight.diskLast = Fight.diskLast or 0
	if now - Fight.diskLast < (cfgB.blastDiskScan or 0.20) then
		return Fight.diskList or {}
	end
	Fight.diskLast = now
	local list = Fight.diskList or {}
	for k in pairs(list) do
		list[k] = nil
	end
	local hrp = nil
	pcall(function() hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") end)
	if not hrp then
		Fight.diskList = list
		return list
	end
	local grab = cfgB.blastDiskGrab or 150
	local pat
	pcall(function() pat = string.lower(cfgB.blastDiskPattern or "disk") end)
	pat = pat or "disk"
	local function consider(inst)
		local ok, part = pcall(function() return inst:IsA("BasePart") end)
		if not (ok and part) then
			part = inst:FindFirstChildWhichIsA("BasePart")
		else
			part = inst
		end
		if not part or not part.Position then
			return
		end
		local d = (part.Position - hrp.Position).Magnitude
		if d > grab then
			return
		end
		local vel = part.AssemblyLinearVelocity or Vector3.zero
		local toward = vel.Magnitude > 1 and vel:Dot(hrp.Position - part.Position) > 0
		if toward or d < grab * 0.35 then
			table.insert(list, {p = part, d = d})
		end
	end
	pcall(function()
		for _, nm in ipairs(workspace:GetChildren()) do
			if string.find(string.lower(nm), pat) then
				consider(nm)
			end
		end
		local cam = workspace.CurrentCamera
		if cam then
			for _, d1 in ipairs(cam:GetChildren()) do
				if string.find(string.lower(d1.Name), pat) then
					consider(d1)
				end
				for _, d2 in ipairs(d1:GetChildren()) do
					if string.find(string.lower(d2.Name), pat) then
						consider(d2)
					end
				end
			end
		end
	end)
	table.sort(list, function(x, y)
		return x.d < y.d
	end)
	Fight.diskList = list
	return list
end
-- the point the next blast must fly to, priority order, LIVE at fire time (never a beat-old value)
function Fight.blastAimSource()
	local cfgB = Fight.cfg or {}
	local disks = Fight.blastDiskScan(os.clock())
	local e = disks[1]
	if e and e.p and e.p.Parent then
		return e.p.Position
	end
	if Fight.blastTarget and Fight.blastTarget.pos then
		return Fight.blastTarget.pos
	end
	local lk = Fight.lock
	if lk and lk.pos then
		return lk.pos
	end
	return nil
end
-- ===== BRAND-NEW AUTO BLAST (ported verbatim from the proven standalone UmbraXAB) ============
-- Self-contained on Fight.ab* (NO new chunk locals - file is near Luau's 200-local limit).
-- Bus detector names the attacker (key=NAMEcSeq), exact DestructoDisk targeting, fake lockOnTarget
-- + ORIGINAL KiBlastState.launch, dispatcher Q taps. The Auto Blast toggle is repointed here.
function Fight.abFindDisk()
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj.Name == "DestructoDisk" and obj:IsA("BasePart") then
			return obj
		end
		if obj:IsA("Model") or obj:IsA("Folder") then
			for _, c in ipairs(obj:GetChildren()) do
				if c.Name == "DestructoDisk" and c:IsA("BasePart") then
					return c
				end
			end
		end
	end
	return nil
end
-- inbound projectile to intercept: any PartStorage BasePart closing on us (DestructoDisk priority,
-- then enemy blast replicas). Our own outgoing blasts move AWAY (toward-gate excludes them); distant
-- debris (shards) is excluded by range. This is "shoot the projectiles themselves."
function Fight.abInboundShot()
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	local ps = workspace:FindFirstChild("PartStorage")
	if not ps then
		return nil
	end
	local now = os.clock()
	Fight.abShotPrev = Fight.abShotPrev or {}
	local hp = hrp.Position
	local best, bestScore
	local function consider(part)
		local okp, isPart = pcall(function()
			return part:IsA("BasePart")
		end)
		if not (okp and isPart) then
			return
		end
		local ok, pos = pcall(function()
			return part.Position
		end)
		if not (ok and pos) then
			return
		end
		local d = (pos - hp).Magnitude
		if d > 220 then
			return
		end
		local prev = Fight.abShotPrev[part]
		local toward = false
		if prev and now - prev.t > 0.02 and now - prev.t < 0.5 then
			local vel = (pos - prev.p) / (now - prev.t)
			if vel.Magnitude > 80 and vel:Dot(hp - pos) > 0 then
				toward = true
			end
		end
		Fight.abShotPrev[part] = {p = pos, t = now}
		local isDisk = part.Name == "DestructoDisk"
		if toward or isDisk then
			local score = (isDisk and -10000 or 0) + d
			if not bestScore or score < bestScore then
				best, bestScore = part, score
			end
		end
	end
	pcall(function()
		for _, c in ipairs(ps:GetChildren()) do
			consider(c)
			if c:IsA("Model") or c:IsA("Folder") then
				for _, cc in ipairs(c:GetChildren()) do
					consider(cc)
				end
			end
		end
	end)
	for p in pairs(Fight.abShotPrev) do
		if not p.Parent then
			Fight.abShotPrev[p] = nil
		end
	end
	return best
end
function Fight.abTarget()
	-- PRIORITY: intercept projectiles first (DestructoDisk, then inbound ki blasts). If nothing to
	-- intercept, still engage the attacker so the blaster never goes idle on a real threat.
	-- 1) DestructoDisk first (exact name, lives in PartStorage).
	local d = Fight.abFindDisk()
	if d then
		return d
	end
	-- 2) inbound ki blast tracked from the bus create -> aim its live (predicted) position.
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	local now = os.clock()
	Fight.abShots = Fight.abShots or {}
	local best, bestDist
	for i = #Fight.abShots, 1, -1 do
		local sh = Fight.abShots[i]
		local age = now - sh.t
		if age > 1.5 then
			table.remove(Fight.abShots, i)
		else
			local px = sh.pos + sh.vel * age
			local pd = (px - hrp.Position).Magnitude
			if pd <= 260 and (not bestDist or pd < bestDist) then
				bestDist, best = pd, px
			end
		end
	end
	if best then
		return { Position = best }
	end
	-- 3) no projectile to intercept -> engage the actual attacker (never go idle on a real threat).
	--    threatNow = the dodge's proven detection; abHot = bus-named caster.
	local th = Fight.threatNow and Fight.threatNow() or nil
	if th and th.pos then
		return { Position = th.pos }
	end
	Fight.abHot = Fight.abHot or {}
	for nm, at in pairs(Fight.abHot) do
		if now - at < 15 then
			local plr = Players:FindFirstChild(nm)
			local r = plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - hrp.Position).Magnitude <= 420 then
				return r
			end
		else
			Fight.abHot[nm] = nil
		end
	end
	return nil
end
function Fight.abInstall()
	if Fight.abInstalled then
		return true
	end
	local okK, KB = pcall(function()
		return require(game:GetService("ReplicatedStorage").Client.Input.PlayerInputHandler.CharacterSkills.KiBlastState)
	end)
	local real = (okK and type(KB) == "table") and rawget(KB, "launch") or nil
	if type(real) ~= "function" then
		return false
	end
	KB.launch = function(self, c, ...)
		local e = Fight.abTarget()
		if e and c then
			local prev = c.lockOnTarget
			c.lockOnTarget = {
				FindFirstChild = function()
					return nil
				end,
				Position = e.Position,
			}
			local okL = pcall(real, self, c, ...)
			c.lockOnTarget = prev
			if okL then
				return
			end
		end
		pcall(real, self, c, ...)
	end
	pcall(function()
		local bus = require(game:GetService("ReplicatedStorage").Modules.Library.EventBus)
		for _, m in ipairs({"On", "Connect", "Listen", "on", "connect", "Subscribe", "Once"}) do
			if type(bus[m]) == "function" then
				Fight.abHot = Fight.abHot or {}
				Fight.abCon = bus[m](bus, "PlayEffect", function(effectName, action, data)
					if not Fight.abOn then
						return
					end
					local hrp = getHRP()
					local cands = {}
					if type(data) == "table" then
						table.insert(cands, data)
						for _, v in pairs(data) do
							if type(v) == "table" and (v.key or v.velocity or v.position) then
								table.insert(cands, v)
							end
						end
					end
					if type(action) == "table" then
						table.insert(cands, action)
					end
					for _, d in ipairs(cands) do
						local key = d.key or d.Key
						local nm = type(key) == "string" and key:match("^(.-)c%d+$") or nil
						if nm and nm ~= LocalPlayer.Name and nm ~= LocalPlayer.DisplayName and hrp then
							local vel, pos = d.velocity or d.Velocity, d.position or d.Position
							local o, vl
							if typeof(pos) == "CFrame" then
								o = pos.Position
							elseif typeof(pos) == "Vector3" then
								o = pos
							end
							if typeof(vel) == "Vector3" then
								vl = vel
							elseif typeof(vel) == "CFrame" then
								vl = vel.LookVector
							end
							if o and vl then
								local toMe = hrp.Position - o
								if toMe.Magnitude <= 420 and vl.Magnitude > 10 and vl.Unit:Dot(toMe.Unit) >= 0.35 then
									Fight.abHot[nm] = os.clock()
									-- track this inbound ki blast to intercept it
									Fight.abShots = Fight.abShots or {}
									table.insert(Fight.abShots, {pos = o, vel = vl, t = os.clock()})
									while #Fight.abShots > 16 do
										table.remove(Fight.abShots, 1)
									end
								end
							end
						end
					end
				end)
				break
			end
		end
	end)
	Fight.abInstalled = true
	return true
end
function Fight.abStart()
	local f, s = Fight.dispatcher()
	local key = Fight.controlKey("KiBlast")
	if not f or key == nil then
		return false
	end
	Fight.abOn = true
	UMBRA_BLASTING = true
	Fight.abHot = Fight.abHot or {}
	Fight.abShots = {}
	Fight.abFn, Fight.abSelf, Fight.abKey = f, s, key
	Fight.abInstall()
	if Fight.abLoop then
		return true
	end
	Fight.abLoop = true
	Fight.abGen = (Fight.abGen or 0) + 1
	local myGen = Fight.abGen
	task.spawn(function()
		while Fight.abOn and Fight.abGen == myGen do
			local ok, err = pcall(function()
				local e = Fight.abTarget()
				if e then
					local fn, sl, kk = Fight.abFn, Fight.abSelf, Fight.abKey
					pcall(function()
						fn(sl, nil, false, {
							KeyCode = kk,
							IsMobile = true,
							UserInputState = Enum.UserInputState.Begin,
						})
					end)
					task.delay(0.06, function()
						pcall(function()
							fn(sl, nil, false, {
								KeyCode = kk,
								IsMobile = true,
								UserInputState = Enum.UserInputState.End,
							})
						end)
					end)
				end
			end)
			if not ok and os.clock() - (Fight.abErrAt or 0) > 3 then
				Fight.abErrAt = os.clock()
				print("[UmbraX] AB loop err: " .. tostring(err))
			end
			print("[AB] loop tick, abOn=" .. tostring(Fight.abOn) .. " gen=" .. tostring(Fight.abGen) .. "/" .. tostring(myGen))
			task.wait(0.15)
		end
		Fight.abLoop = false
		print("[AB] loop exited (abOn=" .. tostring(Fight.abOn) .. " gen=" .. tostring(Fight.abGen) .. " mine=" .. tostring(myGen) .. ")")
	end)
	return true
end
function Fight.abStop()
	Fight.abOn = false
	Fight.blastOn = false
	-- bump the generation so ANY running loop thread breaks on its next check even if abOn races
	Fight.abGen = (Fight.abGen or 0) + 1
	print("[AB] abStop called, abOn=" .. tostring(Fight.abOn) .. " blastOn=" .. tostring(Fight.blastOn) .. " gen=" .. tostring(Fight.abGen))
	-- clear the blasting guard only after the in-flight synthetic taps (Begin->End is 0.06s) have drained,
	-- so a stray End landing right after OFF can't pollute the tracker.
	task.delay(0.4, function()
		if not Fight.abOn then
			UMBRA_BLASTING = false
		end
	end)
	local fn, sl, kk = Fight.abFn, Fight.abSelf, Fight.abKey
	if fn and kk then
		pcall(function()
			fn(sl, nil, false, {
				KeyCode = kk,
				IsMobile = true,
				UserInputState = Enum.UserInputState.End,
			})
		end)
	end
	-- also release the old-engine key if it is still mid-press, so nothing keeps firing after OFF
	if Fight.blastWantEnd and Fight.blastFn and Fight.blastKey then
		pcall(function()
			Fight.blastFn(Fight.blastSelf, nil, false, {
				KeyCode = Fight.blastKey,
				IsMobile = true,
				UserInputState = Enum.UserInputState.End,
			})
		end)
		Fight.blastWantEnd = nil
	end
end
-- Ultra Instinct HELLZONE ESCAPE (port of UmbraXHellDodge). Event-driven, no learned timer.
-- v19.2 LATENCY FIX: the old loop POLLED all of PartStorage every frame with a pcall per child, which on
-- a busy/high-ping server blew the frame budget -> it only "saw" the cage after it had already landed
-- (dodging after the hit). Now the trigger is PartStorage.DescendantAdded (fires the exact frame the cage
-- spawns ON us, so reaction is instant and scan-independent), the loop only RE-PINS (a one-shot anchored
-- teleport gets reconciled back down by the server), and the "cage gone" check is a cheap cached scan run
-- every other frame - being a frame late to come DOWN is safe, being late to leave is what killed him.
Fight.hzCfg = { name = "BlastZoneAttack", trigR = 400, blink = 1200, maxHold = 4, cooldown = 0.5 }
-- v19.3: use the PROVEN mover, not a raw anchor. A bare Anchored+CFrame teleport never reached the
-- server, so it reconciled him straight back = "locked in place, one-tapped". slide() works because it
-- announces the destination via PosRelay.send BEFORE physics replicates. hzPin does the same: move to an
-- ABSOLUTE pos + zero velocity + double relay, so the server adopts the up-spot instead of dragging him
-- down. No Anchoring (anchoring is what froze him).
function Fight.hzPin(pos)
	local hrp = getHRP()
	if not hrp or not pos then
		return
	end
	pcall(function()
		hrp.CFrame = CFrame.new(pos)
		hrp.Position = pos
		hrp.AssemblyLinearVelocity = Vector3.zero
	end)
	PosRelay.send(pos)
	PosRelay.send(pos)
	Dodge.relayPos = pos
end
function Fight.hzNear(at, r)
	local ps = Fight.hzPS or workspace:FindFirstChild("PartStorage")
	Fight.hzPS = ps
	if not ps or not at then
		return 0
	end
	local n = 0
	-- one pcall for the whole sweep (not one per child) - cheap + still safe on a cleared folder
	pcall(function()
		for _, part in ipairs(ps:GetChildren()) do
			if part:IsA("BasePart") and part.Name:find(Fight.hzCfg.name, 1, true) then
				if (part.Position - at).Magnitude <= r then
					n = n + 1
				end
			end
		end
	end)
	return n
end
function Fight.hzStart()
	if Fight.hzLoop then
		return true
	end
	Fight.hzOn = true
	Fight.hzLoop = true
	Fight.hzSeen = false
	Fight.hzPS = workspace:FindFirstChild("PartStorage")
	-- instant, poll-free trigger: a cage part appearing on PartStorage = a Hellzone forming on us
	if Fight.hzPS then
		pcall(function()
			Fight.hzCon = Fight.hzPS.DescendantAdded:Connect(function(d)
				if not Fight.hzOn then
					return
				end
				pcall(function()
					if d:IsA("BasePart") and d.Name:find(Fight.hzCfg.name, 1, true) then
						local r = LocalPlayer and LocalPlayer.Character
							and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
						if r and (d.Position - r.Position).Magnitude <= Fight.hzCfg.trigR then
							Fight.hzSeen = true
						end
					end
				end)
			end)
		end)
	end
	task.spawn(function()
		local escaping = false
		local savedPos, upPos, phaseStart, lastDone = nil, nil, 0, 0
		local frames = 0
		while Fight.hzOn do
			local hrp = getHRP()
			local cfg = Fight.hzCfg
			if hrp and hrp.Parent then
				if not escaping then
					if os.clock() - lastDone >= cfg.cooldown
						and (Fight.hzSeen or Fight.hzNear(hrp.Position, cfg.trigR) >= 1) then
						Fight.hzSeen = false
						savedPos = hrp.Position
						upPos = savedPos + Vector3.new(0, cfg.blink, 0)
						Fight.hzPin(upPos)
						phaseStart = os.clock()
						escaping = true
					end
				else
					-- re-pin + relay every frame so the server keeps him above the cage until it blows
					Fight.hzPin(upPos)
					frames = frames + 1
					if frames % 2 == 0 then
						local held = os.clock() - phaseStart
						if Fight.hzNear(savedPos, cfg.trigR) == 0 or held >= cfg.maxHold then
							Fight.hzPin(savedPos)
							escaping = false
							lastDone = os.clock()
							frames = 0
						end
					end
				end
			end
			task.wait(0)
		end
		if escaping and savedPos then
			Fight.hzPin(savedPos)
		end
		Fight.hzLoop = false
	end)
	return true
end
function Fight.hzStop()
	Fight.hzOn = false
	if Fight.hzCon then
		pcall(function()
			Fight.hzCon:Disconnect()
		end)
		Fight.hzCon = nil
	end
	Fight.hzSeen = false
end
function Fight.installBlastAim()
	if Fight.blastAimOK then
		return true
	end
	local okK, KB = pcall(function() return require(game:GetService("ReplicatedStorage").Client.Input.PlayerInputHandler.CharacterSkills.KiBlastState) end)
	if not (okK and type(KB) == "table") then
		Fight.blastAimNote = "KiBlastState not reachable"
		return false
	end
	local real = rawget(KB, "launch")
	if type(real) ~= "function" then
		Fight.blastAimNote = "launch hidden (minvars)"
		return false
	end
	KB.launch = function(self, c, ...)
		local pos = Fight.blastAimSource()
		if pos and c then
			local prev = c.lockOnTarget
			c.lockOnTarget = {
				FindFirstChild = function(_, _n, _o)
					return nil
				end,
				Position = pos,
			}
			local okL, errL = pcall(real, self, c, ...)
			c.lockOnTarget = prev
			if okL then
				Fight.blastAimHits = (Fight.blastAimHits or 0) + 1
				Fight.blastAimNote = "aimed live x" .. tostring(Fight.blastAimHits)
				return
			end
			-- NEVER stay silent: one aimed failure -> log it + one normal retry, so blasts keep flowing
			if (Fight.blastAimErrs or 0) < 3 then
				Fight.blastAimErrs = (Fight.blastAimErrs or 0) + 1
				Fight.blastAimNote = "aim err: " .. tostring(errL)
				print("[UmbraX] BLAST AIM ERROR: " .. tostring(errL))
			end
			pcall(real, self, c, ...)
			return
		end
		pcall(real, self, c, ...)
	end
	Fight.blastAimOK = true
	Fight.blastAimNote = "patch installed"
	return true
end
function Fight.startBlastLoop()
	if Fight.blastLoop then
		return
	end
	Fight.blastLoop = true
	task.spawn(function()
		while Fight.blastOn do
			local ok, err = pcall(Fight.blastBeat, os.clock())
			if not ok and (Fight.blastLoopErrAt or 0) + 3 < os.clock() then
				Fight.blastLoopErrAt = os.clock()
				print("[UmbraX] BLAST LOOP ERROR: " .. tostring(err))
			end
			task.wait(0.05)
		end
		Fight.blastLoop = false
	end)
end
function Fight.blastBeat(now)
	local cfgB = Fight.cfg or {}
	if not Fight.blastOn then
		return
	end
	-- coexist with Auto Charge: while a charge is being held, no blast presses. It resumes on the next
	-- beat after the charge stops, because nothing here is a loop that can get lost.
	if Fight.rechargeOn and Fight.ac.st == "hold" then
		if Fight.blastWantEnd and Fight.blastFn then
			Fight.blastWantEnd = nil
			pcall(function()
				Fight.blastFn(Fight.blastSelf, nil, false, {
					KeyCode = Fight.blastKey,
					IsMobile = true,
					UserInputState = Enum.UserInputState.End,
				})
			end)
		end
		if now >= (Fight.blastNextShow or 0) then
			Fight.blastNextShow = now + 1
			if Fight.blastLabel and Fight.blastLabel.Parent then
				Fight.blastLabel.Text = string.format("paused - charging - %d sent - t%d",
					Fight.blastSent or 0, Fight.blastTickN or 0)
			end
		end
		return
	end
	if not Fight.blastFn then
		Fight.blastStart()
		return
	end
	local f, s, key = Fight.blastFn, Fight.blastSelf, Fight.blastKey
	if Fight.blastWantEnd and now >= Fight.blastWantEnd then
		Fight.blastWantEnd = nil
		pcall(function()
			f(s, nil, false, {
				KeyCode = key,
				IsMobile = true,
				UserInputState = Enum.UserInputState.End,
			})
		end)
	end
	-- Gate kept from the lock era: blast only fights while Ultra Instinct is on, so it never shoots
	-- while naked. v18.98 FIX: the old check read Dodge.enabled, which is false until arm() runs - a
	-- restored/armed-intent dodge (avoidEnabled) silently self-stopped the whole feature. Both count.
	if (cfgB.blastLockOnlyUI ~= false) and not (Dodge.enabled or Dodge.avoidEnabled) and cfgB.blastFireAlways ~= true then
		Fight.blastNote = "needs ultra instinct on"
		return
	end
	-- v18.97: NO LOCK-ON ANYMORE. The proven aim channel is the KiBlastState.launch patch: the game
	-- sends its own packet, our patch swaps in a live coordinate at fire time. Camera and X key are
	-- never touched. Fire while a threat exists or while incoming disks are tracked.
	local th = nil
	if cfgB.blastSmart ~= false then
		th = Fight.threatNow()
	end
	-- v18.98 fallback: nothing "threatening" yet but a live player stands in range -> blast HIM. This is
	-- the test case (a training partner shooting at you): threatNow only names ACTIVE casters.
	if not th and cfgB.blastSmart ~= false and (cfgB.blastHostileRange or 175) > 0 then
		local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local bd = cfgB.blastHostileRange or 175
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					local ch = plr.Character
					local hum = ch and ch:FindFirstChildOfClass("Humanoid")
					local r = ch and ch:FindFirstChild("HumanoidRootPart")
					if r and hum and hum.Health > 0 then
						local d = (r.Position - hrp.Position).Magnitude
						if d < bd then
							bd = d
							th = {name = plr.Name, pos = r.Position, d = d, why = "hostile"}
						end
					end
				end
			end
		end
	end
	Fight.blastTarget = th
	if not Fight.blastAimOK then
		pcall(Fight.installBlastAim)
	end
	local disks = Fight.blastDiskScan(now)
	if th == nil and #disks == 0 and cfgB.blastFireAlways ~= true and cfgB.blastSmart ~= false then
		Fight.blastTickN = (Fight.blastTickN or 0) + 1
		if now >= (Fight.blastNextShow or 0) then
			Fight.blastNextShow = now + 1
			if Fight.blastLabel and Fight.blastLabel.Parent then
				Fight.blastLabel.Text = string.format("no fight - %d fired - t%d",
					Fight.blastSent or 0, Fight.blastTickN)
			end
		end
		return
	end
	if now - (Fight.blastLastFire or 0) < (cfgB.blastEvery or 0.08) then
		return
	end
	Fight.blastTickN = (Fight.blastTickN or 0) + 1
	local ok = pcall(function()
		f(s, nil, false, {
			KeyCode = key,
			IsMobile = true,
			UserInputState = Enum.UserInputState.Begin,
		})
	end)
	if ok then
		Fight.blastSent = (Fight.blastSent or 0) + 1
		Fight.blastGap = now - (Fight.blastPrevFire or now)
		Fight.blastPrevFire = now
		Fight.blastLastFire = now
		Fight.blastWantEnd = now + (cfgB.actHold or 0.04)
	else
		Fight.blastFn = nil
		Fight.blastNote = "dispatcher lost"
	end
	if now >= (Fight.blastNextShow or 0) then
		local hp = th and Fight.targetHP(th.name) or nil
		local who
		if th then
			who = string.format("%s %.0f st %s%s", th.name, th.d, th.why,
				hp and string.format(" hp%.0f", hp) or "")
		elseif Fight.lock then
			who = "locked " .. Fight.lock.name
		elseif Fight.diskList and Fight.diskList[1] and Fight.diskList[1].p and Fight.diskList[1].p.Parent then
			who = "disk " .. string.format("%.0f st", Fight.diskList[1].d)
		else
			who = "free " .. tostring(Fight.blastAimNote or "?")
		end
		Fight.blastShow = string.format("%s - %d fired - every %.2fs - t%d",
			who, Fight.blastSent or 0, Fight.blastGap or 0, Fight.blastTickN)
		Fight.blastNote = Fight.blastShow
		if Fight.blastLabel and Fight.blastLabel.Parent then
			Fight.blastLabel.Text = Fight.blastShow
		end
		Fight.blastNextShow = now + 1
	end
end

	-- AUTO CHARGE row: ON means the bar is held at the ceiling, not rescued at empty
	local chargeRow = rowBase(4)
	tabs.tag(chargeRow, "farm")
	new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 13),
		Position = UDim2.new(0, 10, 0, 6),
		BackgroundTransparency = 1,
		Font = FONT_MED,
		Text = "Auto Charge",
		TextSize = 13,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, chargeRow)
	local chargeSub = new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 10),
		Position = UDim2.new(0, 10, 0, 19),
		BackgroundTransparency = 1,
		Font = FONT,
		Text = "Keeps your energy near full.",
		TextSize = 10,
		TextColor3 = T.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, chargeRow)
	pcall(function()
		chargeSub.TextTruncate = Enum.TextTruncate.AtEnd
	end)
	Fight.uiLabel = nil  -- no live energy readout in the panel (energy stays in the Diagnostic log)
	addRowIcon(chargeRow, "orb")
	local chargeTrack = new("Frame", {
		Size = UDim2.fromOffset(38, 20),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = T.track,
		BorderSizePixel = 0,
	}, chargeRow)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, chargeTrack)
	local chargeStroke = new("UIStroke", { Color = T.ghost, Thickness = 1, Transparency = 0.4 }, chargeTrack)
	local chargeKnob = new("Frame", {
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(0, 3, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = T.text,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, chargeTrack)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, chargeKnob)
	-- The knob used to be BUILT at the off position while the flag started true, so the first tap
	-- moved nothing he could see and he had to tap twice to get "on". One painter, used at build and
	-- on every click, so the drawing can never disagree with the flag.
	local function paintChargeSwitch(on)
		chargeKnob.Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		chargeKnob.BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or T.text
		chargeTrack.BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or T.track
		chargeStroke.Transparency = on and 0.9 or 0.4
		chargeStroke.Color = on and T.white or T.ghost
		chargeSub.TextColor3 = on and T.text or T.sub
	end
	paintChargeSwitch(Fight.rechargeOn and true or false)
	UMBRA_SYNC[#UMBRA_SYNC + 1] = function()
		paintChargeSwitch(Fight.rechargeOn and true or false)
	end

	local chargeClick = new("TextButton", {
		Size = UDim2.fromOffset(54, 30),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 3,
	}, chargeRow)
	chargeClick.MouseEnter:Connect(function()
		tw(chargeRow, 0.2, { BackgroundColor3 = T.panelHi })
	end)
	chargeClick.MouseLeave:Connect(function()
		tw(chargeRow, 0.2, { BackgroundColor3 = T.panel })
	end)
	onTap(chargeClick, function()
		local on = not (Fight.rechargeOn and true or false)
		-- paint FIRST so the knob always answers the tap, before the worker call
		tw(chargeKnob, 0.16, {
			Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or T.text,
		})
		tw(chargeTrack, 0.16, { BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or T.track })
		tw(chargeStroke, 0.16, { Transparency = on and 0.9 or 0.4, Color = on and T.white or T.ghost })
		chargeSub.TextColor3 = on and T.text or T.sub
		-- state + worker + resume marker + queued payload + settings all flip in one place
		pcall(Fight.setAutoCharge, on)
		pcall(Fight.paint)
	end)

		-- AUTO BLAST row: taps the game's own KiBlast button when an enemy is close
	local blastRow = rowBase(5)
	tabs.tag(blastRow, "combat")
	new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 13),
		Position = UDim2.new(0, 10, 0, 6),
		BackgroundTransparency = 1,
		Font = FONT_MED,
		Text = "Auto Blast",
		TextSize = 13,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, blastRow)
	local blastSub = new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 10),
		Position = UDim2.new(0, 10, 0, 19),
		BackgroundTransparency = 1,
		Font = FONT,
		Text = "Fights whoever attacks you.",
		TextSize = 10,
		TextColor3 = T.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, blastRow)
	pcall(function()
		blastSub.TextTruncate = Enum.TextTruncate.AtEnd
	end)
	Fight.blastLabel = nil  -- no live fire-count/ticker in the panel
	addRowIcon(blastRow, "bolt")
	local blastTrack = new("Frame", {
		Size = UDim2.fromOffset(38, 20),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = T.track,
		BorderSizePixel = 0,
	}, blastRow)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, blastTrack)
	local blastStroke = new("UIStroke", { Color = T.ghost, Thickness = 1, Transparency = 0.4 }, blastTrack)
	local blastKnob = new("Frame", {
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(0, 3, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = T.text,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, blastTrack)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, blastKnob)
	local function paintBlastSwitch(on)
		tw(blastKnob, 0.16, {
			Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or T.text,
		})
		tw(blastTrack, 0.16, { BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or T.track })
		tw(blastStroke, 0.16, { Transparency = on and 0.9 or 0.4, Color = on and T.white or T.ghost })
		tw(blastSub, 0.16, { TextColor3 = on and T.text or T.sub })
	end
	paintBlastSwitch(Fight.blastOn and true or false)
	UMBRA_SYNC[#UMBRA_SYNC + 1] = function()
		paintBlastSwitch(Fight.blastOn and true or false)
	end
	local blastClick = new("TextButton", {
		Size = UDim2.fromOffset(54, 30),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 3,
	}, blastRow)
	blastClick.MouseEnter:Connect(function()
		tw(blastRow, 0.2, { BackgroundColor3 = T.panelHi })
	end)
	blastClick.MouseLeave:Connect(function()
		tw(blastRow, 0.2, { BackgroundColor3 = T.panel })
	end)
	-- Auto Blast uses the EXACT same tap logic as every other toggle: onTap flips the state, paints the
	-- switch AND starts/stops the feature in ONE call, so the visual can never lead the internal state.
	-- (The old press-paint painted on a timer but committed on release - a dropped InputEnded left it "off"
	-- on screen while blasting kept running = "visually off, internally on".) The switch-sized hitbox
	-- (v20.4) already keeps scrolls off the row, and UMBRA_BLASTING keeps the veto from eating the tap.
	onTap(blastClick, function()
		local want = not (Fight.blastOn and true or false)
		Fight.blastOn = want
		paintBlastSwitch(want)
		if blastSub.Parent then
			blastSub.Text = want and "aimed blasts, no lock-on needed" or "Off"
		end
		if want then
			Fight.blastTickN = 0
			Fight.blastNote = Fight.abStart() and "armed" or "no dispatcher here"
		else
			Fight.abStop()
			Fight.blastOn = false
		end
		pcall(UmbraSave)
	end)
	-- TRAINING section label removed (the Farm tab is the section now)

	-- generic switch-row builder for the new training toggles
	local function addSwitchRow(order, title, subText, getOn, onToggle, iconName, tab)
		local row = rowBase(order)
		if tab then
			tabs.tag(row, tab)
		end
		new("TextLabel", {
			Size = UDim2.new(1, -60, 0, 13),
			Position = UDim2.new(0, 10, 0, 6),
			BackgroundTransparency = 1,
			Font = FONT_MED,
			Text = title,
			TextSize = 13,
			TextColor3 = T.text,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local sub = new("TextLabel", {
			Size = UDim2.new(1, -60, 0, 10),
			Position = UDim2.new(0, 10, 0, 19),
			BackgroundTransparency = 1,
			Font = FONT,
			Text = subText,
			TextSize = 10,
			TextColor3 = T.sub,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		pcall(function()
			sub.TextTruncate = Enum.TextTruncate.AtEnd
		end)
		if iconName then
			addRowIcon(row, iconName)
		end
		local track = new("Frame", {
			Size = UDim2.fromOffset(38, 20),
			Position = UDim2.new(1, -12, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundColor3 = T.track,
			BorderSizePixel = 0,
		}, row)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, track)
		local stroke = new("UIStroke", { Color = T.ghost, Thickness = 1, Transparency = 0.4 }, track)
		local knob = new("Frame", {
			Size = UDim2.fromOffset(14, 14),
			Position = UDim2.new(0, 3, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = T.text,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, track)
		new("UICorner", { CornerRadius = UDim.new(0, 7) }, knob)
		local function paint(on)
			-- same animation as the Ultra instinct toggle (tw, not a snap)
			tw(knob, 0.16, {
				Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
				BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or T.text,
			})
			tw(track, 0.16, { BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or T.track })
			tw(stroke, 0.16, { Transparency = on and 0.9 or 0.4, Color = on and T.white or T.ghost })
			tw(sub, 0.16, { TextColor3 = on and T.text or T.sub })
		end
		paint(getOn() and true or false)
		UMBRA_SYNC[#UMBRA_SYNC + 1] = function()
			paint(getOn() and true or false)
		end
		local click = new("TextButton", {
			Size = UDim2.fromOffset(54, 30),
			Position = UDim2.new(1, -12, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 3,
		}, row)
		click.MouseEnter:Connect(function()
			tw(row, 0.2, { BackgroundColor3 = T.panelHi })
		end)
		click.MouseLeave:Connect(function()
			tw(row, 0.2, { BackgroundColor3 = T.panel })
		end)
		-- SAME handler style as the Ultra instinct toggle: plain onTap (which internally does the
		-- press/release/drag-veto), flip + animated paint + save on the commit. No press-preview, no
		-- painted/intent/InputChanged juggling - that juggling is what twitched.
		onTap(click, function()
			local want = not (getOn() and true or false)
			-- paint FIRST so the knob always answers the tap instantly, before any feature work (a worker
			-- start/stop or a world-hop reload can otherwise lag or override the visual)
			paint(want)
			pcall(onToggle, want)
			pcall(UmbraSave)
		end)
		return sub
	end

	local autoTrainSub = addSwitchRow(7, "Auto Train", "trains to cap, hops worlds", function()
		return Fight.autoTrainOn
	end, function(on)
		Fight.setAutoTrain(on)
	end, "bolt", "farm")
	Fight.autoTrainSub = autoTrainSub

	addSwitchRow(8, "Auto Zenkai", "presses ZENKAI when all stats maxed", function()
		return Fight.autoZenkaiOn
	end, function(on)
		Fight.setAutoZenkai(on)
	end, "aura", "farm")

	local partySpamSub = addSwitchRow(9, "Party Spam", "keeps inviting everyone to your party (private servers)", function()
		return Fight.partySpamOn
	end, function(on)
		Fight.setAutoPartySpam(on)
	end, "party", "troll")
	Fight.partySpamSub = partySpamSub

	addSwitchRow(10, "Best Form", "auto-train transforms to your best training mode first", function()
		return Fight.trainFormOn
	end, function(on)
		Fight.trainFormOn = on and true or false
		Fight.atFormAt = nil
	end, "orb", "farm")

	-- input actions through the proven dispatcher (tap and hold variants)
	local function dispFire(key, state)
		local f, s2 = Fight.dispatcher()
		if not f or not key then
			return false
		end
		return pcall(function()
			f(s2, nil, false, {
				KeyCode = key,
				IsMobile = true,
				UserInputState = state,
			})
		end)
	end
	function Fight.tapKey(key, gap)
		if not dispFire(key, Enum.UserInputState.Begin) then
			return false
		end
		task.delay(gap or 0.06, function()
			dispFire(key, Enum.UserInputState.End)
		end)
		return true
	end
	function Fight.holdKey(key, secs)
		if not dispFire(key, Enum.UserInputState.Begin) then
			return false
		end
		task.delay(secs or 1.2, function()
			dispFire(key, Enum.UserInputState.End)
		end)
		return true
	end

	local function addActionRow(order, title, subText, onActivate, pillText)
		local row = rowBase(order)
		new("TextLabel", {
			Size = UDim2.new(1, -60, 0, 13),
			Position = UDim2.new(0, 10, 0, 6),
			BackgroundTransparency = 1,
			Font = FONT_MED,
			Text = title,
			TextSize = 13,
			TextColor3 = T.text,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local sub = new("TextLabel", {
			Size = UDim2.new(1, -60, 0, 10),
			Position = UDim2.new(0, 10, 0, 19),
			BackgroundTransparency = 1,
			Font = FONT,
			Text = subText,
			TextSize = 10,
			TextColor3 = T.sub,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		pcall(function() sub.TextTruncate = Enum.TextTruncate.AtEnd end)
		local pill = new("Frame", {
			Size = UDim2.fromOffset(46, 20),
			Position = UDim2.new(1, -12, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundColor3 = T.track,
			BorderSizePixel = 0,
		}, row)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, pill)
		new("UIStroke", { Color = T.ghost, Thickness = 1, Transparency = 0.4 }, pill)
		new("TextLabel", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			Font = FONT_BOLD,
			Text = pillText,
			TextSize = 9,
			TextColor3 = T.sub,
		}, pill)
		local click = new("TextButton", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 2,
		}, row)
		click.MouseEnter:Connect(function() tw(row, 0.2, { BackgroundColor3 = T.panelHi }) end)
		click.MouseLeave:Connect(function() tw(row, 0.2, { BackgroundColor3 = T.panel }) end)
		click.MouseButton1Down:Connect(function()
			pcall(onActivate)
		end)
		return row
	end

	-- transform/technique action rows removed by owner request (not needed now; re-add later from the
	-- dispatcher helpers Fight.tapKey / Fight.holdKey, which remain).

	-- 1x1 off-screen tap target for the anti-AFK keep-alive (touchinterest needs a real GuiObject)
	Fight._afkTap = new("TextButton", {
		Size = UDim2.new(0, 1, 0, 1),
		Position = UDim2.new(0, -5, 0, -5),
		BackgroundTransparency = 1,
		Text = "",
		Active = false,
		ZIndex = 0,
	}, gui)

	-- footer removed (version lives in the title bar only)

	api = {
		version = "v20.49",
	blastTick = function() return Fight.blastTickN or 0 end,
		destroy = function(o)
			Fight.blastToken = (Fight.blastToken or 0) + 1
			pcall(Fight.stopBlast)
			pcall(Fight.abStop)
			if Fight.abCon then
				pcall(function()
					Fight.abCon:Disconnect()
				end)
				Fight.abCon = nil
			end
			Fight.abOn = false
			UMBRA_BLASTING = false
			pcall(Fight.hzStop)
			pcall(Fight.stopSmash)
			pcall(Fight.stopTrainKi)
			pcall(Fight.stopCombat)
			-- full auto-train stop: flag off, held key released, sub target cleared
			pcall(Fight.stopAutoTrain)
			Fight.autoTrainOn = false
			Fight.autoZenkaiOn = false
			Fight.trainFormOn = false
			Fight.afkKeepAlive = false
			Fight.partySpamOn = false
			Fight.rechargeOn = false
			-- bump the token so the charge worker coroutine exits instead of idling on forever
			Fight.acToken = (Fight.acToken or 0) + 1
			-- always drop the old teleport-rearm connection so a re-exec can't leave a stale one double-queuing
			pcall(function()
				if UMBRA_REJOIN_CONN then
					UMBRA_REJOIN_CONN:Disconnect()
					UMBRA_REJOIN_CONN = nil
				end
			end)
			-- AUTOLOAD OFF belongs ONLY to a genuine close. A re-exec runs destroy() with no opts (purgePrevious);
			-- if it stamped __umbraClosedAt + queued a cancel payload here, the NEXT hop's loader would see
			-- "close >= boot" and print "hop after close skipped" WITHOUT the user ever closing -> GUI stops
			-- autoloading. So re-arms, marker clears and UmbraQueueClose are all gated on o.closed.
			if o and o.closed then
				KeepInfYield = false
				pcall(UmbraClearResume)
				pcall(UmbraClearResume, UMBRA_RESUME_CHARGE)
				pcall(UmbraClearResume, UMBRA_RESUME_ZENKAI)
				pcall(UmbraQueueClose)
			end
			pcall(function()
				Fight.stopCharge("destroyed")
			end)
			pcall(function()
				Fight.beatConn:Disconnect()
			end)
			Fight.uiLabel = nil
			pcall(function()
				Dodge.disarm()
			end)
			-- CLOSED BY THE X: persist every automation OFF (dodge included, so this save runs after
			-- disarm). A reload that slips through (e.g. a hop already in flight when he closed) then
			-- restores OFF settings instead of resuming anything. Re-execs (purgePrevious -> destroy()
			-- with no opts) skip this, so their saved toggles survive for the new instance.
			if o and o.closed then
				Fight.blastOn = false
				Dodge.avoidEnabled = false
				pcall(UmbraSave)
			end
			pcall(function()
				if Dodge.stepConn then
					Dodge.stepConn:Disconnect()
					Dodge.stepConn = nil
				end
			end)
			pcall(function()
				Diag.unhookRemotes()
			end)
			pcall(function()
				if Fight.tapHooked then
					hookmetamethod(game, "__namecall", Fight.tapOld)
					Fight.tapHooked = nil
				end
			end)
			local diagGui = Diag.gui
			pcall(function()
				Diag.teardown()
			end)
			if diagGui then
				pcall(function()
					diagGui:Destroy()
				end)
			end
			pcall(function()
				mainWin.gui:Destroy()
			end)
		end,
		diag = Diag,
		dodgeCfg = DODGE,
		dodge = Dodge,
		fight = Fight,
		window = win,
		toggle = toggleState,
	}
	-- if Auto Train was restored/resumed ON, start its dedicated worker now (the functions exist here)
	if Fight.autoTrainOn then
		pcall(Fight.startAutoTrainLoop)
		-- worker is running => this boot confirmed the resume => delete the transient marker so no
		-- stray file is left behind. The next hop re-creates it only when actually needed.
		if Fight.autoTrainLoop then
			UmbraClearResume()
		end
	end
	-- if Auto Charge was restored/resumed ON, start its machine from THIS (full-identity) thread now,
	-- then clear the transient marker the same way Auto Train does once the worker is confirmed up
	if Fight.rechargeOn then
		pcall(Fight.acStart)
		if Fight.acToken ~= nil then
			UmbraClearResume(UMBRA_RESUME_CHARGE)
		end
	end
	-- AUTO ZENKAI: start the spawned worker from THIS (full-identity) thread and clear its marker the
	-- same way, so a hop that restored the flag actually runs the presses on the new server
	if Fight.autoZenkaiOn then
		pcall(Fight.setAutoZenkai, true)
		if Fight.zenkaiLoop then
			UmbraClearResume(UMBRA_RESUME_ZENKAI)
		end
	end
	-- same contract for the beat-driven toggles: their flags are already restored by UmbraLoad and
	-- the heartbeat beat acts on them; blast just needs its keys re-armed, party spam its loop
	if Fight.blastOn then
		pcall(Fight.abStart)
	end
	if Fight.partySpamOn then
		pcall(Fight.setAutoPartySpam, true)
	end
	-- Ultra instinct (dodge): the build-time arm can run before the world is ready, so re-arm here at
	-- full identity once everything is up. Guarded so it never double-arms if the inline arm already won.
	if Dodge.wantOn and not Dodge.enabled then
		pcall(Dodge.arm)
	end
	-- anti-AFK: always on while the tool runs, no control - keeps the game's idle clock from ever
	-- reaching the 900s AfkTeleportRequest that would hop us out of training
	pcall(Fight.startAfkKeepAlive)
	-- SETTINGS tab: a theme picker dropdown (5 coordinated presets). Lives in the scroll for layout, but the
	-- open menu is parented to the WINDOW so the ScrollingFrame's ClipsDescendants never cuts it off.
	local settingsRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = T.panel,
		BorderSizePixel = 0,
		LayoutOrder = 20,
	}, list, "panel")
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, settingsRow)
	new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, settingsRow, "stroke")
	tabs.tag(settingsRow, "settings")
	new("TextLabel", {
		Size = UDim2.new(1, -170, 0, 13),
		Position = UDim2.new(0, 12, 0, 13),
		BackgroundTransparency = 1,
		Font = FONT_MED,
		Text = "Theme",
		TextSize = 13,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, settingsRow)
	local themeBtn = new("TextButton", {
		Size = UDim2.new(0, 150, 0, 30),
		Position = UDim2.new(1, -8, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = T.button,
		BorderSizePixel = 0,
		Text = "",
		Font = FONT_MED,
		TextSize = 13,
		TextColor3 = T.text,
		AutoButtonColor = false,
		ZIndex = 3,
	}, settingsRow, "button")
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, themeBtn)
	new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.25 }, themeBtn, "stroke")
	hover(themeBtn, { BackgroundColor3 = T.panelHi }, { BackgroundColor3 = T.button })
	-- dropdown: compact, X-CENTRED over the body, opens BELOW the opener (never covers it), and SCROLLS.
	-- Reveals top-to-bottom (height tweens 0 -> MENU_H) and closes the reverse. Each row shows its accent
	-- swatch; the current preset gets an accent border + dot and a tinted fill.
	local themeOpen = false
	local MENU_W = 268
	local ROW_H = 34
	local MENU_H = 8 + 3 * ROW_H + 2 * 6 + 8 + 16
	local function refreshThemeBtn()
		themeBtn.Text = UMBRA_THEME.nameOf(UMBRA_THEME.current) .. (themeOpen and "    ^" or "    v")
	end
	refreshThemeBtn()
	local themeMenu = nil
	local function closeThemeMenu()
		if not themeMenu then
			return
		end
		local m = themeMenu
		themeMenu = nil
		themeOpen = false
		refreshThemeBtn()
		pcall(function()
			tw(m, 0.14, { Size = UDim2.fromOffset(MENU_W, 0), BackgroundTransparency = 1 })
		end)
		task.delay(0.15, function()
			pcall(function()
				m:Destroy()
			end)
		end)
	end
	local function openThemeMenu()
		if themeMenu then
			closeThemeMenu()
			return
		end
		themeOpen = true
		refreshThemeBtn()
		local m = new("ScrollingFrame", {
			Size = UDim2.fromOffset(MENU_W, 0),
			Position = UDim2.new(0.5, 49, 0, 100),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = T.chrome,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			ClipsDescendants = true,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = T.ghost,
			ScrollBarImageTransparency = 0.3,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ZIndex = 60,
		}, win.win)
		themeMenu = m
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, m)
		local ms = new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 1 }, m)
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, m)
		new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, m)
		for i, th in ipairs(UMBRA_THEME.themes) do
			local cur = (i == UMBRA_THEME.current)
			local acc = th.c[9]
			local item = new("TextButton", {
				Size = UDim2.new(1, 0, 0, ROW_H),
				BackgroundColor3 = cur and Color3.fromRGB(th.c[6][1], th.c[6][2], th.c[6][3]) or T.button,
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = i,
				ZIndex = 61,
			}, m)
			new("UICorner", { CornerRadius = UDim.new(0, 8) }, item)
			new("UIStroke", { Color = Color3.fromRGB(acc[1], acc[2], acc[3]), Thickness = cur and 2 or 1, Transparency = cur and 0.05 or 0.6 }, item)
			new("Frame", {
				Size = UDim2.fromOffset(20, 20),
				Position = UDim2.new(0, 12, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.fromRGB(acc[1], acc[2], acc[3]),
				BorderSizePixel = 0,
				ZIndex = 62,
			}, item)
			new("TextLabel", {
				Size = UDim2.new(1, -84, 1, 0),
				Position = UDim2.new(0, 40, 0, 0),
				BackgroundTransparency = 1,
				Font = FONT_MED,
				Text = th.name,
				TextSize = 13,
				TextColor3 = T.text,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 62,
			}, item)
			if cur then
				local onTag = new("TextLabel", {
					Size = UDim2.fromOffset(34, 18),
					Position = UDim2.new(1, -46, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = Color3.fromRGB(acc[1], acc[2], acc[3]),
					BorderSizePixel = 0,
					Font = FONT_BOLD,
					Text = "ON",
					TextSize = 11,
					TextColor3 = T.text,
					ZIndex = 62,
				}, item)
				new("UICorner", { CornerRadius = UDim.new(0, 5) }, onTag)
			end
			hover(item, { BackgroundColor3 = Color3.fromRGB(th.c[5][1], th.c[5][2], th.c[5][3]) }, { BackgroundColor3 = cur and Color3.fromRGB(th.c[6][1], th.c[6][2], th.c[6][3]) or T.button })
			onTap(item, function()
				UMBRA_THEME.set(i)
				closeThemeMenu()
			end, nil, true)
		end
		task.defer(function()
			pcall(function()
				tw(m, 0.2, { Size = UDim2.fromOffset(MENU_W, MENU_H), BackgroundTransparency = 0 })
				tw(ms, 0.2, { Transparency = 0.12 })
			end)
		end)
	end
	onTap(themeBtn, openThemeMenu, nil, true)
	UMBRA_THEME.closeMenu = closeThemeMenu
	-- FINAL SWITCH SYNC: after UmbraLoad + marker/genv resume + all worker re-arms, repaint EVERY toggle
	-- from its now-authoritative flag, so the panel can never show a stale OFF after a hop reload.
	for _, fn in ipairs(UMBRA_SYNC) do
		pcall(fn)
	end
	-- start on the Combat tab (instant: visibility only, so it doesn't fight the entrance fade)
	pcall(function()
		tabs.show("combat", true)
	end)
	-- apply the saved theme preset (base colors are what the panel was built with, so this repaints them)
	if Fight.themeIdx and Fight.themeIdx > 1 then
		pcall(function()
			UMBRA_THEME.set(Fight.themeIdx)
			refreshThemeBtn()
		end)
	end
	genv.UmbraX = api
	genv.UltraInstinct = nil

	-- WINDOW DEDUPE: a teleport re-join can run this whole chunk a second time before either pass
	-- reaches purgePrevious, so two "UmbraX" panels survive. Tag ours with a boot sequence, keep only the
	-- newest, destroy the rest - once now and on a light timer, so a late mounter is cleaned too. The loop
	-- self-terminates the moment a newer instance bumps genv.__umbraSeq, so no dedupe loop survives a re-exec.
	genv.__umbraSeq = (genv.__umbraSeq or 0) + 1
	local MY_UMBRA_SEQ = genv.__umbraSeq
	pcall(function()
		if mainWin and mainWin.gui then
			mainWin.gui:SetAttribute("UmbraSeq", MY_UMBRA_SEQ)
		end
	end)
	local function umbraHosts()
		local hosts = {}
		pcall(function()
			local h = type(gethui) == "function" and gethui()
			if h then
				hosts[#hosts + 1] = h
			end
		end)
		if LocalPlayer then
			pcall(function()
				local pg = LocalPlayer:FindFirstChild("PlayerGui")
				if pg then
					hosts[#hosts + 1] = pg
				end
			end)
		end
		hosts[#hosts + 1] = CoreGui
		return hosts
	end
	local function purgeExtraWindows()
		local best, bestSeq, others = nil, -1, {}
		for _, c in ipairs(umbraHosts()) do
			pcall(function()
				for _, ch in ipairs(c:GetChildren()) do
					if ch:IsA("ScreenGui") and ch.Name == "UmbraX" then
						local s = ch:GetAttribute("UmbraSeq") or 0
						if s > bestSeq then
							if best then
								others[#others + 1] = best
							end
							best, bestSeq = ch, s
						else
							others[#others + 1] = ch
						end
					end
				end
			end)
		end
		for _, o in ipairs(others) do
			pcall(function()
				o:Destroy()
			end)
		end
	end
	pcall(purgeExtraWindows)
	task.spawn(function()
		while genv.__umbraSeq == MY_UMBRA_SEQ do
			task.wait(2)
			if genv.__umbraSeq ~= MY_UMBRA_SEQ then
				break
			end
			pcall(purgeExtraWindows)
		end
	end)
end)
-- release the burst claim whether the build succeeded or threw, so a later genuine re-exec can take over.
genv.__umbraBuilding = false

showBuildError = function(text)
	pcall(function()
		if type(makefolder) == "function" then
			makefolder("UmbraX")
		end
		if type(writefile) == "function" then
			writefile("UmbraX/build_error.txt", tostring(text))
		end
	end)
	local gui = new("ScreenGui", {
		Name = "UmbraX_Error",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 9999,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	mountGui(gui)
	local frame = new("Frame", {
		Size = UDim2.fromOffset(430, 180),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(12, 12, 14),
		BorderSizePixel = 0,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
	new("UIStroke", { Color = Color3.fromRGB(70, 70, 78), Thickness = 1 }, frame)
	new("TextLabel", {
		Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.new(0, 12, 0, 12),
		BackgroundTransparency = 1,
		Font = FONT_BOLD,
		Text = "UmbraX - BUILD ERROR",
		TextColor3 = T.text,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, frame)
	new("TextLabel", {
		Size = UDim2.new(1, -24, 1, -56),
		Position = UDim2.new(0, 12, 0, 40),
		BackgroundTransparency = 1,
		Font = MONO,
		Text = tostring(text) .. "\n\nsaved: UmbraX/build_error.txt",
		TextColor3 = Color3.fromRGB(224, 128, 128),
		TextSize = 11,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, frame)
end

Splash.step(94, "starting the engine")
task.wait(0.05)

if not buildOk then
	-- clear the splash first so the error panel underneath is actually visible
	Splash.step(100, "could not build - see log")
	Splash.finish()
	pcall(showBuildError, "build failed: " .. tostring(buildErr))
else
	Splash.step(100, "ready")
	Splash.finish()
end

if #WARNINGS > 0 and type(writefile) == "function" then
	pcall(function()
		if type(makefolder) == "function" then
			makefolder("UmbraX")
		end
		writefile("UmbraX/build_warnings.txt", table.concat(WARNINGS, "\n") .. "\n")
	end)
end
