-- UmbraXDiagShenron - HEADLESS live recorder. Run it, then WALK TO THE PEDESTAL and spawn Shenron yourself.
-- It logs EVERYTHING that happens at that moment: which ProximityPrompt shows/gets triggered (the summon prompt),
-- the Shenron attribute flip, the server ShowShenronWishes event, and any new Wish GUI. Writes 0A/shenron_live.txt
-- continuously + copies to clipboard at the end. No GUI.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local PS = game:GetService("ProximityPromptService")
local LP = Players.LocalPlayer
pcall(function() repeat task.wait(0.25) until game:IsLoaded() end)
task.wait(1)

local net
pcall(function() net = require(RS.Modules.Library.Network) end)

local lines = {}
local t0 = os.clock()
local function add(s)
	local stamp = string.format("%.1fs", os.clock() - t0)
	lines[#lines + 1] = stamp .. " | " .. s
	print(stamp .. " | " .. s)
	pcall(function()
		makefolder("0A")
		writefile("0A/shenron_live.txt", table.concat(lines, "\n"))
	end)
end
local function pathOf(inst)
	local names = {}
	local n = inst
	for _ = 1, 8 do
		if not n then break end
		table.insert(names, 1, n.Name)
		n = n.Parent
	end
	return table.concat(names, "/")
end

add("=== UmbraXDiagShenron live recorder (90s). Walk to the pedestal and spawn Shenron NOW. ===")
add("place=" .. tostring(game.PlaceId) .. " job=" .. tostring(game.JobId):sub(1, 8))

-- baseline: every ProximityPrompt currently in the world
add("-- baseline ProximityPrompts --")
pcall(function()
	local c = 0
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			c = c + 1
			if c <= 40 then
				add(string.format("  BASE P: %s act='%s' enabled=%s", pathOf(d):sub(1, 70), tostring(d.ActionText), tostring(d.Enabled)))
			end
		end
	end
	add("  baseline prompt count = " .. c)
end)

-- WATCHERS
PS.PromptShown:Connect(function(pr)
	pcall(function()
		add(string.format("PROMPT SHOWN: %s | act='%s' obj='%s' hold=%s maxd=%s key=%s",
			pathOf(pr):sub(1, 70), tostring(pr.ActionText), tostring(pr.ObjectText), tostring(pr.HoldDuration),
			tostring(pr.MaxActivationDistance), tostring(pr.KeyboardKeyCode)))
	end)
end)
PS.PromptHidden:Connect(function(pr)
	pcall(function() add("PROMPT HIDDEN: " .. pathOf(pr):sub(1, 70)) end)
end)
PS.PromptTriggered:Connect(function(pr)
	pcall(function()
		add(string.format(">>> PROMPT TRIGGERED: %s | act='%s' <<<", pathOf(pr):sub(1, 80), tostring(pr.ActionText)))
	end)
end)

-- new instances appearing (Shenron model, Wish gui, spawn markers)
workspace.DescendantAdded:Connect(function(d)
	pcall(function()
		local nm = d.Name
		if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("ScreenGui")
			or nm:find("Shenron", 1, true) or nm:find("Wish", 1, true) or nm:find("Pedestal", 1, true) then
			add("ADDED: " .. d.ClassName .. " " .. pathOf(d):sub(1, 80))
			if d:IsA("ProximityPrompt") then
				add("   -> act='" .. tostring(d.ActionText) .. "' hold=" .. tostring(d.HoldDuration) .. " maxd=" .. tostring(d.MaxActivationDistance))
			end
		end
	end)
end)

-- attribute flips
for _, key in ipairs({ "Shenron", "ShenronCameraControl", "Cutscene" }) do
	local ok = pcall(function()
		LP:GetAttributeChangedSignal(key):Connect(function()
			add("ATTR " .. key .. " = " .. tostring(LP:GetAttribute(key)))
		end)
	end)
	if ok then add("watching attr " .. key .. " (now=" .. tostring(LP:GetAttribute(key)) .. ")") end
end

-- server -> client wish events
pcall(function()
	net:BindEvents({
		["ShowShenronWishes"] = function() add(">>> EVENT ShowShenronWishes <<<") end,
		["HideShenronWishes"] = function() add("EVENT HideShenronWishes") end,
	})
	add("bound ShowShenronWishes/HideShenronWishes")
end)

-- when the Wish ScreenGui shows up, dump its button tree once
local dumpedWish = false
local function dumpWish()
	if dumpedWish then return end
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return end
	for _, g in ipairs(pg:GetDescendants()) do
		if g.Name == "Wish" and g:IsA("ScreenGui") then
			dumpedWish = true
			add("WISH GUI FOUND: " .. pathOf(g):sub(1, 80))
			local n = 0
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("TextButton") or d:IsA("ImageButton") then
					n = n + 1
					if n <= 40 then
						add(string.format("  BTN %s text='%s' name='%s'", pathOf(d):sub(1, 60), tostring(d.Text), d.Name))
					end
				end
			end
			break
		end
	end
end
game:GetService("RunService").Heartbeat:Connect(dumpWish)

add("recording... spawn Shenron now. Stops in 90s.")
for _ = 1, 90 do
	task.wait(1)
	dumpWish()
end

local out = table.concat(lines, "\n")
pcall(setclipboard, out)
add("=== DONE. lines=" .. #lines .. " saved 0A/shenron_live.txt + clipboard ===")
return out
