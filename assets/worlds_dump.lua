-- ============================================================================
-- WORLDS + ZENKAI DUMP (standalone)
--
-- Raw TeleportService is blocked by the game and the ZENKAI button is a
-- placeholder, so to make Auto Train travel worlds and Auto Zenkai actually
-- fire, I need the game's OWN controls. Open the WORLDS menu, then run this.
--
-- It dumps, under PlayerGui.PlayerInterface:
--   * every clickable button (TextButton/ImageButton) - Name + Text, so I can
--     find the world-travel buttons (Beerus / Hell / Gravity Chamber)
--   * every RemoteEvent / BindableEvent (the real zenkai trigger is a remote)
--   * every node whose name/text mentions zenkai / world / beerus / hell / gravity
-- Copies to clipboard. Paste it back.
-- ============================================================================

local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local pg = lp:FindFirstChild("PlayerGui")
local pi = pg and pg:FindFirstChild("PlayerInterface")

local report = {}
local function add(l)
	report[#report + 1] = l
end

if not pi then
	add("PlayerGui.PlayerInterface NOT FOUND (open the menu first?)")
else
	local ok, d = pcall(function()
		return pi:GetDescendants()
	end)
	if not ok then
		add("could not enumerate PlayerInterface")
	else
		add("== PlayerInterface descendants: " .. #d .. " ==")
		add("")
		add("== CLICKABLE BUTTONS (open WORLDS menu first!) ==")
		local nb = 0
		for _, x in ipairs(d) do
			if x:IsA("TextButton") or x:IsA("ImageButton") then
				nb = nb + 1
				if nb > 400 then
					add("... (truncated)")
					break
				end
				local t
				pcall(function()
					t = x.Text
				end)
				add("  " .. x.ClassName .. " · " .. x:GetFullName() .. (t and t ~= "" and ('  TEXT="' .. t .. '"') or ""))
			end
		end
		add("")
		add("== REMOTES / BINDABLES ==")
		local nr = 0
		for _, x in ipairs(d) do
			if x:IsA("RemoteEvent") or x:IsA("BindableEvent") or x:IsA("RemoteFunction") then
				nr = nr + 1
				add("  " .. x.ClassName .. " · " .. x:GetFullName())
			end
		end
		if nr == 0 then
			add("  (none inside PlayerInterface - remotes are in ReplicatedStorage)")
		end
		add("")
		add("== KEYWORD NODES (zenkai/world/beerus/hell/gravity/travel) ==")
		local nk = 0
		for _, x in ipairs(d) do
			local low = string.lower(x.Name)
			local t
			pcall(function()
				if x:IsA("TextLabel") or x:IsA("TextButton") then
					t = x.Text
				end
			end)
			local hit = string.find(low, "zenkai") or string.find(low, "world") or string.find(low, "beerus")
				or string.find(low, "hell") or string.find(low, "gravity") or string.find(low, "travel")
				or (type(t) == "string" and (string.find(string.lower(t), "zenkai") or string.find(string.lower(t), "beerus")
					or string.find(string.lower(t), "hell") or string.find(string.lower(t), "gravity")))
			if hit then
				nk = nk + 1
				local line = "  " .. x.ClassName .. " · " .. x:GetFullName()
				if t and t ~= "" then
					line = line .. '  TEXT="' .. t .. '"'
				end
				-- disabled state matters for the zenkai button
				pcall(function()
					if x:IsA("GuiButton") then
						line = line .. "  AutoButtonColor=" .. tostring(x.AutoButtonColor)
					end
				end)
				add(line)
			end
		end
		if nk == 0 then
			add("  (none)")
		end
	end
end

local text = table.concat(report, "\n")
local okClip = pcall(function()
	setclipboard(text)
end)
print("[worlds-dump] bytes=" .. #text .. " clipboard=" .. (okClip and "COPIED" or "FAILED"))
local CHUNK, part = 1800, 0
for i = 1, #text, CHUNK do
	part = part + 1
	print("[report " .. part .. "] " .. text:sub(i, i + CHUNK - 1))
end
print("[worlds-dump] DONE. Paste it to me.")
