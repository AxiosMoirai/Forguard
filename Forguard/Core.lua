-- Forguard: shared helpers, saved data and events.
--
-- Rules for every file here: read the game's tables, never write to them, and never replace a function the
-- game itself uses. Anything we write is marked as ours, and the game would then block its own steps
-- because of us. The one exception is SmartNavigation_MarkFrameIgnored, the game's own door for addons.
local NAME, ns = ...
_G.Forguard = ns
ns.name = NAME
ns.MAX_LOG = 60
ns.defaults = { buttons = true, craftShuffle = true, dock = true, fullBags = false, warn = true, titleButtons = true,
	padMenu = true, front = true, tips = true, searches = true, dockPolestar = true, starTips = true, bagsWait = true, keyboard = true, suggest = true, handOver = true, dockCraftProfit = true,
	craftButtons = true, disenchantry = true, bagTips = true, wayBack = true, flyout = true, padFirst = true, closeWith = true, minimap = true,
	follow = true } -- the colors and buttons all our addons share, see Shared\Shared.lua

function ns.GamepadUI()
	local util = InputUtil
	if type(util) ~= "table" or type(util.IsGamepadUIEnabled) ~= "function" then return false end
	local ok, on = pcall(util.IsGamepadUIEnabled)
	return ok and on == true
end

function ns.InCombat() return InCombatLockdown and InCombatLockdown() and true or false end

function ns.Print(text)
	local chat = DEFAULT_CHAT_FRAME
	if chat then chat:AddMessage("|cff66bbffForguard:|r " .. text) end
end

-- Saved data. Before it has loaded, the defaults stand in.
function ns.Option(key)
	local db = ForguardDB
	local v = type(db) == "table" and type(db.options) == "table" and db.options[key]
	if v == nil or type(db) ~= "table" or type(db.options) ~= "table" then return ns.defaults[key] end
	return v
end

local function SetUpSaved()
	if type(ForguardDB) ~= "table" then ForguardDB = {} end
	local db = ForguardDB
	db.options = type(db.options) == "table" and db.options or {}
	db.allow = type(db.allow) == "table" and db.allow or {}
	db.places = type(db.places) == "table" and db.places or {}
	db.log = type(db.log) == "table" and db.log or {}
	ns.db = db
	AxiosMoiraiShared:Load()
end

function ns.Log(kind, addon, text)
	local db = ns.db
	if not db then return end
	local log = db.log
	log[#log + 1] = { t = time(), kind = kind, addon = addon, text = text }
	while #log > ns.MAX_LOG do table.remove(log, 1) end
end

-- Who wrote table[key]: an addon's name, or nil when it is the game's own (or can't be told).
function ns.Writer(tbl, key)
	if type(tbl) ~= "table" or type(issecurevariable) ~= "function" then return nil end
	local ok, secure, addon = pcall(issecurevariable, tbl, key)
	if not ok or secure ~= false then return nil end
	if type(addon) ~= "string" or addon == "" or addon == NAME then return nil end
	return addon
end

-- Events, several handlers for each.
local handlers = {}
local frame = CreateFrame("Frame")
function ns.On(event, fn)
	if not handlers[event] then
		if not pcall(frame.RegisterEvent, frame, event) then return false end
		handlers[event] = {}
	end
	table.insert(handlers[event], fn)
	return true
end
frame:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then ns.Log("error", NAME, event .. ": " .. tostring(err)) end
	end
end)

ns.On("ADDON_LOADED", function(addon) if addon == NAME then SetUpSaved() end end)

-- The game's windows this addon looks at.
ns.WINDOWS = {
	{ "AuctionHouseFrame", "auction house" }, { "BankFrame", "bank" }, { "GuildBankFrame", "guild bank" },
	{ "ContainerFrameCombinedBags", "bags" }, { "ProfessionsFrame", "professions" }, { "MerchantFrame", "vendor" },
	{ "MailFrame", "mail" }, { "ClassTrainerFrame", "trainer" },
}

function ns.OpenWindows()
	local out = {}
	for _, w in ipairs(ns.WINDOWS) do
		local f = _G[w[1]]
		if type(f) == "table" and f.IsShown then
			local ok, shown = pcall(f.IsShown, f)
			if ok and shown then out[#out + 1] = w[2] end
		end
	end
	local fp = _G.ForeverProfiteerFrame
	if type(fp) == "table" and fp.IsShown and fp:IsShown() then out[#out + 1] = "Forever Profiteer" end
	return #out > 0 and table.concat(out, ", ") or "none"
end

-- Runs `fn` just after a game window opens, once the game's own code for it is done, and again shortly
-- after for addons that add their buttons late.
function ns.OnWindow(fn)
	local function soon()
		if not ns.GamepadUI() then return end
		C_Timer.After(0, fn)
		C_Timer.After(0.6, fn)
	end
	for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "BANKFRAME_OPENED", "GUILDBANKFRAME_OPENED", "MERCHANT_SHOW",
		"MAIL_SHOW", "TRADE_SKILL_SHOW", "TRAINER_SHOW", "PLAYER_REGEN_ENABLED" }) do
		ns.On(event, soon)
	end
end
