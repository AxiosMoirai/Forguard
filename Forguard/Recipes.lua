-- Searches other addons start while Forever Profiteer's window is up go to its Search tab, instead of a list in the
-- game's window behind it. Also the buttons CraftProfit puts inside the game's window, for Forguard's own row.
-- Each is written for one addon and does nothing when that addon looks different.
local _, ns = ...
local Recipes = {}
ns.Recipes = Recipes

-- Forever Profiteer's window and its functions, while it is up.
function Recipes.Profiteer()
	local fp, f = _G.ForeverProfiteer, _G.ForeverProfiteerFrame
	if type(fp) == "table" and ns.Windows.Shown(f) then return f, fp end
end

-- Its own search, the one its rows use. True when it was sent. With the gamepad UI it stays inside its own window;
-- otherwise it may drive the game's, so then it is not used.
function Recipes.Search(itemID)
	if not ns.Option("searches") then return false end
	local _, fp = Recipes.Profiteer()
	local bridge = fp and fp.AHBridge
	if not (itemID and type(bridge) == "table" and type(bridge.Search) == "function") then return false end
	if type(fp.KeepBlizzardAH) ~= "function" or not fp.KeepBlizzardAH() then return false end
	local ok, sent = pcall(bridge.Search, bridge, itemID)
	return ok and sent and true or false
end

-- The order of sides to try for a tooltip next to `box`, keeping off `over`.
function Recipes.TipSides(box, over, screen)
	local left, right = box.l, screen - box.r
	if over and over.r <= box.l + 1 then left = box.l - over.r end
	if over and over.l >= box.r - 1 then right = over.l - box.r end
	local wide = 340
	if left >= wide then return { "left", "above", "below", "right" } end
	if right >= wide then return { "right", "above", "below", "left" } end
	return { "above", "below", "left", "right" }
end

-- The edges of the auction house windows on either side of `box`.
function Recipes.Beside(box, rect)
	local near = { r = 0, l = UIParent:GetWidth() }
	local list = { [_G.AuctionHouseFrame or 0] = true, [_G.ForeverProfiteerFrame or 0] = true, [_G.PolestarAuctionBuys or 0] = true,
		[_G.CraftProfitShoppingFrame or 0] = true }
	for f in pairs(ns.Windows.moved) do list[f] = true end
	for f in pairs(ns.Windows.own) do list[f] = true end
	for f in pairs(list) do
		local r = ns.Windows.Shown(f) and rect(f)
		if r and r.b < box.t and r.t > box.b then
			if r.r <= box.l + 1 then near.r = math.max(near.r, r.r)
			elseif r.l >= box.r - 1 then near.l = math.min(near.l, r.l) end
		end
	end
	return near
end

local done = {}
function Recipes.Install()
	local craft = _G.CraftProfit
	local shop = type(craft) == "table" and craft.Shopping
	if not done.craft and type(shop) == "table" and type(shop.Search) == "function" and type(shop.SearchAll) == "function" then
		done.craft = true
		local search, all = shop.Search, shop.SearchAll
		function shop:Search(itemID, ...)
			if Recipes.Search(itemID) then return true end
			return search(self, itemID, ...)
		end
		function shop:SearchAll(...)
			local n = all(self, ...)
			if n and ns.Option("searches") and Recipes.Profiteer() then
				ns.Print("Forever Profiteer can't show a search for several items. The results are on the Buy tab of Blizzard's window; a click on one item searches here.")
			end
			return n
		end
	end
	local star = _G.Polestar
	local materials = type(star) == "table" and star.Materials
	if not done.star and type(materials) == "table" and type(materials.Search) == "function" then
		done.star = true
		local search = materials.Search
		function materials.Search(itemID, count, ...)
			if Recipes.Search(itemID) then
				ns.Print(string.format("search sent. Polestar's list needs %s.", tostring(count or 1)))
				return true
			end
			return search(itemID, count, ...)
		end
	end
	-- Controller Forever swaps its full bag window for its small one whenever the game's auction house is up with room at
	-- its right, whatever layout you picked. With the switch on it is told there is no room, as on a narrow screen.
	local cf = _G.ControllerForever
	local bags = type(cf) == "table" and cf.Inv
	if done.bags ~= bags and type(bags) == "table" and type(bags.dockHost) == "function" then
		done.bags = bags
		local host = bags.dockHost
		function bags.dockHost(...)
			local where = host(...)
			if where == "game" and ns.Option("fullBags") then return nil end
			return where
		end
		-- Beside the game's auction house it puts item tooltips outside both windows, which ends up in the corner of
		-- the screen, far from the bags. Here they go beside the bags, clear of the windows next to them.
		local tips, kit = bags.dockTips, cf.Kit
		if type(tips) == "function" and type(kit) == "table" and type(kit.placeTipsAround) == "function"
			and type(kit.frameRect) == "function" and type(kit.unionRect) == "function" then
			function bags.dockTips(inst, ...)
				if not (ns.Option("bagTips") and type(inst) == "table" and type(inst.dock) == "table" and inst.dock.host == "game") then return tips(inst, ...) end
				local box = kit.unionRect({ kit.frameRect(inst.frame) or false, kit.frameRect(inst.simpleSide) or false })
				if not box then return tips(inst, ...) end
				return kit.placeTipsAround("kit", box, Recipes.TipSides(box, Recipes.Beside(box, kit.frameRect), UIParent:GetWidth()))
			end
		end
	end
end

Recipes.Install()
ns.On("ADDON_LOADED", function(name) if name == "CraftProfit" or name == "Polestar" or name == "ControllerForever_Bags" then Recipes.Install() end end)
ns.On("PLAYER_LOGIN", Recipes.Install)

-- Polestar's list opens with the auction house and takes the controller, ahead of Forever Profiteer, which asks for
-- it only once you press the D-pad, and of the game's own window, with no way over to it. Its own way for a window that opened by itself is to wait until you ask for it (its
-- focus binding), so the list is put in that state, once a visit. Take it back after that and it stays yours.
local handed = false
function Recipes.HandOver()
	if handed or ns.InCombat() or not ns.Option("handOver") or not ns.GamepadUI()
		or not (Recipes.Profiteer() or ns.Windows.Shown(_G.AuctionHouseFrame)) then return end
	local star, list = _G.Polestar, _G.PolestarAuctionBuys
	local pad = type(star) == "table" and star.Gamepad
	if not (type(pad) == "table" and type(pad.Close) == "function" and type(pad.Open) == "function") then return end
	local entry = pad.entry
	if not (ns.Windows.Shown(list) and type(entry) == "table" and entry.frame == list) then return end
	handed = true
	if entry.manual then return end
	local spec = {}
	for key, value in pairs(type(entry.spec) == "table" and entry.spec or {}) do spec[key] = value end
	spec.unasked = function() return true end
	pad.Close(list)
	pad.Open(list, spec)
end
ns.On("AUCTION_HOUSE_CLOSED", function() handed = false end)

-- An addon's own button inside the game's window: { its name, a short label, or nil for the button's own text }
Recipes.BUTTONS = {
	{ "CraftProfitScanButton", nil, 150 },
	{ "CraftProfitShoppingButton", "CraftProfit list", 130, "CraftProfitShoppingFrame" },
}

-- Does what a click on that button does.
function Recipes.Press(name)
	local b = _G[name]
	local click = type(b) == "table" and b.GetScript and b:GetScript("OnClick")
	if click then click(b, "LeftButton") end
end

-- The bags open with the auction house, a moment before Forever Profiteer's window, and light an item at once. Its
-- tooltip was then placed without that window, and stays there as long as the same item is lit. So it is looked at
-- while the auction house is open, and placed again when it covers that window or isn't beside the bags.
local bagTip = {}
function Recipes.BagTip()
	local cf, profiteer, ah = _G.ControllerForever, Recipes.Profiteer(), _G.AuctionHouseFrame
	local host = profiteer or ns.Windows.Shown(ah) and ah
	local bags, kit = type(cf) == "table" and cf.Inv, type(cf) == "table" and cf.Kit
	if not (host and ns.Option("bagTips") and type(bags) == "table" and type(kit) == "table") then return end
	pcall(function()
		local inst = kit.live and kit.live[bags.ID]
		if not (inst and inst.open and inst.tipShown and type(inst.dock) == "table" and inst.dock.host == "game") then return end
		local set = kit.tipsNow("kit")
		local tip = set and set.own
		if not (tip and ns.Windows.Shown(tip)) or set.real and not kit.tipOurs() then return end
		local r, over = ns.Windows.Rect(tip), ns.Windows.Rect(host)
		local box = ns.Windows.Rect(inst.frame)
		if not (r and over and box) then return end
		local side = ns.Windows.Shown(inst.simpleSide) and ns.Windows.Rect(inst.simpleSide)
		if side then box = { l = math.min(box.l, side.l), r = math.max(box.r, side.r), b = math.min(box.b, side.b), t = math.max(box.t, side.t) } end
		local away = math.max(r.l - box.r, box.l - r.r, r.b - box.t, box.b - r.t) > 40 * UIParent:GetEffectiveScale()
		if not away and ns.Windows.Overlap(r, over) == 0 then return end
		if bagTip.l == r.l and bagTip.t == r.t and bagTip.ol == over.l and bagTip.ot == over.t then return end -- no better place
		bags.dockTips(inst)
		r = ns.Windows.Rect(tip) or r
		bagTip.l, bagTip.t, bagTip.ol, bagTip.ot = r.l, r.t, over.l, over.t
	end)
end

-- Forever Profiteer takes the controller at the first press on the D-pad or L1/R1, a press that does nothing else.
-- Until then the game has it: Circle closes the auction house behind that window and leaves it standing. So that first
-- press is made for you, once a visit, through its own handler.
local started = false
function Recipes.PadFirst()
	if started or not ns.Option("padFirst") or ns.InCombat() or not ns.CraftShuffleFix.inUse then return end
	local _, fp = Recipes.Profiteer()
	local pad = _G.ForeverProfiteerPadInput
	if not (fp and ns.Windows.Shown(pad)) or ns.Pad.Focused() or ns.Pad.Popup() then return end
	local gp = fp.Gamepad
	if type(gp) ~= "table" or type(gp.Focus) ~= "function" then return end
	started = true
	if gp:Focus() then return end
	local down, up = pad:GetScript("OnGamePadButtonDown"), pad:GetScript("OnGamePadButtonUp")
	if not (down and up) then return end
	pcall(down, pad, "PADLSHOULDER")
	pcall(up, pad, "PADLSHOULDER")
end

-- Closes Forever Profiteer's window with the auction house, unless it was open before.
local visiting, before = false, false
function Recipes.Before() -- looked at now and then away from the auction house
	if not visiting then before = Recipes.Profiteer() ~= nil end
end
ns.On("AUCTION_HOUSE_SHOW", function() visiting, started = true, false end)
ns.On("AUCTION_HOUSE_CLOSED", function()
	if not visiting then return end
	C_Timer.After(0, function()
		if not visiting then return end
		visiting = false
		local host, fp = Recipes.Profiteer()
		if before or not host or not ns.Option("closeWith") or not ns.GamepadUI() or ns.InCombat() then return end
		if type(fp.KeepBlizzardAH) == "function" and fp.KeepBlizzardAH() then host:Hide() end
	end)
end)

-- Controller Forever's bags open with the auction house and hold the controller, so the game's window under them gets no
-- presses. Its own step for "over to the window beside" (L2, or Select) is done for you, once a visit and only as
-- it opens, the way it does by itself at a mailbox. That lets go of its own keys; nothing of the game's is touched.
-- With Forever Profiteer's window up there is nothing to do: that one reads the controller itself.
local BAGS_FROM, BAGS_UNTIL = 0.3, 2
local opened
ns.On("AUCTION_HOUSE_SHOW", function() opened = GetTime() end)
ns.On("AUCTION_HOUSE_CLOSED", function() opened = nil end)
function Recipes.BagsWait()
	if not opened or GetTime() - opened < BAGS_FROM then return end
	if GetTime() - opened > BAGS_UNTIL or not ns.Option("bagsWait") or Recipes.Profiteer() then opened = nil return end
	if not ns.GamepadUI() or not ns.Windows.Shown(_G.AuctionHouseFrame) then return end
	local cf = _G.ControllerForever
	local bags, kit = type(cf) == "table" and cf.Inv, type(cf) == "table" and cf.Kit
	if not (type(bags) == "table" and type(kit) == "table" and type(bags.visit) == "function" and type(bags.selectVisit) == "function") then return end
	pcall(function()
		local inst = kit.live and kit.live[bags.ID]
		if not (inst and inst.open) then return end
		if inst.away then opened = nil return end -- already waiting, or you went over yourself
		-- (nil while you hold an item, type, or have one of its panels open: then it stays yours)
		if bags.selectVisit(inst) == "auction house" and bags.visit(inst) then opened = nil end
	end)
end

-- What Enter does in a text box. Forever Profiteer's search hangs on the box as an extra step that may not be part of
-- what the box hands out, so on its Search tab the search is started when that didn't.
function Recipes.Enter(box)
	local _, fp = Recipes.Profiteer()
	local search = fp and fp.AHSearch
	local own = type(search) == "table" and type(search.SearchText) == "function" and ns.Windows.Shown(rawget(box, "recent"))
	if own then
		if not done.search then
			done.search = true
			hooksecurefunc(search, "SearchText", function() Recipes.searched = true end)
		end
		Recipes.searched = false
	end
	local enter = box:GetScript("OnEnterPressed")
	if enter then
		local ok, err = pcall(enter, box)
		if not ok then ns.Log("error", ns.name, "enter: " .. tostring(err)) end
	end
	if own and not Recipes.searched then pcall(search.SearchText, search, box:GetText()) end
end
