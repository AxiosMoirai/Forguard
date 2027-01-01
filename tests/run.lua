-- Usage: lua5.1 run.lua <Forguard folder> [folder holding CraftShuffle's own Core.lua and Planner.lua]
-- A stand-in for the game. It records who writes to the auction house window. It cannot prove how the real
-- client marks things, only that our code and CraftShuffle's do or don't touch the window.
local PG, CSDIR = arg[1], arg[2]
local passed, failed = 0, 0
local function check(name, ok, extra) if ok then passed = passed + 1 else failed = failed + 1 print("FAIL " .. name .. " " .. tostring(extra or "")) end end

local function World(gamepad, withCS, withPG, combat)
	local W = { writes = {}, sent = {}, prints = {}, marked = {}, timers = {}, combat = combat, tainted = {}, errors = {} }
	local env = setmetatable({}, { __index = _G }); env._G = env; W.env = env
	local frames = {}
	local ANY = {}
	local any = setmetatable({}, ANY)
	ANY.__index = function() return any end
	ANY.__call = function() return any end
	ANY.__newindex = function() end
	ANY.__concat = function() return "" end
	local methods = {}
	local function Frame(kind, name, parent)
		local f = { _kids = {}, _scripts = {}, _events = {}, _kind = kind, _name = name, _parent = parent, _shown = true }
		setmetatable(f, { __index = function(_, k)
			if methods[k] then return methods[k] end
			if type(k) == "string" and k:match("^[A-Z]") and (k:match("^Set") or k:match("^Register") or k:match("^Enable") or k:match("^Clear") or k:match("^Get") or k:match("^Is") or k:match("^Lock") or k:match("^Unlock") or k:match("^Disable") or k:match("^Raise") or k:match("^Add") or k:match("^Unregister")) then return function() return nil end end
		end })
		frames[#frames + 1] = f
		if name then env[name] = f; W.tainted[name] = W.who end
		if parent and rawget(parent, "_kids") then table.insert(parent._kids, f) end
		return f
	end
	function methods:GetChildren() return unpack(self._kids) end
	function methods:GetName() return self._name end
	function methods:SetParent(p)
		local old = self._parent and rawget(self._parent, "_kids")
		if old then for i, k in ipairs(old) do if k == self then table.remove(old, i) break end end end
		self._parent = p; if p and rawget(p, "_kids") then table.insert(p._kids, self) end
	end
	function methods:GetParent() return self._parent end
	function methods:IsForbidden() return false end
	function methods:GetSourceLocation() return self._src end
	function methods:Show() local was = self._shown; self._shown = true; if not was and self._scripts.OnShow then self._scripts.OnShow(self) end end
	function methods:Hide() local was = self._shown; self._shown = false; if was and self._scripts.OnHide then self._scripts.OnHide(self) end end
	function methods:SetShown(v) self._shown = v and true or false end
	function methods:IsShown() return self._shown end
	function methods:GetWidth() return self._w or 800 end
	function methods:GetHeight() return self._h or 500 end
	function methods:SetSize(w, h) self._w, self._h = w, h end
	function methods:GetEffectiveScale() return self._scale or 1 end
	function methods:GetScale() return self._scale or 1 end
	function methods:SetScale(v) self._scale = v end
	function methods:GetRegions() return unpack(self._regions or {}) end
	function methods:IsObjectType(k) return k == self._kind end
	function methods:GetOwner() return self._owner end
	function methods:GetEffectiveAlpha() return 1 end
	function methods:GetLeft() return self._l or 0 end
	function methods:GetRight() return self:GetLeft() + self:GetWidth() end
	function methods:GetTop() return self._t or 0 end
	function methods:GetBottom() return self:GetTop() - self:GetHeight() end
	function methods:SetPoint(...) self._point = { ... }; if self._hook then self._hook(self, ...) end end
	function methods:GetPoint() if self._point then return unpack(self._point) end end
	function methods:GetNumPoints() return self._point and 1 or 0 end
	function methods:GetFrameStrata() return self._strata or "MEDIUM" end
	function methods:SetFrameStrata(v) self._strata = v end
	function methods:IsVisible() local f = self; while f do if not f._shown then return false end f = f._parent end return true end
	function methods:IsEnabled() return self._off ~= true end
	function methods:IsMouseEnabled() return true end
	function methods:IsMouseOver() return self._over or false end
	function methods:Click() if self._scripts.OnClick then self._scripts.OnClick(self, "LeftButton") end end
	function methods:GetStringWidth() return 100 end
	function methods:IsProtected() return self._prot or false end
	function methods:GetText() return self._text end
	function methods:GetFrameLevel() return 1 end
	function methods:SetScript(k, fn) self._scripts[k] = fn end
	function methods:GetScript(k) return self._scripts[k] end
	function methods:HookScript(k, fn) local o = self._scripts[k]; self._scripts[k] = function(...) if o then o(...) end fn(...) end end
	function methods:RegisterEvent(e) self._events[e] = true end
	function methods:SetText(t) self._text = t end
	function methods:SetAttribute(k, v) self["attr_" .. k] = v end
	function methods:CreateTexture() return Frame("Texture") end
	function methods:CreateFontString() return Frame("FontString") end
	function methods:CreateMaskTexture() return Frame("Mask") end
	env.CreateFrame = function(kind, name, parent) return Frame(kind, name, parent) end
	env.UIParent = Frame("Frame", "UIParent")
	env.GameTooltip = Frame("GameTooltip"); env.GameTooltip._shown = false
	env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, t) W.prints[#W.prints + 1] = t end }
	env.InputUtil = { IsGamepadUIEnabled = function() return W.gamepad end }
	W.gamepad = gamepad; W.frames = frames
	env.InCombatLockdown = function() return W.combat end
	env.GetTime = function() return W.now or 100 end
	env.time, env.date = os.time, os.date
	env.C_Timer = { After = function(_, fn) W.timers[#W.timers + 1] = fn end }
	env.SlashCmdList, env.UISpecialFrames, env.StaticPopupDialogs = {}, {}, {}
	env.SmartNavigation_MarkFrameIgnored = function(f) assert(not W.combat); f.smartNavigationIgnored = true; W.marked[f] = true end
	env.SmartNavigation_ClearIgnoreStatus = function(f) f.smartNavigationIgnored = nil; W.marked[f] = nil end
	env.Enum = { AuctionHouseSortOrder = { Price = 0 } }
	env.C_AuctionHouse = { MakeItemKey = function(id) return { itemID = id } end, SearchForItemKeys = function(keys) W.sent[#W.sent + 1] = keys[1].itemID end }
	env.hooksecurefunc = function(t, k, fn) W.hooks = (W.hooks or 0) + 1; if k == "SetPoint" then t._hook = fn else local o = t[k]; t[k] = function(...) local r = o(...); fn(...); return r end end end
	env.PanelTemplates_SetNumTabs = function(f, n) f.numTabs = n end
	env.PanelTemplates_TabResize = function() end
	env.issecurevariable = function(t, k)
		if t == env then local a = W.tainted[k]; return a == nil, a end
		if W.writes[k] and t == env.AuctionHouseFrame then return false, W.writes[k] end
		local m = rawget(t, "_taint"); if m and m[k] then return false, m[k] end
		return true
	end
	env.strsplit, env.wipe, env.tinsert = function(s) return s end, function(t) for k in pairs(t) do t[k] = nil end return t end, table.insert
	env.format, env.max, env.min, env.floor = string.format, math.max, math.min, math.floor

	function W:Load(path, name, ns)
		self.who = name
		local chunk = assert(loadfile(path)); setfenv(chunk, env); chunk(name, ns); self.who = nil
	end
	function W:Fire(event, ...)
		for i = 1, #frames do local f = frames[i]
			if rawget(f, "_events") and f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
		end
	end
	function W:Run() for _ = 1, 5 do local t = self.timers; self.timers = {}; for _, fn in ipairs(t) do fn() end end end
	function W:Said(text) for _, p in ipairs(self.prints) do if p:find(text, 1, true) then return true end end return false end

	-- the auction house window: writes to it are recorded
	function W:OpenAH()
		local real = Frame("Frame", "AuctionHouseFrame"); W.tainted.AuctionHouseFrame = nil
		rawset(real, "Tabs", { Frame("Button"), Frame("Button"), Frame("Button") })
		rawset(real, "numTabs", 3)
		real.SetDisplayMode = function(s, m) s.displayMode = m end
		real.SelectBrowseResult = function(s) s.displayMode = "buy" end
		local proxy = setmetatable({}, { __index = real, __newindex = function(_, k, v) W.writes[k] = W.blame or "CraftShuffle"; real[k] = v end })
		rawset(proxy, "_kids", real._kids)
		env.AuctionHouseFrame = proxy
		env.AuctionHouseFrameDisplayMode = { Buy = { "b" }, CommoditiesBuy = { "c" }, ItemBuy = { "i" } }
		self:Fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
		self.tabs = #real.Tabs
		self:Fire("AUCTION_HOUSE_SHOW"); self:Run()
	end
	if withCS then
		env.CraftProfit = setmetatable({ Scanner = { GetItemKey = function(_, id) return { itemID = id } end, GetMin = function() return 5 end }, On = function() end, settings = {}, GetReagentCost = function() return 1 end }, { __index = function() return any end })
		local cs = {}; W.cs = cs
		W:Load(CSDIR .. "/Core.lua", "CraftShuffle", cs)
		cs.settings = cs.settings or setmetatable({}, { __index = cs.defaults })
		W:Load(CSDIR .. "/Planner.lua", "CraftShuffle", cs)
	end
	if withPG then
		local ns = {}; W.pg = ns
		for line in io.lines(PG .. "/Forguard.toc") do
			line = line:gsub("%s+$", "")
			if line:match("%.lua$") then W:Load(PG .. "/" .. line:gsub("\\", "/"), "Forguard", ns) end
		end
		W:Fire("ADDON_LOADED", "Forguard")
		ns.db.options.flyout = false -- the row of separate buttons; the flyout has its own checks
	end
	W.Frame = Frame
	return W
end

local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

if CSDIR then
	local w = World(true, true, false); w:OpenAH()
	check("CraftShuffle alone adds its tab", w.tabs == 4, w.tabs)
	check("CraftShuffle alone writes to the window", w.writes.numTabs == "CraftShuffle")

	w = World(true, true, true); w:OpenAH()
	check("no tab with the guard", w.tabs == 3, w.tabs)
	check("nothing written to the window", next(w.writes) == nil or (count(w.writes) == 0), next(w.writes))
	check("window not made while the auction house opens", w.env.CraftShuffleShopping == nil)
	w.env.ForguardShuffleButton._scripts.OnClick(); w.env.ForguardShuffleButton._scripts.OnClick()
	check("window not a child of the game's", w.env.CraftShuffleShopping:GetParent() == w.env.UIParent)
	check("side window skipped by the controller", w.env.CraftShuffleShopping and w.marked[w.env.CraftShuffleShopping])
	check("buy sends a search", w.cs.Planner:BuyItem(2589, 40) == true and w.sent[1] == 2589)
	check("buy tells the amount", w:Said("buy 40"))
	check("buy leaves no pending quantity", w.cs.Planner.pendingBuy == nil)
	-- the way in, and where the list lands
	local b, list = w.env.ForguardShuffleButton, w.env.CraftShuffleShopping
	local shop = w.env.AuctionHouseFrame
	rawset(shop, "_t", 900); w.pg.CraftShuffleFix.Update()
	check("button below the window", b and b:IsShown() and b._point[2] == shop and b._point[3] == "BOTTOMLEFT")
	-- the game's tabs, and Auctionator's two levels deeper in a tiny frame
	do
		local holder, kids, l, t = w.Frame("Frame", nil, nil), #shop._kids, shop._l, shop._t
		rawset(shop, "_l", 20); rawset(shop, "_t", 900); table.insert(shop._kids, holder); holder._w, holder._h = 10, 10
		for i, parent in ipairs({ shop, holder, holder }) do local tab = w.Frame("Button", nil, nil); tab._l, tab._t, tab._w, tab._h = 20 + i * 90, 402, 80, i == 3 and 34 or 28; table.insert(parent._kids, tab) end
		w.pg.CraftShuffleFix.Update(); check("button clear of every tab", b._point[2] == shop and b._point[5] == -38, b._point[5])
		rawset(shop, "_t", 540); for _, c in ipairs({ shop._kids[kids + 2], holder._kids[1], holder._kids[2] }) do c._t = 42 end
		w.pg.CraftShuffleFix.Update(); check("above the window without room below", b._point[1] == "BOTTOMLEFT" and b._point[3] == "TOPLEFT")
		while #shop._kids > kids do table.remove(shop._kids) end
		rawset(shop, "_l", l); rawset(shop, "_t", t); w.pg.CraftShuffleFix.Update()
	end
	check("button skipped by the controller", w.marked[b])
	check("list closed without a shuffle", not list:IsShown())
	local ui, ah = w.env.UIParent, getmetatable(w.env.AuctionHouseFrame).__index
	local function spot(screenW, ahLeft, bags, scale)
		ui._w, ui._h, ui._l, ui._t = screenW, 1200, 0, 1200
		ah._w, ah._h, ah._l, ah._t, ah._scale = 800, 538, ahLeft, 1000, scale
		list._scale = scale
		if w.bags then w.bags._shown = false end
		if bags then w.bags = w.Frame("Frame", nil, ui); w.bags._w, w.bags._h, w.bags._l, w.bags._t = bags[2], 700, bags[1], 1000 end
		if list:IsShown() then list:Hide() end
		b._scripts.OnClick(b); w:Run()
		return list._point[4] * (scale or 1), list:IsShown()
	end
	local x, shown = spot(2867, 20)
	check("click opens it beside the auction house", shown and x == 824, x)
	x = spot(2867, 20, { 826, 424 }); check("goes past docked bags", x == 1254, x)
	x = spot(1900, 550); check("stays on a normal screen", x >= 0 and x <= 1100, x)
	x = spot(2867, 1000, { 1806, 1000 }); check("goes left when the right is taken", x == 196, x)
	x = spot(2867, 20, nil, 0.8); check("scale counted", math.abs(x - 659.2) < 0.01, x)
	b._scripts.OnClick(b); check("click closes it", not list:IsShown())
	w.env.SlashCmdList.FORGUARD("list"); check("command opens it", list:IsShown())
	check("empty list says what to do", (list.Total._text or ""):find("Start one in the planner", 1, true), list.Total._text)
	check("nothing of ours inside the game's window", (function() for _, k in ipairs(w.env.AuctionHouseFrame._kids) do if k == b then return false end end return true end)())
	-- Forever Profiteer's window over the game's
	local fpf = w.Frame("Frame", "ForeverProfiteerFrame", ui); fpf._w, fpf._h, fpf._l, fpf._t = 1200, 700, 100, 1100
	local asked
	w.env.ForeverProfiteer = { KeepBlizzardAH = function() return w.pad ~= false end, AHBridge = { Search = function(_, id) asked = id return true end } }
	w.pg.CraftShuffleFix.Update()
	local sw = w.env.ForguardSwitchButton
	check("switch button under its window", sw and sw:IsShown() and sw._point[2] == fpf and sw._point[5] == -30 and sw:GetParent() == fpf)
	check("list button beside it", b:IsShown() and b._point[2] == sw and b:GetParent() == fpf)
	check("buy uses its search", w.cs.Planner:BuyItem(55, 3) and asked == 55 and #w.sent == 1)
	x = spot(2867, 20); check("list clear of its window", x >= 1300, x)
	w.pad = false; w.pg.CraftShuffleFix.Update(); check("its own switch button is enough without a controller", not sw:IsShown())
	w.pad = nil; w.pg.CraftShuffleFix.Update(); sw._scripts.OnClick()
	check("switch closes its window", not fpf:IsShown())
	w.pg.CraftShuffleFix.Update(); check("list button back at the game's window", not sw:IsShown() and b._point[2] == w.env.AuctionHouseFrame and b:GetParent() == ui)
	w.cs:SelectAuctionItem({ itemID = 7 }, 1, 1)
	check("scan list sends a search", w.sent[2] == 7)
	check("still nothing written after buying", next(w.writes) == nil, next(w.writes))

	if not list:IsShown() then b._scripts.OnClick() end
	ah._shown = false; w:Fire("AUCTION_HOUSE_CLOSED"); w:Run()
	check("all closed with the auction house", not list:IsShown() and not b:IsShown())
	w = World(true, true, true); w.cs.Planner.session, w.cs.Planner.model = {}, {}
	w.cs.Planner.ShopModel = function() return nil end; w.cs.Planner.Refresh = function() end
	w:OpenAH(); check("opens by itself during a shuffle", w.env.CraftShuffleShopping and w.env.CraftShuffleShopping:IsShown())

	w = World(false, true, true); w:OpenAH()
	check("mouse UI keeps the tab", w.tabs == 4, w.tabs)
	check("mouse UI has no extra button", w.env.ForguardShuffleButton == nil)
	check("mouse UI marks nothing", count(w.marked) == 0)
	w.cs.Planner:BuyItem(2589, 40)
	check("mouse UI keeps CraftShuffle's own buying", #w.sent == 0 and w.writes.displayMode ~= nil)
end

-- windows docked beside the game's, with Forever Profiteer's over it
do
	local w = World(true, false, true); local env = w.env; local ui = env.UIParent
	ui._w, ui._h, ui._l, ui._t = 2867, 1200, 0, 1200
	w:OpenAH(); local ah = env.AuctionHouseFrame; local real = getmetatable(ah).__index
	real._w, real._h, real._l, real._t = 800, 538, 20, 1000
	local function dock(name, parent, wd, l, addon, src)
		local f = w.Frame("Frame", name, parent); f._w, f._h, f._l, f._t, f._src = wd, 400, l, 1000, src
		if name then w.tainted[name] = addon end
		f:SetPoint("TOPLEFT", ah, "TOPRIGHT", 8, 0); f._strata = "LOW"; return f
	end
	local layer = w.Frame("Frame", "PolestarUIParent", ui); layer._w, layer._h, layer._l, layer._t = 2867, 1200, 0, 1200; w.tainted.PolestarUIParent = "Polestar"
	local star = dock("PolestarAuctionBuys", layer, 380, 828, "Polestar")
	local craft = dock("CraftProfitShoppingFrame", ah, 330, 824, "CraftProfit")
	local game = dock("SideDressUpFrame", ui, 300, 828, nil)
	local plain = dock(nil, ui, 300, 828); plain.title = {}; plain._taint = setmetatable({}, { __index = function() return "MyMapIsRich_Crafts" end })
	local inside = dock("InsidePanel", ah, 600, 100, "Someone")
	local safe = dock("ProtectedThing", ui, 300, 828, "Someone"); safe._prot = true
	local small = dock("SmallButton", ui, 60, 828, "Someone")
	w.pg.Windows.Update(); check("nothing moves without another window", star._point[2] == ah)
	local fp = w.Frame("Frame", "ForeverProfiteerFrame", ui); fp._w, fp._h, fp._l, fp._t = 1200, 700, 100, 1100
	w.combat = true; w.pg.Windows.Update(); check("nothing moves in combat", star._point[2] == ah); w.combat = false
	w.pg.Windows.Update()
	check("Polestar's list moved", star._point[2] == fp, tostring(star._point[2] and star._point[2]._name))
	check("CraftProfit's list moved", craft._point[2] == fp)
	check("unnamed addon window moved", plain._point[2] == fp)
	check("moved out of the covering window", star._point[4] >= 1200 or star._point[4] <= -380, star._point[4])
	check("not under it", star._strata == "DIALOG")
	check("game's own window left", game._point[2] == ah); check("built-in panel left", inside._point[2] == ah)
	check("protected left", safe._point[2] == ah); check("button left", small._point[2] == ah)
	star:SetPoint("TOPLEFT", ah, "TOPRIGHT", 8, 0); w:Run(); check("docks again after its addon moved it", star._point[2] == fp)
	craft:SetPoint("CENTER", ui, "CENTER", 5, 5)
	fp._shown = false; w.pg.Windows.Update()
	check("put back when it closes", star._point[2] == ah and star._point[4] == 8 and star._strata == "LOW")
	check("a dragged window stays", craft._point[2] == ui)
	fp._shown = true; w.pg.Windows.Update(); w.env.SlashCmdList.FORGUARD("status"); w.env.SlashCmdList.FORGUARD("dock off")
	check("dock off puts it back", star._point[2] == ah); w.env.SlashCmdList.FORGUARD("dock on")
	for _, f in ipairs({ plain, safe, game, craft }) do f._shown = false end
	w.pg.Windows.Update(); fp._l = 1600; star._shown = false; w.pg.Windows.Update(); star._shown = true; w.pg.Windows.Update()
	check("goes left when the right is full", star._point[2] == fp and star._point[4] == -384, star._point[4])

	-- the screen from a real screenshot: the window in the middle, small bags and a guide at the right
	fp._w, fp._h, fp._l, fp._t = 1533, 855, 571, 1055; ui._h, ui._t, layer._h, layer._t = 1127, 1127, 1127, 1127
	local bag = w.Frame("Frame", nil, ui); bag._w, bag._h, bag._l, bag._t = 430, 540, 2318, 544
	local guide = w.Frame("Frame", nil, layer); guide._w, guide._h, guide._l, guide._t = 300, 265, 2510, 855
	star._shown = false; w.pg.Windows.Update(); star._shown = true; w.pg.Windows.Update()
	local left = 571 + star._point[4]
	check("clear of everything on that screen", star._point[2] == fp and (left + 380 <= 571 or left >= 2104) and left >= 0 and left + 380 <= 2867, left)
	-- the controller: Polestar's own rules for its window list, in short
	local pad = { stack = {} }
	function pad.Close(f) for i, e in ipairs(pad.stack) do if e.frame == f then table.remove(pad.stack, i) end end if pad.entry and pad.entry.frame == f then pad.entry = nil end end
	function pad.Open(f, spec) local e = { frame = f, spec = spec or {} }; e.waiting = pad.entry == nil and e.spec.unasked and e.spec.unasked() or nil; table.insert(pad.stack, e); if not e.waiting then pad.entry = e end end
	env.ForeverProfiteer = {}; env.Polestar = { Gamepad = pad }; pad.Open(star)
	w.pg.Windows.Update()
	check("controller let go by Polestar's list", pad.entry == nil and #pad.stack == 1 and pad.stack[1].waiting and star:IsShown())
	pad.stack[1].manual, pad.stack[1].waiting, pad.entry = true, nil, pad.stack[1]
	w.pg.Windows.Update(); check("yours once you ask for it", pad.entry ~= nil)
	pad.Close(star); pad.Open(star); w:Fire("AUCTION_HOUSE_CLOSED"); fp._shown = false; w:Run(); w.pg.Windows.Update()
	check("at Blizzard's window too", pad.entry == nil and pad.stack[#pad.stack].waiting)
	pad.Close(star); pad.entry = nil; pad.Open(star); w:Fire("AUCTION_HOUSE_CLOSED"); rawset(env.AuctionHouseFrame, "_shown", false); w.pg.Windows.Update()
	check("left alone away from the auction house", pad.entry ~= nil); rawset(env.AuctionHouseFrame, "_shown", nil); fp._shown = true; env.Polestar = nil
	-- the bag layout
	env.ControllerForever = { Inv = { dockHost = function() return "game" end } }; w:Fire("ADDON_LOADED", "ControllerForever_Bags")
	check("bags left alone by default", env.ControllerForever.Inv.dockHost() == "game")
	w.env.SlashCmdList.FORGUARD("bags on"); check("full bags when asked", env.ControllerForever.Inv.dockHost() == nil)

	-- searches and buttons
	local pressed, asked, own = 0, nil, nil
	env.ForeverProfiteer = { KeepBlizzardAH = function() return true end, AHBridge = { Search = function(_, id) asked = id return true end } }
	env.Polestar = { Materials = { Search = function(id) own = id return true end } }
	env.CraftProfit = { Shopping = { Search = function(_, id) own = id return true end, SearchAll = function() return 2 end } }
	w:Fire("ADDON_LOADED", "Polestar")
	env.Polestar.Materials.Search(5, 9); check("Polestar searches in the window in use", asked == 5 and own == nil and w:Said("needs 9"))
	env.CraftProfit.Shopping:Search(6); check("CraftProfit too", asked == 6 and own == nil)
	env.CraftProfit.Shopping:SearchAll(); check("several items explained", w:Said("several items"))
	local scan = w.Frame("Button", "CraftProfitScanButton", ah); scan:SetText("CraftProfit Scan"); scan:SetScript("OnClick", function() pressed = pressed + 1 end)
	w.pg.CraftShuffleFix.Update()
	local row = env.ForguardExtraButton1
	check("scan button in the row", row and row:IsShown() and row._text == "CraftProfit Scan" and row._point[2] == env.ForguardSwitchButton)
	row._scripts.OnClick(row); check("it presses the real one", pressed == 1)
	check("no list button without a list", env.ForguardExtraButton2 == nil)
	-- the title bar, the menu and L3
	local dash = w.Frame("Button", nil, fp); dash._w, dash._h, dash._l, dash._t = 80, 22, 1700, 1047
	local gold = w.Frame("FontString"); gold._w, gold._h, gold._l, gold._t = 300, 14, 800, 1045; fp._regions = { gold }
	local F = env.ForeverProfiteer
	F.MainWindow = { titleBtns = { { "dashboard", dash } } }; F.Widgets = {}
	w.pg.CraftShuffleFix.Update()
	check("row in the title bar", row._point[2] == dash and env.ForguardSwitchButton._point[2] == row and row:GetParent() == fp)
	gold._w = 800; w.pg.CraftShuffleFix.Update()
	local more = env.ForguardMoreButton
	check("one button when narrow", more and more:IsShown() and more._point[2] == dash and not row:IsShown() and not env.ForguardSwitchButton:IsShown())
	star._shown = true; star:SetPoint("TOPLEFT", ah, "TOPRIGHT", 8, 0); w.pg.Windows.Update()
	check("list beside it again", star._point[2] == fp)
	local P, prop = w.pg.Pad, nil
	P.Update(); local pad2 = env.ForguardPadInput; pad2.SetPropagateKeyboardInput = function(_, v) prop = v end
	local down, up = pad2._scripts.OnGamePadButtonDown, pad2._scripts.OnGamePadButtonUp
	down(pad2, "PADDUP"); check("D-pad left to Forever Profiteer", prop == true)
	w.pg.db.options.flyout = nil; gold._w = 300; w.pg.CraftShuffleFix.Update(); check("folded into one button", more:IsShown() and not row:IsShown() and more._text == "Other addons")
	more._scripts.OnClick(more); check("it opens the list under it", env.ForguardMenu:IsShown() and env.ForguardMenu._point[2] == more); more._scripts.OnClick(more); check("and closes it", not env.ForguardMenu:IsShown())
	w.pg.db.options.flyout = false; gold._w = 800; w.pg.CraftShuffleFix.Update()
	-- places for the buttons, since nothing lays them out here
	local function lay(f, l, t) f._l, f._t, f._w, f._h = l, t, 800, 600; for i, k in ipairs(f._kids) do if k._kind == "Button" then k._w, k._h, k._l, k._t = 200, 30, l + 20, t - 40 * i end end end
	local ring = w.Frame("Frame", "ForeverProfiteerPadRing", ui); ring.SetAlpha = function(self, v) self._alpha = v end
	down(pad2, "PADLSTICK"); check("L3 opens the menu", env.ForguardMenu and env.ForguardMenu:IsShown() and prop == false)
	up(pad2, "PADLSTICK"); check("its release is ours too", prop == false)
	local names = {}; for _, r in ipairs(w.pg.Menu.rows) do if r:IsShown() then names[#names + 1] = r.text._text end end
	names = table.concat(names, "|"); check("menu lists what there is", names == "Go to Polestar's window|Blizzard's window|CraftProfit Scan|Forguard options", names)
	check("Forever Profiteer's ring steps back", ring._alpha == 0)
	lay(env.ForguardMenu, 0, 900)
	down(pad2, "PADLSTICK"); check("L3 closes it", not env.ForguardMenu:IsShown() and ring._alpha == 1)
	down(pad2, "PADLSTICK"); check("first line chosen", P.Focused() == w.pg.Menu.rows[1])
	down(pad2, "PADDDOWN"); up(pad2, "PADDDOWN"); down(pad2, "PADDDOWN"); up(pad2, "PADDDOWN"); check("down moves", P.Focused() == w.pg.Menu.rows[3])
	down(pad2, "PAD1"); up(pad2, "PAD1"); check("menu presses the real one", pressed == 2 and not env.ForguardMenu:IsShown())
	-- into Polestar's list and back
	local hits = 0
	local s1, s2, secure = w.Frame("Button", nil, star), w.Frame("Button", nil, star), w.Frame("Button", nil, star); secure._prot = true
	for i, x in ipairs({ s1, s2, secure }) do x:SetScript("OnClick", function() hits = hits + i end) end
	lay(star, star._l, star._t)
	down(pad2, "PADLSTICK"); up(pad2, "PADLSTICK"); down(pad2, "PAD1"); up(pad2, "PAD1")
	local _, holds = P.Focused(); check("controller in Polestar's list", holds == star and P.Focused() == s1)
	down(pad2, "PADDDOWN"); up(pad2, "PADDDOWN"); down(pad2, "PADDDOWN"); up(pad2, "PADDDOWN"); down(pad2, "PAD1"); up(pad2, "PAD1"); check("presses its button, never a secure one", hits == 2, hits)
	s2._off = true; pad2._scripts.OnUpdate(pad2, 0.01); check("moves on when a button is off", P.Focused() == s1); s2._off = nil
	down(pad2, "PADBACK"); check("Select stays the game's", prop == true and P.Focused() == nil)
	w.pg.Menu.Into(star); down(pad2, "PAD2"); up(pad2, "PAD2"); check("Circle goes back, list stays", P.Focused() == nil and star:IsShown())
	w.pg.Menu.Into(star); env.StaticPopup1 = w.Frame("Frame", nil, ui); down(pad2, "PAD1"); check("a game popup goes first", prop == true and hits == 2); env.StaticPopup1 = nil
	w:Fire("PLAYER_REGEN_DISABLED"); check("let go before a fight", P.Focused() == nil and not pad2:IsShown())
	w.combat = true; P.Update(); check("not in a fight", not pad2:IsShown()); w.combat = false; P.Update(); check("back after it", pad2:IsShown())
	env.SlashCmdList.FORGUARD("x"); w.pg.db.options.padMenu = false; P.Update(); check("L3 off gives it back", not pad2:IsShown()); w.pg.db.options.padMenu = nil
	gold._w = 300; w.pg.CraftShuffleFix.Update(); check("row back when wide", row:IsShown() and not more:IsShown())
	-- switching sides, and staying in front
	local function overlap() return w.pg.Windows.Overlap({ l = fp._l + star._point[4], r = fp._l + star._point[4] + star._w, t = 1000, b = 900 }, w.pg.Windows.Rect(fp)) end
	star._w = 380; fp._l = 1200; w.pg.Windows.Update(); fp._l = 30; w.pg.Windows.Update()
	check("switches to the side with room", star._point[2] == fp and star._point[4] > 0 and overlap() == 0, star._point[4])
	fp._l = 1300; w.pg.Windows.Update(); check("and back", star._point[4] < 0 and overlap() == 0, star._point[4])
	check("never behind", star._strata == "DIALOG")
	fp.fpStrata, fp._strata = "HIGH", "LOW"; star._over = true; w:Fire("GLOBAL_MOUSE_DOWN"); w:Run()
	check("stays in front of a click on the list", fp._strata == "HIGH" and fp.fpStrata == nil); star._over = nil
	fp.fpStrata, fp._strata = "HIGH", "LOW"; w:Fire("GLOBAL_MOUSE_DOWN"); w:Run(); check("bags still go first", fp._strata == "LOW"); fp.fpStrata, fp._strata = nil, "HIGH"
	-- its button on Blizzard's window
	local way = w.Frame("Button", nil, ui); way.text = w.Frame("FontString"); way.text:SetText("Forever Profiteer"); way:SetPoint("TOPLEFT", ah, "TOPLEFT", 64, -1)
	way.SetAlpha = function(self, v) self._alpha = v end; way.EnableMouse = function(self, v) self._mouse = v end
	w.pg.Windows.Update(); check("way back not drawn over its window", way._alpha == 0 and way._mouse == false)
	fp:Hide(); check("there at once on Blizzard's window", way._alpha == 1 and way._mouse == true)
	fp:Show(); check("gone again", way._alpha == 0)
	w.pg.db.options.wayBack = false; w.pg.Windows.WayBack(); check("switch off leaves it", way._alpha == 1); w.pg.db.options.wayBack = nil; w.pg.Windows.WayBack()
	-- the controller starts in its window, and the bags' tooltip keeps off it
	local pressedPad, tipAt = {}, nil
	local fpPad = w.Frame("Frame", "ForeverProfiteerPadInput", ui)
	fpPad:SetScript("OnGamePadButtonDown", function(_, b) pressedPad[#pressedPad + 1] = "down " .. b end); fpPad:SetScript("OnGamePadButtonUp", function(_, b) pressedPad[#pressedPad + 1] = "up " .. b end)
	F.Gamepad = { Focus = function() return nil end }
	w:Fire("AUCTION_HOUSE_SHOW"); w:Run(); w.pg.Windows.Update(); w.pg.Windows.Update()
	check("one press to take the controller", table.concat(pressedPad, ",") == "down PADLSHOULDER,up PADLSHOULDER", table.concat(pressedPad, ","))
	local bagWin, bagTip = w.Frame("Frame", nil, ui), w.Frame("Frame", nil, ui); bagTip._w, bagTip._h, bagTip._l, bagTip._t = 200, 100, fp._l + 5, fp._t - 5
	local moves = 0
	env.ControllerForever = { Inv = { ID = "bags", dockTips = function() moves = moves + 1; bagTip._l = 10 bagTip._t = 2000 end },
		Kit = { live = { bags = { open = true, tipShown = true, dock = { host = "game" }, frame = bagWin } }, tipsNow = function() return { own = bagTip } end } }
	w.pg.Windows.Update(); w.pg.Windows.Update(); check("bag tooltip placed again when it covers the window", moves == 1, moves)
	env.ControllerForever.Inv.dockTips = function() moves = moves + 1 end; bagTip._l, bagTip._t = fp._l + 5, fp._t - 5
	w.pg.Windows.Update(); w.pg.Windows.Update(); w.pg.Windows.Update(); check("no tug of war without room", moves == 2, moves); env.ControllerForever = nil
	-- the same bags at Blizzard's window alone, at the sizes in a real screenshot with Auctionator
	do
		local ahFrame = env.AuctionHouseFrame; local l, t, wd, ht = ahFrame._l, ahFrame._t, ahFrame._w, ahFrame._h; fp._shown = false
		ahFrame._l, ahFrame._t, ahFrame._w, ahFrame._h = 20, 1090, 805, 545; bagWin._l, bagWin._t, bagWin._w, bagWin._h = 2320, 540, 430, 540
		bagTip._l, bagTip._t = 20, 1180; local sides
		local function rect(f) return f and { l = f:GetLeft(), r = f:GetRight(), t = f:GetTop(), b = f:GetBottom() } end
		local inst = { open = true, tipShown = true, dock = { host = "game" }, frame = bagWin }
		local Inv = { ID = "bags", dockHost = function() return "game" end, dockTips = function() error("its own place") end }
		env.ControllerForever = { Inv = Inv, Kit = { live = { bags = inst }, tipsNow = function() return { own = bagTip } end, frameRect = rect,
			unionRect = function(list) return list[1] end, placeTipsAround = function(_, box, order) sides = order; bagTip._l, bagTip._t = box.l - 206, box.t end } }
		w:Fire("ADDON_LOADED", "ControllerForever_Bags"); w.pg.Windows.Update()
		check("tooltip beside the bags at Blizzard's window", sides and sides[1] == "left" and bagTip._l == 2114, bagTip._l)
		sides = nil; w.pg.Windows.Update(); check("and left there", sides == nil)
		w.pg.CraftShuffleFix.Update(); local said = {}; for _, e in ipairs(w.pg.Menu.Entries()) do said[#said + 1] = e.text end; said = table.concat(said, "|")
		check("L3 menu at Blizzard's window", w.pg.Menu.Here() and said:find("Go to Polestar's window", 1, true) and not said:find("Blizzard's window", 1, true), said)
		w.pg.Menu.Open(); check("and it opens there", env.ForguardMenu:IsShown() and w.pg.Pad.Focused() == w.pg.Menu.rows[1]); w.pg.Menu.Close()
		-- the auction house before the bags
		local visits, holding = 0, true
		Inv.selectVisit = function(i) return not holding and not i.away and "auction house" or nil end; Inv.visit = function(i) visits = visits + 1; i.away = "visit"; return true end
		w.now = 500; w:Fire("AUCTION_HOUSE_SHOW"); w.pg.Recipes.BagsWait(); w.now = 500.5; w.pg.Recipes.BagsWait(); check("bags keep it while you hold an item", visits == 0)
		holding = false; w.pg.Recipes.BagsWait(); check("bags wait beside the auction house", visits == 1 and inst.away == "visit")
		inst.away = nil; w.pg.Recipes.BagsWait(); check("once a visit: yours after that", visits == 1)
		w:Fire("AUCTION_HOUSE_SHOW"); w.now = 503; w.pg.Recipes.BagsWait(); check("not for bags opened later", visits == 1)
		w:Fire("AUCTION_HOUSE_SHOW"); w.now = 503.5; w.pg.db.options.bagsWait = false; w.pg.Recipes.BagsWait(); check("off leaves them alone", visits == 1); w.pg.db.options.bagsWait = nil; w.now = nil; w.timers = {}
		-- Polestar's tooltip at Blizzard's window, at the sizes in a real screenshot
		local oldStar = env.Polestar
		local sl, st, sw_, sh, base = star._l, star._t, star._w, star._h, star._shown
		ahFrame._l, ahFrame._t, ahFrame._w, ahFrame._h = 40, 930, 965, 655; star._l, star._t, star._w, star._h, star._shown = 1012, 950, 460, 660, true; bagWin._shown = false
		ui._w, ui._h, ui._l, ui._t = 2658, 1064, 0, 1064
		local gt, shopTip, dressed = env.GameTooltip, w.Frame("Frame", "ShoppingTooltip1", ui), nil
		local item = w.Frame("Button", nil, star); star.GetParent = function() return ui end
		env.Polestar = { Widgets = { ItemTip = function(owner, _, _, place) gt._owner, gt._shown, gt._w, gt._h = owner, true, 460, 530; gt._l, gt._t = 1080, 1030; dressed = place; if place then place(gt); gt._l, gt._t = 1476, 950 end end } }
		w.pg.Windows.Update(); shopTip._l, shopTip._t, shopTip._w, shopTip._h = 1940, 950, 295, 200
		env.Polestar.Widgets.ItemTip(item, 1)
		local x, y = gt._point[4], gt._point[5]
		check("tooltip beside Polestar's list, not on it", dressed and gt._point[2] == ui and x >= 1472 and x + 460 + 299 <= 2658 and y - 530 >= 0, x)
		shopTip._l = 1177; gt._l, gt._t = 1476, 950; for _, f in ipairs(w.frames) do if f._scripts.OnUpdate and f._shown and f ~= gt then f._scripts.OnUpdate(f, 0.01) end end
		check("moved on when the worn one hangs at its left", gt._point[4] - 299 >= 1472, gt._point[4])
		shopTip._shown = false; gt._shown = false; dressed = nil; env.Polestar.Widgets.ItemTip(w.Frame("Button", nil, ui), 1); check("other Polestar tooltips left alone", dressed == nil)
		env.Polestar = oldStar; gt._shown = false; env.ShoppingTooltip1 = nil; star._l, star._t, star._w, star._h, star._shown = sl, st, sw_, sh, base
		w.pg.db.options.flyout = nil; w.pg.CraftShuffleFix.Update(); check("one button at Blizzard's window", more:IsShown() and more:GetParent() == ui and more._point[2] == ahFrame and more._text:find("Other addons", 1, true) and not w.pg.Windows.Shown(env.ForguardShuffleButton))
		w.pg.db.options.flyout = false; w.pg.CraftShuffleFix.Update()
		env.ControllerForever = nil; ahFrame._l, ahFrame._t, ahFrame._w, ahFrame._h = l, t, wd, ht; fp._shown = true
	end
	-- closing together
	w:Fire("AUCTION_HOUSE_CLOSED"); w:Run(); check("closes with the auction house", not fp:IsShown())
	fp:Show(); w.pg.Recipes.Before(); w:Fire("AUCTION_HOUSE_SHOW"); w:Run(); w:Fire("AUCTION_HOUSE_CLOSED"); w:Run(); check("stays when it was open before", fp:IsShown())
	w.pg.CraftShuffleFix.Update(); w.pg.Windows.Update()
	-- Disenchantry
	fp._l = 571
	local dis = w.Frame("Frame", nil, ah); dis.scan, dis.moneyFields, dis.materialMenu = {}, {}, {}; dis._shown = false
	w.pg.CraftShuffleFix.Update(); local db = env.ForguardDisenchantryButton
	check("Disenchantry in the row", db and db:IsShown()); db._scripts.OnClick(db)
	check("its list opens in our window", dis:GetParent() == env.ForguardDisenchantry and dis:IsShown() and env.ForguardDisenchantry:IsShown())
	env.ForguardDisenchantry:Hide(); check("and goes back", dis:GetParent() == ah and not dis:IsShown())
	db._scripts.OnClick(db); fp._shown = false; w.pg.CraftShuffleFix.Update(); check("closes with the window in use", dis:GetParent() == ah and not dis:IsShown()); w.pg.Disenchantry.Toggle(); check("opens at Blizzard's window too", dis:GetParent() == env.ForguardDisenchantry); w.pg.CraftShuffleFix.Update(); check("and stays", env.ForguardDisenchantry:IsShown()); dis:Hide(); check("a tab press gives it back", dis:GetParent() == ah and not env.ForguardDisenchantry:IsShown()); fp._shown = true
	w.pg.CraftShuffleFix.Update()
	-- the bags' tooltips
	local S = w.pg.Recipes.TipSides
	check("tooltip left of the bags", S({ l = 2300, r = 2750 }, { l = 30, r = 1550 }, 2867)[1] == "left")
	check("above when both sides are taken", S({ l = 2300, r = 2750 }, { l = 700, r = 2290 }, 2867)[1] == "above")
	-- the keyboard
	do
		local K, kbFocus, entered, searched = w.pg.Keyboard, nil, nil, nil; w.now = 103
		env.GetCurrentKeyBoardFocus = function() return kbFocus end; env.GetTime = function() return w.now or 100 end
		local box = w.Frame("EditBox", nil, fp); box._src = "Interface/AddOns/ForeverProfiteer/UI/Widgets.lua:297"; box._text = ""; box._l, box._t, box._w, box._h = 420, 960, 240, 22
		function box:ClearFocus() if kbFocus == self then kbFocus = nil end end
		box._scripts.OnEnterPressed = function(b) entered = b._text end
		local recent = w.Frame("Button", nil, box); rawset(box, "recent", recent); F.AHSearch = { SearchText = function(_, text) searched = text end }
		local function look() K.Watch(); w:Run() end
		local function tap(b) down(pad2, b); up(pad2, b) end
		kbFocus = box; look(); check("keyboard opens for an addon's box", K.IsOpen() and env.ForguardKeyboard:IsShown() and kbFocus == nil)
		tap("PAD1"); tap("PADDRIGHT"); tap("PAD1"); tap("PAD4"); tap("PADRSTICK"); tap("PAD1"); check("types", box._text == "qw W", box._text)
		check("R3 is Capital there, and no menu", not (env.ForguardMenu and env.ForguardMenu:IsShown()))
		tap("PAD3"); check("Square deletes", box._text == "qw ", box._text)
		tap("PADLSTICK"); check("L3 is Signs, not the menu", not (env.ForguardMenu and env.ForguardMenu:IsShown())); tap("PADDUP"); tap("PAD1"); check("signs", box._text == "qw @", box._text); tap("PAD3"); tap("PAD3")
		tap("PADFORWARD"); check("Options runs its Enter and the search", not K.IsOpen() and entered == "qw" and searched == "qw", tostring(entered) .. "/" .. tostring(searched))
		look(); kbFocus = box; look(); tap("PAD2"); check("Circle closes, text stays", not K.IsOpen() and box._text == "qw" and fp:IsShown())
		look(); w:Fire("GLOBAL_MOUSE_DOWN"); kbFocus = box; look(); check("not for the mouse", not K.IsOpen()); kbFocus = nil; look(); w.now = 105
		w.pg.db.options.keyboard = false; kbFocus = box; look(); check("off", not K.IsOpen()); w.pg.db.options.keyboard = nil; kbFocus = nil; look()
		env.ControllerForeverChatEdit = w.Frame("Frame", nil, ui); kbFocus = box; look(); check("not beside Controller Forever's keyboard", not K.IsOpen()); env.ControllerForeverChatEdit = nil; kbFocus = nil; look()
		-- item names
		local loads = {}; w.now = 108; env.GetLocale = function() return "enUS" end
		local gameNames = { [4338] = "Mageweave Cloth", [7] = "Iron Bar" }
		env.C_Item = env.C_Item or {}; env.C_Item.GetItemNameByID = function(id) return gameNames[id] end; env.C_Item.RequestLoadItemDataByID = function(id) loads[#loads + 1] = id end
		env.C_Container = { GetContainerNumSlots = function(b) return b == 0 and 1 or 0 end, GetContainerItemID = function() return 7 end }
		F.db = { itemCache = { [1] = { "Mage Hat" }, [2] = { "Robe of the Magi" }, [3] = { "Damage Oil" }, [4] = { "Heavy Iron Rod" } }, recentSearches = { "silk cloth" },
			realms = { ["X-Horde"] = { prices = { [4338] = { 100, 900 }, [1] = { 5, 1 }, [99] = { 5, 700 } } } } }
		local function shown() local t = {}; for _, e in ipairs(w.pg.Suggest.List(F, box._text)) do t[#t + 1] = e.name end; return table.concat(t, "|") end
		box._text = ""; kbFocus = box; look(); check("past searches first", K.IsOpen() and shown() == "silk cloth", shown())
		check("asks the game for a missing name once", #loads == 1 and loads[1] == 99, #loads)
		gameNames[99] = "Magebloom"; w:Fire("ITEM_DATA_LOAD_RESULT", 99, true); check("and keeps it", w.pg.db.names[99] == "Magebloom" and w.pg.db.names[4338] == nil)
		box._text = "mag"; check("mag", shown() == "Mageweave Cloth|Magebloom|Mage Hat|Robe of the Magi|Damage Oil", shown())
		box._text = "iron"; check("own bags and word starts", shown() == "Iron Bar|Heavy Iron Rod", shown())
		box._text = "silk cloth; mag"; check("the last of several", w.pg.Suggest.List(F, box._text)[1].text == "silk cloth; Mageweave Cloth")
		box._text = "ma"; K.Names(); tap("PADLSTICK"); tap("PADLSTICK"); tap("PADRIGHT")
		tap("PADLTRIGGER"); tap("PADDRIGHT"); check("L2 and D-pad in the names", P.Focused().text._text == "Magebloom", P.Focused().text._text)
		tap("PADDDOWN"); tap("PADDDOWN"); check("down to the keys", P.Focused().char ~= nil, P.Focused().char); tap("PADDUP"); check("up to the names", P.Focused().text._text ~= nil and P.Focused().char == nil)
		tap("PAD2"); check("Circle closes from the names too", not K.IsOpen() and box._text == "ma"); look()
		searched = nil; kbFocus = box; look(); tap("PADLTRIGGER"); tap("PAD1"); check("picking one searches", not K.IsOpen() and searched == "Mageweave Cloth" and box._text == searched, searched)
		look(); recent:Hide(); kbFocus = box; look(); tap("PADLTRIGGER"); check("no names in other boxes", K.IsOpen() and P.Focused().char ~= nil and #loads == 1); tap("PAD2"); look(); recent:Show()
		w.pg.db.options.suggest = false; check("suggestions off", w.pg.Suggest.For(box) == nil); w.pg.db.options.suggest = nil; F.db = nil
		box._src = "Interface/AddOns/ControllerForever_Bags/x.lua:1"; check("not in its windows", not K.Suits(box)); box._src = "Interface/AddOns/Blizzard_AuctionHouseUI/x.lua:1"; check("not for the game's boxes", not K.Suits(box))
		box._src = "Interface/AddOns/Auctionator/x.lua:1"; box:SetParent(env.AuctionHouseFrame); check("nor for any box in its windows", not K.Suits(box)); box:SetParent(nil); w.now = nil; F.AHSearch = nil
	end
	-- the options window
	env.C_AddOns = { IsAddOnLoaded = function(n) return n == "Polestar" or n == "ForeverProfiteer" or n == "Posty_Forever" end }
	w.pg.db.log[#w.pg.db.log + 1] = { t = 1, kind = "buttons", addon = "Posty_Forever", text = "37 skipped" }
	env.SlashCmdList.FORGUARD(""); local O = env.ForguardOptions
	check("/fg opens the options", O and O:IsShown())
	local keys = {}; for _, x in ipairs(w.pg.Options.Sections()) do keys[#keys + 1] = x.name end
	check("a section for each addon", table.concat(keys, "|") == "Overview|Auction House|Forever Profiteer|Polestar|Mail|General", table.concat(keys, "|"))
	check("controller hints", O.hints._text:find("L2", 1, true) and O.hints._text:find("Open", 1, true), O.hints._text)
	env.InputIconTextureSetUtility = { GetNormalActiveInputIconButtonTexture = function(b) return "pic-" .. b end }; env.C_Texture = { GetAtlasInfo = function() return {} end }
	w.pg.Options.Refresh(); check("as pictures when the game has them", O.hints._text:find("|A:pic-PAD1:", 1, true), O.hints._text)
	local function tap(b) down(pad2, b); up(pad2, b) end
	lay(O, 0, 1000); tap("PADRTRIGGER"); check("R2 to the next place", P.Focused().row.go == "ForeverProfiteer:ah")
	tap("PADRSHOULDER"); tap("PADRSHOULDER"); check("R1 to the next addon", P.Focused().row.option == "dockPolestar")
	tap("PAD2"); check("Circle goes back to the place", O:IsShown() and P.Focused().row.go == "Polestar:ah")
	do -- an addon that is installed but turned off keeps its place, and no row hides behind a shared setting's name
		env.C_AddOns.DoesAddOnExist = function(n) return n == "Polestar" or n == "CraftProfit" end
		local has = {}; for _, x in ipairs(w.pg.Options.List()) do has[x.key] = true end
		check("turned off but listed", has["CraftProfit:ah"] and not has["Disenchantry:ah"] and w.pg.Options.Intro("CraftProfit:ah"):find("turned off", 1, true) and not w.pg.Options.Intro("Polestar:ah"):find("turned off", 1, true))
		env.C_AddOns.DoesAddOnExist = nil
		local all, shown = w.pg.Options.Rows("general"), 0
		for _, r in ipairs(all) do if not env.AxiosMoiraiShared.KEYS[r.key or ""] then shown = shown + 1 end end
		check("all general settings reach the shared page", #all == 5 and shown == 5, shown .. "/" .. #all)
	end
	do -- on the shared page an addon with fixes in two places is one entry
		w.pg.db.places.Polestar = { vendor = true }; w.pg.db.places.ForeverProfiteer = { vendor = true }
		local n, key, old = 0, nil, #w.pg.Options.Rows("Polestar:ah")
		for _, x in ipairs(w.pg.Options.List()) do if x.name == "Polestar" then n, key = n + 1, x.key end end
		local two = 0; for _, x in ipairs(w.pg.Options.Sections()) do if x.addon == "Polestar" then two = two + 1 end end
		local rows = key and w.pg.Options.Rows(key) or {}
		check("one entry for two places", two == 2 and n == 1 and #rows == 4 and rows[4].fix.allow == "Polestar", two .. "/" .. n .. "/" .. #rows)
		check("same rows each time", #w.pg.Options.Rows(key) == old)
		w.pg.db.places.Polestar, w.pg.db.places.ForeverProfiteer = nil, nil
	end
	do -- another addon of ours beside it: the bumpers take the bigger step, unless its colors and buttons are not shared
		env.UnitName = function() return "A" end; env.GetRealmName = function() return "R" end; local shared = env.AxiosMoiraiShared; check("alone nothing changes", not shared:Several())
		local before = O.hints._text
		shared:Register({ key = "Other", name = "Other", order = 9, wantsButton = function() return true end, follows = function() return true end, placeButton = function() end,
			kit = { Theme = { Get = function() return 0.1, 0.2, 0.3 end } } })
		w.pg.Options.Refresh(); check("hints follow the bumpers", O.hints._text ~= before and O.hints._text:find("PADLSHOULDER.-PADRSHOULDER.-Place"), O.hints._text)
		check("shared color", shared:Color("bg") == 0.1)
		local at = P.Focused().row.go; tap("PADRSHOULDER"); check("R1 changes the place", P.Focused().row.go ~= at, P.Focused().row.go); tap("PADLSHOULDER")
		w.pg.db.options.follow = false; w.pg.Options.Refresh(); check("not when it has its own", O.hints._text:find("PADLTRIGGER.-PADRTRIGGER.-Place")); w.pg.db.options.follow = nil
		w.pg.Options.PlaceButton(); for i, m in ipairs(shared.members) do if m.key == "Other" then table.remove(shared.members, i) break end end; w.pg.Options.Refresh()
	end
	tap("PADRTRIGGER"); check("R2 skips the addons; one addon is the place's page", P.Focused().row.allow == "Posty_Forever")
	tap("PADRTRIGGER"); local g1 = P.Focused(); check("general settings", g1.row.option == "warn")
	local g2; for _, c in ipairs({ O:GetChildren() }) do if c.row and c.row.option == "buttons" then g2 = c end end
	local said = O.help._text; g2._scripts.OnEnter(g2, false); check("a resting mouse changes nothing", P.Focused() == g1 and O.help._text == said)
	g2._scripts.OnEnter(g2, true); check("a moving mouse takes the highlight along", P.Focused() == g2 and O.help._text ~= said)
	w.pg.Options.Show("ForeverProfiteer:ah"); local f1 = P.Focused()
	check("an addon's fixes", f1 and f1.row and f1.row.option == "titleButtons", f1 and f1.row and f1.row.go)
	down(pad2, "PADDRIGHT"); up(pad2, "PADDRIGHT"); check("right turns a fix off", w.pg.Option("titleButtons") == false)
	w.pg.CraftShuffleFix.Update(); check("and it is", not row:IsShown() and w.pg.Menu.Here())
	down(pad2, "PAD1"); up(pad2, "PAD1"); check("Cross turns it on", w.pg.Option("titleButtons") == true)
	w.pg.Options.Show("mail"); f1.row = O and f1.row; P.Focused():Click(); check("an addon's buttons allowed", w.pg.db.allow.posty_forever == true); P.Focused():Click()
	check("and skipped again", w.pg.db.allow.posty_forever == nil)
	for _, x in ipairs(w.pg.Options.Sections()) do check("status for " .. x.name, type(x.now()) == "string") end
	check("Auctionator keeps its buttons", w.pg.Buttons.Allowed("Auctionator"))
	w.pg.db.places.Posty_Forever = { mail = true, vendor = true }; w.pg.db.places.Forpost = { mail = true }; keys = {}
	for _, x in ipairs(w.pg.Options.Sections()) do keys[#keys + 1] = x.key end
	check("an addon in two places", table.concat(keys, "|") == "overview|ah|ForeverProfiteer:ah|Polestar:ah|mail|other|general", table.concat(keys, "|"))
	down(pad2, "PAD2"); up(pad2, "PAD2"); check("Circle closes the options", not O:IsShown())
	w.pg.CraftShuffleFix.Update()
	-- item tooltips, at the sizes in a second real screenshot
	local tt = w.Frame("GameTooltip", "GameTooltip", ui); w.tainted.GameTooltip = nil
	ui._w, ui._h, ui._t = 2000, 876, 876; layer._w, layer._h, layer._t = 2000, 876, 876
	fp._w, fp._h, fp._l, fp._t = 1330, 740, 642, 800
	star._w, star._h, star._l, star._t = 335, 485, 300, 822; star._shown = true
	w.pg.Windows.moved[star] = w.pg.Windows.moved[star] or { host = fp, addon = "Polestar", strata = "LOW", points = {}, pair = {} }
	F.Widgets.ItemTooltip = function(owner) tt._point = nil; tt._owner, tt._shown, tt._w, tt._h, tt._l, tt._t = owner, true, 322, 200, 314, 800; tt:SetPoint("TOPRIGHT", fp, "TOPLEFT", -6, 0) end
	w.pg.Windows.WatchTips()
	local function at() local s = tt._scale or 1; if tt._point[2] ~= ui then return end; return tt._point[4] * s, tt._point[5] * s, s end
	local function clear() local x, y, s = at(); if not x then return false end
		local r = { l = x, t = y, r = x + tt._w * s, b = y - tt._h * s }
		return w.pg.Windows.Overlap(r, w.pg.Windows.Rect(star)) == 0 and w.pg.Windows.Overlap(r, w.pg.Windows.Rect(fp)) == 0 and r.l >= 0 and r.b >= 0 and r.r <= 2000 and r.t <= 876 end
	F.Widgets.ItemTooltip(dash, fp); check("short tooltip clear of both windows", clear(), at())
	tt._h = 370; for _, f in ipairs(w.frames) do if f._scripts.OnUpdate and f._shown and f ~= tt then f._scripts.OnUpdate(f, 0.01) end end
	local _, _, size = at(); check("still clear when it grows, a little smaller", clear() and size < 1 and size >= 0.79, size)
	tt._shown = false; for _, f in ipairs(w.frames) do if f._scripts.OnUpdate and f._shown then f._scripts.OnUpdate(f, 0.01) end end
	check("its size is put back", tt._scale == 1, tt._scale)
	star._shown = false; F.Widgets.ItemTooltip(dash, fp); check("left alone with nothing to cover", tt._point[2] == fp); star._shown = true
	fp._shown = false; w.pg.CraftShuffleFix.Update(); check("row gone on Blizzard's window", not row:IsShown())
	env.Polestar.Materials.Search(8, 1); check("Polestar's own search otherwise", own == 8)
	for _, l in ipairs(w.pg.db.log) do check("no handler errors", l.kind ~= "error", l.text) end
end

-- a CraftShuffle we don't know
local w = World(true, false, false); w.env.CraftShuffle = { Planner = {} }
do local ns = {}; for _, f in ipairs({ "Core", "Buttons", "Options", "Windows", "Recipes", "CraftShuffle", "Disenchantry", "Pad", "Menu", "Suggest", "Keyboard", "Checker", "Blame", "Commands" }) do w:Load(PG .. "/" .. f .. ".lua", "Forguard", ns) end; w.pg = ns end
check("unknown CraftShuffle left alone", w.pg.CraftShuffleFix.unknown and w.env.CraftShuffle.Planner.BuyItem == nil)

-- button rule
w = World(true, false, true); w:OpenAH()
local ah = w.env.AuctionHouseFrame
local function child(name, src, writer) local f = w.Frame("Button", name, ah); f._src = src; if name then w.tainted[name] = writer end return f end
local a = child(nil, "Interface/AddOns/SomeAddon/UI.lua:10")
local b = child("OtherAddonButton", "UI.lua:3", "OtherAddon")
local c = child(nil, "Interface/AddOns/Blizzard_AuctionHouseUI/x.xml:1")
local d = child("BankSlot1", "Bank.xml:4", "SomeAddon")
local e = child(nil, "Interface/AddOns/ControllerForever_AuctionHouse/x.lua:1")
local s = child(nil, "x.lua:9"); s._taint = { [0] = "Mystery" }
w.pg.Buttons.Scan()
check("addon button by source skipped", w.marked[a]); check("addon button by name skipped", w.marked[b])
check("game button kept", not w.marked[c]); check("game frame made while marked kept", not w.marked[d])
check("Controller Forever kept", not w.marked[e]); local sampled = false; for _, l in ipairs(w.pg.db.log) do if l.kind == "sample" and l.addon == "Mystery" then sampled = true end end
check("unclear frame kept, sampled", not w.marked[s] and sampled)
w.env.SlashCmdList.FORGUARD("allow SomeAddon"); check("allow gives buttons back", not w.marked[a] and w.marked[b])
w.env.SlashCmdList.FORGUARD("skip SomeAddon"); check("skip takes them again", w.marked[a])
w.env.SlashCmdList.FORGUARD("buttons off"); check("off releases all", count(w.marked) == 0)
w.pg.Buttons.Scan(); check("off stays off", count(w.marked) == 0)
w.env.SlashCmdList.FORGUARD("buttons on"); w.env.SlashCmdList.FORGUARD("status"); w.env.SlashCmdList.FORGUARD("log")
local cw = World(true, false, true, true); cw:OpenAH(); cw.Frame("Button", nil, cw.env.AuctionHouseFrame)._src = "Interface/AddOns/Q/u.lua:1"; cw.pg.Buttons.Scan()
check("nothing marked in combat", count(cw.marked) == 0)

-- checker
w = World(true, false, true); w:OpenAH(); w.blame = "TabAddon"; w.env.AuctionHouseFrame.numTabs = 5
w.tainted.ToggleAllBags = "BagAddon"; w.env.ToggleAllBags = function() end
w.pg.Checker.Run(); w.pg.Checker.Run()
local n = 0 for _, p in ipairs(w.prints) do if p:find("TabAddon", 1, true) then n = n + 1 end end
check("checker names the addon once", n == 1, n)
check("weak finding only logged", not w:Said("BagAddon") and count(w.pg.Checker.found) == 2)

-- blame
w:Fire("ADDON_ACTION_FORBIDDEN", "Bad", "SetPreferredGamepadInteractTarget()")
check("blame said", w:Said("blames |cffffd100Bad")); check("reload offered", w.env.ForguardPanel and w.env.ForguardPanel:IsShown())
check("reload is the secure kind", w.env.ForguardReload.attr_macrotext == "/reload")
w:Fire("ADDON_ACTION_FORBIDDEN", "Bad", "SetPreferredGamepadInteractTarget()"); check("counted, said once", w.pg.Blame.counts.Bad == 2)
w = World(true, false, true, true); w:Fire("ADDON_ACTION_FORBIDDEN", "Bad", "SetPreferredGamepadInteractTarget()")
check("no panel in combat", w.env.ForguardPanel == nil); w.combat = false; w:Fire("PLAYER_REGEN_ENABLED"); check("panel after combat", w.env.ForguardPanel ~= nil)
w = World(false, false, true); w:Fire("ADDON_ACTION_FORBIDDEN", "Bad", "X()"); check("quiet with the mouse UI", #w.prints == 0)
for _, l in ipairs(w.pg.db.log) do check("no handler errors", l.kind ~= "error", l.text) end
print(passed .. " passed, " .. failed .. " failed"); os.exit(failed == 0 and 0 or 1)
