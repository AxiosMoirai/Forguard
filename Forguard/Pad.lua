-- The controller in addon windows that have no controller support of their own, and L3 for Forguard's menu.
--
-- One frame of ours reads the buttons before any other. It takes only what it uses and lets the rest through, and it is
-- up only while there is something for it to do: never in combat, never with the mouse and keyboard UI. It works on
-- addon windows only, by the buttons' own OnClick. Nothing of the game's is focused, moved or written to.
local _, ns = ...
local Pad = {}
ns.Pad = Pad

local DIRS = { PADDUP = "up", PADDDOWN = "down", PADDLEFT = "left", PADDRIGHT = "right" }
local TAKEN = { PAD1 = true, PAD2 = true, PAD3 = true, PAD4 = true, PADLSHOULDER = true, PADRSHOULDER = true,
	PADLTRIGGER = true, PADRTRIGGER = true, PADDUP = true, PADDDOWN = true, PADDLEFT = true, PADDRIGHT = true }
local REPEAT_START, REPEAT_EVERY = 0.4, 0.12
local TYPING = { PADLSTICK = true, PADRSTICK = true, PADFORWARD = true } -- taken too while our keyboard is up
local MAX_DEPTH = 12

local input, ring, bar
local current -- { frame, spec, focus, rect }
local eaten, held, wait = {}, nil, 0

local function Rect(f) return ns.Windows.Rect(f) end

-- "Cross" or "A": as the connected controller calls them.
function Pad.Name(button)
	local shapes = true
	if C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetActiveDeviceID then
		local ok, state = pcall(function() return C_GamePad.GetDeviceMappedState(C_GamePad.GetActiveDeviceID()) end)
		if ok and type(state) == "table" and state.labelStyle and state.labelStyle ~= "Shapes" then shapes = false end
	end
	local names = shapes and { PAD1 = "Cross", PAD2 = "Circle", PAD3 = "Square", PAD4 = "Triangle", PADRSTICK = "R3", PADFORWARD = "Options", PADLTRIGGER = "L2", PADRTRIGGER = "R2", PADLSHOULDER = "L1", PADRSHOULDER = "R1", PADLSTICK = "L3",
		PADDUP = "Up", PADDDOWN = "Down", PADDLEFT = "Left", PADDRIGHT = "Right" }
		or { PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y", PADRSTICK = "RS", PADFORWARD = "Menu", PADLTRIGGER = "LT", PADRTRIGGER = "RT", PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLSTICK = "LS",
			PADDUP = "Up", PADDDOWN = "Down", PADDLEFT = "Left", PADDRIGHT = "Right" }
	return names[button] or button
end

-- The button's picture as the game draws it for the controller in use, inside a line of text; its name without one.
function Pad.Icon(button)
	local ok, atlas = pcall(function() return InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(button) end)
	if ok and type(atlas) == "string" and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
		return "|A:" .. atlas .. ":26:26|a"
	end
	return "|cffffd100" .. Pad.Name(button) .. "|r"
end

local function Clickable(f)
	if not f:IsObjectType("Button") or not f:IsEnabled() or not f:IsMouseEnabled() then return false end
	if f:IsProtected() then return false end -- the game's secure kind: a click from an addon is blocked
	return f:GetScript("OnClick") ~= nil and (f:GetEffectiveAlpha() or 1) > 0.05
end

-- Every button to choose in `root`: { frame, rect, scroll }. What is scrolled out of view in a scroll area counts too.
function Pad.Collect(root)
	local out = {}
	local function Walk(f, clip, scroll, depth)
		if depth > MAX_DEPTH then return end
		for _, c in ipairs({ f:GetChildren() }) do
			if not c:IsForbidden() and c:IsShown() then
				local r = Rect(c)
				local area, inside = clip, scroll
				if r then
					local x, y = (r.l + r.r) / 2, (r.t + r.b) / 2
					if r.r - r.l > 4 and r.t - r.b > 4 and Clickable(c)
						and (scroll or not clip or (x >= clip.l and x <= clip.r and y >= clip.b and y <= clip.t)) then
						out[#out + 1] = { frame = c, rect = r, scroll = scroll }
					end
					if c:IsObjectType("ScrollFrame") then inside = c
					elseif c.DoesClipChildren and c:DoesClipChildren() then area = r end
				end
				Walk(c, area, inside, depth + 1)
			end
		end
	end
	Walk(root, nil, nil, 1)
	return out
end

-- The nearest one that way: the gap between the facing edges, plus twice how far it sits to the side.
function Pad.Nearest(list, from, dir, skip)
	local fx, fy = (from.l + from.r) / 2, (from.t + from.b) / 2
	local best, bestScore
	for _, e in ipairs(list) do
		if e.frame ~= skip then
			local r = e.rect
			local x, y = (r.l + r.r) / 2, (r.t + r.b) / 2
			local along, side, off
			if dir == "down" and y < fy - 2 then along, side, off = from.b - r.t, math.max(0, r.l - from.r, from.l - r.r), x - fx
			elseif dir == "up" and y > fy + 2 then along, side, off = r.b - from.t, math.max(0, r.l - from.r, from.l - r.r), x - fx
			elseif dir == "left" and x < fx - 2 then along, side, off = from.l - r.r, math.max(0, r.b - from.t, from.b - r.t), y - fy
			elseif dir == "right" and x > fx + 2 then along, side, off = r.l - from.r, math.max(0, r.b - from.t, from.b - r.t), y - fy
			elseif not dir then along, side, off = math.abs(x - fx), math.abs(y - fy), 0 end
			if along then
				local score = math.max(0, along) + side * 2 + math.abs(off) * 0.05
				if not bestScore or score < bestScore then best, bestScore = e, score end
			end
		end
	end
	return best
end

local function Run(f, script, ...)
	local fn = f and f.GetScript and f:GetScript(script)
	if not fn then return false end
	local ok, err = pcall(fn, f, ...)
	if not ok then ns.Log("error", ns.name, script .. ": " .. tostring(err)) end
	return true
end

local function Reveal(e)
	local sf = e.scroll
	local child = sf and sf:GetScrollChild()
	local top, a, z = child and child:GetTop(), e.frame:GetTop(), e.frame:GetBottom()
	if not (top and a and z) then return end
	local k = e.frame:GetEffectiveScale() / child:GetEffectiveScale()
	a, z = top - a * k, top - z * k
	local at, view, to = sf:GetVerticalScroll(), sf:GetHeight(), nil
	if a < at then to = a - 8 elseif z > at + view then to = z - view + 8 end
	if not to then return end
	to = math.max(0, math.min(to, math.max(at, sf:GetVerticalScrollRange())))
	local star = _G.Polestar
	local widgets = type(star) == "table" and star.Widgets
	if sf.psContent and type(widgets) == "table" and type(widgets.ScrollTo) == "function" then pcall(widgets.ScrollTo, sf, to)
	else sf:SetVerticalScroll(to) end
end

local function Paint()
	if not ring then
		ring = CreateFrame("Frame", nil, UIParent)
		ring:SetFrameStrata("TOOLTIP")
		for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
			local t = ring:CreateTexture(nil, "OVERLAY")
			t:SetColorTexture(1, 0.86, 0.35, 1)
			t:SetPoint(side[1])
			t:SetPoint(side[2])
			t:SetSize(2, 2)
		end
		bar = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		bar:SetFrameStrata("TOOLTIP")
		bar:SetClampedToScreen(true)
		ns.Skin(bar)
		bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		bar.text:SetPoint("CENTER")
	end
	local focus = current and current.focus
	ring:SetShown(focus ~= nil)
	if focus then
		ring:ClearAllPoints()
		ring:SetPoint("TOPLEFT", focus, "TOPLEFT", -2, 2)
		ring:SetPoint("BOTTOMRIGHT", focus, "BOTTOMRIGHT", 2, -2)
	end
	local hints = current ~= nil and current.spec.hints ~= false
	bar:SetShown(hints)
	if hints then
		bar.text:SetText(string.format("%s  Select          %s  %s", Pad.Icon("PAD1"), Pad.Icon("PAD2"), current.spec.back or "Back"))
		bar:SetSize((bar.text:GetStringWidth() or 200) + 32, 36)
		bar:ClearAllPoints()
		bar:SetPoint("TOP", current.frame, "BOTTOM", 0, -4)
	end
end

function Pad.Focus(f)
	if not current or current.focus == f then return end
	if current.focus then Run(current.focus, "OnLeave") end
	current.focus = f
	current.rect = f and Rect(f) or current.rect
	if f then Run(f, "OnEnter") end
	Paint()
end

-- What has the controller now, to give it back later.
function Pad.Holding() return current and { frame = current.frame, spec = current.spec, focus = current.focus } end

function Pad.Focused() return current and current.focus, current and current.frame end

local function Move(dir)
	local list = Pad.Collect(current.frame)
	if #list == 0 then return end
	local focus, here = current.focus, nil
	for _, e in ipairs(list) do if e.frame == focus then here = e end end
	if not here then
		local to = current.rect and Pad.Nearest(list, current.rect) or list[1]
		Reveal(to)
		Pad.Focus(to.frame)
		return
	end
	local to = Pad.Nearest(list, here.rect, dir, focus)
	if to then
		Reveal(to)
		Pad.Focus(to.frame)
	elseif dir == "up" or dir == "down" then -- a list that is turned by the mouse wheel
		local f = focus
		for _ = 1, MAX_DEPTH do
			if not f then return end
			if f:GetScript("OnMouseWheel") then
				Run(f, "OnMouseWheel", dir == "down" and -1 or 1)
				if focus:IsVisible() then Run(focus, "OnEnter") end
				return
			end
			if f == current.frame then return end
			f = f:GetParent()
		end
	end
end

-- Forever Profiteer's own ring and hints step back while another window has the controller.
local function Others(alpha)
	for _, name in ipairs({ "ForeverProfiteerPadRing", "ForeverProfiteerPadHints" }) do
		local f = _G[name]
		if type(f) == "table" and f.SetAlpha then f:SetAlpha(alpha) end
	end
end

-- Gives the controller to an addon window. spec: key(button, isRepeat) -> true when it did the job; back = what Circle
-- does, in words; onBack() instead of just letting go; first = the button to start on; hints = false for none.
function Pad.Enter(frame, spec)
	if ns.InCombat() or not ns.GamepadUI() or not ns.Windows.Shown(frame) then return false end
	Pad.Leave()
	current = { frame = frame, spec = spec or {} }
	held = nil
	Others(0)
	GameTooltip:Hide()
	local list = Pad.Collect(frame)
	local first
	for _, e in ipairs(list) do
		if e.frame == current.spec.first then first = e break end
		if not e.scroll and first and first.scroll then -- keep: what is in the list comes before a close button
		elseif not first or (e.scroll and not first.scroll) or e.rect.t > first.rect.t + 4
			or (math.abs(e.rect.t - first.rect.t) <= 4 and e.rect.l < first.rect.l) then first = e end
	end
	if first then Pad.Focus(first.frame) end
	Paint()
	Pad.Update()
	return true
end

function Pad.Leave(frame)
	if not current or (frame and current.frame ~= frame) then return end
	if current.focus then Run(current.focus, "OnLeave") end
	current, held = nil, nil
	Others(1)
	Paint()
end

function Pad.Popup()
	for i = 1, 4 do if ns.Windows.Shown(_G["StaticPopup" .. i]) then return true end end
	return false
end

local function PassOn(yes)
	if not ns.InCombat() then pcall(input.SetPropagateKeyboardInput, input, yes and true or false) end
end

local function Press(button, isRepeat)
	if current.spec.key and current.spec.key(button, isRepeat) then return end
	if not current then return end
	if DIRS[button] then Move(DIRS[button]) return end
	if button == "PAD2" then
		local back = current.spec.onBack
		Pad.Leave()
		if back then back() end
	elseif button == "PAD1" then
		local f = current.focus
		if not (f and f:IsVisible() and f:IsEnabled()) then Move("down") return end
		local ok, err = pcall(f.Click, f, "LeftButton")
		if not ok then ns.Log("error", ns.name, "click: " .. tostring(err)) end
	end
end

function Pad.Down(button)
	if ns.InCombat() then return end
	local typing = current and current.spec.typing
	if Pad.Popup() or (not typing and GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then PassOn(true) return end
	if button == "PADLSTICK" and not typing and ns.Menu.Here() then
		eaten[button] = true
		PassOn(false)
		ns.Menu.Toggle()
		PassOn(false)
		return
	end
	if button == "PADBACK" then Pad.Leave() end -- Select stays the game's: it switches windows
	if not current or not (TAKEN[button] or typing and TYPING[button]) then PassOn(true) return end
	eaten[button] = true
	PassOn(false)
	if DIRS[button] or typing and button == "PAD3" then held, wait = button, REPEAT_START end
	Press(button, false)
	PassOn(false) -- the press may have closed the window; it was still ours
end

function Pad.Up(button)
	if held == button then held = nil end
	PassOn(not eaten[button])
	eaten[button] = nil
end

-- Reads the controller only while there is something to do with it.
function Pad.Update()
	if ns.InCombat() then return end
	if current and not current.frame:IsVisible() then Pad.Leave() end
	local need = ns.GamepadUI() and (current ~= nil or ns.Menu.Here() or next(eaten) ~= nil) and true or false
	if not input then
		if not need then return end
		input = CreateFrame("Frame", "ForguardPadInput", UIParent)
		input:SetFrameStrata("TOOLTIP") -- asked before the addon windows
		input:SetFrameLevel(200)
		input:SetAllPoints(UIParent)
		input:Hide()
		input:SetScript("OnGamePadButtonDown", function(_, button) Pad.Down(button) end)
		input:SetScript("OnGamePadButtonUp", function(_, button) Pad.Up(button) end)
		input:SetScript("OnUpdate", function(_, elapsed)
			if not current then return end
			if not current.frame:IsVisible() then Pad.Leave() return end
			local f = current.focus
			if f and not (f:IsVisible() and f:IsEnabled()) then -- the button went away or is waiting: the nearest one
				local list = Pad.Collect(current.frame)
				local to = current.rect and Pad.Nearest(list, current.rect)
				Pad.Focus(to and to.frame or nil)
			end
			if not held then return end
			wait = wait - elapsed
			if wait <= 0 then
				wait = REPEAT_EVERY
				Press(held, true)
			end
		end)
	end
	if need == input:IsShown() then return end
	input:SetShown(need)
	pcall(input.EnableGamePadButton, input, need)
	if not need then eaten = {} end
	PassOn(true)
end

local since, watch = 0, CreateFrame("Frame")
watch:SetScript("OnUpdate", function(_, elapsed)
	since = since + elapsed
	if since < 0.25 then return end
	since = 0
	ns.Recipes.Before()
	Pad.Update()
end)
-- just before the fight locks these settings
ns.On("PLAYER_REGEN_DISABLED", function()
	Pad.Leave()
	eaten = {}
	if input and not ns.InCombat() then
		PassOn(true)
		pcall(input.EnableGamePadButton, input, false)
		input:Hide()
	end
end)
ns.On("GLOBAL_MOUSE_DOWN", function()
	if current and not current.frame:IsMouseOver() then Pad.Leave() end
end)
