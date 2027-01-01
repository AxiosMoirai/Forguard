-- An on-screen keyboard for the text boxes of other addons. The game has none, so with a controller such a box can be
-- lit but not filled. It opens when a box gets the typing focus without the mouse, writes into that box, and at the end
-- runs the box's own Enter. The box gives up the typing focus meanwhile, or the controller's buttons could go to it.
--
-- It stays away from: the game's own boxes and every box inside a game window (text put there by an addon can get the
-- controller's steps blocked a visit or two later, as Controller Forever's notes say of the auction house), passwords,
-- and the addons that bring their own typing: Controller Forever, Forpost and Forvender.
local _, ns = ...
local Keyboard = {}
ns.Keyboard = Keyboard

local OWN_TYPING = { "^ControllerForever", "^Forpost$", "^Forvender$", "^Forguard$" }
local COLUMNS, KEY_W, KEY_H, GAP = 10, 50, 36, 4
local WIDTH, HEIGHT = COLUMNS * (KEY_W + GAP) + 24, 5 * (KEY_H + GAP) + 92
local NAME_ROWS = 3 -- of two item names each, above the keys
local NAMES_H = NAME_ROWS * (KEY_H + GAP) + 6
local PAGES = {
	{ name = "Letters", "1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm,.-" },
	{ name = "Signs", "!@#$%^&*()", "_=+[]{}/\\?", ";:\"<>~`€£§", "°«»¡¿…–.,-" },
	{ name = "Accents", "àáâäãåæçèé", "êëìíîïñòóô", "õöøùúûüýÿß", "œ.,'-?!:;/" },
}
local WIDE = { { "Capital", "caps" }, { "Signs", "page" }, { "Space", "space" }, { "Delete", "delete" }, { "Done", "done" } }

local function Characters(text) -- one can be more than a byte
	local list = {}
	for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do list[#list + 1] = char end
	return list
end
for _, page in ipairs(PAGES) do for row = 1, 4 do page[row] = Characters(page[row]) end end

local function Upper(char)
	if #char == 1 then return char:upper() end
	if char == "œ" then return "Œ" elseif char == "ÿ" then return "Ÿ" end
	local lead, tail = char:byte(1, 2)
	if lead == 195 and tail >= 160 and tail ~= 183 and #char == 2 then return string.char(lead, tail - 32) end
	return char
end

---------------------------------------------------------------------------
-- Which boxes
---------------------------------------------------------------------------
local function Ask(box, method)
	local ok, value = pcall(function() return box[method](box) end)
	if ok then return value end
end

-- Controller Forever's keyboard is up, or is about to come for this box.
function Keyboard.Theirs(box)
	if ns.Windows.Shown(_G.ControllerForeverChatEdit) then return true end
	local cf = _G.ControllerForever
	if type(cf) ~= "table" then return false end
	local kit, mail = cf.Kit, cf.AHKeyboard
	if type(kit) == "table" and type(kit.typing) == "function" then
		local ok, typing = pcall(kit.typing)
		if ok and typing then return true end
	end
	if type(mail) ~= "table" then return false end
	return mail.busy ~= nil or box ~= nil and type(mail.hooked) == "table" and mail.hooked[box] == true
end

function Keyboard.Suits(box)
	if type(box) ~= "table" or Ask(box, "IsForbidden") or not Ask(box, "IsVisible") or Ask(box, "IsProtected") then return false end
	if Ask(box, "IsPassword") or Ask(box, "IsSecureText") or Keyboard.Theirs(box) then return false end
	local owner = ns.Buttons.Owner(box)
	if not owner then return false end -- the game's, or not certain
	for _, pattern in ipairs(OWN_TYPING) do if owner:find(pattern) then return false end end
	local f = box
	for _ = 1, 25 do
		if not f or f == UIParent then return true end
		for _, w in ipairs(ns.WINDOWS) do if f == _G[w[1]] then return false end end
		for i = 1, 4 do if f == _G["StaticPopup" .. i] then return false end end
		f = Ask(f, "GetParent")
	end
	return false
end

---------------------------------------------------------------------------
-- The keyboard
---------------------------------------------------------------------------
local root
local keys, wide, names = {}, {}, {}
local on -- { box, prev = { frame, spec, focus }, items = where item names come from, or nil }
local list, pick = {}, nil -- the names shown, and the one the controller is on
local page, row, column, caps = 1, 2, 1, false

local function Text() return Ask(on.box, "GetText") or "" end

local function Draw()
	for r = 1, 4 do
		for c = 1, COLUMNS do
			local char = PAGES[page][r][c]
			keys[r][c].char = char
			keys[r][c].text:SetText(char and (caps and Upper(char) or char) or "")
		end
	end
	for i, key in ipairs(wide) do
		key.text:SetText(WIDE[i][2] == "page" and PAGES[page % #PAGES + 1].name or WIDE[i][1])
		key.text:SetTextColor(1, WIDE[i][2] == "caps" and caps and 0.82 or 1, WIDE[i][2] == "caps" and caps and 0 or 1)
	end
	root.echo:SetText((Text():gsub("|", "||")) .. "|cffffd100_|r")
	ns.Pad.Focus(pick and names[pick] or row == 5 and wide[math.ceil(column / 2)] or keys[row][column])
end

-- The item names for what is typed now. While the controller is on one, they stay as they are.
function Keyboard.Names()
	if not on or not on.items or pick then return end
	local ok, found = pcall(ns.Suggest.List, on.items, Text())
	list = ok and found or {}
	for i, b in ipairs(names) do
		b.text:SetText(list[i] and (list[i].name:gsub("|", "||")) or "")
		b:SetShown(list[i] ~= nil)
	end
end

local function Write(text)
	pick = nil
	local ok, err = pcall(function()
		on.box:SetText(text)
		on.box:SetCursorPosition(#text)
	end)
	if not ok then ns.Log("error", ns.name, "keyboard: " .. tostring(err)) end
	Keyboard.Names()
end

local function Put(char)
	if Ask(on.box, "IsNumeric") and not char:find("^%d$") then return end
	local most, text = tonumber(Ask(on.box, "GetMaxLetters")) or 0, Text()
	if most <= 0 or #Characters(text) < most then Write(text .. char) end
	caps = false
	Draw()
end

local function Delete()
	local chars = Characters(Text())
	chars[#chars] = nil
	Write(table.concat(chars))
	Draw()
end

local ACTS = {
	caps = function() caps = not caps Draw() end,
	page = function() page = page % #PAGES + 1 Draw() end,
	space = function() Put(" ") end,
	delete = Delete,
	done = function() Keyboard.Done() end,
}

-- A name goes into the box and is searched for right away.
local function Take(i)
	if not list[i] then return end
	Write(list[i].text)
	Keyboard.Done()
end

local function Press()
	if pick then Take(pick) return end
	if row == 5 then ACTS[WIDE[math.ceil(column / 2)][2]]() return end
	local char = keys[row][column].char
	if char then Put(caps and Upper(char) or char) end
end

local BUTTONS = { PAD1 = Press, PAD2 = function() Keyboard.Close() end, PAD3 = Delete, PAD4 = ACTS.space, PADLSTICK = ACTS.page,
	PADRSTICK = ACTS.caps, PADFORWARD = ACTS.done,
	PADLTRIGGER = function() pick = not pick and list[1] and 1 or nil Draw() end }

-- Two names to a row, right above the keys.
local function MoveInNames(button)
	if button == "PADDDOWN" then
		if list[pick + 2] then pick = pick + 2 else row, column, pick = 1, pick % 2 == 1 and 3 or 8, nil end
	elseif button == "PADDUP" then pick = pick > 2 and pick - 2 or pick
	else
		local other = pick % 2 == 1 and pick + 1 or pick - 1
		if list[other] then pick = other end
	end
	Draw()
end

local function Key(button, isRepeat)
	if not on then return true end
	if pick and button:find("^PADD") then MoveInNames(button)
	elseif button == "PADDUP" and row == 1 and #list > 0 then
		local last = math.ceil(#list / 2) * 2 - 1 -- the row nearest the keys
		pick = column > COLUMNS / 2 and list[last + 1] and last + 1 or last
		Draw()
	elseif button == "PADDUP" then row = math.max(1, row - 1) Draw()
	elseif button == "PADDDOWN" then row = math.min(5, row + 1) Draw()
	elseif button == "PADDLEFT" or button == "PADDRIGHT" then
		local step = button == "PADDLEFT" and -1 or 1
		if row == 5 then column = (math.ceil(column / 2) - 1 + step) % #WIDE * 2 + 1
		else column = (column - 1 + step) % COLUMNS + 1 end
		Draw()
	elseif BUTTONS[button] and (not isRepeat or button == "PAD3") then BUTTONS[button]() end
	return true
end

local function NewKey(r, c, columns)
	local b = ns.RowButton(root)
	b:SetSize(columns * (KEY_W + GAP) - GAP, KEY_H)
	b:SetPoint("BOTTOMLEFT", 12 + (c - 1) * (KEY_W + GAP), HEIGHT - 48 - KEY_H - (r - 1) * (KEY_H + GAP))
	b.text:ClearAllPoints()
	b.text:SetPoint("CENTER")
	b:SetScript("OnClick", function()
		row, column, pick = r, c, nil
		if on then Press() end
	end)
	return b
end

local function NewName(i)
	local b, wideAs = ns.RowButton(root), (WIDTH - 24 - GAP) / 2
	b:SetSize(wideAs, KEY_H)
	b:SetPoint("TOPLEFT", 12 + (i - 1) % 2 * (wideAs + GAP), -48 - math.floor((i - 1) / 2) * (KEY_H + GAP))
	b.text:SetWidth(wideAs - 28)
	b.text:SetWordWrap(false)
	b:SetScript("OnClick", function() if on then Take(i) end end)
	b:Hide()
	return b
end

local function Build()
	root = CreateFrame("Frame", "ForguardKeyboard", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	root:SetSize(WIDTH, HEIGHT)
	root:SetFrameStrata("FULLSCREEN_DIALOG")
	root:SetClampedToScreen(true)
	root:EnableMouse(true)
	root:Hide()
	ns.Skin(root)
	root.echo = root:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	root.echo:SetPoint("TOPLEFT", 16, -16)
	root.echo:SetSize(WIDTH - 132, 20)
	root.echo:SetJustifyH("LEFT")
	root.echo:SetWordWrap(false)
	root.more = root:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	root.more:SetPoint("TOPRIGHT", -16, -16)
	root.hints = root:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	root.hints:SetPoint("BOTTOM", 0, 12)
	for r = 1, 4 do
		keys[r] = {}
		for c = 1, COLUMNS do keys[r][c] = NewKey(r, c, 1) end
	end
	for i = 1, #WIDE do wide[i] = NewKey(5, i * 2 - 1, 2) end
	for i = 1, NAME_ROWS * 2 do names[i] = NewName(i) end
	-- real keys work too while it is up
	root:EnableKeyboard(true)
	root:SetScript("OnChar", function(_, char) if on and char ~= "|" then Put(char) end end)
	root:SetScript("OnKeyDown", function(_, key)
		if not on then return end
		if key == "BACKSPACE" then Delete() elseif key == "ENTER" then Keyboard.Done() elseif key == "ESCAPE" then Keyboard.Close() end
	end)
	root:SetScript("OnUpdate", function()
		if not on then root:Hide() return end
		local _, holds = ns.Pad.Focused()
		if holds ~= root or not Ask(on.box, "IsVisible") or Keyboard.Theirs() then Keyboard.Close(holds ~= root) end
	end)
end

-- Clear of the box's window and the others when there is room, else right under the box.
local function Place(box)
	local host = box
	for _ = 1, 25 do
		local parent = Ask(host, "GetParent")
		local r, screen = parent and ns.Windows.Rect(parent), ns.Windows.Rect(UIParent)
		if not r or parent == UIParent or screen and r.r - r.l > 0.95 * (screen.r - screen.l) then break end
		host = parent
	end
	local k, screen = root:GetEffectiveScale(), ns.Windows.Rect(UIParent)
	local at, b = ns.Windows.Rect(host), ns.Windows.Rect(box)
	root:ClearAllPoints()
	if not (at and b and screen) then root:SetPoint("CENTER") return end
	local rects = ns.Windows.Others({ [host] = true, [root] = true }, k, screen)
	rects[#rects + 1] = at
	local tall = root:GetHeight()
	local x, y = ns.Windows.Free(WIDTH * k, tall * k, at, rects, screen, 1)
	if not x then
		x, y = b.l, b.b - 8 * k
		if y - tall * k < screen.b then y = math.min(screen.t, b.t + (8 + tall) * k) end
	end
	root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / k, y / k)
end

function Keyboard.IsOpen() return on ~= nil end

function Keyboard.Open(box)
	if on or ns.InCombat() or not ns.GamepadUI() or not ns.Option("keyboard") or not Keyboard.Suits(box) then return false end
	if not root then Build() end
	local I, before = ns.Pad.Icon, Ask(box, "GetText")
	local items = ns.Suggest and ns.Suggest.For(box)
	if items and not pcall(ns.Suggest.Prepare, items) then items = nil end
	on = { box = box, prev = ns.Pad.Holding(), items = items }
	list, pick = {}, nil
	for _, b in ipairs(names) do b:Hide() end
	root:SetHeight(HEIGHT + (items and NAMES_H or 0))
	root.more:SetText(items and I("PADLTRIGGER") .. " Names" or "")
	Keyboard.Names()
	page, row, column, caps = 1, Ask(box, "IsNumeric") and 1 or 2, 1, false
	Place(box)
	root.hints:SetText(table.concat({ I("PAD3") .. " Delete", I("PAD4") .. " Space", I("PADLSTICK") .. " Signs", I("PADRSTICK") .. " Capital",
		I("PADFORWARD") .. " Done", I("PAD2") .. " Close" }, "    "))
	root:Show()
	if not ns.Pad.Enter(root, { key = Key, hints = false, typing = true }) then
		on = nil
		root:Hide()
		return false
	end
	pcall(box.ClearFocus, box)
	-- a box that goes away or takes its text back without the typing focus can't be filled this way
	if not Ask(box, "IsVisible") or Ask(box, "GetText") ~= before then Keyboard.Close() return false end
	Draw()
	return true
end

-- lost: something else has the controller already.
function Keyboard.Close(lost)
	if not on then return end
	local prev = on.prev
	on = nil
	ns.Pad.Leave(root)
	root:Hide()
	if prev and not lost and ns.Windows.Shown(prev.frame) then
		local spec = {}
		for k, v in pairs(prev.spec) do spec[k] = v end
		spec.first = prev.focus
		ns.Pad.Enter(prev.frame, spec)
	end
end

function Keyboard.Done()
	local box = on and on.box
	if not box then return end
	Keyboard.Close()
	if Ask(box, "IsMultiLine") then return end -- Enter there is a new line
	ns.Recipes.Enter(box)
end

---------------------------------------------------------------------------
-- When: a box got the typing focus, and not by the mouse
---------------------------------------------------------------------------
local last, stay, mouseAt, otherAt = nil, false, -10, -10
local function Mouse() mouseAt = GetTime() end
ns.On("GLOBAL_MOUSE_DOWN", Mouse)
ns.On("GLOBAL_MOUSE_UP", Mouse)

function Keyboard.Watch()
	local ok, box = pcall(GetCurrentKeyBoardFocus)
	box = ok and box or nil
	if box == last then return end
	local before = last
	last = box
	if not box then stay = false return end
	local down = type(IsMouseButtonDown) == "function" and IsMouseButtonDown()
	-- straight from a box it stayed away from (Tab on a real keyboard), or from a typed /command: real keys are in use
	if before and stay or down or GetTime() - mouseAt < 0.3 or GetTime() - otherAt < 0.5 then stay = true return end
	stay = not Keyboard.Suits(box)
	if not stay then
		C_Timer.After(0, function() -- not inside the addon's own step, and after Controller Forever had its say
			local fine, now = pcall(GetCurrentKeyBoardFocus)
			if fine and now == box then Keyboard.Open(box) end
		end)
	end
end

local watch = CreateFrame("Frame")
watch:SetScript("OnUpdate", function()
	if on or not ns.GamepadUI() or ns.InCombat() or not ns.Option("keyboard") then last = nil return end
	if stay and last then otherAt = GetTime() end
	Keyboard.Watch()
end)
ns.On("PLAYER_REGEN_DISABLED", function() Keyboard.Close(true) end)
