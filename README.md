# CarefreeBag

![CarefreeBag](media/logo.png)

**Questing or in a dungeon, you never have to think about your inventory.**

CarefreeBag is a simple bag addon for WoW Forever, made with retail and Classic in mind too. It does the boring bag chores for you, so you can keep playing.

## Why CarefreeBag?
- **No rules to set up.** Drag an item over another group and drop it anywhere inside the gold border. CarefreeBag remembers where it belongs.
- **It does your chores.** Grey items are sold at a vendor, half stacks are combined, and your AH items and BoEs are mailed to your alts with one click.
- **Calm and simple.** One window, the classic Blizzard look, and only a few options.

## Features
- **Works out of the box**: ready-made categories (Consumables, Professions, Gear, and more in the options) fill themselves. Drag an item onto any group and it stays there. Groups, learned items and settings are kept per character.
- Fixed groups: **Quest**, **BoE**, **Auto Sell**, **Other** and **Keys** (off by default). Each can be turned off.
- **Auto Sell** sells grey items and items you drop into the group when you open a vendor. It skips items recognized by WoW's Equipment Manager as part of a saved set.
- **Equipment sets** appear in the tooltip with a shield and each set’s icon and name. Right-click a set item to review the proposed action. Confirm to sell, deposit, attach to mail, add to trade or select for auction. Mail, trade and auction still need your final approval in WoW. If the action needs another click, CarefreeBag gives you eight seconds. You also get a warning when a set item leaves your bags and equipped gear. Advanced settings lets you silence both warnings. Actions outside CarefreeBag may bypass the prompt.
- **Stacks**: the same item shows as one tile; half stacks are combined in your bags (never during combat).
- **Mail to alts.** Hover over a group and click the mailbox to choose a recipient. You can have items attached at the mailbox or turn on automatic sending.
- **Customize groups.** Click the icon beside a title to change it. Hover over the title to sort or collapse the group. Right-click to hide it and right-click the eye to restore it.
- **Bank & alts**: a panel next to your bags shows your bank, and the bags and bank of your other characters (view only). Tooltips show where else you have an item.
- **Bags full?** When loot does not fit, a small window shows the loot next to the cheapest item in your bags, with both prices. One click destroys that item and loots. Mark items or whole groups "Always keep" and they are never offered.
- **AH value** of a stack after the AH cut in the tooltip, if you have Auctionator.
- Search box, bag fill bar, hide items you never need (like your Hearthstone), new items flash once.
- English, Nederlands, Deutsch, Français, Español, Italiano, Português and Русский. Picks your client language automatically.

## Usage
- Open your bags the way you always do (B, the backpack key or a bag button): CarefreeBag opens instead.
- Minimap button: **left-click** bags, **right-click** options. Options are also in Esc → Options → AddOns.
- `/cfb` options · `/cfb log` shows the log (handy for bug reports).

## Works with
- **WoW Forever**: built and tested here.
- **Retail (Midnight)**, **MoP Classic**, **TBC Classic Anniversary** and **Classic Era** (incl. Hardcore and SoD): new and less tested. Found a problem? Please open an issue on GitHub, `/cfb log` helps a lot.
- Optional: **Auctionator** (for AH prices).
- If another bag addon (Baganator, Bagnon, AdiBags, ...) is installed, CarefreeBag asks which one you want to use.

## Usage reports
Usage sharing is on by default after the in-game notice. Equipment reports include action counts and up to five recent examples with item and set names per report. Other players in the in-game statistics channel can read these messages and see your character name. Turn off **Help improve CarefreeBag** in Advanced settings to stop sharing and clear unsent reports.

## Development
- Run the tests: `lua5.1 tests/run.lua`, `python3 tests/check_locales.py` and `python3 tests/check_globals.py` (GitHub runs them on every push).
- How the code is organised: see `CLAUDE.md`.

## License
MIT – see [LICENSE](LICENSE).
