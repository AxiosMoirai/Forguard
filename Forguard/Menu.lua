-- Forguard's menu at the auction house (L3, or the "Other addons" button): what other addons offer there, and a way into
-- their windows with the controller.
local _, ns = ...
local Menu = { rows = {} }
ns.Menu = Menu

local WIDTH, ROW = 300, 34
local frame

-- L3 is ours only while the auction house is open.
function Menu.Here()
	return ns.Option("padMenu") and ns.GamepadUI() and ns.Windows.Shown(_G.AuctionHouseFrame) and true or false
end

-- Into an addon's window with the controller. Circle comes back, and leaves the window open.
function Menu.Into(f)
	return ns.Pad.Enter(f, { back = ns.Recipes.Profiteer() and "Back to Forever Profiteer" or "Back to the auction house" })
end

local function Nice(addon) return ns.Options and ns.Options.Name(addon) or addon end

function Menu.Entries()
	local out = {}
	for f, was in pairs(ns.Windows.moved) do
		if ns.Windows.Shown(f) then out[#out + 1] = { text = "Go to " .. Nice(was.addon) .. "'s window", click = function() Menu.Into(f) end } end
	end
	local star = _G.PolestarAuctionBuys -- beside Blizzard's window, where it wasn't moved
	if ns.Windows.Shown(star) and not ns.Windows.moved[star] then
		out[#out + 1] = { text = "Go to Polestar's window", click = function() Menu.Into(star) end }
	end
	table.sort(out, function(a, b) return a.text < b.text end)
	for _, e in ipairs(ns.CraftShuffleFix.row or {}) do
		out[#out + 1] = { text = e.menu or e.text, click = function()
			if e.window and ns.Windows.Shown(e.window()) then Menu.Into(e.window()) return end
			e.click()
			if e.window then C_Timer.After(0.3, function() if ns.Windows.Shown(e.window()) then Menu.Into(e.window()) end end) end
		end }
	end
	out[#out + 1] = { text = "Forguard options", click = function() ns.Options.Open() end }
	return out
end

local function Build()
	frame = CreateFrame("Frame", "ForguardMenu", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	ns.Skin(frame)
	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	frame.title:SetPoint("TOPLEFT", 16, -14)
	frame.title:SetText("Other addons")
	frame:Hide()
	return frame
end

function Menu.Close()
	if frame then
		frame:Hide()
		ns.Pad.Leave(frame)
	end
end

function Menu.IsOpen() return frame and frame:IsShown() or false end

function Menu.Open()
	local host = ns.Recipes.Profiteer() or _G.AuctionHouseFrame
	if ns.InCombat() or not ns.Windows.Shown(host) then return false end
	local f = frame or Build()
	local entries = Menu.Entries()
	for i, e in ipairs(entries) do
		local b = Menu.rows[i]
		if not b then
			b = ns.RowButton(f)
			b:SetSize(WIDTH - 24, ROW - 4)
			b:SetPoint("TOPLEFT", 12, -42 - (i - 1) * ROW)
			Menu.rows[i] = b
		end
		b.text:SetText(e.text)
		b:SetScript("OnClick", function()
			Menu.Close()
			e.click()
		end)
		b:Show()
	end
	for i = #entries + 1, #Menu.rows do Menu.rows[i]:Hide() end
	f:SetSize(WIDTH, 52 + #entries * ROW)
	f:ClearAllPoints()
	local button = ns.CraftShuffleFix.made.ForguardMoreButton
	if ns.Windows.Shown(button) then f:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -4)
	else f:SetPoint("TOPRIGHT", host, "TOPRIGHT", -20, -70) end
	f:Show()
	ns.Pad.Enter(f, { back = "Close", onBack = Menu.Close, first = Menu.rows[1] })
	return true
end

function Menu.Toggle() if Menu.IsOpen() then Menu.Close() else Menu.Open() end end

ns.On("GLOBAL_MOUSE_DOWN", function() 	local button = ns.CraftShuffleFix.made.ForguardMoreButton
	if Menu.IsOpen() and not frame:IsMouseOver() and not (ns.Windows.Shown(button) and button:IsMouseOver()) then Menu.Close() end
 end)
ns.On("AUCTION_HOUSE_CLOSED", Menu.Close)
ns.On("PLAYER_REGEN_DISABLED", Menu.Close)
