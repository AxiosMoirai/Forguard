-- Looks at the values the controller depends on and notes which addon wrote them. Reads only.
-- It cannot see marks kept in local variables, or ones that only exist while code is running.
local _, ns = ...
local Checker = { found = {} }
ns.Checker = Checker

-- Calls visit(label, table, key, strong) for each value. strong: known to lead to blocked controls.
function Checker.Each(visit)
	local ah = _G.AuctionHouseFrame
	if type(ah) == "table" then
		for _, key in ipairs({ "numTabs", "selectedTab", "displayMode" }) do visit("the auction house's tabs", ah, key, true) end
		if type(ah.Tabs) == "table" then
			for i = 1, #ah.Tabs do visit("the auction house's tabs", ah.Tabs, i, true) end
		end
	end
	for _, key in ipairs({ "OpenAllBags", "CloseAllBags", "ToggleAllBags", "OpenBag", "OpenBackpack", "ToggleBackpack",
		"FRAME_THAT_OPENED_BAGS" }) do
		visit("how the game opens your bags (" .. key .. ")", _G, key, false)
	end
	for _, key in ipairs({ "ShowUIPanel", "HideUIPanel", "StaticPopup_Show", "CreateFrame" }) do
		visit("a function the game uses (" .. key .. ")", _G, key, false)
	end
	local mode, shared = _G.GamepadMode, _G.GamepadSharedUtility
	local focus = type(mode) == "table" and mode.FrameControlsManager
	if type(focus) == "table" then
		for _, key in ipairs({ "focusedFrame", "shownFrames", "isUIFocused", "topSuspendedFrame", "fallThroughCatcherActive" }) do
			visit("which window has the controller", focus, key, true)
		end
	end
	local binds = type(shared) == "table" and shared.InputBindingManager
	if type(binds) == "table" then
		for _, key in ipairs({ "bindingSetStack", "currentCoreBindingActive", "assumeCoreBindingsUsable" }) do
			visit("what the controller buttons do", binds, key, true)
		end
		if type(binds.bindingSetStack) == "table" then
			for i = 1, #binds.bindingSetStack do visit("what the controller buttons do", binds.bindingSetStack, i, true) end
		end
	end
	local nav = _G.SmartNavigation
	if type(nav) == "table" then
		for _, key in ipairs({ "currentButton", "activeInfo" }) do visit("where the controller cursor is", nav, key, true) end
	end
end

function Checker.Run()
	if not ns.GamepadUI() then return end
	local news = {}
	Checker.Each(function(label, tbl, key, strong)
		local addon = ns.Writer(tbl, key)
		if not addon then return end
		local id = addon .. "\1" .. label
		if Checker.found[id] then return end
		Checker.found[id] = { addon = addon, label = label, strong = strong }
		ns.Log("mark", addon, label .. " [" .. tostring(key) .. "], open: " .. ns.OpenWindows())
		if strong then news[addon] = news[addon] or label end
	end)
	Checker.warned = Checker.warned or {}
	for addon, label in pairs(news) do
		if ns.Option("warn") and not Checker.warned[addon] then
			Checker.warned[addon] = true
			ns.Print(string.format("|cffffd100%s|r changed %s. The controls may stick until you /reload.", addon, label))
		end
	end
end

ns.OnWindow(Checker.Run)
ns.On("PLAYER_ENTERING_WORLD", function() C_Timer.After(3, Checker.Run) end)
