-- When an addon shows its own window over one of the game's, the windows other addons docked beside the game's are
-- moved beside the one in use, and put back when it closes.
--
-- Only addon-made frames are touched, never the game's: not a frame the game protects, not one in combat, and not
-- one that sits inside the game's window (those often read or drive it, so they need a recipe of their own).
-- Another pair, such as a mail window, is one more line in PAIRS.
local _, ns = ...
-- own: windows Forguard places itself (CraftShuffle's list, Disenchantry's)
local Windows = { moved = {}, noted = {}, own = {} }
ns.Windows = Windows

local PAIRS = {
	{ game = "AuctionHouseFrame", own = { "ForeverProfiteerFrame" }, show = "AUCTION_HOUSE_SHOW", hide = "AUCTION_HOUSE_CLOSED" },
}

local MIN_W, MIN_H = 120, 80 -- smaller than this is a button or a bar, not a window
local SEARCH_EVERY = 1.5 -- seconds between looks for newly docked windows

-- Frame positions in screen pixels, so windows with different scales can be compared.
function Windows.Rect(f)
	local ok, l, b, r, t = pcall(function()
		local k = f:GetEffectiveScale()
		return f:GetLeft() * k, f:GetBottom() * k, f:GetRight() * k, f:GetTop() * k
	end)
	if ok and r > l and t > b then return { l = l, b = b, r = r, t = t } end
end
local Rect = Windows.Rect

function Windows.Overlap(a, c)
	local w, h = math.min(a.r, c.r) - math.max(a.l, c.l), math.min(a.t, c.t) - math.max(a.b, c.b)
	return (w > 0 and h > 0) and w * h or 0
end
local Overlap = Windows.Overlap

local function Shown(f)
	if type(f) ~= "table" or type(f.IsShown) ~= "function" then return false end
	local ok, shown = pcall(f.IsShown, f)
	return ok and shown and true or false
end
Windows.Shown = Shown

-- The frames on the screen: those on UIParent, and those on a layer an addon keeps over the whole screen for its own
-- windows (Polestar does).
function Windows.Frames()
	local out, layered, screen = {}, {}, Rect(UIParent)
	for _, f in ipairs({ UIParent:GetChildren() }) do
		out[#out + 1] = f
		pcall(function()
			if f:IsForbidden() or not f:IsShown() then return end
			local name = f:GetName()
			local r = name and ns.Writer(_G, name) and Rect(f)
			if r and screen and r.r - r.l > 0.95 * (screen.r - screen.l) and r.t - r.b > 0.95 * (screen.t - screen.b) then
				for _, child in ipairs({ f:GetChildren() }) do
					out[#out + 1] = child
					layered[#layered + 1] = child
				end
			end
		end)
	end
	return out, layered
end

-- The windows on the screen, but for those in `seen` and the game's window under the one in use.
function Windows.Others(seen, scale, screen)
	local others = {}
	for _, pair in ipairs(PAIRS) do
		if _G[pair.game] then seen[_G[pair.game]] = true end
	end
	local function Add(o)
		if seen[o] then return end
		seen[o] = true
		pcall(function()
			if o:IsForbidden() or not o:IsShown() or o:GetEffectiveAlpha() < 0.1 then return end
			local r = Rect(o)
			-- windows only: no small bars, no covers over the whole screen
			if r and r.r - r.l > 150 * scale and r.t - r.b > 200 * scale and r.r - r.l < (screen.r - screen.l) * 0.6 then
				others[#others + 1] = r
			end
		end)
	end
	for _, o in ipairs(Windows.Frames()) do Add(o) end
	for o in pairs(Windows.moved) do Add(o) end
	if _G.CraftProfitShoppingFrame then Add(_G.CraftProfitShoppingFrame) end
	return others
end

-- Where `f` covers the least, level with `host` and on the screen: beside it, or past what already sits there.
-- Returns left and top in screen pixels.
function Windows.Spot(f, host)
	local at, screen = Rect(host), Rect(UIParent)
	local ok, scale = pcall(f.GetEffectiveScale, f)
	if not (at and screen and ok and type(scale) == "number" and scale > 0) then return end
	local w, h = f:GetWidth() * scale, f:GetHeight() * scale
	local others = Windows.Others({ [f] = true, [host] = true }, scale, screen)

	local gap = 4 * scale
	local spots = { at.r + gap, at.l - w - gap, screen.r - w }
	for _, o in ipairs(others) do
		spots[#spots + 1] = o.r + gap
		spots[#spots + 1] = o.l - w - gap
	end
	local top = math.max(math.min(at.t, screen.t), screen.b + h)
	local best, bestCost
	for _, x in ipairs(spots) do
		x = math.max(screen.l, math.min(x, screen.r - w))
		local spot = { l = x, r = x + w, t = top, b = top - h }
		-- covering the window in use counts double; between equals, the nearest one
		local cost = Overlap(spot, at) * 2 + math.min(math.abs(x - at.r), math.abs(at.l - spot.r))
		for _, o in ipairs(others) do cost = cost + Overlap(spot, o) end
		if not bestCost or cost < bestCost then best, bestCost = x, cost end
	end
	return best, top, scale, at
end

-- The addon's window in use over the game's, if any.
function Windows.InUse(pair)
	for _, name in ipairs(pair.own) do
		if Shown(_G[name]) then return _G[name] end
	end
end

-- The addon that made `f`, or nil when it may be the game's.
local function Maker(f)
	local owner = ns.Buttons.Owner(f)
	if owner then return owner end
	local ok, name = pcall(f.GetName, f)
	if ok and type(name) == "string" then return ns.Writer(_G, name) end
	-- no name: every field on it has to be an addon's
	local maker
	for key in pairs(f) do
		if type(key) == "string" then
			local writer = ns.Writer(f, key)
			if not writer then return nil end
			maker = writer
		end
	end
	return maker
end

local function AnchoredTo(f)
	local ok, _, rel = pcall(f.GetPoint, f, 1)
	return ok and rel or nil
end

local function IsDocked(f, game)
	if f:IsForbidden() or not f:IsShown() or f:IsProtected() or AnchoredTo(f) ~= game then return false end
	if f:GetWidth() < MIN_W or f:GetHeight() < MIN_H then return false end
	local a, b = Rect(f), Rect(game)
	if not (a and b) or Overlap(a, b) > 0.15 * (a.r - a.l) * (a.t - a.b) then return false end -- inside, not beside
	local maker = Maker(f)
	return maker and maker ~= ns.name and not maker:find("^ControllerForever") and maker or false
end

local moving = false
local function MoveTo(f, host)
	local x, top, scale, at = Windows.Spot(f, host)
	if not x then return end
	local hostScale = host:GetEffectiveScale()
	moving = true
	f:ClearAllPoints()
	-- tied to the window in use, so it follows when you drag that one
	f:SetPoint("TOPLEFT", host, "TOPLEFT", (x - at.l) / scale, (top - at.t) / scale)
	f:SetFrameStrata("DIALOG") -- never behind the window in use, also when there is no room beside it
	moving = false
	return hostScale
end

local function Take(f, host, addon, pair)
	local was = { host = host, addon = addon, strata = f:GetFrameStrata(), points = {}, pair = pair }
	for i = 1, f:GetNumPoints() do was.points[i] = { f:GetPoint(i) } end
	Windows.moved[f] = was
	MoveTo(f, host)
	if not Windows.noted[f] then
		Windows.noted[f] = true
		ns.Log("docked", addon, "moved beside " .. tostring(host:GetName()))
		-- some addons dock their window again whenever it is redrawn: follow at once
		hooksecurefunc(f, "SetPoint", function(self, _, rel)
			local now = Windows.moved[self]
			if moving or not now or rel ~= _G[now.pair.game] then return end
			C_Timer.After(0, function()
				if Windows.moved[self] == now and AnchoredTo(self) == rel and not ns.InCombat() then MoveTo(self, now.host) end
			end)
		end)
	end
end

local function GiveBack(f, was)
	Windows.moved[f] = nil
	pcall(f.SetFrameStrata, f, was.strata)
	if AnchoredTo(f) ~= was.host then return end -- you dragged it, or its addon placed it: leave it
	f:ClearAllPoints()
	for _, p in ipairs(was.points) do f:SetPoint(unpack(p)) end
end

local function Look(pair, host)
	local game = _G[pair.game]
	local function Try(f)
		if Windows.moved[f] then return end
		local ok, addon = pcall(IsDocked, f, game)
		if ok and addon and ns.Option("dock" .. addon) ~= false then Take(f, host, addon, pair) end
	end
	for _, f in ipairs(Windows.Frames()) do Try(f) end
	for _, f in ipairs({ game:GetChildren() }) do Try(f) end
end

-- Item tooltips of the window in use. Forever Profiteer puts them beside its window, right where the moved windows
-- are. When one would cover a moved window it goes to the nearest free place, a little smaller if only that fits.
local tip = {}
Windows.tip = tip

local function ResetTip()
	if tip.scale then pcall(GameTooltip.SetScale, GameTooltip, tip.scale) end
	tip.owner, tip.side, tip.scale, tip.w, tip.h, tip.always = nil, nil, nil, nil, nil, nil
end

-- Left, top (screen pixels) and size factor for a box of w by h that covers none of `rects`, nearest to `at`; nil if none.
function Windows.Free(w, h, at, rects, screen, least)
	for factor = 1, least or 0.795, -0.05 do
		local fw, fh = w * factor, h * factor
		local xs, ys, best, bestCost = { at.l - fw - 4, at.r + 4, screen.l, screen.r - fw }, { at.t, screen.t, screen.b + fh }, nil, nil
		for _, r in ipairs(rects) do
			xs[#xs + 1], xs[#xs + 2] = r.l - fw - 4, r.r + 4
			ys[#ys + 1], ys[#ys + 2], ys[#ys + 3] = r.t, r.b - 4, r.t + fh + 4
		end
		for _, x in ipairs(xs) do
			for _, y in ipairs(ys) do
				local spot = { l = x, r = x + fw, t = y, b = y - fh }
				if spot.l >= screen.l - 0.5 and spot.r <= screen.r + 0.5 and spot.t <= screen.t + 0.5 and spot.b >= screen.b - 0.5 then
					local free = true
					for _, r in ipairs(rects) do if Overlap(spot, r) > 0 then free = false break end end
					local cost = math.min(math.abs(at.l - spot.r), math.abs(spot.l - at.r)) + math.abs(at.t - y)
					if free and (not best or cost < bestCost) then best, bestCost = { x, y, factor }, cost end
				end
			end
		end
		if best then return best[1], best[2], best[3] end
	end
end

-- The tooltip together with those of what you wear, which hang on its side: width, height, and how far the tooltip's
-- own corner sits inside. Nil without one.
local function Group(tt)
	local r = Rect(tt)
	if not r then return end
	local all, any = { l = r.l, r = r.r, t = r.t, b = r.b }, false
	for _, f in ipairs({ _G.ShoppingTooltip1 or false, _G.ShoppingTooltip2 or false }) do
		if Shown(f) then
			for _, part in ipairs({ f, Shown(f.CompareHeader) and f.CompareHeader or nil }) do
				local o = Rect(part)
				if o then
					any = true
					all.l, all.r, all.t, all.b = math.min(all.l, o.l), math.max(all.r, o.r), math.max(all.t, o.t), math.min(all.b, o.b)
				end
			end
		end
	end
	if any then return all.r - all.l, all.t - all.b, r.l - all.l, all.t - r.t end
end

local function PlaceTip()
	local tt = GameTooltip
	local w, h = tt:GetWidth(), tt:GetHeight()
	local gw, gh, dx, dy = Group(tt)
	local kw, kh = w + (gw or 0) + 3 * (dx or 0), h + (gh or 0) -- (told apart by its side too)
	if tip.w and math.abs(tip.w - kw) < 0.5 and math.abs(tip.h - kh) < 0.5 then return end
	tip.w, tip.h = kw, kh
	local base, screen, at = tt:GetEffectiveScale() / tt:GetScale() * (tip.scale or tt:GetScale()), Rect(UIParent), Rect(tip.side)
	if not (screen and at and w > 0 and h > 0) then return end
	local rects = { at }
	local function Add(f) if Shown(f) then rects[#rects + 1] = Rect(f) end end
	for f in pairs(Windows.moved) do Add(f) end
	for f in pairs(Windows.own) do Add(f) end
	local docked = #rects
	Add((ns.Recipes.Profiteer()))
	if not ns.Recipes.Profiteer() then Add(_G.AuctionHouseFrame) end
	if docked == 1 and not tip.always then return end
	if not tip.scale and not tip.always then -- still where its addon put it: fine unless it covers one
		local now, covers = Rect(tt), false
		for i = 2, docked do if now and Overlap(now, rects[i]) > 0 then covers = true end end
		if not covers then return end
	end
	-- clear of every window when it can be (bags too), else at least of the moved ones
	local all = Windows.Others({ [tt] = true }, base, screen)
	for _, r in ipairs(rects) do all[#all + 1] = r end
	local x, y, factor
	if gw then
		x, y, factor = Windows.Free(gw, gh, at, all, screen, 1)
		if not x then x, y, factor = Windows.Free(gw, gh, at, rects, screen, 1) end
		if x then x, y = x + dx, y - dy end
	end
	if not x then x, y, factor = Windows.Free(w * base, h * base, at, all, screen) end
	if not x then x, y, factor = Windows.Free(w * base, h * base, at, rects, screen) end
	if not x then return end
	tip.scale = tip.scale or tt:GetScale()
	tt:SetScale(tip.scale * factor)
	tt:ClearAllPoints()
	tt:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / (base * factor), y / (base * factor))
end

-- The tooltip grows when the item's data or another addon's lines arrive, so it is looked at while it is up.
local tipWatch = CreateFrame("Frame")
tipWatch:Hide()
tipWatch:SetScript("OnUpdate", function(self)
	if not (tip.owner and GameTooltip:IsShown() and GameTooltip:GetOwner() == tip.owner) then
		ResetTip()
		self:Hide()
		return
	end
	pcall(PlaceTip)
end)

-- Polestar opens an item's tooltip over its own list. Its way for a tooltip with a place of its own is used here, so it
-- comes back to that place when Polestar draws it again.
local starTip
local function WatchStar()
	local star = _G.Polestar
	local widgets = type(star) == "table" and star.Widgets
	if starTip or type(widgets) ~= "table" or type(widgets.ItemTip) ~= "function" then return end
	starTip = widgets.ItemTip
	function widgets.ItemTip(owner, item, extra, place)
		local list, inside = _G.PolestarAuctionBuys, false
		if not place and ns.Option("starTips") and not ns.InCombat() and Shown(list) and Shown(_G.AuctionHouseFrame) then
			local f = owner
			for _ = 1, 12 do
				if f == list then inside = true break end
				f = f and f.GetParent and f:GetParent()
			end
		end
		if not inside then return starTip(owner, item, extra, place) end
		ResetTip()
		starTip(owner, item, extra, function(tt)
			tip.w = nil
			tt:SetPoint("TOPLEFT", list, "TOPRIGHT", 4, 0)
		end)
		if not (GameTooltip:IsShown() and GameTooltip:GetOwner() == owner) then return end
		tip.owner, tip.side, tip.always = owner, list, true
		pcall(PlaceTip)
		tipWatch:Show()
	end
end

function Windows.WatchTips()
	WatchStar()
	local _, fp = ns.Recipes.Profiteer()
	local widgets = fp and fp.Widgets
	if tip.hooked or type(widgets) ~= "table" or type(widgets.ItemTooltip) ~= "function" then return end
	tip.hooked = true
	hooksecurefunc(widgets, "ItemTooltip", function(owner, side)
		ResetTip()
		if not ns.Option("tips") or ns.InCombat() then return end
		if not (GameTooltip:IsShown() and GameTooltip:GetOwner() == owner) then return end
		tip.owner, tip.side = owner, side
		pcall(PlaceTip)
		tipWatch:Show()
	end)
end

-- The window in use was moved or resized: the others look for their place again, on the other side if that has room.
function Windows.Follow(pair, host)
	local r = Rect(host)
	if not r then return end
	local was = pair.rect
	pair.rect = r
	if not was or (math.abs(was.l - r.l) < 1 and math.abs(was.r - r.r) < 1 and math.abs(was.t - r.t) < 1 and math.abs(was.b - r.b) < 1) then return end
	for f, info in pairs(Windows.moved) do
		if info.pair == pair and AnchoredTo(f) == host then MoveTo(f, host) end
	end
	for f in pairs(Windows.own) do if Shown(f) then ns.CraftShuffleFix.Place(f) end end
end

-- Forever Profiteer steps behind the window you click when that one overlaps it. Polestar's windows sit on a layer as
-- large as the screen, so a click on any of them counted. Brought back unless the window clicked really covers it.
function Windows.KeepFront()
	local host = ns.Recipes.Profiteer()
	if not ns.Option("front") or ns.InCombat() or not host or not host.fpStrata then return end
	local mine = false
	for f in pairs(Windows.moved) do if Shown(f) and f:IsMouseOver() then mine = true end end
	for f in pairs(Windows.own) do if Shown(f) and f:IsMouseOver() then mine = true end end
	if not mine then
		local _, layered = Windows.Frames()
		local at, any = Rect(host), false
		for _, f in ipairs(layered) do
			local r = Shown(f) and f:IsMouseOver() and Rect(f)
			if r then
				if at and Overlap(at, r) > 0 then return end
				any = true
			end
		end
		if not any then return end
	end
	host:SetFrameStrata(host.fpStrata)
	host.fpStrata = nil
end
ns.On("GLOBAL_MOUSE_DOWN", function() C_Timer.After(0, Windows.KeepFront) end)

-- Forever Profiteer's button on the game's window, the way back to its own, is drawn above every window, so above its
-- own too. Seen through while that one is in front. Its addon shows and hides it all the time, so that is left alone.
local back = {}
local function FindBack()
	local game = _G.AuctionHouseFrame
	if back.button or not game then return back.button end
	for _, f in ipairs({ UIParent:GetChildren() }) do
		local ok, found = pcall(function()
			return not f:IsForbidden() and f:IsObjectType("Button") and not f:GetName() and AnchoredTo(f) == game
				and type(f.text) == "table" and f.text:GetText() == "Forever Profiteer" and not f:IsProtected()
		end)
		if ok and found then back.button = f return f end
	end
end

function Windows.WayBack()
	local host = ns.Recipes.Profiteer()
	if host and not back.host then
		back.host = host
		host:HookScript("OnShow", Windows.WayBack)
		host:HookScript("OnHide", Windows.WayBack)
	end
	local b = FindBack()
	if not b then return end
	local hide = ns.Option("wayBack") and host and not host.fpStrata and true or false
	if hide == (back.hidden or false) then return end
	back.hidden = hide
	b:SetAlpha(hide and 0 or 1)
	b:EnableMouse(not hide)
end

local since = 0
function Windows.Update(elapsed)
	if ns.InCombat() then return end
	since = since + (elapsed or SEARCH_EVERY)
	local look = since >= SEARCH_EVERY
	if look then since = 0 end
	ns.Recipes.HandOver()
	Windows.WatchTips()
	Windows.WayBack()
	ns.Recipes.BagTip()
	ns.Recipes.PadFirst()
	ns.Recipes.BagsWait()
	for _, pair in ipairs(PAIRS) do
		local host = ns.Option("dock") and Shown(_G[pair.game]) and Windows.InUse(pair) or nil
		for f, was in pairs(Windows.moved) do
			if was.pair == pair and (host ~= was.host or not Shown(f) or ns.Option("dock" .. was.addon) == false) then GiveBack(f, was) end
		end
		if host and (look or pair.host ~= host) then Look(pair, host) end
		if host then Windows.Follow(pair, host) end
		pair.host = host
	end
end

local watch, wait = CreateFrame("Frame"), 0
watch:Hide()
watch:SetScript("OnUpdate", function(self, elapsed)
	wait = wait + elapsed
	if wait < 0.2 then return end
	Windows.Update(wait)
	wait = 0
	for _, pair in ipairs(PAIRS) do if Shown(_G[pair.game]) then return end end
	if next(Windows.moved) == nil then self:Hide() end
end)
for _, pair in ipairs(PAIRS) do
	ns.On(pair.show, function() C_Timer.After(0, function() Windows.Update() watch:Show() end) end)
	ns.On(pair.hide, function() C_Timer.After(0, function() Windows.Update() end) end)
end
