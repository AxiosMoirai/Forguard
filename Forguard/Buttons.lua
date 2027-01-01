-- Tells the controller cursor to skip buttons that other addons put inside the game's windows.
-- Done with SmartNavigation_MarkFrameIgnored, which the game offers for this. It works out of combat only.
-- The buttons still work with the mouse.
local _, ns = ...
local Buttons = { marked = {}, seen = {} }
ns.Buttons = Buttons

-- Addons made with the controller in mind keep their buttons.
local FRIENDLY = { "^ControllerForever", "^Forvender$", "^Forpost$", "^Forguard$", "^Baganator$", "^Syndicator$", "^ForeverLevelingBiS",
	"^Auctionator$" } -- (its buttons in the game's window can be reached with the controller as they are)

local MAX_DEPTH, MAX_FRAMES, MAX_SAMPLES = 7, 2500, 15

function Buttons.Friendly(addon)
	for _, pattern in ipairs(FRIENDLY) do if addon:find(pattern) then return true end end
	return false
end

function Buttons.Allowed(addon)
	if not addon or Buttons.Friendly(addon) then return true end
	return ns.db and ns.db.allow[addon:lower()] and true or false
end

local function Call(frame, method)
	local fn = frame[method]
	if type(fn) ~= "function" then return nil end
	local ok, value = pcall(fn, frame)
	if ok then return value end
end

-- The addon that made a frame, only when that is certain. A frame of the game's own can be created while an
-- addon's mark is about, so the mark alone is not enough: skipping a bank slot would be worse than the block.
function Buttons.Owner(frame)
	local where = Call(frame, "GetSourceLocation")
	if type(where) == "string" then
		-- the game may hand out text that addons can't look into, so this is a careful try
		local ok, folder = pcall(string.match, where, "[Aa]dd[Oo]ns[/\\]([^/\\]+)[/\\]")
		if not ok then where, folder = nil, nil end
		if folder then return not folder:find("^Blizzard_") and folder or nil end
	end
	local name = Call(frame, "GetName")
	if type(name) ~= "string" then return nil, where end
	local addon = ns.Writer(_G, name)
	if addon and name:lower():find(addon:lower(), 1, true) then return addon end
	return nil, where
end

function Buttons.Mark(frame, addon)
	if Buttons.marked[frame] or not ns.Option("buttons") or Buttons.Allowed(addon) then return false end
	if ns.InCombat() or type(SmartNavigation_MarkFrameIgnored) ~= "function" then return false end
	if frame.smartNavigationIgnored then return false end -- the addon did it itself
	if not pcall(SmartNavigation_MarkFrameIgnored, frame) then return false end
	Buttons.marked[frame] = addon
	return true
end

local function Walk(frame, depth, state)
	if depth > MAX_DEPTH then return end
	for _, child in ipairs({ frame:GetChildren() }) do
		state.count = state.count + 1
		if state.count > MAX_FRAMES then return end
		if not Call(child, "IsForbidden") then
			local owner, where = Buttons.Owner(child)
			if owner then
				if Buttons.Mark(child, owner) then
					local at = ns.db.places[owner] or {} -- which windows it adds to, for the options
					at[state.window], ns.db.places[owner] = true, at
					state.new[owner] = (state.new[owner] or 0) + 1
				end
			else
				-- a few samples of how the game describes frames an addon may have made, for the next version
				local writer = ns.Writer(child, 0)
				if writer and where and not Buttons.seen[where] and state.samples < MAX_SAMPLES then
					Buttons.seen[where] = true
					state.samples = state.samples + 1
					ns.Log("sample", writer, tostring(where))
				end
				Walk(child, depth + 1, state)
			end
		end
	end
end

Buttons.samples = 0
function Buttons.Scan()
	if not ns.Option("buttons") or not ns.GamepadUI() or ns.InCombat() then return end
	local state = { count = 0, new = {}, samples = Buttons.samples }
	for _, w in ipairs(ns.WINDOWS) do
		local f = _G[w[1]]
		if type(f) == "table" and f.GetChildren and Call(f, "IsShown") then
			state.window = w[2]
			pcall(Walk, f, 1, state)
		end
	end
	Buttons.samples = state.samples
	for addon, n in pairs(state.new) do ns.Log("buttons", addon, n .. " skipped") end
end

-- Gives buttons back to the controller: one addon's, or all.
function Buttons.Release(addon)
	if ns.InCombat() or type(SmartNavigation_ClearIgnoreStatus) ~= "function" then return false end
	for frame, owner in pairs(Buttons.marked) do
		if not addon or owner:lower() == addon:lower() then
			pcall(SmartNavigation_ClearIgnoreStatus, frame)
			Buttons.marked[frame] = nil
		end
	end
	return true
end

ns.OnWindow(Buttons.Scan)
