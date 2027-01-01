-- What this addon passes to Shared.lua, so that all our addons can have one page for their settings.
local ADDON, ns = ...
local Options = ns.Options

AxiosMoiraiShared:Register({
	key = ADDON, name = "Forguard", order = 3, icon = "Interface\\Icons\\INV_Shield_06",
	-- no kit: Forguard has no themes, it takes the colors of the shared one. And no profile: its fixes are for all characters.

	follows = function() return ns.Option("follow") end,
	follow = function(on) ns.db.options.follow = on end,
	changed = function() ns.Repaint() end,

	wantsButton = function() return ns.Option("minimap") end,
	angle = function() return ns.db.minimapAngle end,
	placeButton = function() Options.PlaceButton() end,

	sections = Options.List,
	rows = Options.Rows,
	intro = Options.Intro,
	show = function(row) return Options.IsOn(row) and "On" or "Off" end,
	help = function(row) return Options.HelpOf(row) end,
	step = function(row) Options.Flip(row) end,
})
