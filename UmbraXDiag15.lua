-- UmbraX Diag — ZENKAI VERIFY (single-purpose build; no dropdown)
-- 1) verifies the current place id against the game's own Worlds config
-- 2) decompiles StatUtils + the ErrorMsgs catalogue and prints every zenkai/boost/cap line
-- 3) spoofs the client gate, fires one RequestZenkaiBoost, prints the exact server answer
-- 4) watches stats 5s, restores spoofs, shows live values

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local T = {
	bg = Color3.fromRGB(10, 10, 12),
	panel = Color3.fromRGB(17, 17, 20),
	panelHi = Color3.fromRGB(25, 25, 30),
	stroke = Color3.fromRGB(40, 40, 46),
	text = Color3.fromRGB(240, 240, 245),
	sub = Color3.fromRGB(132, 132, 142),
	ghost = Color3.fromRGB(72, 72, 80),
	white = Color3.fromRGB(236, 236, 242),
}
local FONT = Enum.Font.Gotham
local FONT_MED = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold
local MONO = Enum.Font.Code

local function new(class, props, parent)
	local o = Instance.new(class)
	if props then for k, v in pairs(props) do pcall(function() o[k] = v end) end end
	if parent then o.Parent = parent end
	return o
end

local TS = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local function tw(inst, dur, props, style)
	local gi = TweenInfo.new(dur, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local ok, t = pcall(function() return TS:Create(inst, gi, props) end)
	if ok and t then t:Play() end
end

local logLines = {}
local UI = {}
local function out(s)
	logLines[#logLines + 1] = s
	if #logLines > 500 then table.remove(logLines, 1) end
	print("[zverify] " .. s)
	if UI.log then UI.log.Text = table.concat(logLines, "\n") end
end

local function net() return require(RS.Modules.Library.Network) end

local function statsNow()
	local t = {}
	local s = LP:FindFirstChild("Stats")
	if s then
		for _, nm in ipairs({ "Attack", "Agility", "Defense", "Ki" }) do
			local v = s:FindFirstChild(nm)
			t[nm] = v and v.Value
		end
	end
	return t
end

local function srcOf(path)
	local ok, src = pcall(function()
		local inst = RS
		for part in path:gmatch("[^%.]+") do inst = inst:WaitForChild(part, 3) end
		local d
		pcall(function() if type(decompile) == "function" then d = decompile(inst) end end)
		if d and #d > 0 then return d end
		return inst.Source
	end)
	return ok and src and #src > 0 and src or nil
end

-- ---------------- the diagnostic: SCRIPT DUMP ----------------
-- Edit TARGETS to what you want next. RUN queues them; each NEXT tap copies one
-- <=17.5KB chunk to the clipboard (phone limit); nothing copies by itself.
local TARGETS = {
	"Modules.Shared.StatUtils",
	"Content.TimedRewardsTiers",
	"Systems.TimedRewards.Packets",
	"Skills.Definitions.Combat",
	"Skills.Definitions.Special",
	"Skills.Hurtbox",
	"Skills.ProjectileMath",
	"Content.Bosses.MobLookUp",
}
local queue, copied = {}, 0
local function dumpNext()
	if #queue == 0 then out("DUMP: finished (" .. copied .. " chunks)") return end
	local CHUNK, buf, size = 17500, {}, 0
	while #queue > 0 do
		local job = queue[1]
		local add = "
=====" .. job.path .. "=====
" .. job.src
		if size + #add > CHUNK and size > 0 then break end
		table.remove(queue, 1)
		if #add > CHUNK then add = add:sub(1, CHUNK) .. "
...truncated" end
		buf[#buf + 1] = add
		size = size + #add
	end
	local c = table.concat(buf, "")
	copied = copied + 1
	local clip = "no"
	pcall(function() if setclipboard then setclipboard(c) clip = "yes" end end)
	out(string.format("DUMP: chunk %d copied(%s) %d bytes, %d files waiting", copied, clip, #c, #queue))
	if clip == "no" then
		local pos = 1
		while pos <= #c do out("part: " .. c:sub(pos, pos + 400)) pos = pos + 400 end
	end
	if UI.runPill then UI.runPill.Text = (#queue > 0) and ("NEXT " .. copied) or "DONE" end
end
local function runVerify()
	if #queue == 0 and copied == 0 then
		for _, path in ipairs(TARGETS) do
			local src = srcOf(path)
			if src then
				queue[#queue + 1] = { path = path, src = src }
			else
				out("DUMP: unreadable " .. path)
			end
		end
		out("DUMP: " .. #queue .. " files queued - tap NEXT to copy chunk 1")
		if UI.runPill then UI.runPill.Text = "NEXT 0" end
	else
		dumpNext()
	end
end

-- ---------------- window ----------------
local sg = new("ScreenGui", {
	Name = "UmbraXDiag", ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 9989, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
pcall(function() sg.Parent = LP:WaitForChild("PlayerGui") end)
if not sg.Parent then pcall(function() sg.Parent = LP.PlayerGui end) end

local W, H = 372, 336
local win = new("Frame", {
	Name = "Window", Size = UDim2.fromOffset(W, H),
	Position = UDim2.new(0.5, 0, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(14, 14, 17), BorderSizePixel = 0,
	ClipsDescendants = true, Active = true, ZIndex = 1,
}, sg)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, win)
new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.1 }, win)
local scale = new("UIScale", { Scale = 0.72 }, win)
task.spawn(function()
	task.wait(0.05)
	tw(scale, 0.28, { Scale = 0.86 }, Enum.EasingStyle.Back)
end)

local handle = new("Frame", {
	Name = "Handle", Size = UDim2.new(1, 0, 0, 32),
	BackgroundColor3 = Color3.fromRGB(17, 17, 21), BorderSizePixel = 0, Active = true, ZIndex = 2,
}, win)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, handle)
new("Frame", {
	Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1),
	BackgroundColor3 = T.stroke, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 3,
}, handle)
local dia = new("Frame", {
	Size = UDim2.fromOffset(9, 9), Position = UDim2.new(0, 15, 0.5, 0),
	AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = T.text, Rotation = 45, BorderSizePixel = 0, ZIndex = 3,
}, handle)
new("UICorner", { CornerRadius = UDim.new(0, 2) }, dia)

do
	local dragging, last = false, nil
	handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			last = UIS:GetMouseLocation()
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging then
			local now = UIS:GetMouseLocation()
			local d = now - last
			last = now
			win.Position = win.Position + UDim2.fromOffset(d.X, d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)
end

local titleLbl = new("TextLabel", {
	Size = UDim2.new(0, 172, 0, 16), Position = UDim2.new(0, 32, 0.5, 0),
	AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 1,
	Font = FONT_BOLD, Text = "UmbraX Diag", TextSize = 12, TextColor3 = T.text,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
}, handle)
pcall(function()
	local tg = Instance.new("UIGradient")
	tg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(139, 123, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(91, 200, 255)),
	})
	tg.Parent = titleLbl
end)
new("TextLabel", {
	Size = UDim2.new(0, 60, 0, 12), Position = UDim2.new(0, 182, 0.5, 0),
	AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 1,
	Font = FONT_MED, Text = "dump v1", TextSize = 10, TextColor3 = T.sub,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
}, handle)

local function iconBtn(glyph, rightOffset)
	local b = new("TextButton", {
		Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, rightOffset, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.fromRGB(28, 28, 33),
		BackgroundTransparency = 0.35, BorderSizePixel = 0, Text = glyph,
		Font = FONT_BOLD, TextSize = 14, TextColor3 = T.sub, AutoButtonColor = false, ZIndex = 3,
	}, handle)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, b)
	b.MouseEnter:Connect(function() tw(b, 0.15, { BackgroundTransparency = 0 }); b.TextColor3 = T.text end)
	b.MouseLeave:Connect(function() tw(b, 0.15, { BackgroundTransparency = 0.35 }); b.TextColor3 = T.sub end)
	return b
end

local body = new("Frame", {
	Name = "Body", Position = UDim2.new(0, 0, 0, 32), Size = UDim2.new(1, 0, 1, -36),
	BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1,
}, win)
new("UIPadding", {
	PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
	PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
}, body)

print("[zverify] build: handle ok")
local minBtn = iconBtn("-", -64)
local closeBtn = iconBtn("×", -34)
local function closeGui()
	pcall(function() sg:Destroy() end)
end
closeBtn.MouseButton1Down:Connect(closeGui)
closeBtn.MouseButton1Click:Connect(closeGui)

-- ball
local ball = new("TextButton", {
	Size = UDim2.fromOffset(54, 54), Position = UDim2.new(0.5, 0, 0.5, 120),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(17, 17, 20),
	BorderSizePixel = 0, Text = "", Visible = false, ZIndex = 40, AutoButtonColor = false,
}, sg)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, ball)
new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.15 }, ball)
local ballImg
pcall(function()
	if type(getcustomasset) == "function" and type(writefile) == "function" and type(game.HttpGet) == "function" then
		local data = game:HttpGet("https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/assets/umbra_u.png")
		if data and #data > 500 then
			writefile("umbra_u.png", data)
			ballImg = getcustomasset("umbra_u.png")
		end
	end
end)
if ballImg then
	new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Image = ballImg, ScaleType = Enum.ScaleType.Fit,
	}, ball)
else
	local bU = new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONT_BOLD,
		Text = "U", TextSize = 24, TextColor3 = T.text,
	}, ball)
	pcall(function()
		local g2 = Instance.new("UIGradient")
		g2.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(139, 123, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(91, 200, 255)),
		})
		g2.Parent = bU
	end)
end

local function dragify(target, onTap)
	local drag, last, moved = false, nil, 0
	target.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = true
			last = UIS:GetMouseLocation()
			moved = 0
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if drag then
			local now = UIS:GetMouseLocation()
			local d = now - last
			last = now
			moved = moved + math.abs(d.X) + math.abs(d.Y)
			target.Position = target.Position + UDim2.fromOffset(d.X, d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) then
			drag = false
			if moved < 8 and onTap then onTap() end
		end
	end)
end

local fullH, minimized = H, false
local function setMin(v)
	minimized = v
	if v then
		ball.Position = UDim2.new(win.Position.X.Scale, win.Position.X.Offset, win.Position.Y.Scale, win.Position.Y.Offset)
		win.Visible = false
		ball.Visible = true
		ball.Size = UDim2.fromOffset(12, 12)
		tw(ball, 0.26, { Size = UDim2.fromOffset(54, 54) }, Enum.EasingStyle.Back)
	else
		ball.Visible = false
		win.Visible = true
		body.Visible = false
		win.Size = UDim2.fromOffset(W, 32)
		task.delay(0.05, function() body.Visible = true end)
		tw(win, 0.22, { Size = UDim2.fromOffset(W, fullH) })
	end
end
local lastMin = 0
local function tryMin()
	if os.clock() - lastMin < 0.35 then return end
	lastMin = os.clock()
	setMin(not minimized)
end
minBtn.MouseButton1Click:Connect(tryMin)
minBtn.MouseButton1Down:Connect(tryMin)
dragify(ball, function() setMin(false) end)

-- rows: Run + live stats
local list = new("Frame", { Size = UDim2.new(1, 0, 0, 78), BackgroundTransparency = 1 }, body)
new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local function rowBase(order)
	local r = new("Frame", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = T.panel,
		BorderSizePixel = 0, LayoutOrder = order,
	}, list)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, r)
	new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, r)
	return r
end
local function rowLabel(r, title, sub)
	new("TextLabel", {
		Size = UDim2.new(1, -130, 0, 13), Position = UDim2.new(0, 10, 0, 6),
		BackgroundTransparency = 1, Font = FONT_MED, Text = title, TextSize = 13,
		TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left,
	}, r)
	local s = new("TextLabel", {
		Size = UDim2.new(1, -130, 0, 10), Position = UDim2.new(0, 10, 0, 19),
		BackgroundTransparency = 1, Font = FONT, Text = sub, TextSize = 10,
		TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left,
	}, r)
	pcall(function() s.TextTruncate = Enum.TextTruncate.AtEnd end)
	return s
end
local function pill(row, text)
	local p = new("Frame", {
		Size = UDim2.fromOffset(54, 20), Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(24, 24, 29), BorderSizePixel = 0,
	}, row)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, p)
	new("UIStroke", { Color = T.ghost, Thickness = 1, Transparency = 0.4 }, p)
	local l = new("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Font = FONT_BOLD,
		Text = text, TextSize = 9, TextColor3 = T.sub,
	}, p)
	return p, l
end
local function rowClick(r, fn)
	local c = new("TextButton", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
		BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 2,
	}, r)
	c.MouseEnter:Connect(function() tw(r, 0.18, { BackgroundColor3 = T.panelHi }) end)
	c.MouseLeave:Connect(function() tw(r, 0.18, { BackgroundColor3 = T.panel }) end)
	c.MouseButton1Click:Connect(fn)
end

print("[zverify] build: body ok")
local runRow = rowBase(1)
rowLabel(runRow, "Script dump", "RUN queues · NEXT copies one chunk")
local runPillFrame, runPillLbl = pill(runRow, "RUN")
UI.runPill = runPillLbl
rowClick(runRow, function()
	runPillLbl.TextColor3 = T.white
	task.delay(0.25, function() runPillLbl.TextColor3 = T.sub end)
	local ok, err = pcall(runVerify)
	if not ok then out("DIAG ERROR: " .. tostring(err)) end
end)

local liveRow = rowBase(2)
UI.liveSub = rowLabel(liveRow, "Live stats", "press RUN to fill")

-- log console with bar
local logFrame = new("Frame", {
	Size = UDim2.new(1, 0, 1, -88), Position = UDim2.new(0, 0, 0, 88),
	BackgroundColor3 = T.panel, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 1,
}, body)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, logFrame)
new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, logFrame)
local logBar = new("Frame", {
	Size = UDim2.new(1, 0, 0, 20), BackgroundColor3 = Color3.fromRGB(24, 24, 29),
	BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 31,
}, logFrame)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, logBar)
new("TextLabel", {
	Size = UDim2.fromOffset(60, 20), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1,
	Font = FONT_BOLD, Text = "LOG", TextSize = 9, TextColor3 = T.sub,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32,
}, logBar)
new("Frame", {
	Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1),
	BackgroundColor3 = T.stroke, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 32,
}, logBar)

UI.logScroll = new("ScrollingFrame", {
	Size = UDim2.new(1, -8, 1, -8), Position = UDim2.new(0, 4, 0, 4),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
	ScrollBarImageColor3 = T.ghost, ScrollBarImageTransparency = 0.3,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ClipsDescendants = true,
}, logFrame)
new("UIPadding", { PaddingTop = UDim.new(0, 24), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, UI.logScroll)
UI.log = new("TextLabel", {
	Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
	BackgroundTransparency = 1, Font = MONO, TextSize = 9, TextColor3 = T.sub,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	Text = "",
}, UI.logScroll)

local function logBtn(text, xoff, fn)
	local b = new("TextButton", {
		Size = UDim2.fromOffset(46, 16), Position = UDim2.new(1, xoff, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(34, 34, 40),
		BackgroundTransparency = 0.15, BorderSizePixel = 0, Font = FONT_BOLD,
		TextSize = 9, TextColor3 = T.sub, Text = text, ZIndex = 33, AutoButtonColor = false,
	}, logBar)
	new("UICorner", { CornerRadius = UDim.new(0, 9) }, b)
	b.MouseEnter:Connect(function() tw(b, 0.12, { BackgroundTransparency = 0, BackgroundColor3 = T.panelHi }); b.TextColor3 = T.text end)
	b.MouseLeave:Connect(function() tw(b, 0.12, { BackgroundTransparency = 0.15, BackgroundColor3 = Color3.fromRGB(34, 34, 40) }); b.TextColor3 = T.sub end)
	b.MouseButton1Click:Connect(fn)
	return b
end
logBtn("Stop", -116, function()
	local gc = (type(getgenv) == "function") and getgenv() or _G
	gc.__diagStop = os.clock()
	out("STOP: halted")
end)
logBtn("Save", -62, function()
	local blob = table.concat(logLines, "\n")
	local ok = false
	pcall(function()
		if type(writefile) == "function" then
			writefile("UmbraXDiag_log.txt", blob)
			ok = true
		else
			error("no writefile")
		end
	end)
	out("log saved -> UmbraXDiag_log.txt ok=" .. tostring(ok))
end)
logBtn("Copy", -8, function()
	local ok = false
	pcall(function()
		if setclipboard then setclipboard(table.concat(logLines, "\n")) ok = true end
	end)
	out("log copied(" .. tostring(ok) .. ", " .. #logLines .. " lines)")
end)
pcall(function()
	for _, ch in ipairs(logBar:GetChildren()) do
		if ch:IsA("TextButton") and ch.Text == "Stop" then
			ch.TextColor3 = Color3.fromRGB(226, 130, 130)
			ch.BackgroundColor3 = Color3.fromRGB(30, 24, 26)
		end
	end
end)

print("[zverify] build: log ok")
out("SCRIPT DUMP ready - RUN queues, NEXT copies chunk by chunk. place " .. tostring(game.PlaceId))