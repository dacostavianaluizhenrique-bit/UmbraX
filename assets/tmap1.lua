-- UmbraX TRAVEL DIAG v3 (LOCAL - workspace only)
-- FAST-PATH hook: the namecall hook does only cheap string checks; deep formatting runs
-- ONLY for calls whose first arg looks like a place id (a big number) or a short travel
-- word. Hard line cap, hard stop, everything auto. A visible STOP button exists in case
-- the world never changes.

local Players = game:GetService("Players")
local LP = Players.LocalPlayer

local g = (type(getgenv) == "function") and getgenv() or _G
g.__travelDiag = g.__travelDiag or { lines = {}, started = os.clock(), place = game.PlaceId }
local Cap = g.__travelDiag
-- fresh run in the SAME session: reset the capture and restart recording
if Cap.done then
	Cap.lines = {}
	Cap.started = os.clock()
	Cap.place = game.PlaceId
end
Cap.done = nil
Cap.full = nil
Cap.recording = true
local START_PLACE = Cap.place or game.PlaceId

local DIAG_MAX = 250
local BIG = 1000000 -- place ids are >= ~10^6; combat remotes use small numbers

local Diag_label, Diag_status, Diag_resize, Diag_gui

local function log(line)
	if #Cap.lines >= DIAG_MAX then
		Cap.full = true
		return
	end
	Cap.lines[#Cap.lines + 1] = line
	print("[travel-diag] " .. line)
	if Diag_label then
		Diag_label.Text = table.concat(Cap.lines, "\n")
		if Diag_resize then Diag_resize() end
	end
end

local function fmtVal(v)
	local t = type(v)
	if t == "string" then
		if #v > 48 then return "\"" .. v:sub(1, 48) .. "...\"" end
		return "\"" .. v .. "\""
	elseif t == "number" or t == "boolean" then
		return tostring(v)
	elseif typeof and typeof(v) == "Instance" then
		return "<" .. v.ClassName .. " " .. (v.Name or "?") .. ">"
	elseif t == "table" then
		local parts = {}
		local n = 0
		for kk, vv in pairs(v) do
			n = n + 1
			if n > 6 then parts[#parts + 1] = "..." break end
			local tt = type(vv)
			parts[#parts + 1] = tostring(kk) .. "=" .. (tt == "table" and "{..}" or tostring(vv):sub(1, 24))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	else
		return t
	end
end

-- ONE global metamethod hook, cheap inside
local metamethodOk = false
if not g.__travelDiagHooked then
	g.__travelDiagHooked = true
	local okHook = pcall(function()
		local oldNM
		oldNM = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			if Cap.recording then
				local method = getnamecallmethod()
				if method == "FireServer" or method == "InvokeServer" then
					local a1 = select(1, ...)
					local tv = type(a1)
					-- deep-check only likely travel calls: big number or short word first arg
					local likely = (tv == "number" and a1 >= BIG) or (tv == "string" and #a1 <= 24)
					if likely then
						local args = { ... }
						local ok, err = pcall(function()
							local cls = self.ClassName
							if cls ~= "RemoteEvent" and cls ~= "RemoteFunction" then return end
							local p1 = self.Parent
							local p2 = p1 and p1.Parent or nil
							local path = (p2 and (p2.Name .. ".") or "") .. (p1 and (p1.Name .. ".") or "") .. (self.Name or "?")
							local parts = {}
							for i = 1, math.min(#args, 5) do parts[#parts + 1] = fmtVal(args[i]) end
							log((method == "InvokeServer" and "INVOKE " or "FIRE   ") .. path .. " (" .. table.concat(parts, ", ") .. ")")
						end)
						-- pcall swallows any diag fault; the game's call below is untouched
					end
				end
			end
			return oldNM(self, ...)
		end))
	end)
	metamethodOk = okHook
	print("[travel-diag] metamethod hook: " .. tostring(okHook))
end

-- fallback for executors without hookmetamethod: wrap FireServer on the Communication
-- folder's direct children + Events/Functions subfolders only (small, cheap scan)
if not metamethodOk and not g.__travelDiagWrapped then
	g.__travelDiagWrapped = true
	local comm = game:GetService("ReplicatedStorage"):FindFirstChild("Communication")
	if comm then
		local wrapped = 0
		for _, grp in ipairs(comm:GetChildren()) do
			for _, r in ipairs(grp:GetChildren()) do
				if wrapped > 400 then break end
				if r:IsA("RemoteEvent") or r:IsA("RemoteFunction") then
					local isRF = r:IsA("RemoteFunction")
					local old = isRF and r.InvokeServer or r.FireServer
					if typeof(old) == "function" then
						local fname = (grp.Name .. "." .. r.Name)
						if isRF then
							r.InvokeServer = function(self2, ...)
								local args = { ... }
								if Cap.recording then
									pcall(function()
										local parts = {}
										for i = 1, math.min(#args, 5) do parts[#parts + 1] = fmtVal(args[i]) end
										log("INVOKE " .. fname .. " (" .. table.concat(parts, ", ") .. ")")
									end)
								end
								return old(self2, ...)
							end
						else
							r.FireServer = function(self2, ...)
								local args = { ... }
								if Cap.recording then
									pcall(function()
										local parts = {}
										for i = 1, math.min(#args, 5) do parts[#parts + 1] = fmtVal(args[i]) end
										log("FIRE   " .. fname .. " (" .. table.concat(parts, ", ") .. ")")
									end)
								end
								return old(self2, ...)
							end
						end
						wrapped = wrapped + 1
					end
				end
			end
		end
		log("fallback: wrapped " .. wrapped .. " remotes under Communication")
	else
		log("ERROR: no metamethod hook available AND no Communication folder found")
	end
end

-- structural map first: every remote under Communication, with empty names marked.
-- This plus the click traffic answers WHERE the remote is and WHAT it carries, once.
task.spawn(function()
	task.wait(0.2)
	local comm = game:GetService("ReplicatedStorage"):FindFirstChild("Communication")
	if not comm then
		log("NOTE: no ReplicatedStorage.Communication folder in this place")
		return
	end
	local okD, d = pcall(function() return comm:GetDescendants() end)
	if okD then
		local n = 0
		for _, r in ipairs(d) do
			if r:IsA("RemoteEvent") or r:IsA("RemoteFunction") then
				n = n + 1
				if n > 120 then log("... remote list capped at 120") break end
				local pp = r.Parent
				local gp = pp and pp.Parent
				local path = (gp and gp.Name == "Communication" and (pp.Name .. ".") or "") .. (pp and pp.Name or "?")
				local nm = (r.Name == "") and "<EMPTY>" or r.Name
				log("REMOTE " .. path .. "." .. nm .. " [" .. r.ClassName .. "]")
			end
		end
		log("communication map: " .. n .. " remotes")
	else
		log("map failed: cannot read Communication descendants")
	end
end)

-- ---------------- auto stop + auto copy ----------------
local copied = false
local function finish(reason)
	if copied then return end
	copied = true
	Cap.recording = false
	Cap.done = true
	local out = table.concat(Cap.lines, "\n")
	if Cap.full then out = out .. "\n... (capped at " .. DIAG_MAX .. " lines)" end
	out = out .. "\n[finished: " .. reason .. "]"
	pcall(function()
		if setclipboard then setclipboard(out)
		elseif Clipboard and Clipboard.set then Clipboard.set(out) end
	end)
	log("AUTO-COPIED (" .. reason .. ", " .. #Cap.lines .. " lines)")
	if Diag_status then
		Diag_status.Text = "DONE - copied to clipboard (" .. reason .. ")"
		Diag_status.TextColor3 = Color3.fromRGB(120, 255, 120)
	end
end

task.spawn(function()
	while not copied do
		local okP, cur = pcall(function() return game.PlaceId end)
		if okP and cur and cur ~= START_PLACE then
			finish("world changed " .. tostring(START_PLACE) .. " -> " .. tostring(cur))
			return
		end
		if os.clock() - (Cap.started or 0) > 90 then
			finish("90s timeout")
			return
		end
		task.wait(0.5)
	end
end)

-- ---------------- GUI ----------------
local sg = Instance.new("ScreenGui")
sg.Name = "UmbraXTravelDiag"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() sg.Parent = LP:WaitForChild("PlayerGui") end)
if not sg.Parent then
	pcall(function() sg.Parent = LP.PlayerGui end)
end
Diag_gui = sg

local win = Instance.new("Frame")
win.Size = UDim2.fromOffset(300, 300)
win.Position = UDim2.new(0.5, -150, 0.5, -150)
win.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
win.BorderSizePixel = 0
win.Active = true
win.Draggable = true
win.Parent = sg
Instance.new("UICorner", win).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 28)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextColor3 = Color3.fromRGB(240, 240, 245)
title.Text = "TRAVEL DIAG v3 - recording"
title.Parent = win

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -16, 0, 30)
status.Position = UDim2.new(0, 8, 0, 26)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 11
status.TextColor3 = Color3.fromRGB(240, 200, 80)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = "click a world in WORLDS - it stops and\ncopies itself. STOP button = copy now."
status.Parent = win
Diag_status = status

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -16, 1, -76)
scroll.Position = UDim2.new(0, 8, 0, 58)
scroll.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
scroll.BorderSizePixel = 0
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.ScrollBarThickness = 4
scroll.Parent = win
Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 6)

local label = Instance.new("TextLabel")
label.Position = UDim2.new(0, 4, 0, 4)
label.Size = UDim2.new(1, -8, 0, 0)
label.BackgroundTransparency = 1
label.Font = Enum.Font.Code
label.TextSize = 10
label.TextColor3 = Color3.fromRGB(200, 200, 210)
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.Text = table.concat(Cap.lines, "\n")
label.Parent = scroll
Diag_label = label

Diag_resize = function()
	label.Size = UDim2.new(1, -8, 0, math.max(20, label.TextBounds.Y + 8))
	scroll.CanvasSize = UDim2.new(0, 0, 0, label.Size.Y.Offset)
end

local stopBtn = Instance.new("TextButton")
stopBtn.Size = UDim2.fromOffset(90, 28)
stopBtn.Position = UDim2.new(1, -98, 1, -34)
stopBtn.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
stopBtn.BorderSizePixel = 0
stopBtn.Font = Enum.Font.GothamBold
stopBtn.TextSize = 12
stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
stopBtn.Text = "STOP + COPY"
stopBtn.Parent = win
Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)
stopBtn.MouseButton1Click:Connect(function()
	finish("manual stop")
end)

log("TRAVEL DIAG v3 ready. place=" .. tostring(game.PlaceId) .. " player=" .. LP.Name)
Diag_resize()