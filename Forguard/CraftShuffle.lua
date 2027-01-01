-- CraftShuffle adds a tab to the game's auction house window and drives that window when you press Buy.
-- The game then counts the window as touched by an addon, and the bags it opens too.
-- While the gamepad UI is on, its list goes in its own side window (a fallback CraftShuffle already has),
-- and Buy only sends a search, which touches no window. With mouse and keyboard nothing changes.
local _, ns = ...
local Fix = {}
ns.CraftShuffleFix = Fix

local function Active() return ns.Option("craftShuffle") and ns.GamepadUI() end

local function Profiteer() return ns.Recipes.Profiteer() end

-- Sends the search for one item key. Returns where the results show up.
local function Search(key)
	if key and ns.Recipes.Search(key.itemID) then return "Forever Profiteer's Search tab" end
	if not (key and C_AuctionHouse and C_AuctionHouse.SearchForItemKeys) then return false end
	local order = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price
	local sorts = order and { { sortOrder = order, reverseSort = false } } or {}
	if pcall(C_AuctionHouse.SearchForItemKeys, { key }, sorts) then return "the Buy tab of Blizzard's auction house window" end
	return false
end

function Fix.Install()
	if Fix.installed then return true end
	local cs = _G.CraftShuffle
	local planner = type(cs) == "table" and cs.Planner
	if type(planner) ~= "table" then return false end
	local tab, shop, buy, select = planner.SetupShopTab, planner.GetShopFrame, planner.BuyItem, cs.SelectAuctionItem
	local show = planner.ShowShop
	if not (type(tab) == "function" and type(shop) == "function" and type(buy) == "function" and type(select) == "function"
		and type(show) == "function") then
		-- another version of CraftShuffle than the one this was written for: leave it alone and say so
		Fix.unknown = true
		return false
	end
	Fix.installed = true

	function planner:SetupShopTab(...)
		if self.shopTab == nil and Active() then self.shopTab = false end
		return tab(self, ...)
	end

	-- CraftShuffle makes its window as the auction house loads, whether or not you want it. Made only when it is
	-- to be shown, the game's window has nothing of anyone's in it while it opens.
	local wanted = false
	function planner:GetShopFrame(...)
		if Active() then
			if self.shopTab == nil then self.shopTab = false end
			if self.shopTab == false and not self.shop and not wanted then return nil end
		end
		local f = shop(self, ...)
		if f and Active() then
			ns.Buttons.Mark(f, "CraftShuffle")
			if self.shopTab == false then Fix.Prepare(f) end
		end
		return f
	end

	function planner:ShowShop(...)
		wanted = true
		local shown = show(self, ...)
		wanted = false
		return shown
	end

	function Fix.Frame()
		wanted = true
		local ok, f = pcall(planner.GetShopFrame, planner)
		wanted = false
		return ok and f or nil
	end

	function cs:SelectAuctionItem(key, ...)
		if not Active() then return select(self, key, ...) end
		local where = Search(key)
		if not where then error("search not sent") end
		ns.Print("search sent. The listings are on " .. where .. ".")
	end

	function planner:BuyItem(itemID, qty, ...)
		if not Active() then return buy(self, itemID, qty, ...) end
		local scanner = cs.CP and cs.CP.Scanner
		local ok, key = false, nil
		if scanner and scanner.GetItemKey then ok, key = pcall(scanner.GetItemKey, scanner, itemID) end
		if not (ok and key) and C_AuctionHouse and C_AuctionHouse.MakeItemKey then
			ok, key = pcall(C_AuctionHouse.MakeItemKey, itemID)
		end
		local where = ok and Search(key)
		if not where then
			ns.Print("the search could not be sent. Try again in a moment.")
			return false
		end
		ns.Print(string.format("search sent. Open it on %s and buy %s.", where, tostring(qty or 1)))
		return true
	end
	return true
end

-- Beside the auction house window in use, clear of the bags and other lists.
function Fix.Place(f)
	local fp = Profiteer()
	local x, top, scale = ns.Windows.Spot(f, fp or _G.AuctionHouseFrame)
	if not x then return end
	f:SetFrameStrata(fp and "DIALOG" or "HIGH") -- over that window when there is no room beside it
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, top / scale)
end

-- One-time setup of CraftShuffle's side window.
function Fix.Prepare(f)
	if Fix.list == f then return end
	Fix.list = f
	ns.Windows.own[f] = true
	f:SetParent(UIParent) -- not inside the game's window; closed with it below
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	-- the stock close button goes through the game's own window code; this just hides the list
	local close = f.CloseButton
	if type(close) == "table" and close.SetScript then close:SetScript("OnClick", function() f:Hide() end) end
	f:HookScript("OnShow", function()
		local function place() if f:IsShown() then Fix.Place(f) end end
		C_Timer.After(0, place)
		C_Timer.After(0.5, place) -- the bags open a moment later
	end)
end

-- Shows or hides the list. CraftShuffle opens it by itself only while a shuffle is running.
function Fix.Toggle()
	local planner = Fix.installed and _G.CraftShuffle.Planner
	if not planner then ns.Print("CraftShuffle is not loaded.") return end
	if not Active() or planner.shopTab then ns.Print("use the Shuffle tab in the auction house.") return end
	local ah = _G.AuctionHouseFrame
	if not (ah and ah:IsShown()) then ns.Print("open the auction house first.") return end
	local f = Fix.Frame()
	if not f then ns.Print("CraftShuffle's list could not be made.") return end
	if f:IsShown() then f:Hide() return end
	f:Show()
	planner:UpdateShop()
end

-- Buttons of our own. They are never children of the game's window: that alone can get the game's steps blocked. A
-- timer that runs only while the auction house is open keeps them in the right place.
--   Over Blizzard's window, with Forever Profiteer's up and a controller: a row in the free part of that window's
--   title bar. Its D-pad movement reaches every button inside its own window, so ours too. L3 opens them as a menu (Menu.lua).
--   At the game's window: "Other addons", which opens the same menu, or only "Shuffle list". Below the row of tabs, however many addons add to it, or under Forever Profiteer's window.
-- "Blizzard's window" closes Forever Profiteer's. That addon hides its own switch button when the gamepad UI is on and
-- a controller is connected, because the game's window is then open behind it all along.
local function NewButton(name, text, width, click)
	local b = CreateFrame("Button", name, UIParent, "UIPanelButtonTemplate")
	b:SetSize(width, 26)
	b:SetText(text)
	b:SetClampedToScreen(true)
	b:SetScript("OnClick", click)
	b:Hide()
	return b
end

-- The free part of that window's title bar: the leftmost button there, and the room left of it.
function Fix.TitleRoom(f, fp)
	local list = type(fp.MainWindow) == "table" and fp.MainWindow.titleBtns
	local first
	for _, e in ipairs(type(list) == "table" and list or {}) do
		local b = type(e) == "table" and e[2]
		if ns.Windows.Shown(b) and b:GetLeft() and (not first or b:GetLeft() < first:GetLeft()) then first = b end
	end
	if not (first and f:GetLeft() and f:GetTop()) then return end
	local from = f:GetLeft() + 200
	for _, r in ipairs({ f:GetRegions() }) do -- its name and your gold
		if r.IsObjectType and r:IsObjectType("FontString") and r:IsShown() and r:GetTop() and r:GetRight()
			and r:GetTop() > f:GetTop() - 34 and r:GetRight() < first:GetLeft() then
			from = math.max(from, r:GetRight())
		end
	end
	return first, first:GetLeft() - from - 16
end

-- How far the tabs reach below the game's window, in screen pixels: its own, and those addons add, which may sit a
-- level or two deeper.
function Fix.TabRoom(ah)
	local at, low = ns.Windows.Rect(ah), 0
	if not at then return low end
	local k = ah:GetEffectiveScale()
	local function Walk(f, depth)
		for _, c in ipairs({ f:GetChildren() }) do
			if not c:IsForbidden() and c:IsShown() then
				local r = c:IsObjectType("Button") and ns.Windows.Rect(c)
				if r and r.b < at.b - 4 * k and r.t > at.b - 20 * k and r.t < at.b + 20 * k and r.t - r.b < 60 * k then
					low = math.max(low, at.b - r.b)
				end
				if depth < 3 then Walk(c, depth + 1) end
			end
		end
	end
	pcall(Walk, ah, 1)
	return low
end

-- What the row holds now, left to right.
local function RowEntries(canList, inUse)
	local out = {}
	if inUse then out[1] = { key = "ForguardSwitchButton", text = "Blizzard's window", width = 130, addon = "CraftShuffle", click = function()
		local f = Profiteer()
		if f then f:Hide() end
	end } end
	if canList then
		out[#out + 1] = { key = "ForguardShuffleButton", text = "Shuffle list", width = 100, addon = "CraftShuffle", click = Fix.Toggle,
			window = function() return Fix.list end }
	end
	-- CraftProfit's buttons sit inside the game's window; the same two here while that one is covered
	for i, info in ipairs(ns.Recipes.BUTTONS) do
		local real = _G[info[1]]
		if ns.Option("craftButtons") and ns.Windows.Shown(real) then
			out[#out + 1] = { key = "ForguardExtraButton" .. i, text = info[2] or real:GetText() or "CraftProfit Scan", width = info[3],
				addon = "CraftProfit", click = function() ns.Recipes.Press(info[1]) end,
				window = info[4] and function() return _G[info[4]] end }
		end
	end
	if ns.Disenchantry.Available() then
		out[#out + 1] = { key = "ForguardDisenchantryButton", text = "Disenchantry", width = 100, addon = "Disenchantry", click = ns.Disenchantry.Toggle,
			window = ns.Disenchantry.Window }
	end
	return out
end

Fix.made = {}
local function Made(e)
	local b = Fix.made[e.key]
	if not b then
		b = NewButton(e.key, e.text, e.width, e.click)
		Fix.made[e.key] = b
	end
	return b
end

function Fix.Update()
	local ah = _G.AuctionHouseFrame
	local open = ah and ah:IsShown() and ns.GamepadUI()
	local fpFrame, fp = Profiteer()
	local inUse = open and fpFrame and type(fp.KeepBlizzardAH) == "function" and fp.KeepBlizzardAH() and true or false
	local canList = open and Fix.installed and Active() and _G.CraftShuffle.Planner.shopTab == false or false
	Fix.row = open and RowEntries(canList, inUse) or {} -- L3 lists these at the game's window too
	Fix.inUse = inUse
	local shown = {}
	if inUse and ns.Option("titleButtons") then
		local anchor, room = Fix.TitleRoom(fpFrame, fp)
		local entries, need = Fix.row, 0
		for _, e in ipairs(entries) do need = need + e.width + 6 end
		if ns.Option("flyout") or anchor and need > room then -- one button that opens the menu: as set, or in a narrow window
			entries = { { key = "ForguardMoreButton", text = "Other addons", width = 110, addon = "CraftShuffle", click = function() ns.Menu.Toggle() end } }
		end
		local before
		for i = 1, #entries do
			local e = anchor and entries[#entries + 1 - i] or entries[i] -- in the title bar from right to left
			local b = Made(e)
			shown[e.key] = true
			ns.Buttons.Mark(b, e.addon)
			if b:GetParent() ~= fpFrame then b:SetParent(fpFrame) end
			b:SetFrameStrata(fpFrame:GetFrameStrata())
			b:SetSize(e.width, 22)
			b:SetText(e.text)
			b:ClearAllPoints()
			if anchor then b:SetPoint("RIGHT", before or anchor, "LEFT", -6, 0)
			elseif before then b:SetPoint("LEFT", before, "RIGHT", 6, 0)
			else b:SetPoint("TOPLEFT", fpFrame, "BOTTOMLEFT", 8, -30) end -- below its line of button hints
			b:Show()
			before = b
		end
	elseif open and not inUse and (canList or ns.Option("flyout") and (#Fix.row > 0 or ns.Windows.Shown(_G.PolestarAuctionBuys))) then
		local fold = ns.Option("flyout") and not fpFrame
		local e = fold and { key = "ForguardMoreButton", text = "Other addons", width = 110, click = function() ns.Menu.Toggle() end }
			or { key = "ForguardShuffleButton", text = "Shuffle list", width = 120, click = Fix.Toggle }
		if not fold and not canList then return Fix.Finish(open, shown) end
		local b = Made(e)
		shown[e.key] = true
		-- the game's cursor doesn't come here, so the button names its key
		b:SetText(fold and ns.Option("padMenu") and ns.Pad.Icon("PADLSTICK") .. "  Other addons" or e.text)
		ns.Buttons.Mark(b, "CraftShuffle")
		if b:GetParent() ~= UIParent then b:SetParent(UIParent) end
		b:SetFrameStrata(fpFrame and "DIALOG" or "HIGH")
		b:SetSize(fold and 150 or 120, 26)
		b:ClearAllPoints()
		if fpFrame then b:SetPoint("TOPLEFT", fpFrame, "BOTTOMLEFT", 8, -30)
		else
			local low, k = Fix.TabRoom(ah), b:GetEffectiveScale()
			local bottom = ah:GetBottom() and ah:GetBottom() * ah:GetEffectiveScale() - low - 34 * k
			if bottom and bottom < 0 then b:SetPoint("BOTTOMLEFT", ah, "TOPLEFT", 8, 6) -- no room below: above the window
			else b:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 8, -low / k - 6) end
		end
		b:Show()
	end
	return Fix.Finish(open, shown)
end

function Fix.Finish(open, shown)
	for key, b in pairs(Fix.made) do
		if not shown[key] then b:Hide() end
	end
	if not open and Fix.list and ns.GamepadUI() then Fix.list:Hide() end
	ns.Disenchantry.Update()
	return open
end

local watch, wait = CreateFrame("Frame"), 0
watch:Hide()
watch:SetScript("OnUpdate", function(self, elapsed)
	wait = wait - elapsed
	if wait > 0 then return end
	wait = 0.2
	if not Fix.Update() then self:Hide() end
end)
ns.On("AUCTION_HOUSE_SHOW", function() C_Timer.After(0, function() Fix.Update() watch:Show() end) end)
ns.On("AUCTION_HOUSE_CLOSED", function() C_Timer.After(0, Fix.Update) end)

Fix.Install()
ns.On("ADDON_LOADED", function(addon) if addon == "CraftShuffle" then Fix.Install() end end)
