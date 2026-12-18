-- UmbraXDiagPedestal - HEADLESS live inspector for the Shenron / Dragon Ball pedestal. No GUI.
-- Writes 0A/pedestal_dump.txt, copies it to the clipboard, and prints the top so you can screenshot.
-- Purpose: the dump proves there is NO client summon command, so I need to see what the pedestal object ACTUALLY
-- contains live (trigger parts, hidden prompts, click detectors, billboard buttons, the ShenronSpawn marker).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local LP = Players.LocalPlayer
pcall(function() repeat task.wait(0.25) until game:IsLoaded() end)
task.wait(1)

local lines = {}
local function add(s)
	lines[#lines + 1] = s
end
local function root()
	local ch = LP.Character
	if not ch then return end
	return ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChildOfClass("BasePart")
end
local hrp = root()
local myPos = hrp and hrp.Position or Vector3.zero

add("=== UmbraXDiagPedestal ===")
add("place=" .. tostring(game.PlaceId) .. " job=" .. tostring(game.JobId):sub(1, 8))
add("player pos=" .. tostring(myPos))

-- player state
add("-- LocalPlayer attributes --")
pcall(function()
	for k, v in pairs(LP:GetAttributes()) do
		add("  attr " .. k .. " = " .. tostring(v))
	end
end)
pcall(function()
	local st = LP:FindFirstChild("Stats")
	local db = st and st:FindFirstChild("DragonBalls")
	local zk = st and st:FindFirstChild("ZenkaiBoost")
	add("  Stats.DragonBalls = " .. (db and tostring(db.Value) or "nil"))
	add("  Stats.ZenkaiBoost = " .. (zk and tostring(zk.Value) or "nil"))
	local items = st and st:FindFirstChild("Items")
	local rs = items and items:FindFirstChild("RadarScan")
	add("  Stats.Items.RadarScan = " .. (rs and tostring(rs.Value) or "nil"))
end)

-- 1) every object in workspace.Map whose name mentions the relevant keywords
add("-- workspace.Map keyword objects (Shenron/Pedestal/Dragon/Wish/Spawn) --")
local map = workspace:FindFirstChild("Map")
local function posOf(inst)
	if inst:IsA("BasePart") then return inst.Position end
	local ok, pv = pcall(function() return inst:GetPivot().Position end)
	if ok then return pv end
end
pcall(function()
	if not map then add("  NO workspace.Map"); return end
	for _, d in ipairs(map:GetDescendants()) do
		local nm = d.Name
		if nm:find("Shenron", 1, true) or nm:find("Pedestal", 1, true) or nm:find("Dragon", 1, true)
			or nm:find("Wish", 1, true) or nm:find("Spawn", 1, true) then
			local p = posOf(d)
			local dist = p and math.floor((p - myPos).Magnitude) or -1
			add(string.format("  %s | %s | dist=%d", d.ClassName, nm, dist))
		end
	end
end)

-- 2) ALL ProximityPrompts in the ENTIRE workspace (no distance filter) with full props
add("-- ALL ProximityPrompts in workspace (whole bundle) --")
pcall(function()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			local host = d.Parent
			local hp = host and posOf(host)
			local dist = hp and math.floor((hp - myPos).Magnitude) or -1
			local path = {}
			local n = d
			for _ = 1, 6 do
				n = n and n.Parent
				if not n then break end
				table.insert(path, 1, n.Name)
			end
			add(string.format("  [%s] act='%s' obj='%s' hold=%s maxdist=%s enabled=%s key=%s dist=%d",
				table.concat(path, "/"):sub(1, 70), tostring(d.ActionText), tostring(d.ObjectText),
				tostring(d.HoldDuration), tostring(d.MaxActivationDistance), tostring(d.Enabled),
				tostring(d.KeyboardKeyCode), dist))
		end
	end
end)

-- 2b) ALL ClickDetectors in the ENTIRE workspace
add("-- ALL ClickDetectors in workspace --")
pcall(function()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ClickDetector") then
			local host = d.Parent
			local hp = host and posOf(host)
			local dist = hp and math.floor((hp - myPos).Magnitude) or -1
			add(string.format("  ClickDetector on %s dist=%d maxdist=%s", tostring(host and host:GetFullName()), dist, tostring(d.MaxActivationDistance)))
		end
	end
end)

-- 2c) PlayerGui buttons that could BE the Interact (the on-screen button may be a GUI, not a world prompt)
add("-- PlayerGui buttons named Interact/Prompt/Wish/Shenron --")
pcall(function()
	local pg = LP:FindFirstChild("PlayerGui") or LP:WaitForChild("PlayerGui", 5)
	if not pg then add("  no PlayerGui"); return end
	for _, d in ipairs(pg:GetDescendants()) do
		if (d:IsA("TextButton") or d:IsA("ImageButton")) then
			local t = (d:IsA("TextButton") and d.Text) or ""
			if d.Name:find("Interact", 1, true) or d.Name:find("Prompt", 1, true) or d.Name:find("Wish", 1, true)
				or d.Name:find("Shenron", 1, true) or t:find("Interact", 1, true) or t:find("Wish", 1, true) then
				add(string.format("  %s | name='%s' text='%s' visible=%s", d:GetFullName():sub(1, 70), d.Name, t, tostring(d.Visible)))
			end
		end
	end
end)

-- 4) the tagged Pedestal models: full descendant tree (depth-limited)
add("-- Pedestal tagged models: full tree --")
pcall(function()
	local peds = CS:GetTagged("Pedestal")
	add("  tag 'Pedestal' count = " .. #peds)
	for pi, ped in ipairs(peds) do
		local pp = posOf(ped)
		add(string.format("  PEDESTAL[%d] name='%s' class=%s dist=%d", pi, ped.Name, ped.ClassName,
			pp and math.floor((pp - myPos).Magnitude) or -1))
		for _, a in pairs(ped:GetAttributes()) do add("    ped attr " .. tostring(a)) end
		local cnt = 0
		for _, d in ipairs(ped:GetDescendants()) do
			cnt = cnt + 1
			if cnt > 80 then add("    ...(truncated)"); break end
			local depth = 0
			local n = d
			while n and n ~= ped do
				depth = depth + 1
				n = n.Parent
			end
			local ind = string.rep("  ", depth + 1)
			local extra = ""
			if d:IsA("BasePart") then
				extra = " size=" .. tostring(d.Size) .. " anchored=" .. tostring(d.Anchored)
			end
			local attrs = ""
			for k, v in pairs(d:GetAttributes()) do
				attrs = attrs .. " @" .. k .. "=" .. tostring(v)
			end
			add(string.format("  %s%s: %s%s%s", ind, d.ClassName, d.Name, extra, attrs))
		end
	end
end)

-- 5) also dump any model named containing "Pedestal Balls" anywhere (in case not tagged)
add("-- models named *Pedestal* anywhere in workspace --")
pcall(function()
	for _, d in ipairs(workspace:GetDescendants()) do
		if (d:IsA("Model") or d:IsA("Folder")) and d.Name:find("Pedestal", 1, true) then
			add("  " .. d.ClassName .. " " .. d:GetFullName())
		end
	end
end)

local out = table.concat(lines, "\n")
pcall(function()
	makefolder("0A")
	writefile("0A/pedestal_dump.txt", out)
end)
pcall(setclipboard, out)
-- print the whole thing too (he can screenshot); cap to keep console readable
for i = 1, math.min(#lines, 60) do
	print(lines[i])
end
print("... total lines=" .. #lines .. "  SAVED 0A/pedestal_dump.txt  CLIP=" .. #out)
return out
