-- ============================================================
--  UmbraUI - personal GUI library. TRANSCRIBED VERBATIM from the real UltraInstinct.lua UI code
--  (theme T, makeWindow, rowBase, addSwitchRow, onTap + global drag tracker, attachDrag, Icons).
--  Not a re-interpretation - the window, colors, fonts, sizes, icons and animations are the exact ones.
--  Usage:
--    local UI = loadstring(game:HttpGet(".../UmbraUI.lua"))()
--    local win = UI.new("UMBRA X", "v1.0")
--    win:Section("TEST")
--    win:Toggle("Test", "description", false, "aura", function(on) end)
--    win:Button("Test", function() end)
-- ============================================================
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

-- EXACT theme (T) + fonts from UltraInstinct.lua --------------------------------
local T = {
	bg = Color3.fromRGB(10, 10, 12), panel = Color3.fromRGB(17, 17, 20),
	panelHi = Color3.fromRGB(25, 25, 30), stroke = Color3.fromRGB(40, 40, 46),
	text = Color3.fromRGB(240, 240, 245), sub = Color3.fromRGB(132, 132, 142),
	ghost = Color3.fromRGB(72, 72, 80), white = Color3.fromRGB(236, 236, 242),
	black = Color3.fromRGB(10, 10, 12),
}
local FONT = Enum.Font.Gotham
local FONT_MED = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

local HAS_GROUP_TRANSPARENCY = pcall(function()
	local probe = Instance.new("Frame")
	probe.GroupTransparency = 0.5
	probe:Destroy()
end)

-- helpers (verbatim) -------------------------------------------------------------
local function new(class, props, parent)
	local obj = Instance.new(class)
	if props then
		for key, value in pairs(props) do
			pcall(function() obj[key] = value end)
		end
	end
	if parent then obj.Parent = parent end
	return obj
end
local function tw(obj, time, props, style, dir)
	local ok, result = pcall(function()
		local info = TweenInfo.new(time, style or Enum.EasingStyle.Quart, dir or Enum.EasingDirection.Out)
		local tweenObj = TweenService:Create(obj, info, props)
		tweenObj:Play()
		return tweenObj
	end)
	if not ok then return nil end
	return result
end
local function hover(btn, onProps, offProps)
	btn.MouseEnter:Connect(function() tw(btn, 0.12, onProps) end)
	btn.MouseLeave:Connect(function() tw(btn, 0.12, offProps) end)
end

-- drag surface + global pointer tracker + onTap (verbatim) -----------------------
local SURF_DRAGGED = setmetatable({}, { __mode = "k" })
local TOUCH_START = setmetatable({}, { __mode = "k" })
local DRAGGED_INPUT = setmetatable({}, { __mode = "k" })
local UMBRA_LAST_TOUCH = nil
UIS.InputBegan:Connect(function(input)
	local ut = input.UserInputType
	if ut == Enum.UserInputType.Touch or ut == Enum.UserInputType.MouseButton1 then
		TOUCH_START[input] = { X = input.Position.X, Y = input.Position.Y, t = os.clock() }
		DRAGGED_INPUT[input] = nil
	end
end)
UIS.InputChanged:Connect(function(input)
	local ut = input.UserInputType
	if ut ~= Enum.UserInputType.Touch and ut ~= Enum.UserInputType.MouseMovement then return end
	local st = TOUCH_START[input]
	if st then
		local dx, dy = input.Position.X - st.X, input.Position.Y - st.Y
		if (dx * dx + dy * dy) > 121 then DRAGGED_INPUT[input] = true end
	end
end)
UIS.InputEnded:Connect(function(input)
	local ut = input.UserInputType
	if ut ~= Enum.UserInputType.Touch and ut ~= Enum.UserInputType.MouseButton1 then
		TOUCH_START[input] = nil
		return
	end
	local st = TOUCH_START[input]
	if st then
		UMBRA_LAST_TOUCH = { moved = DRAGGED_INPUT[input] == true, hold = os.clock() - (st.t or os.clock()), at = os.clock() }
	end
	TOUCH_START[input] = nil
end)

local function onTap(btn, fn, maxHold, silent)
	local downAt, downPos, lastAt = nil, nil, -1e9
	local holdLimit = maxHold or 0.7
	local function fire(x, y)
		local now = os.clock()
		if now - lastAt < 0.3 then return end
		if SURF_DRAGGED[btn] then downAt, downPos = nil, nil return end
		if not downAt then
			local lt = UMBRA_LAST_TOUCH
			if lt and (now - (lt.at or 0)) < 0.35 and (lt.moved or (lt.hold or 0) > holdLimit) then return end
		end
		if downAt then
			if now - downAt > holdLimit then downAt, downPos = nil, nil return end
			if x and y and downPos then
				local dx, dy = x - downPos.X, y - downPos.Y
				if (dx * dx + dy * dy) > 121 then downAt, downPos = nil, nil return end
			end
		end
		lastAt = now
		downAt, downPos = nil, nil
		fn()
	end
	local function isPtr(input)
		local ut = input and input.UserInputType
		return ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.Touch
	end
	local function armPress(x, y)
		downAt = os.clock()
		lastAt = -1e9
		downPos = x and { X = x, Y = y } or nil
		SURF_DRAGGED[btn] = nil
	end
	pcall(function()
		btn.InputBegan:Connect(function(input)
			if not isPtr(input) then return end
			local p = input.Position
			armPress(p and p.X or 0, p and p.Y or 0)
		end)
		btn.InputChanged:Connect(function(input)
			local ut = input and input.UserInputType
			if ut ~= Enum.UserInputType.Touch and ut ~= Enum.UserInputType.MouseMovement then return end
			local p = input.Position
			if downPos and p then
				local dx, dy = p.X - downPos.X, p.Y - downPos.Y
				if (dx * dx + dy * dy) > 121 then downAt, downPos = nil, nil end
			end
		end)
		btn.InputEnded:Connect(function(input)
			if not isPtr(input) then return end
			if DRAGGED_INPUT[input] then downAt, downPos = nil, nil return end
			local p = input.Position
			fire(p and p.X or 0, p and p.Y or 0)
		end)
		btn.MouseButton1Down:Connect(function(x, y) armPress(x, y) end)
		btn.MouseButton1Click:Connect(function() fire(nil, nil) end)
	end)
end

local function mountGui(gui)
	local candidates = {}
	if type(gethui) == "function" then candidates[#candidates + 1] = function() return gethui() end end
	candidates[#candidates + 1] = function() return LocalPlayer and LocalPlayer:WaitForChild("PlayerGui", 5) end
	candidates[#candidates + 1] = function() return CoreGui end
	for _, get in ipairs(candidates) do
		local okGet, container = pcall(get)
		if okGet and container then
			local okSet = pcall(function() gui.Parent = container end)
			if okSet and gui.Parent then return true end
		end
	end
	return false
end

local function attachDrag(win, surface)
	local dragging, activeInput = false, nil
	local lastPos = Vector2.new(0, 0)
	local function clampToScreen()
		local cam = workspace.CurrentCamera
		if not cam then return end
		local vp, sz, abs = cam.ViewportSize, win.AbsoluteSize, win.AbsolutePosition
		local hiX = math.max(0, vp.X - sz.X)
		local hiY = math.max(0, vp.Y - sz.Y)
		local nx = math.max(0, math.min(abs.X, hiX))
		local ny = math.max(0, math.min(abs.Y, hiY))
		if nx ~= abs.X or ny ~= abs.Y then
			win.Position = win.Position + UDim2.fromOffset(nx - abs.X, ny - abs.Y)
		end
	end
	surface.InputBegan:Connect(function(input)
		local ut = input.UserInputType
		if ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch then return end
		if dragging then return end
		clampToScreen()
		dragging = true
		activeInput = input
		SURF_DRAGGED[surface] = nil
		lastPos = Vector2.new(input.Position.X, input.Position.Y)
	end)
	UIS.InputChanged:Connect(function(input)
		if not dragging then return end
		local ut = input.UserInputType
		if ut == Enum.UserInputType.MouseMovement then
			if not (activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1) then return end
		elseif ut == Enum.UserInputType.Touch then
			if input ~= activeInput then return end
		else
			return
		end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local dx, dy = pos.X - lastPos.X, pos.Y - lastPos.Y
		lastPos = pos
		if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then return end
		win.Position = win.Position + UDim2.fromOffset(dx, dy)
		SURF_DRAGGED[surface] = true
		clampToScreen()
	end)
	UIS.InputEnded:Connect(function(input)
		if not dragging then return end
		local isMouse = activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1
		if input == activeInput or (isMouse and input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = false
			activeInput = nil
			clampToScreen()
		end
	end)
	pcall(function()
		local cam = workspace.CurrentCamera
		if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(clampToScreen) end
	end)
end

-- icon sprite loader (verbatim) --------------------------------------------------
local ICONS_BASE = "https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/assets/icons/"
local ICON_NAMES = { "aura", "bolt", "shield", "orb", "noplayer", "swords", "umbra", "umbra2" }
local Icons = {}
pcall(function()
	if getcustomasset and game and game.HttpGet then
		for _, nm in ipairs(ICON_NAMES) do
			local file = "umbrax_icon_" .. nm .. ".png"
			local ok = pcall(function()
				if not (isfile and isfile(file)) then writefile(file, game:HttpGet(ICONS_BASE .. nm .. ".png")) end
				Icons[nm] = getcustomasset(file)
			end)
			if not ok then Icons[nm] = nil end
		end
	end
end)
local function addRowIcon(row, name)
	local asset = Icons[name]
	if not asset then return end
	for _, ch in ipairs(row:GetChildren()) do
		if ch:IsA("TextLabel") and ch.Position.X.Scale == 0 and (ch.Position.X.Offset == 10 or ch.Position.X.Offset == 12) then
			ch.Position = UDim2.new(0, 32, 0, ch.Position.Y.Offset)
		end
	end
	new("ImageLabel", {
		Size = UDim2.fromOffset(20, 20), Position = UDim2.new(0, 8, 0, 7), BackgroundTransparency = 1,
		Image = asset, ScaleType = Enum.ScaleType.Fit,
	}, row)
end

-- window factory (verbatim makeWindow) ------------------------------------------
local function makeWindow(cfg)
	local width = (cfg.size and cfg.size.X) or 372
	local height = (cfg.size and cfg.size.Y) or 284
	local gui = new("ScreenGui", {
		Name = cfg.name or "UmbraUIWindow", ResetOnSpawn = false, IgnoreGuiInset = true, Enabled = true,
		DisplayOrder = cfg.order or 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	mountGui(gui)
	local win = new("Frame", {
		Name = "Window", Size = UDim2.fromOffset(width, height),
		Position = UDim2.new(0.5, (cfg.offset and cfg.offset.X) or 0, 0.5, (cfg.offset and cfg.offset.Y) or 0),
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(14, 14, 17), BorderSizePixel = 0,
		ClipsDescendants = true, Active = true, ZIndex = 1,
	}, gui)
	local winCorner = new("UICorner", { CornerRadius = UDim.new(0, 12) }, win)
	local winStroke = new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.1 }, win)
	local handle = new("Frame", {
		Name = "Handle", Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = Color3.fromRGB(17, 17, 21),
		BorderSizePixel = 0, Active = true, ZIndex = 2,
	}, win)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, handle)
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = T.stroke,
		BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 3,
	}, handle)
	local surface = new("TextButton", {
		Name = "DragSurface", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
		Text = "", AutoButtonColor = false, ZIndex = 2,
	}, handle)
	local dia = new("Frame", {
		Size = UDim2.fromOffset(9, 9), Position = UDim2.new(0, 15, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = T.text, Rotation = 45, BorderSizePixel = 0, ZIndex = 3,
	}, handle)
	new("UICorner", { CornerRadius = UDim.new(0, 2) }, dia)
	local titleLbl = new("TextLabel", {
		Size = UDim2.new(0, 172, 0, 16), Position = UDim2.new(0, 32, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1, Font = FONT_BOLD, Text = cfg.title or "UMBRA X", TextSize = 12,
		TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, handle)
	pcall(function()
		local tg = Instance.new("UIGradient")
		tg.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(139, 123, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(91, 200, 255)),
		})
		tg.Rotation = 0
		tg.Parent = titleLbl
	end)
	if cfg.version then
		new("TextLabel", {
			Size = UDim2.new(0, 50, 0, 12), Position = UDim2.new(0, 182, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1, Font = FONT_MED, Text = cfg.version, TextSize = 10, TextColor3 = T.sub,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
		}, handle)
	end
	local function iconBtn(glyph, rightOffset)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, rightOffset, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.fromRGB(28, 28, 33), BackgroundTransparency = 0.35, BorderSizePixel = 0,
			Text = glyph, Font = FONT_BOLD, TextSize = 14, TextColor3 = T.sub, AutoButtonColor = false, ZIndex = 3,
		}, handle)
		new("UICorner", { CornerRadius = UDim.new(0, 7) }, b)
		hover(b, { BackgroundTransparency = 0, TextColor3 = T.text }, { BackgroundTransparency = 0.35, TextColor3 = T.sub })
		return b
	end
	local minBtn = iconBtn("-", -64)
	local closeBtn = iconBtn("X", -34)
	local body = new("Frame", {
		Name = "Body", Position = UDim2.new(0, 0, 0, 32), Size = UDim2.new(1, 0, 1, -36),
		BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1,
	}, win)
	new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, body)
	local scroll = new("ScrollingFrame", {
		Name = "Scroll", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, ScrollBarImageColor3 = T.ghost, ScrollBarImageTransparency = 0.3,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ClipsDescendants = true,
	}, body)
	new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, scroll)
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	local scale = new("UIScale", { Scale = 0.86 }, win)
	if HAS_GROUP_TRANSPARENCY then win.GroupTransparency = 1 end
	local expanded = UDim2.fromOffset(width, height)
	local isMin, BALL, homePos = false, 54, win.Position
	local ballBtn = new("TextButton", {
		Name = "BallTap", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "",
		BorderSizePixel = 0, AutoButtonColor = false, Visible = false, ZIndex = 20,
	}, win)
	local ballArt = new("Frame", { Name = "Sigil", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 21 }, win)
	local ballEmblem = Icons["umbra2"] or Icons["umbra"]
	if ballEmblem then
		local ballImg = new("ImageLabel", {
			Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Image = ballEmblem, ScaleType = Enum.ScaleType.Fit, ZIndex = 21,
		}, ballArt)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, ballImg)
	end
	local function setMin(v)
		isMin = v
		minBtn.Text = v and "+" or "-"
		if v then
			homePos = win.Position
			body.Visible = false
			handle.Visible = false
			ballBtn.Visible = true
			ballArt.Visible = true
			pcall(function()
				winCorner.CornerRadius = UDim.new(0, BALL / 2)
				win.BackgroundColor3 = Color3.fromRGB(6, 6, 7)
				winStroke.Transparency = 0.75
			end)
			tw(win, 0.28, { Size = UDim2.fromOffset(BALL, BALL), Position = UDim2.new(0, 14 + BALL / 2, 0.5, 0) },
				Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		else
			ballBtn.Visible = false
			ballArt.Visible = false
			handle.Visible = true
			pcall(function()
				winCorner.CornerRadius = UDim.new(0, 12)
				win.BackgroundColor3 = Color3.fromRGB(14, 14, 17)
				winStroke.Transparency = 0.1
			end)
			tw(win, 0.34, { Size = expanded, Position = homePos }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.delay(0.28, function() if not isMin then body.Visible = true end end)
		end
	end
	onTap(ballBtn, function() setMin(false) end, 0.5)
	attachDrag(win, ballBtn)
	local function close()
		if cfg.onClose then pcall(cfg.onClose) end
		if HAS_GROUP_TRANSPARENCY then tw(win, 0.22, { GroupTransparency = 1 }, Enum.EasingStyle.Quad) end
		tw(scale, 0.22, { Scale = 1.03 }, Enum.EasingStyle.Quad)
		task.delay(0.17, function() gui:Destroy() end)
	end
	onTap(minBtn, function() setMin(not isMin) end, nil, true)
	onTap(closeBtn, close, nil, true)
	attachDrag(win, surface)
	-- entrance (verbatim)
	win.Position = win.Position + UDim2.fromOffset(0, 14)
	tw(win, 0.42, { Position = win.Position - UDim2.fromOffset(0, 14) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	tw(scale, 0.42, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	if HAS_GROUP_TRANSPARENCY then tw(win, 0.34, { GroupTransparency = 0 }) end
	return { gui = gui, win = win, scroll = scroll, setMin = setMin, close = close }
end

-- public API ---------------------------------------------------------------------
local UI = {}
function UI.new(title, version)
	local W = makeWindow({ name = "UmbraUI_" .. tostring(title), title = title, version = version, size = { X = 372, Y = 284 }, order = 100 })
	local list = W.scroll
	local order = 0
	local api = { gui = W.gui, win = W.win }
	local function rowBase()
		order = order + 1
		local r = new("Frame", {
			Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = T.panel, BorderSizePixel = 0, LayoutOrder = order,
		}, list)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, r)
		new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, r)
		return r
	end
	function api:Section(text)
		order = order + 1
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, Font = FONT_BOLD, Text = string.upper(text or ""),
			TextSize = 10, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, ZIndex = 2,
		}, list)
		return api
	end
	-- Toggle: EXACT addSwitchRow visuals + releaseRun (press-preview, DRAGGED scroll veto, animated).
	function api:Toggle(text, sub, default, iconName, cb)
		local row = rowBase()
		new("TextLabel", {
			Size = UDim2.new(1, -60, 0, 13), Position = UDim2.new(0, 10, 0, 6), BackgroundTransparency = 1,
			Font = FONT_MED, Text = text or "", TextSize = 13, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local subLbl = new("TextLabel", {
			Size = UDim2.new(1, -60, 0, 10), Position = UDim2.new(0, 10, 0, 19), BackgroundTransparency = 1,
			Font = FONT, Text = sub or "", TextSize = 10, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		if iconName then addRowIcon(row, iconName) end
		local track = new("Frame", {
			Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
			BackgroundColor3 = Color3.fromRGB(24, 24, 29), BorderSizePixel = 0,
		}, row)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, track)
		local stroke = new("UIStroke", { Color = T.ghost, Thickness = 1, Transparency = 0.4 }, track)
		local knob = new("Frame", {
			Size = UDim2.fromOffset(14, 14), Position = UDim2.new(0, 3, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.fromRGB(110, 110, 120), BorderSizePixel = 0, ZIndex = 2,
		}, track)
		new("UICorner", { CornerRadius = UDim.new(0, 7) }, knob)
		local state = default and true or false
		local function paint(on)
			tw(knob, 0.16, {
				Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
				BackgroundColor3 = on and Color3.fromRGB(12, 12, 14) or Color3.fromRGB(110, 110, 120),
			})
			tw(track, 0.16, { BackgroundColor3 = on and Color3.fromRGB(238, 238, 244) or Color3.fromRGB(24, 24, 29) })
			tw(stroke, 0.16, { Transparency = on and 0.9 or 0.4, Color = on and T.white or T.ghost })
			tw(subLbl, 0.16, { TextColor3 = on and T.text or T.sub })
		end
		paint(state)
		local click = new("TextButton", {
			Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
			AutoButtonColor = false, ZIndex = 2,
		}, row)
		onTap(click, function()
			state = not state
			paint(state)
			pcall(cb, state)
		end)
		return { row = row, set = function(on) state = on and true or false; paint(state) end }
	end
	function api:Button(text, cb)
		local b = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = T.panel, BorderSizePixel = 0, Text = "  " .. (text or ""),
			Font = FONT_MED, TextSize = 13, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left,
			AutoButtonColor = false, LayoutOrder = (function() order = order + 1 return order end)(), ZIndex = 2,
		}, list)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
		new("UIStroke", { Color = T.stroke, Thickness = 1, Transparency = 0.35 }, b)
		onTap(b, function() pcall(cb) end)
		return b
	end
	return api
end

return UI
