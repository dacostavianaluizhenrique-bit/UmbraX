-- ============================================================
--  UmbraUI - personal GUI library (additive, standalone file)
--  Load it and build panels with calls; never regenerate the GUI.
--    local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/dacostavianaluizhenrique-bit/UmbraX/main/UmbraUI.lua"))()
--    local win = UI:new("UmbraX")
--    win:Section("TRAINING")
--    win:Toggle("Auto Train", false, function(on) end)
--    win:Button("Save", function() end)
--    win:Slider("Range", 20, 300, 160, function(v) end)
--  Design rules (fix the bugs that kept happening):
--   * Title X / - buttons are placed OUTSIDE the drag surface so they always get their own taps.
--   * Buttons fire on MouseButton1Click AND a press->release tap, so whichever signal the executor
--     delivers, the action runs once (idempotent guards included).
--   * Toggles preview the knob on press, and COMMIT on release only if the finger did not travel
--     (a scroll moves -> cancels), so scroll never flips anything and a tap is instant, not twitchy.
-- ============================================================
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LP = Players.LocalPlayer

local FONT = Enum.Font.GothamMedium
local FONT_B = Enum.Font.GothamBold
local C = {
	bg = Color3.fromRGB(17, 17, 21), panel = Color3.fromRGB(24, 24, 29),
	hi = Color3.fromRGB(34, 34, 41), white = Color3.fromRGB(238, 238, 244),
	text = Color3.fromRGB(224, 224, 232), sub = Color3.fromRGB(120, 120, 132),
	knobOff = Color3.fromRGB(110, 110, 120), knobOn = Color3.fromRGB(12, 12, 14),
	stroke = Color3.fromRGB(46, 46, 56),
}

local function tw(inst, t, props)
	pcall(function()
		TweenService:Create(inst, TweenInfo.new(t or 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
	end)
end
local function corner(inst, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 8); c.Parent = inst; return c
end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local UI = {}

-- pick the best mount parent (executor layer that receives touch first)
local function mountParent()
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and h then return h end
	if LP:FindFirstChild("PlayerGui") then return LP:FindFirstChild("PlayerGui") end
	return game:GetService("CoreGui")
end

function UI:new(title)
	local root = new("ScreenGui", {
		Name = "UmbraUI_" .. tostring(title), ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true,
		DisplayOrder = 100,
	}, mountParent())

	local win = new("Frame", {
		Size = UDim2.fromOffset(360, 300), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true,
	}, root)
	corner(win, 12)

	-- title bar: drag surface spans the LEFT only; buttons reserved on the RIGHT (never overlapped)
	local handle = new("Frame", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.panel, BorderSizePixel = 0, ZIndex = 3,
	}, win)
	corner(handle, 12)
	local drag = new("TextButton", {
		Size = UDim2.new(1, -90, 1, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 4,
	}, handle)
	new("TextLabel", {
		Size = UDim2.new(1, -110, 1, 0), Position = UDim2.new(0, 14, 0, 0), BackgroundTransparency = 1,
		Font = FONT_B, TextSize = 15, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
		Text = title or "Umbra", ZIndex = 5,
	}, handle)

	-- body scroll
	local body = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -40), Position = UDim2.new(0, 0, 0, 36), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.stroke,
		ScrollBarImageTransparency = 0.4, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 1, -40), ZIndex = 1,
	}, win)
	new("UIListLayout", {
		Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder,
	}, body)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, body)

	local order = 0
	local self = {}

	-- drag (title) --
	local dragging, dragStart, startPos
	drag.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			startPos = win.Position
		end
	end)
	drag.InputEnded:Connect(function() dragging = false end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local d = input.Position - dragStart
			win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)

	-- universal button wiring: fire on Click + on a real tap (press then release without travel)
	local function bindPress(btn, cb)
		local down, downX, downY, fired
		local function isPtr(i)
			local u = i and i.UserInputType
			return u == Enum.UserInputType.MouseButton1 or u == Enum.UserInputType.Touch
		end
		btn.InputBegan:Connect(function(i)
			if isPtr(i) then down = true; fired = false; downX, downY = i.Position.X, i.Position.Y end
		end)
		btn.InputEnded:Connect(function(i)
			if not isPtr(i) then return end
			down = false
			if i.Position and downX then
				local dx, dy = i.Position.X - downX, i.Position.Y - downY
				if (dx * dx + dy * dy) <= 144 and not fired then -- <=12px = a tap
					fired = true
					cb()
				end
			end
		end)
		btn.MouseButton1Click:Connect(function()
			if not fired then
				fired = true
				cb()
			end
			-- reset the one-shot so the NEXT tap works
			task.defer(function() fired = false end)
		end)
	end

	local function iconBtn(glyph, xoff, cb)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, xoff, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = C.panel, BackgroundTransparency = 0.3, BorderSizePixel = 0, Text = glyph,
			Font = FONT_B, TextSize = 15, TextColor3 = C.sub, AutoButtonColor = false, ZIndex = 5,
		}, handle)
		corner(b, 7)
		bindPress(b, cb)
		return b
	end

	-- close + minimize (self-contained; gui destroy is idempotent)
	local minimized = false
	local ball
	local function restore()
		if ball then ball:Destroy(); ball = nil end
		win.Visible = true
		minimized = false
	end
	local function minimize()
		if minimized then return end
		minimized = true
		win.Visible = false
		ball = new("TextButton", {
			Size = UDim2.fromOffset(36, 36), Position = UDim2.fromScale(0.04, 0.5), BackgroundColor3 = Color3.fromRGB(6, 6, 7),
			BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 200,
		}, root)
		corner(ball, 18)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, ball)
		bindPress(ball, restore)
	end
	iconBtn("X", -28, function() root:Destroy() end)
	iconBtn("-", -58, minimize)

	function self:Section(text)
		order = order + 1
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = FONT_B, TextSize = 11,
			TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(text or ""),
			LayoutOrder = order, ZIndex = 2,
		}, body)
		return self
	end

	function self:Button(text, cb)
		order = order + 1
		local b = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C.panel, BorderSizePixel = 0, Text = "  " .. (text or ""),
			Font = FONT, TextSize = 13, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
			AutoButtonColor = false, LayoutOrder = order, ZIndex = 2,
		}, body)
		corner(b, 8)
		bindPress(b, function() pcall(cb) end)
		return b
	end

	function self:Toggle(text, default, cb)
		order = order + 1
		local state = default and true or false
		local row = new("Frame", {
			Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.panel, BorderSizePixel = 0, LayoutOrder = order, ZIndex = 2,
		}, body)
		corner(row, 8)
		new("TextLabel", {
			Size = UDim2.new(1, -60, 1, 0), Position = UDim2.new(0, 12, 0, 0), BackgroundTransparency = 1,
			Font = FONT, TextSize = 13, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
			Text = text or "", ZIndex = 3,
		}, row)
		local track = new("Frame", {
			Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
			BorderSizePixel = 0, ZIndex = 3,
		}, row)
		corner(track, 10)
		local knob = new("Frame", {
			Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
			BorderSizePixel = 0, ZIndex = 4,
		}, track)
		corner(knob, 7)
		local function paint(on)
			tw(knob, 0.16, {
				Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
				BackgroundColor3 = on and C.knobOn or C.knobOff,
			})
			tw(track, 0.16, { BackgroundColor3 = on and C.white or C.panel })
		end
		paint(state)
		local click = new("TextButton", {
			Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 5,
		}, row)
		local downX, downY, downState
		click.InputBegan:Connect(function(i)
			local u = i and i.UserInputType
			if u == Enum.UserInputType.MouseButton1 or u == Enum.UserInputType.Touch then
				downX, downY = i.Position.X, i.Position.Y
				downState = not state
				paint(downState) -- preview
			end
		end)
		click.InputEnded:Connect(function(i)
			local u = i and i.UserInputType
			if u ~= Enum.UserInputType.MouseButton1 and u ~= Enum.UserInputType.Touch then return end
			if downX and downY and i.Position then
				local dx, dy = i.Position.X - downX, i.Position.Y - downY
				if (dx * dx + dy * dy) <= 144 then
					-- clean tap (no travel) -> commit
					state = downState
					pcall(cb, state)
				else
					-- scroll/drag -> revert preview, never commit
					paint(state)
				end
			end
			downX, downY, downState = nil, nil, nil
		end)
		-- click fallback (some executors only send this)
		click.MouseButton1Click:Connect(function()
			if downState ~= nil then return end -- release path already handled
			state = not state
			paint(state)
			pcall(cb, state)
		end)
		return { row = row, set = function(on) state = on and true or false; paint(state) end }
	end

	function self:Slider(text, mn, mx, val, cb)
		order = order + 1
		local hold = new("Frame", {
			Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 2,
		}, body)
		new("TextLabel", {
			Size = UDim2.new(1, -60, 0, 14), BackgroundTransparency = 1, Font = FONT, TextSize = 12,
			TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = text or "", ZIndex = 3,
		}, hold)
		local valLbl = new("TextLabel", {
			Size = UDim2.new(0, 52, 0, 14), Position = UDim2.new(1, -56, 0, 0), BackgroundTransparency = 1,
			Font = FONT, TextSize = 12, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3,
		}, hold)
		local track = new("Frame", {
			Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 0, 26), BackgroundColor3 = C.stroke,
			BorderSizePixel = 0, ZIndex = 3,
		}, hold)
		corner(track, 2)
		local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.white, BorderSizePixel = 0, ZIndex = 4 }, track)
		corner(fill, 2)
		local function set(v)
			v = math.clamp(v, mn, mx)
			local p = (v - mn) / (mx - mn)
			fill.Size = UDim2.new(p, 0, 1, 0)
			valLbl.Text = tostring(math.floor(v + 0.5))
			pcall(cb, v)
		end
		local down = false
		local function fromX(x)
			local p = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
			set(mn + (mx - mn) * p)
		end
		track.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
				down = true; fromX(i.Position.X)
			end
		end)
		UserInputService.InputChanged:Connect(function(i)
			if down and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
				fromX(i.Position.X)
			end
		end)
		UserInputService.InputEnded:Connect(function() down = false end)
		set(val or mn)
		return { set = set }
	end

	return self
end

return UI
