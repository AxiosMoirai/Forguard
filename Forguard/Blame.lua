-- When the game blocks a step, says which addon it blames and offers a reload, the only thing that clears it.
local _, ns = ...
local Blame = { counts = {}, last = {} }
ns.Blame = Blame

local panel, waiting

local function Panel()
	if panel then return panel end
	-- The Reload button is the game's secure kind, so this may only be made, shown or hidden out of combat.
	local f = CreateFrame("Frame", "ForguardPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(420, 120)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, -140)
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		f:SetBackdropColor(0.05, 0.07, 0.12, 0.95)
		f:SetBackdropBorderColor(0.4, 0.7, 1, 1)
	end
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.text:SetPoint("TOPLEFT", 16, -14)
	f.text:SetPoint("TOPRIGHT", -16, -14)
	local reload = CreateFrame("Button", "ForguardReload", f, "SecureActionButtonTemplate, UIPanelButtonTemplate")
	reload:SetSize(150, 26)
	reload:SetPoint("BOTTOMLEFT", 40, 14)
	reload:SetText("Reload")
	reload:RegisterForClicks("AnyUp", "AnyDown")
	reload:SetAttribute("type", "macro")
	reload:SetAttribute("macrotext", "/reload")
	local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	close:SetSize(150, 26)
	close:SetPoint("BOTTOMRIGHT", -40, 14)
	close:SetText("Not now")
	close:SetScript("OnClick", function() if not ns.InCombat() then f:Hide() end end)
	f:Hide()
	panel = f
	return f
end

local function Offer(addon)
	if ns.InCombat() then waiting = addon return end
	waiting = nil
	local f = Panel()
	f.text:SetText(string.format("The game blocked a controller step and blames |cffffd100%s|r.\nIf your controls are stuck, reload. Your mouse works here.", addon))
	f:Show()
end

function Blame.Blocked(kind, addon, fn)
	addon = type(addon) == "string" and addon or "an unknown addon"
	fn = type(fn) == "string" and fn or "?"
	Blame.counts[addon] = (Blame.counts[addon] or 0) + 1
	local now = GetTime()
	if Blame.last[addon] and now - Blame.last[addon] < 30 then return end
	Blame.last[addon] = now
	ns.Log(kind, addon, fn .. ", open: " .. ns.OpenWindows())
	if not ns.GamepadUI() then return end
	ns.Print(string.format("the game blocked %s and blames |cffffd100%s|r. Open windows: %s.", fn, addon, ns.OpenWindows()))
	if fn:find("SetPreferredGamepadInteractTarget", 1, true) then Offer(addon) end
end

ns.On("ADDON_ACTION_FORBIDDEN", function(addon, fn) Blame.Blocked("forbidden", addon, fn) end)
ns.On("ADDON_ACTION_BLOCKED", function(addon, fn) Blame.Blocked("blocked", addon, fn) end)
ns.On("PLAYER_REGEN_ENABLED", function() if waiting then Offer(waiting) end end)
-- Combat is about to start: put the panel away while that is still allowed.
ns.On("PLAYER_REGEN_DISABLED", function() if panel and panel:IsShown() and not ns.InCombat() then panel:Hide() end end)
