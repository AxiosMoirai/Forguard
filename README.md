# Forguard

An addon for World of Warcraft: Forever, for people who play with a controller in the gamepad UI. It helps keep other addons from sticking your controls or getting in each other's way.

> **Built with generative AI.** Forguard's code and docs were made with generative AI, directed and tested in the game by
> Axios Moirai. If something doesn't work, please [open an issue](https://github.com/AxiosMoirai/Forguard/issues) and say
> what happened. `/fg log` in the chat shows the last things Forguard noted, which helps.

**[Download the latest version](https://github.com/AxiosMoirai/Forguard/releases/latest)** · [How to install](#install)

![Forever Profiteer with Polestar's list beside it and the on-screen keyboard suggesting item names](docs/images/auction-house.png)

*The auction house with Forever Profiteer. Forguard puts Polestar's list beside it, and brings the keyboard on the right.*

## What it does
- **Names the culprit.** When the game blocks an action because of an addon, Forguard notes which addon the game blames. It can also warn you in chat when an addon changes something the controller depends on.
- **Skips addon buttons in the game's own windows.** Landing on them with the controller can get the controls stuck. The mouse still works on them.
- **Tidies the auction house.** With Forever Profiteer, other addons' lists stand beside its window, their buttons fold into one, and item tooltips stay off those windows. L3 opens a menu of the other addons there.
- **Brings an on-screen keyboard** for other addons' text boxes, with item names suggested in Forever Profiteer's search.
- **Has fixes for** Forever Profiteer, Polestar, CraftProfit, CraftShuffle, Disenchantry and Controller Forever's bags. Each one can be switched off.

It can't repair controls that are already stuck. Type `/reload` for that. It never changes another addon's files.

## Pictures

<table>
<tr>
<td width="50%" valign="top"><a href="docs/images/options.png"><img src="docs/images/options.png" alt="Forguard's fixes for Forever Profiteer"></a><br><b>Options.</b> Every fix has its own switch, sorted by place and addon.</td>
<td width="50%" valign="top"><a href="docs/images/menu.png"><img src="docs/images/menu.png" alt="The menu of other addons at the auction house"></a><br><b>L3 menu.</b> The way into other addons' windows at the auction house.</td>
</tr>
<tr>
<td width="50%" valign="top"><a href="docs/images/forfig.png"><img src="docs/images/forfig.png" alt="Forguard's general settings on the Forfig page"></a><br><b>Forfig.</b> The same settings on the page all our addons share, once you have two of them.</td>
<td width="50%" valign="top"><a href="docs/images/craftshuffle.png"><img src="docs/images/craftshuffle.png" alt="Forguard's settings for CraftShuffle"></a><br><b>One addon at a time.</b> What is done for CraftShuffle, and why.</td>
</tr>
</table>

## Install

1. Download `Forguard-<version>.zip` from the [latest release](https://github.com/AxiosMoirai/Forguard/releases/latest). You
   don't need the "Source code" files there.
2. Close the game.
3. Unpack the zip into `World of Warcraft\_forever_\Interface\AddOns`. You should end up with `AddOns\Forguard\Forguard.toc`.
4. Start the game and make sure Forguard is on in the list of addons.

To update, delete the old `Forguard` folder in `AddOns` first, then do the same again. Your settings are kept.

## Settings and the Forfig button
With Forguard alone, its options open from the Forguard button at the minimap, the game's list of addons there, or `/fg`.

With two or more of Axios Moirai's addons (Forvender, Forpost, Forguard), there is one gear button at the minimap instead, called **Forfig**. It opens one page for all of them: themes, borders and controller buttons set once for every addon, and a group for each addon's own settings. If you would rather keep a button for each addon, or none, change "Button at the minimap" on that page.

While a game window such as the auction house is open, `/fg` still opens Forguard's own window. So does "Forguard options" in the L3 menu at the auction house.

## Commands
`/forguard` and `/fg` do the same. Add one of these words:

| Command | What it does |
| --- | --- |
| `/fg` or `/fg options` | Opens or closes the options. |
| `/fg status` or `/fg help` | Shows what Forguard has found and done, and the list of commands. |
| `/fg list` | Opens or closes CraftShuffle's shopping list in its own window, at the auction house. |
| `/fg log` | Shows the last 15 things Forguard noted. |
| `/fg buttons on` or `off` | Lets the controller skip addon buttons in the game's windows. |
| `/fg shuffle on` or `off` | Keeps CraftShuffle out of the game's auction house window. Needs a `/reload`. |
| `/fg dock on` or `off` | Moves other addons' windows beside the one you use. |
| `/fg bags on` or `off` | Shows Controller Forever's full bag window at the auction house. |
| `/fg warn on` or `off` | Warns in chat when an addon may stick the controls. |
| `/fg allow AddonName` | Lets the controller reach that addon's buttons again. |
| `/fg skip AddonName` | Lets the controller skip them once more. |

Without `on` or `off`, those five say how they are set now.

With two or more of Axios Moirai's addons, `/forfig` opens the Forfig page.

## Good to know

- You don't need any of the addons named here. A fix only does something while its addon is installed and turned on.
- Forguard leaves alone what it doesn't recognize, such as a new version of CraftShuffle that works differently.
- It doesn't add controller support to addons that have none. It keeps them out of the controller's way.

## For developers

[docs/DEVELOPING.md](docs/DEVELOPING.md) describes how the parts fit together. The tests run outside the game and need Lua
5.1:

```sh
lua5.1 tests/run.lua Forguard
```

With CraftShuffle installed, add its folder at the end to also test against its own files. They are not in this repository.

## Credits

Forguard is a separate fan project. It is not made or endorsed by Blizzard Entertainment or by the authors of the addons it
works beside, and it contains no code or art from any of them. Thank you to all of them, above all to
[Controller Forever](https://www.curseforge.com/wow/addons/controllerforever), which makes the whole game feel at home on a
controller.

## License

[MIT](LICENSE): use, change and share it as you like, as long as the copyright notice stays with it. The screenshots show
Blizzard's art and other addons' windows, which this license does not cover.
