-- UmbraX TRAVEL DIAG v1
-- Purpose: find the game's REAL world-travel remote by watching what fires when YOU
-- click a world in the WORLDS menu. No name guessing.
--
-- HOW TO USE (Delta, in-game):
--   1. exec this script (panel appears)
--   2. press START (hooks all RemoteEvent/RemoteFunction traffic)
--   3. open the game's WORLDS menu and click the world you want to travel to
--   4. press STOP, then COPY and send me the log
--
-- The log shows every remote the game called during your click, with its arguments.
-- That tells us the exact remote + argument shape the auto-hop must fire.

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")

local Diag = {
	recording = false,
	lines = {},
	capped = false,
	maxLines = 400,
}

local function stamp()
	return string.format("[%02d:%02d]", math.floor((os.clock() % 3600) / 60), math.floor(os.clock() % 60))
end

local function log(line)
	if #Diag.lines >= Diag.maxLines then
		Diag.capped = true
		return
	end
	Diag.lines[#Diag.lines + 1] = stamp() .. " " .. line
	if Diag.label then
		Diag.label.Text = table.concat(Diag.lines, "\n")
	end
	print("[travel-diag] " .. line)
end

local function fmtVal(v, depth)
	depth = depth or 0
	if depth > 2 then return "..." end
	local t = type(v)
	if t == "string" then
		if #v > 60 then return "\"" .. v:sub(1, 60) .. "...\"" end
		return "\"" .. v .. "\""
	elseif t == "number" or t == "boolean" then
		return tostring(v)
	elseif t == "table" then
		local parts = {}
		local n = 0
		for kk, vv in pairs(v) do
			n = n + 1
			if n > 8 then parts[#parts + 1] = "..." break end
			parts[#parts + 1] = tostring(kk) .. "=" .. fmtVal(vv, depth + 1)
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	elseif typeof and typeof(v) == "Instance" then
		return "<" .. v.ClassName .. " " .. v:GetFullName() .. ">"
	elseif t == "function" then
		return "<fn>"
	else
		return t
	end
end

-- hook every RemoteEvent/RemoteFunction FireServer/InvokeServer
local hookCount = 0
local function hookRemote(r)
	if hookCount > 3000 then return end
	local isRF = r:IsA("RemoteFunction")
	local oldFS, oldIS
	if isRF then
		oldIS = r.InvokeServer
		r.InvokeServer = function(self, ...)
			if Diag.recording then
				local args = { ... }
				local parts = {}
				for i = 1, math.min(#args, 6) do parts[#parts + 1] = fmtVal(args[i]) end
				log("INVOKE " .. r:GetFullName() .. " (" .. table.concat(parts, ", ") .. ")")
			end
			return oldIS(self, ...)
		end
	else
		oldFS = r.FireServer
		r.FireServer = function(self, ...)
			if Diag.recording then
				local args = { ... }
				local parts = {}
				for i = 1, math.min(#args, 6) do parts[#parts + 1] = fmtVal(args[i]) end
				log("FIRE   " .. r:GetFullName() .. " (" .. table.concat(parts, ", ") .. ")")
			end
			return oldFS(self, ...)
		end
	end
	hookCount = hookCount + 1
end

local function hookAll()
	local ok, d = pcall(function() return RS:GetDescendants() end)
	if not ok then
		log("ERROR: cannot read ReplicatedStorage descendants")
		return
	end
	hookCount = 0
	for _, r in ipairs(d) do
		if r:IsA("RemoteEvent") or r:IsA("RemoteFunction") then
			hookRemote(r)
		end
	end
	log("hooked " .. hookCount .. " remotes under ReplicatedStorage")
	-- catch remotes created later
	local conn
	conn = RS.DescendantAdded:Connect(function(x)
		if x:IsA("RemoteEvent") or x:IsA("RemoteFunction") then
			hookRemote(x)
		end
	end)
	table.insert(Dig.lines, 1, "")
	Dig.conn = conn
end

local function unhookAll()
	if Diag.conn then
		pcall(function() Diag.conn:Disconnect() end)
		Dig.conn = nil
	end
	log("STOPPED recording (" .. #Diag.lines .. " lines captured)")
end

-- ---------------- GUI ----------------
local sg = Instance.new("ScreenGui")
sg.Name = "UmbraXTravelDiag"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() sg.Parent = LP:WaitForChild("PlayerGui") end)
if not sg.Parent then
	pcall(function() sg.Parent = LP.PlayerGui end)
end

local win = Instance.new("Frame")
win.Size = UDim2.fromOffset(300, 340)
win.Position = UDim2.new(0.5, -150, 0.5, -170)
win.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
win.BorderSizePixel = 0
win.Active = true
win.Draggable = true
win.Parent = sg
Instance.new("UICorner", win).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextColor3 = Color3.fromRGB(240, 240, 245)
title.Text = "TRAVEL DIAG  (place " .. tostring(game.PlaceId) .. ")"
title.Parent = win

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -16, 0, 18)
status.Position = UDim2.new(0, 8, 0, 30)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 11
status.TextColor3 = Color3.fromRGB(150, 220, 150)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = "not recording - press START, then click a world"
status.Parent = win

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -16, 1, -110)
scroll.Position = UDim2.new(0, 8, 0, 52)
scroll.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
scroll.BorderSizePixel = 0
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.ScrollBarThickness = 4
scroll.Parent = win
Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 6)

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -8, 1, -8)
label.Position = UDim2.new(0, 4, 0, 4)
label.BackgroundTransparency = 1
label.Font = Enum.Font.Code
label.TextSize = 10
label.TextColor3 = Color3.fromRGB(200, 200, 210)
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.Text = ""
label.Parent = scroll
label.Size = UDim2.new(1, -8, 0, 0)
Diag.label = label

local function resizeLog()
	label.Size = UDim2.new(1, -8, 0, math.max(20, label.TextBounds.Y + 8))
	scroll.CanvasSize = UDim2.new(0, 0, 0, label.Size.Y.Offset)
	label.AutomaticSize = Enum.AutomaticSize.None
end
Diag.resizeLog = resizeLog

local function mkBtn(text, x, color, fn)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(90, 30)
	b.Position = UDim2.new(0, x, 1, -38)
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = text
	b.Parent = win
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	b.MouseButton1Click:Connect(fn)
	return b
end

local startBtn = mkBtn("START", 8, Color3.fromRGB(40, 120, 60), function()
	if Diag.recording then return end
	Diag.recording = true
	Diag.lines = {}
	Diag.capped = false
	hookAll()
	status.Text = "RECORDING - click a world in WORLDS now"
	status.TextColor3 = Color3.fromRGB(240, 200, 80)
	startBtn.Text = "REC..."
end)

local stopBtn = mkBtn("STOP", 104, Color3.fromRGB(150, 50, 50), function()
	if not Diag.recording then return end
	Diag.recording = false
	unhookAll()
	status.Text = "stopped - press COPY and send me the log"
	status.TextColor3 = Color3.fromRGB(150, 220, 150)
	startBtn.Text = "START"
end)

local copyBtn = mkBtn("COPY", 200, Color3.fromRGB(50, 70, 150), function()
	local out = table.concat(Diag.lines, "\n")
	if Diag.capped then
		out = out .. "\n... (capped at " .. Diag.maxLines .. " lines)"
	end
	pcall(function()
		if setclipboard then
			setclipboard(out)
		elseif Clipboard and Clipboard.set then
			Clipboard.set(out)
		end
	end)
	status.Text = "copied " .. #Diag.lines .. " lines to clipboard"
end)

log("TRAVEL DIAG ready. place=" .. tostring(game.PlaceId) .. " player=" .. LP.Name)
log("steps: START -> click a world in WORLDS -> STOP -> COPY")
resizeLog()