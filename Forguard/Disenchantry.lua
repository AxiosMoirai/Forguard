-- Disenchantry's auction list sits inside the game's auction house window, under Forever Profiteer's. Opened from
-- there it is lent a window of our own, beside the one in use, and put back when that closes. Its own tab is not
-- pressed: that one changes the game's window. All its buttons stay Disenchantry's.
local _, ns = ...
local Dis = {}
ns.Disenchantry = Dis

local holder, panel, host

-- Its list has no name; these three together are its own.
local function Panel()
	if panel then return panel end
	local ah = _G.AuctionHouseFrame
	if not ah then return end
	for _, f in ipairs({ ah:GetChildren() }) do
		if type(f) == "table" and type(rawget(f, "scan")) == "table" and type(rawget(f, "moneyFields")) == "table"
			and type(rawget(f, "materialMenu")) == "table" then
			panel = f
			return f
		end
	end
end

-- (not while its own tab in the game's window shows it)
function Dis.Available()
	local p = ns.Option("disenchantry") and Panel()
	return p and (ns.Recipes.Profiteer() or p:GetParent() ~= _G.AuctionHouseFrame or not p:IsShown()) and true or false
end
function Dis.Window() return holder end

local function GiveBack()
	local ah = _G.AuctionHouseFrame
	if not (panel and ah and panel:GetParent() == holder) then return end
	panel:Hide()
	panel:SetParent(ah)
	panel:SetFrameLevel(ah:GetFrameLevel() + 10)
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", ah, "TOPLEFT", 5, -34)
	panel:SetPoint("BOTTOMRIGHT", ah, "BOTTOMRIGHT", -5, 5)
end

local function Build()
	holder = CreateFrame("Frame", "ForguardDisenchantry", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	holder:SetClampedToScreen(true)
	holder:EnableMouse(true)
	ns.Skin(holder)
	holder:Hide()
	local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 14, -9)
	title:SetText("Disenchantry")
	local close = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
	close:SetSize(26, 22)
	close:SetPoint("TOPRIGHT", -8, -7)
	close:SetText("X")
	close:SetScript("OnClick", function() holder:Hide() end)
	holder:SetScript("OnHide", GiveBack)
	ns.Windows.own[holder] = true
end

function Dis.Toggle()
	local ah = _G.AuctionHouseFrame
	if ns.InCombat() or not (Dis.Available() and ah and ah:IsShown()) then return end
	if not holder then
		Build()
		-- put away by Disenchantry, as when you press a tab: back to its place at once
		hooksecurefunc(panel, "Hide", function() if panel:GetParent() == holder and holder:IsShown() then holder:Hide() end end)
	end
	if holder:IsShown() then holder:Hide() return end
	host = ns.Recipes.Profiteer()
	holder:SetSize(math.max(800, ah:GetWidth()), math.max(500, ah:GetHeight()))
	holder:Show()
	panel:SetParent(holder)
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", holder, "TOPLEFT", 5, -34)
	panel:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -5, 5)
	panel:SetFrameLevel(holder:GetFrameLevel() + 10)
	panel:Show()
	ns.CraftShuffleFix.Place(holder)
end

-- Closes with the window it stands beside, or when Disenchantry puts its list away.
function Dis.Update()
	if holder and holder:IsShown() and not (host == ns.Recipes.Profiteer() and ns.GamepadUI() and ns.Option("disenchantry") and panel:IsShown()) then holder:Hide() end
end
ns.On("AUCTION_HOUSE_CLOSED", function() if holder then holder:Hide() end end)
