local _, ns = ...

local function Toggle(key, word, label)
	if word ~= "on" and word ~= "off" then
		ns.Print(label .. " is " .. (ns.Option(key) and "on" or "off") .. ".")
		return
	end
	ns.db.options[key] = word == "on"
	ns.Print(label .. " is now " .. word .. ".")
end

local function Status()
	local fix = ns.CraftShuffleFix
	ns.Print("gamepad UI is " .. (ns.GamepadUI() and "on" or "off") .. ".")
	local cs = "CraftShuffle is not loaded"
	if fix.installed then
		local tab = _G.CraftShuffle.Planner.shopTab
		if not ns.Option("craftShuffle") then cs = "CraftShuffle fix is off"
		elseif tab then cs = "CraftShuffle already added its tab; /reload with the gamepad UI on to keep it out"
		else cs = "CraftShuffle fix is ready" end
	elseif fix.unknown then cs = "this CraftShuffle version is new to Forguard, so it is left alone" end
	ns.Print(cs .. ".")
	local by = {}
	for _, addon in pairs(ns.Buttons.marked) do by[addon] = (by[addon] or 0) + 1 end
	for addon, n in pairs(by) do ns.Print(string.format("%s: %d skipped by the controller.", addon, n)) end
	for _, was in pairs(ns.Windows.moved) do ns.Print(was.addon .. ": its window is beside the one in use.") end
	for _, m in pairs(ns.Checker.found) do ns.Print(m.addon .. " changed " .. m.label .. ".") end
	for addon, n in pairs(ns.Blame.counts) do ns.Print(string.format("%s: blamed %d times since your last reload.", addon, n)) end
end

SLASH_FORGUARD1 = "/forguard"
SLASH_FORGUARD2 = "/fg"
SlashCmdList.FORGUARD = function(msg)
	if not ns.db then return end
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	if cmd == "" or cmd == "options" then
		ns.Options.Toggle()
	elseif cmd == "status" or cmd == "help" then
		Status()
		ns.Print("commands: /fg (options), /fg status, /fg list (CraftShuffle's shopping list), /fg log, /fg buttons on or off, /fg shuffle on or off, /fg dock on or off, /fg bags on or off, /fg warn on or off, /fg allow AddonName, /fg skip AddonName")
	elseif cmd == "list" then
		ns.CraftShuffleFix.Toggle()
	elseif cmd == "log" then
		local log = ns.db.log
		if #log == 0 then ns.Print("nothing noted yet.") end
		for i = math.max(1, #log - 14), #log do
			local e = log[i]
			ns.Print(string.format("%s %s: %s, %s", date("%m-%d %H:%M", e.t), e.kind, tostring(e.addon), e.text))
		end
	elseif cmd == "buttons" then
		Toggle("buttons", rest:lower(), "skipping addon buttons")
		if rest:lower() == "off" then ns.Buttons.Release() elseif rest:lower() == "on" then ns.Buttons.Scan() end
	elseif cmd == "shuffle" then
		Toggle("craftShuffle", rest:lower(), "the CraftShuffle fix")
		if rest:lower() == "on" or rest:lower() == "off" then ns.Print("type /reload for this to take full effect.") end
	elseif cmd == "dock" then
		Toggle("dock", rest:lower(), "moving other addons' windows beside the one in use")
		ns.Windows.Update()
	elseif cmd == "bags" then
		Toggle("fullBags", rest:lower(), "Controller Forever's full bag window at the auction house")
	elseif cmd == "warn" then
		Toggle("warn", rest:lower(), "the early warning")
	elseif (cmd == "allow" or cmd == "skip") and rest ~= "" then
		ns.db.allow[rest:lower()] = cmd == "allow" or nil
		if cmd == "allow" then ns.Buttons.Release(rest) else ns.Buttons.Scan() end
		ns.Print(cmd == "allow" and ("the controller can reach " .. rest .. "'s buttons again.") or ("the controller skips " .. rest .. "'s buttons."))
	else
		ns.Print("unknown command. Type /fg help for the list.")
	end
end
