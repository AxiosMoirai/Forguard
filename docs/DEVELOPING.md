# Forguard: how it is put together

In the gamepad UI the game blocks a controller step once an addon has touched something the step depends on. Often only a
`/reload` clears that. Forguard keeps other addons from getting that far, and names the one the game blames.

## Rules for every file
- Read the game's tables, never write to them, and never replace a function the game itself uses. Anything we write is marked as ours, and the game would then block its own steps because of us. The one exception is `SmartNavigation_MarkFrameIgnored`, the game's own door for addons.
- Other addons are changed in memory only, never in their files, and only when they look as expected. Unknown versions are left alone.
- Nothing is made, shown or moved in combat where the game doesn't allow it.
- Our frames sit on UIParent or on another addon's frame, never on a frame of the game.
- The scope is keeping addons out of each other's and the controller's way, not adding controller support addon by addon.

## Files
- `Core.lua`: helpers, saved data (`ForguardDB`), events, the list of options and their defaults.
- `Options.lua`: the options window. Sections go by place (Auction House, Bags and Bank, Mail, Other Windows, General); a fix belongs to the window it changes. A new fix is one row in `SECTIONS`.
- `Buttons.lua`: lets the controller skip addon buttons inside the game's windows. `FRIENDLY` lists addons that keep theirs.
- `Windows.lua`: stands other addons' windows beside the one in use (`PAIRS`), and keeps tooltips off them.
- `Recipes.lua`, `CraftShuffle.lua`, `Disenchantry.lua`: fixes written for one addon each.
- `Pad.lua`: drives addon windows with the controller, through their buttons' own OnClick. `Menu.lua`: the L3 menu at the auction house.
- `Keyboard.lua`: the on-screen keyboard. It stays away from the game's own boxes and from every box inside a game window. `Suggest.lua`: item names while typing.
- `Checker.lua`: finds which addon wrote values the controller depends on. `Blame.lua`: what to do once the game has blocked a step.
- `Commands.lua`: the chat commands. Keep the list in the README complete.
- `Shared/`: the settings page all our addons have in common. The two files are the same in every addon of ours and are changed for all of them at once, never here alone. `Together.lua` tells it what Forguard has. `HANDOVER.md`, which their comments mention, is a working note that is not in this repository.

## Tests
`lua5.1 tests/run.lua Forguard`, and optionally the path of an installed CraftShuffle folder after it. The stand-in client
records who writes to the auction house window. It can't prove how the real client marks things.
