-- Forguard's own window: what it is doing now, and each addon's fixes with their switches.
-- A fix is one line in SECTIONS; an addon Forguard meets on its own (skipped buttons) gets a section by itself.
-- Sections are sorted by place. A fix belongs to the window it changes, so an addon can have a section in two places.
local _, ns = ...
local Options = {}
ns.Options = Options

local ICON = "Interface\\Icons\\INV_Shield_06"
local NAMES = { ForeverProfiteer = "Forever Profiteer", ControllerForever = "Controller Forever", Posty_Forever = "Posty Forever" }
function Options.Name(addon) return NAMES[addon] or (addon:gsub("_", " ")) end

---------------------------------------------------------------------------
-- Looks shared by Forguard's windows
---------------------------------------------------------------------------
local skinned = setmetatable({}, { __mode = "k" })

-- The shared colors, while another of our addons brings them; otherwise Forguard's own.
local function Paint(f, soft)
	local shared = ns.Option("follow") and AxiosMoiraiShared
	local r, g, b = nil, nil, nil
	if shared then r, g, b = shared:Color("bg") end
	if r then
		f:SetBackdropColor(r, g, b, soft and 0.9 or 0.97)
		f:SetBackdropBorderColor(shared:Color("border"))
	else
		f:SetBackdropColor(0.05, 0.035, 0.025, soft and 0.9 or 0.97)
		f:SetBackdropBorderColor(0.62, 0.45, 0.22, 1)
	end
end

function ns.Repaint()
	for f, how in pairs(skinned) do Paint(f, how == "soft") end
	Options.Refresh()
end

-- With several of our addons, "Bumpers change: Tabs" puts the bigger step on L1 and R1 here too. Alone it is L2 and R2.
local SWAP = { PADLTRIGGER = "PADLSHOULDER", PADRTRIGGER = "PADRSHOULDER", PADLSHOULDER = "PADLTRIGGER", PADRSHOULDER = "PADRTRIGGER" }
local function Shoulder(button)
	local shared = AxiosMoiraiShared
	return shared:Several() and ns.Option("follow") and shared:Get("bumpers") == "tabs" and SWAP[button] or button
end

function ns.Skin(f, soft)
	if not f.SetBackdrop then return end
	f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = soft and 12 or 16,
		insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	skinned[f] = soft and "soft" or "full"
	Paint(f, soft)
end

function ns.RowButton(parent)
	local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	ns.Skin(b, true)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	b.text:SetPoint("LEFT", 14, 0)
	b.text:SetJustifyH("LEFT")
	b.value = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	b.value:SetPoint("RIGHT", -14, 0)
	b.value:SetJustifyH("RIGHT")
	local light = b:CreateTexture(nil, "HIGHLIGHT")
	light:SetPoint("TOPLEFT", 4, -4)
	light:SetPoint("BOTTOMRIGHT", -4, 4)
	light:SetColorTexture(1, 0.82, 0, 0.14)
	return b
end

---------------------------------------------------------------------------
-- What the window says
---------------------------------------------------------------------------
local function Loaded(addon)
	local fn = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	if type(fn) ~= "function" then return false end
	local ok, yes = pcall(fn, addon)
	return ok and yes and true or false
end

-- Installed, but turned off in the game's list of addons (for this character, or by an addon that switches sets of them).
local function TurnedOff(addon)
	local ok, there = pcall(function() return C_AddOns.DoesAddOnExist(addon) end)
	return ok and there and not Loaded(addon) or false
end
local function OffNow() return "|cffffd100This addon is turned off.|r Its fixes wait until it is on again." end

local function Skipped(addon)
	local n = 0
	for _, owner in pairs(ns.Buttons.marked) do if owner == addon then n = n + 1 end end
	return n
end

local function MovedOf(addon)
	for f, was in pairs(ns.Windows.moved) do if was.addon == addon and ns.Windows.Shown(f) then return true end end
	return false
end

local function Blocks()
	local n, who = 0, nil
	for addon, count in pairs(ns.Blame.counts) do n = n + count who = who or addon end
	return n, who
end

local DOCK = function() ns.Windows.Update() end
local AT_AH = "Nothing to do right now. It works while the auction house is open."

local PLACES = {
	{ key = "ah", name = "Auction House", now = "Fixes for the auction house and the addons that work there." },
	{ key = "bags", name = "Bags and Bank", now = "Fixes for your bags and the bank." },
	{ key = "mail", name = "Mail", now = "Fixes for the mailbox." },
	{ key = "other", name = "Other Windows", now = "Fixes for the vendor, trainers and professions." },
}
local PLACE_OF = { ["auction house"] = "ah", bank = "bags", ["guild bank"] = "bags", bags = "bags", mail = "mail" }
local KNOWN = { Posty_Forever = "mail" } -- met by versions that didn't note the window

local SECTIONS = {
	{ addon = "ForeverProfiteer", place = "ah", rows = {
		{ option = "titleButtons", text = "Other addons' buttons in its title bar", help = "Blizzard's window, Shuffle list, CraftProfit Scan and Disenchantry, left of Dashboard." },
		{ option = "flyout", text = "Fold them into one button", help = "One \"Other addons\" button that opens a list, instead of a button for each. Off shows them side by side when there is room. At Blizzard's window the button sits below the tabs; off leaves only Shuffle list there." },
		{ option = "padMenu", text = "L3 opens a menu of other addons", help = "From there the controller also gets into their windows. It works at Blizzard's window too. While the auction house is open, L3 does this instead of its usual job." },
		{ option = "padFirst", text = "Controller starts in its window", help = "At the auction house the controller goes straight to Forever Profiteer, without a press on the D-pad first. Circle then closes its window before the others." },
		{ option = "closeWith", text = "Close it with the auction house", help = "When the auction house closes, its window closes too, unless you already had it open before." },
		{ option = "dock", text = "Move other addons' windows beside it", after = DOCK, help = "Windows made to stand beside Blizzard's auction house stand beside this one. They switch sides when there is no room." },
		{ option = "front", text = "Keep it in front when you click those", help = "Its window steps behind whenever you click another addon's. This keeps it in front when the click was on a window that doesn't cover it." },
		{ option = "wayBack", text = "Hide its button on Blizzard's window behind it", after = function() ns.Windows.WayBack() end, help = "The Forever Profiteer button on Blizzard's window would show through on top of this one. It is there again when you switch to Blizzard's window." },
		{ option = "tips", text = "Keep item tooltips off those windows", help = "A tooltip goes to the nearest free place, a little smaller if only that fits." },
		{ option = "searches", text = "Send other addons' searches here", help = "Searches from Polestar, CraftProfit and CraftShuffle show on its Search tab." } },
		now = function()
			if not ns.CraftShuffleFix.inUse then return AT_AH end
			local n = 0
			for _, was in pairs(ns.Windows.moved) do if was then n = n + 1 end end
			return string.format("|cff7ddc7dIn use.|r %d buttons added, %d windows moved beside it.", #(ns.CraftShuffleFix.row or {}), n)
		end },
	{ addon = "Polestar", place = "ah", rows = {
		{ option = "dockPolestar", text = "Move its list beside Forever Profiteer", after = DOCK, help = "Its auction list stands beside the window you use, not beside Blizzard's." },
		{ option = "starTips", text = "Keep item tooltips off its list", help = "An item's tooltip, and the one you wear beside it, go to free space next to the list instead of on top of it." },
		{ option = "handOver", text = "The auction house gets the controller first", help = "Polestar's list opens with the auction house and would take the controller. Reach it with L3 instead." } },
		now = function() return MovedOf("Polestar") and "|cff7ddc7dIn use.|r Its list is beside Forever Profiteer." or AT_AH end },
	{ addon = "CraftProfit", place = "ah", rows = {
		{ option = "dockCraftProfit", text = "Move its list beside Forever Profiteer", after = DOCK, help = "Its shopping list stands beside the window you use, not beside Blizzard's." },
		{ option = "craftButtons", text = "Its buttons in Forever Profiteer's title bar", help = "Its own buttons sit inside Blizzard's window, behind Forever Profiteer." } },
		now = function() return MovedOf("CraftProfit") and "|cff7ddc7dIn use.|r Its list is beside Forever Profiteer." or AT_AH end },
	{ addon = "CraftShuffle", place = "ah", rows = {
		{ option = "craftShuffle", text = "Keep it out of Blizzard's window", reload = true, help = "Its tab in the auction house window can leave the controls stuck. Its list opens in a window of its own instead. Needs a /reload." } },
		now = function()
			local fix = ns.CraftShuffleFix
			if fix.unknown then return "|cffff8060Left alone.|r This version is new to Forguard." end
			local planner = fix.installed and _G.CraftShuffle.Planner
			if planner and planner.shopTab then return "|cffff8060Its tab is in Blizzard's window.|r Type /reload to keep it out." end
			return planner and ns.Option("craftShuffle") and "|cff7ddc7dReady.|r No tab in Blizzard's window." or "This fix is off."
		end },
	{ addon = "Disenchantry", place = "ah", rows = {
		{ option = "disenchantry", text = "Open its auction list beside Forever Profiteer", help = "Its list sits inside Blizzard's window. This lends it a window of its own, without pressing its tab." },
		{ allow = "Disenchantry" } },
		now = function()
			local w = ns.Disenchantry.Window()
			if ns.Windows.Shown(w) then return "|cff7ddc7dIn use.|r Its list is open beside Forever Profiteer." end
			return Skipped("Disenchantry") > 0 and Skipped("Disenchantry") .. " of its buttons are skipped by the controller." or AT_AH
		end },
	{ addon = "ControllerForever", place = "bags", rows = {
		{ option = "bagTips", text = "Item tooltips beside the bags", help = "At the auction house its bags put tooltips above Blizzard's window, in the corner of the screen. This puts them beside the bags." },
		{ option = "bagsWait", text = "Auction house gets the controller before the bags", help = "Your bags open with the auction house and would take the controller. They wait beside it instead, dimmed. R2 goes to them, L2 back." },
		{ option = "fullBags", text = "Full bag window at the auction house", help = "It opens its small bags there by itself. The full window sits in the middle and may cover other windows." } },
		now = function() return ns.Windows.Shown(_G.AuctionHouseFrame) and ns.Option("bagTips") and "|cff7ddc7dIn use.|r Tooltips stay beside your bags." or AT_AH end },
}

local function Health()
	local n, who = Blocks()
	if n > 0 then return string.format("|cffff8060%d blocked since your last reload.|r The game blames %s.", n, Options.Name(who)) end
	for _, m in pairs(ns.Checker.found) do return "|cffffd100Worth knowing:|r " .. Options.Name(m.addon) .. " changed " .. m.label .. "." end
	return "|cff7ddc7dAll clear.|r No blocked action since your last reload."
end

local GENERAL = { key = "general", name = "General", place = "general", head = "Settings", rows = {
	{ option = "warn", text = "Chat warning when an addon may stick the controls", help = "Says once in chat which addon changed something the controller depends on." },
	{ option = "buttons", text = "Skip addon buttons in Blizzard's windows", help = "The controller passes over buttons that addons put in the game's windows, which can get the controls stuck. The mouse still works on them.",
		after = function() if ns.Option("buttons") then ns.Buttons.Scan() else ns.Buttons.Release() end end },
	{ option = "keyboard", text = "On-screen keyboard for addons' text boxes", help = "Opens when the controller goes into another addon's text box, such as Forever Profiteer's search. It stays away from the mouse, from Blizzard's windows, and wherever Controller Forever brings its own." },
	{ option = "suggest", text = "Suggest item names while typing", help = "In Forever Profiteer's search, the on-screen keyboard shows past searches and names of items it has seen or scanned. Picking one searches for it." },
	{ option = "minimap", text = "Button at the minimap", help = "Opens this window. So does /fg, and L3 at the auction house.", after = function() Options.PlaceButton() end } },
	now = function() return "These work everywhere, not for one addon." end }

local function State(section)
	local on, all = 0, 0
	for _, r in ipairs(section.rows) do
		if r.option then
			all = all + 1
			if ns.Option(r.option) then on = on + 1 end
		end
	end
	if section.off then return "Addon is off" end
	if section.addon and MovedOf(section.addon) then return "Window moved" end
	if section.addon == "Disenchantry" and ns.Windows.Shown(ns.Disenchantry.Window()) then return "List open" end
	if all == 0 then
		local n = Skipped(section.addon)
		return n > 0 and n .. " buttons skipped" or ns.db.allow[section.addon:lower()] and "Buttons allowed" or "Buttons skipped"
	end
	return on .. " of " .. all .. " on"
end

local function Count(list)
	local on, all = 0, 0
	for _, s in ipairs(list) do
		for _, r in ipairs(s.rows) do
			all = all + 1
			if r.option and ns.Option(r.option) or r.allow and not ns.db.allow[r.allow:lower()] then on = on + 1 end
		end
	end
	return on .. " of " .. all .. " on"
end

-- The pages in order: the overview, each place followed by its addons (child = true), the general settings. Only what
-- you have is listed, also while it is turned off. A place with one addon is that addon's page.
local MOST = 9
function Options.Sections()
	local at, have = {}, {}
	for _, p in ipairs(PLACES) do at[p.key] = {} end
	local function Add(place, s)
		if #at[place] >= MOST then return end
		s.key, s.name, s.place, s.child = s.addon .. ":" .. place, Options.Name(s.addon), place, true
		table.insert(at[place], s)
	end
	for _, s in ipairs(SECTIONS) do
		have[s.addon .. s.place] = true
		if Loaded(s.addon) then Add(s.place, { addon = s.addon, rows = s.rows, now = s.now })
		elseif TurnedOff(s.addon) then Add(s.place, { addon = s.addon, rows = s.rows, now = OffNow, off = true }) end
	end
	-- addons Forguard met by their buttons in the game's windows
	local met, more = {}, {}
	for _, e in ipairs(ns.db.log) do if e.kind == "buttons" then met[e.addon] = {} end end
	for addon, windows in pairs(ns.db.places) do
		met[addon] = {}
		for window in pairs(windows) do met[addon][PLACE_OF[window] or "other"] = true end
	end
	for addon, places in pairs(met) do
		if addon ~= ns.name and not ns.Buttons.Friendly(addon) and Loaded(addon) then
			if not next(places) then
				local known = KNOWN[addon]
				for _, p in ipairs(PLACES) do if have[addon .. p.key] then known = p.key end end
				places[known or "other"] = true
			end
			for place in pairs(places) do if not have[addon .. place] then more[#more + 1] = { addon = addon, place = place } end end
		end
	end
	table.sort(more, function(a, b) return a.addon < b.addon end)
	for _, m in ipairs(more) do
		local addon = m.addon
		Add(m.place, { addon = addon, rows = { { allow = addon } }, now = function()
			local n = Skipped(addon)
			return n > 0 and "|cff7ddc7dIn use.|r " .. n .. " of its buttons are skipped." or "Nothing to do right now. It works in Blizzard's windows."
		end })
	end

	local overview = { key = "overview", name = "Overview", place = "overview", head = "Where Forguard helps", rows = {}, now = Health }
	local out = { overview }
	for _, p in ipairs(PLACES) do
		local list = at[p.key]
		if #list > 0 then
			local names = {}
			for i, s in ipairs(list) do names[i] = s.name end
			overview.rows[#overview.rows + 1] = { go = p.key, text = p.name, value = function() return Count(list) end, help = table.concat(names, ", ") .. "." }
			if #list == 1 then
				local s = list[1]
				out[#out + 1] = { key = p.key, name = p.name, place = p.key, head = s.name, rows = s.rows, now = s.now, addon = s.addon }
			else
				local page = { key = p.key, name = p.name, place = p.key, head = "Addons", rows = {}, now = function() return p.now end }
				out[#out + 1] = page
				for i, s in ipairs(list) do
					page.rows[i] = { go = s.key, text = s.name, value = function() return State(s) end, help = "Opens its fixes." }
					out[#out + 1] = s
				end
			end
		end
	end
	overview.rows[#overview.rows + 1] = { go = "general", text = "General", value = function() return Count({ GENERAL }) end, help = "Settings that aren't for one addon." }
	out[#out + 1] = GENERAL
	return out
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local W, H, SIDE, ROW, CHILD = 880, 740, 210, 42, 34
local f, sections, at
local tabs, rows = {}, {}

local function Value(r)
	if r.value then return r.value() end
	if r.option then return ns.Option(r.option) and "|cffffd100<|r  On  |cffffd100>|r" or "|cffffd100<|r  Off  |cffffd100>|r" end
	if r.allow then return ns.db.allow[r.allow:lower()] and "|cffffd100<|r  Off  |cffffd100>|r" or "|cffffd100<|r  On  |cffffd100>|r" end
	return ""
end
local function Text(r) return r.allow and "Skip its buttons in Blizzard's windows" or r.text end
local function Help(r)
	return r.allow and "The controller passes over them, because pressing one can get the controls stuck. The mouse still works. Off lets the controller reach them." or r.help or ""
end

function Options.Refresh()
	if not (f and f:IsShown()) then return end
	local s = sections[at]
	f.now:SetText(s.now())
	f.head:SetText(s.head or "Fixes")
	-- the controller's buttons, in the order they sit on it; words for the mouse without one
	local I = function(button) return ns.Pad.Icon(Shoulder(button)) end
	local hints = { I("PADLTRIGGER") .. " " .. I("PADRTRIGGER") .. "  Place" }
	if s.child or (sections[at + 1] and sections[at + 1].child) then hints[2] = I("PADLSHOULDER") .. " " .. I("PADRSHOULDER") .. "  Addon" end
	hints[#hints + 1] = I("PADDUP") .. " " .. I("PADDDOWN") .. "  Choose"
	hints[#hints + 1] = s.rows[1].go and I("PAD1") .. "  Open" or I("PADDLEFT") .. " " .. I("PADDRIGHT") .. " " .. I("PAD1") .. "  Change"
	hints[#hints + 1] = I("PAD2") .. (s.child and "  Back" or "  Close")
	f.hints:SetText(not ns.GamepadUI() and "Click a line to change it. Escape closes." or table.concat(hints, "          "))
	-- the places, with the addons of the one you are in
	local listed = {}
	for i, info in ipairs(sections) do if not info.child or info.place == s.place then listed[#listed + 1] = i end end
	local y = -56
	for i, tab in ipairs(tabs) do
		local info = sections[listed[i]]
		tab.page = listed[i]
		tab:SetShown(info ~= nil)
		if info then
			local on, inset = tab.page == at, info.child and 18 or 0
			tab:SetSize(SIDE - inset, info.child and CHILD or ROW)
			tab:ClearAllPoints()
			tab:SetPoint("TOPLEFT", 20 + inset, y)
			y = y - (info.child and CHILD + 4 or ROW + 5)
			tab.text:SetText(info.name)
			tab.text:SetTextColor(1, on and 0.82 or 1, on and 0 or 1)
			if tab.SetBackdropColor then
				if on then tab:SetBackdropColor(0.27, 0.21, 0.03, 0.95) else Paint(tab, true) end
			end
		end
	end
	for i, b in ipairs(rows) do
		local r = s.rows[i]
		b:SetShown(r ~= nil)
		b.row = r
		if r then
			b.text:SetText(Text(r))
			b.value:SetText(Value(r))
		end
	end
end

local function Act(r)
	if r.go then Options.Show(r.go) return end
	if r.option then
		ns.db.options[r.option] = not ns.Option(r.option)
		if r.reload then ns.Print("type /reload for this to take full effect.") end
	elseif r.allow then
		local key = r.allow:lower()
		ns.db.allow[key] = not ns.db.allow[key] or nil
		if ns.db.allow[key] then ns.Buttons.Release(r.allow) else ns.Buttons.Scan() end
	end
	if r.after then r.after() end
	Options.Refresh()
end

function Options.Show(key, from)
	for i, s in ipairs(sections) do if s.key == key then at = i end end
	f.help:SetText("")
	Options.Refresh()
	local _, holds = ns.Pad.Focused()
	if holds == f and rows[1]:IsShown() then
		local first = rows[1]
		for _, b in ipairs(rows) do if from and b:IsShown() and b.row.go == from then first = b end end
		ns.Pad.Focus(nil)
		ns.Pad.Focus(first)
	end
end

-- The next page that `fits`, round and round.
local function Step(by, fits)
	local i = at
	repeat i = (i - 1 + by) % #sections + 1 until i == at or fits(sections[i])
	if i ~= at then Options.Show(sections[i].key) end
end

local function Key(button, isRepeat)
	local here = sections[at]
	button = Shoulder(button)
	if button == "PADLTRIGGER" or button == "PADRTRIGGER" then
		local by = button == "PADRTRIGGER" and 1 or -1
		if not isRepeat then Step(by, function(s) return not s.child and s.place ~= here.place end) end
		return true
	elseif button == "PADLSHOULDER" or button == "PADRSHOULDER" then
		if not isRepeat then Step(button == "PADRSHOULDER" and 1 or -1, function(s) return s.place == here.place end) end
		return true
	elseif button == "PAD2" and here.child then
		if not isRepeat then Options.Show(here.place, here.key) end
		return true
	end
	local focus = ns.Pad.Focused()
	if (button == "PADDLEFT" or button == "PADDRIGHT") and focus and focus.row and not focus.row.go then
		if not isRepeat then Act(focus.row) end
		return true
	end
	if button == "PADDRIGHT" and focus and focus.row then return true end
end

local function Build()
	f = CreateFrame("Frame", "ForguardOptions", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(W, H)
	f:SetPoint("CENTER")
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()
	ns.Skin(f)
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	title:SetPoint("TOPLEFT", 22, -18)
	title:SetText("Forguard")
	local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	close:SetSize(28, 24)
	close:SetPoint("TOPRIGHT", -14, -14)
	close:SetText("X")
	close:SetScript("OnClick", Options.Close)
	-- The mouse takes the controller's highlight along, so the text below is always about the line that is lit. A line
	-- that only turned up under a resting mouse (moved == false) changes nothing.
	local function Enter(self, moved)
		local focus, holds = ns.Pad.Focused()
		if holds == f and moved ~= nil and focus ~= self then
			if moved then ns.Pad.Focus(self) end
			return
		end
		f.help:SetText(self.row and Help(self.row) or "")
	end
	for i = 1, #PLACES + 2 + MOST do
		local tab = ns.RowButton(f)
		tab:SetScript("OnClick", function(self) Options.Show(sections[self.page].key) end)
		tab:SetScript("OnEnter", Enter)
		tabs[i] = tab
	end
	local left, wide = SIDE + 38, W - SIDE - 58
	f.now = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.now:SetPoint("TOPLEFT", left + 4, -62)
	f.now:SetWidth(wide - 8)
	f.now:SetHeight(34)
	f.now:SetJustifyH("LEFT")
	f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.head:SetPoint("TOPLEFT", left + 4, -106)
	for i = 1, 10 do
		local b = ns.RowButton(f)
		b:SetSize(wide, ROW)
		b:SetPoint("TOPLEFT", left, -132 - (i - 1) * (ROW + 5))
		b:SetScript("OnClick", function(self) if self.row then Act(self.row) end end)
		b:SetScript("OnEnter", Enter)
		rows[i] = b
	end
	f.help = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.help:SetPoint("BOTTOMLEFT", left + 4, 58)
	f.help:SetWidth(wide - 8)
	f.help:SetHeight(50)
	f.help:SetJustifyH("LEFT")
	f.help:SetJustifyV("TOP")
	f.hints = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.hints:SetPoint("BOTTOM", 0, 20)
	local line = f:CreateTexture(nil, "ARTWORK")
	line:SetPoint("BOTTOMLEFT", 20, 50)
	line:SetPoint("BOTTOMRIGHT", -20, 50)
	line:SetHeight(1)
	line:SetColorTexture(0.62, 0.45, 0.22, 0.6)
	local wait = 0
	f:SetScript("OnUpdate", function(_, elapsed)
		wait = wait + elapsed
		if wait > 0.5 then wait = 0 Options.Refresh() end
	end)
	f:SetScript("OnHide", function() ns.Pad.Leave(f) end)
	-- Escape closes it, without a word in the game's own list of windows
	f:EnableKeyboard(true)
	f:SetScript("OnKeyDown", function(self, key)
		if ns.InCombat() then return end
		self:SetPropagateKeyboardInput(key ~= "ESCAPE")
		if key == "ESCAPE" then Options.Close() end
	end)
end

function Options.IsOpen() return f and f:IsShown() or false end
function Options.Close() if f then f:Hide() end end

function Options.Open(key)
	if ns.InCombat() then ns.Print("the options can open when the fight is over.") return end
	if not ns.db then return end
	if not f then Build() end
	sections, at = Options.Sections(), 1
	f:Show()
	pcall(f.SetPropagateKeyboardInput, f, true)
	Options.Show(key or "overview")
	ns.Pad.Enter(f, { key = Key, onBack = Options.Close, first = rows[1], hints = false })
end

-- With several of our addons this opens the page they share. At the auction house and wherever else a game window is
-- open it stays this one, which gets along with those windows.
function Options.Toggle()
	if not Options.IsOpen() and (AxiosMoiraiShared:IsOpen() or ns.OpenWindows() == "none") and AxiosMoiraiShared:Toggle(ns.name) then return end
	if Options.IsOpen() then Options.Close() else Options.Open() end
end
ns.On("PLAYER_REGEN_DISABLED", Options.Close)

---------------------------------------------------------------------------
-- For the page all our addons share: the same places and fixes, without the pages that only lead to others
---------------------------------------------------------------------------
-- There an addon with fixes in two places is one entry with all of them.
local function Listed()
	local general, out, by = nil, {}, {}
	for _, s in ipairs(Options.Sections()) do
		local first = s.addon and by[s.addon]
		if s.key == "general" then general = s
		elseif first then
			local has = {}
			first.name = Options.Name(s.addon)
			for _, r in ipairs(first.rows) do has[r.option or r.allow] = true end
			for _, r in ipairs(s.rows) do if not has[r.option or r.allow] then table.insert(first.rows, r) end end
		elseif s.rows[1] and not s.rows[1].go then
			local own = { key = s.key, name = s.name, now = s.now, rows = {} }
			for i, r in ipairs(s.rows) do own.rows[i] = r end
			out[#out + 1] = own
			if s.addon then by[s.addon] = own end
		end
	end
	table.insert(out, 1, general)
	return out
end

function Options.List()
	local out = {}
	for i, s in ipairs(Listed()) do out[i] = { key = s.key, name = s.name } end
	return out
end

local ON, NAMED = { true, false }, { "On", "Off" }
function Options.Rows(key)
	local out = {}
	for _, s in ipairs(Listed()) do
		if s.key == key then
			-- the page leaves out rows whose key is one of its own settings; only the minimap button is the same thing here
			for i, r in ipairs(s.rows) do out[i] = { key = r.option == "minimap" and "minimap" or nil, name = Text(r), values = ON, labels = NAMED, fix = r } end
		end
	end
	return out
end

function Options.Intro(key)
	if key == "general" then return Health() end
	for _, s in ipairs(Listed()) do if s.key == key then return s.now() end end
end

function Options.IsOn(row)
	if row.fix.allow then return not ns.db.allow[row.fix.allow:lower()] end
	return ns.Option(row.fix.option) and true or false
end
function Options.Flip(row) Act(row.fix) end
function Options.HelpOf(row) return Help(row.fix) end

---------------------------------------------------------------------------
-- Ways in: a button at the minimap, the game's list of addons there, /fg, and the menu at the auction house
---------------------------------------------------------------------------
local button
local function Tooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:SetText("Forguard")
	GameTooltip:AddLine("Click for options", 1, 1, 1)
	if owner == button then GameTooltip:AddLine("Drag to move this button", 1, 1, 1) end
	GameTooltip:Show()
end

local function OnEdge()
	local angle = math.rad(ns.db.minimapAngle or 235)
	local x, y = math.cos(angle), math.sin(angle)
	if (GetMinimapShape and GetMinimapShape() or "ROUND") ~= "ROUND" then
		local most = math.max(math.abs(x), math.abs(y))
		x, y = x / most, y / most
	end
	button:SetPoint("CENTER", Minimap, "CENTER", x * (Minimap:GetWidth() / 2 + 6), y * (Minimap:GetHeight() / 2 + 6))
end

function Options.PlaceButton()
	if not ns.db or not Minimap then return end
	local show = ns.Option("minimap") and not AxiosMoiraiShared:HidesButtons()
	if show and not button then
		button = CreateFrame("Button", "ForguardMinimapButton", Minimap)
		button:SetSize(31, 31)
		button:SetFrameStrata("MEDIUM")
		button:SetFrameLevel(8)
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:RegisterForDrag("LeftButton")
		button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetTexture(ICON)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		icon:SetSize(18, 18)
		icon:SetPoint("CENTER")
		local edge = button:CreateTexture(nil, "OVERLAY")
		edge:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
		edge:SetSize(50, 50)
		edge:SetPoint("TOPLEFT")
		button:SetScript("OnEnter", Tooltip)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button:SetScript("OnClick", function() GameTooltip:Hide() Options.Toggle() end)
		button:SetScript("OnDragStart", function(self)
			GameTooltip:Hide()
			self:SetScript("OnUpdate", function()
				local x, y = GetCursorPosition()
				local mapX, mapY = Minimap:GetCenter()
				local scale = Minimap:GetEffectiveScale()
				ns.db.minimapAngle = math.deg(math.atan2(y / scale - mapY, x / scale - mapX)) % 360
				OnEdge()
			end)
		end)
		button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	end
	if button then
		button:SetShown(show)
		OnEdge()
	end
end
ns.On("PLAYER_LOGIN", function()
	Options.PlaceButton()
	if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
		AddonCompartmentFrame:RegisterAddon({ text = "Forguard", icon = ICON, func = Options.Toggle, funcOnEnter = Tooltip,
			funcOnLeave = function() GameTooltip:Hide() end })
	end
end)
