-- Item names to pick from while typing in an item search. The names are the game's own, for items this computer has
-- met: what Forever Profiteer remembers and has scanned (read from its running tables, never written) and the bags.
-- A scan keeps item numbers only, so the game is asked for the names still missing, a few at a time, and those are
-- kept in our saved data. No item list comes with Forguard.
local _, ns = ...
local Suggest = {}
ns.Suggest = Suggest

Suggest.MOST = 6
local KEEP, EACH, EVERY = 15000, 20, 0.1 -- names kept, asked for at a time, seconds between
local entries, known = {}, {} -- { name, low, many }, itemID -> its entry
local missing, asked, asking = {}, {}, false -- asked: itemID -> how many were on sale

local function Low(text)
	return (text:lower():gsub("\195([\128-\150\152-\158])", function(c) return "\195" .. string.char(c:byte() + 32) end))
end

local function Table(t, key)
	local v = type(t) == "table" and t[key]
	return type(v) == "table" and v or {}
end

local function Learn(id, name)
	if known[id] or type(name) ~= "string" or name == "" then return known[id] end
	local e = { name = name, low = Low(name), many = 0 }
	known[id] = e
	entries[#entries + 1] = e
	return e
end

local function GameName(id)
	local ok, name = pcall(function() return C_Item.GetItemNameByID(id) end)
	return ok and name or nil
end

-- Forever Profiteer's item search: its search box while the Search tab is up (the button for past searches shows).
function Suggest.For(box)
	if not ns.Option("suggest") then return nil end
	local _, fp = ns.Recipes.Profiteer()
	if fp and ns.Windows.Shown(rawget(box, "recent")) then return fp end
end

---------------------------------------------------------------------------
-- Names the game has to look up
---------------------------------------------------------------------------
local function Loaded(id, fine)
	if not asked[id] or known[id] or fine == false then return end
	local name = GameName(id)
	local e = Learn(id, name)
	if not e then return end
	e.many = asked[id]
	local db = ns.db
	if not db then return end
	if not db.names or db.namesIn ~= GetLocale() then db.names, db.namesIn, db.namesCount = {}, GetLocale(), 0 end
	if not db.names[id] and db.namesCount < KEEP then db.names[id], db.namesCount = name, db.namesCount + 1 end
end
ns.On("ITEM_DATA_LOAD_RESULT", Loaded)

local function AskSome()
	if not ns.InCombat() then
		for _ = 1, EACH do
			local id = table.remove(missing)
			if not id then break end
			pcall(function() C_Item.RequestLoadItemDataByID(id) end)
		end
		if ns.Keyboard.IsOpen() then ns.Keyboard.Names() end
	end
	asking = #missing > 0
	if asking then C_Timer.After(EVERY, AskSome)
	else C_Timer.After(1, function() if ns.Keyboard.IsOpen() then ns.Keyboard.Names() end end) end
end

---------------------------------------------------------------------------
-- What to show
---------------------------------------------------------------------------
-- Once when the keyboard opens; only names not met before cost anything.
function Suggest.Prepare(fp)
	local db = Table(fp, "db")
	for id, item in pairs(Table(db, "itemCache")) do
		if not known[id] and type(item) == "table" then Learn(id, item[1]) end
	end
	if ns.db and ns.db.namesIn == GetLocale() then for id, name in pairs(Table(ns.db, "names")) do Learn(id, name) end end
	for _, e in ipairs(entries) do e.many, e.mine = 0, nil end
	for _, realm in pairs(Table(db, "realms")) do
		for id, price in pairs(Table(realm, "prices")) do
			local e = known[id] or not asked[id] and type(id) == "number" and Learn(id, GameName(id))
			local many = type(price) == "table" and tonumber(price[2]) or 0
			if e then e.many = math.max(e.many, many)
			elseif type(id) == "number" and not asked[id] then
				asked[id] = many
				missing[#missing + 1] = id
			end
		end
	end
	for bag = 0, 5 do
		local ok, slots = pcall(function() return C_Container.GetContainerNumSlots(bag) end)
		for slot = 1, ok and tonumber(slots) or 0 do
			local fine, id = pcall(function() return C_Container.GetContainerItemID(bag, slot) end)
			local e = fine and id and (known[id] or Learn(id, GameName(id)))
			if e then e.mine = true end
		end
	end
	if #missing > 0 and not asking then
		table.sort(missing, function(a, b) return asked[a] < asked[b] end) -- taken from the end: the most seen first
		asking = true
		C_Timer.After(EVERY, AskSome)
	end
end

-- Several names can be searched at once ("mageweave cloth; iron bar"): only the last one is being typed.
local function Split(text)
	local before, last = text:match("^(.*;%s*)(.-)$")
	return before or "", last or text
end

-- Past searches first, then names that start with it, then a word that does, then (from three letters) anywhere in the
-- name. Within each: in your bags, the most seen on sale, the shortest.
function Suggest.List(fp, text)
	local before, typed = Split(text)
	typed = Low(typed:gsub("^%s+", ""))
	local out, had = {}, {}
	local function Add(name, low)
		if #out >= Suggest.MOST or had[low] or low == typed then return end
		had[low] = true
		out[#out + 1] = { name = name, text = before .. name }
	end
	for _, name in ipairs(Table(Table(fp, "db"), "recentSearches")) do
		if type(name) == "string" and Low(name):sub(1, #typed) == typed then Add(name, Low(name)) end
	end
	if typed == "" then return out end
	local found, word = {}, " " .. typed
	for _, e in ipairs(entries) do
		local at = e.low:find(typed, 1, true)
		local rank = at and (at == 1 and 1 or e.low:find(word, 1, true) and 2 or #typed >= 3 and 3)
		if rank and (rank == 1 or #typed >= 2) then
			e.rank = rank
			found[#found + 1] = e
		end
	end
	table.sort(found, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		if a.mine ~= b.mine then return a.mine == true end
		if a.many ~= b.many then return a.many > b.many end
		if #a.low ~= #b.low then return #a.low < #b.low end
		return a.low < b.low
	end)
	for _, e in ipairs(found) do
		if #out >= Suggest.MOST then break end
		Add(e.name, e.low)
	end
	return out
end
