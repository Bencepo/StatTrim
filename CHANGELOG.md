# Changelog

## Unreleased

StatTrim 2.0: a new look for the list window with foldable categories, a window look of your own, short commands, and fixes for taint, hidden (secret) label positions and the gear icon tooltip.

### New

- Settings reorganised: tabs instead of closed sections. Stats (pages List and Profiles), Item levels and Look (style and window look, the Minimap button, the import offer); Export and Import sit at the bottom. A line under the tiles says where to reorder: the gear icon in the character window.
- Item levels: a number placed in the middle of the icon moves down while the item's cooldown counts down, so it never covers the cooldown time.
- Item levels in Baganator: with the Bags switch on, Baganator's bags and bank show the item level too, at the point chosen under Position on the icon (Baganator corner widget "StatTrim: item level").
- Item levels show right away: gear whose data the game had not loaded yet gets its number as soon as the data arrives, in the game's bags and in Baganator, instead of after the next bag update.
- Item levels: choose where the number sits on the icon (top, centre, bottom; left, middle, right) in the Item levels tab.
- Item levels (#33, replaces Simple Item Level): every equipped slot in the character window shows its item level in the bottom right corner, in the colour of the item's quality and outlined so it reads on any icon. The average item level of your equipped gear is a new stat row in General; hide it or move it like any other stat. New tab "Item levels" in the list window with a switch per place: Character window (on), Inspect window, Bags, Merchant and Loot (off at first), and the Average row. Items without an item level (trade goods, bags, shirts, tabards) show nothing.
- Settings window with a centred header (logo next to the name, Report a bug, What's new and Website as round buttons) and tabs; settings strings: Export and Import (BencepoUI 33).
- New characters: on the first login of a character without its own profile, StatTrim offers to copy the profiles (one per spec too) of another character of the same class, with a preview. Skip asks never again for that character; "Not for new characters" turns it off (switch under Share settings).
- Report a bug (round bug button in the settings header): a window with the link for a new issue and a report to copy: version, game client, language, the errors this addon caught (with how often) and its last steps. "Clear errors" empties the list.
- When this addon causes a Lua error, a small message says so once per error and session (never in combat); a click opens the report.
- What's new: after an update, once per version, a window lists the changes of that version. Switch "Show after an update" in it; the round sparkle button in the settings header opens it any time.
- Share settings: Export gives your settings as one line of text, Import takes such a line and shows each change ("setting: now -> new") before anything is applied. Window positions, histories and records are not part of it.
- Shared toolkit updated to BencepoUI 35: the round buttons in the settings header (What's new, Report a bug, Website) keep at least 14 px from the logo; with a long name they move closer to the edge and get a little smaller instead of touching it, the close button takes the same size.
- List window more compact: the list of categories is as tall as its rows (up to the old height, only a longer list scrolls), so there is no empty area under it any more; less space between the rows of Profiles and Item levels.
- Profiles: your hidden stats and order are a profile, saved for all characters. The list window shows the active one and can copy another character's profile, apply a role template (Tank, Healer, Melee, Caster, Hunter) or remove old profiles. "One profile per spec" gives each talent tree its own profile and switches with your main tree. Your current setup becomes your character's profile.
- Appearance > window look: opacity and background colour of the addon's windows (apply at once; the settings window keeps its own colours and stays solid), the background can be switched off entirely, and an accent colour of your own (applies after a reload), with Reset look.
- Colours of the Bencepo logo family (warm black, StatTrim green). Style in the list window: Logo, Slate (the old blue grey) or Graphite; applies after a reload.
- The list window opens and closes each category with the +/- in front of it, all closed at first, so the list starts short. Your open categories are remembered.
- Short command /st opens the addon (next to the long one).
- /stt menu (or /stt list) opens the list window; /stt alone still switches edit mode.
- Role templates show only the few stats a role needs, by their name in the stats panel, and hide everything else, General and Resistances included: Tank shows Stamina, Defense, Armor, Dodge, Parry and Hit Chance; Melee Hit Chance, Strength, Agility, Critical Strike, Attack Power and the weapon damage (Main Hand, and Off Hand and Ranged where shown); Hunter Hit Chance, Agility, Ranged Attack Power, Critical Strike and Ranged weapon damage; Caster Spell Damage, Hit Chance, Critical Strike and Intellect; Healer Spell Healing, Intellect, Spirit and Critical Strike. Haste is left out to keep them short; tick it if you want it. A category with nothing left loses its title too. The order stays.

### Look

- New look of the list window: the logo large at the top with the name in Cinzel, Report a bug, Ko-fi and the website as round buttons, Show all, Rescan list and Default order as tiles at the top, a switch for the minimap button.
- Section titles are centred; dropdowns stay inside the window (a long choice uses a smaller font) and show a chevron.
- Settings: the options of a section are centred from top to bottom; with one column also from left to right.
- Settings: switch labels and slider bars always stay inside their section (smaller font or a second line where needed).
- No text in the windows is cut off any more: buttons, tiles and dropdowns grow or wrap to fit their text.
- Readable without a background: with the window background off, the texts get an outline.
- The logo in the game (header of the windows) is round now, without the dark square corners, so it fits every background colour.
- Shared settings window (BencepoUI 20): simpler and faster code, no visible change.
- Shared settings window (BencepoUI 21): the colour boxes of the window look (background and accent colour) open a small colour picker in the addon's look, with 16 presets and a hex field, instead of the game's. The prompt to reload after a style or accent change is a small window in the same look.
- Shared settings window (BencepoUI 22): a background colour of your own under Appearance > window look now also colours the panels and lists, darker than the frame so the texts stay readable. The colour picker offers a light silver grey instead of a second blue.
- Shared settings window (BencepoUI 23): with a bright background colour of your own (white, silver grey, yellow) the panels, lists and round buttons stay dark enough for their texts and icons to stand out. The settings window keeps the style's own colours completely, frame lines included.
- Shared settings window (BencepoUI 24): the round buttons at the top have no discs any more. With a background colour of your own the header gets a dark bar, so the name and the buttons stay readable on a bright colour. A new background colour applies at once everywhere, no reload needed.
- Shared settings window (BencepoUI 25): with a background colour of your own the top of the window is near black behind the title and the round buttons and fades into your colour below, without a hard edge.
- Shared toolkit updated to BencepoUI 26 (the auction house close button of VendorFloor and TransmogSweep without its ring); no visible change here.
- Shared toolkit updated to BencepoUI 28 (auction house helpers for VendorFloor and TransmogSweep: centred tab text, the auction house window movable by its header); no visible change here.
- Shared toolkit updated to BencepoUI 29 (choices as dropdown rows in the Edit Mode panel, for SwingCast's strip presets later); no visible change here.
- Shared toolkit updated to BencepoUI 30 (a confirm dialog in the popup look, for ProfCD's questions later; Edit Mode panels can be redrawn by the addon); no visible change here.
- Code check: a stale global (`UISpecialFrames`) left the LuaLS settings, and CLAUDE.md states the taint rules; no visible change.
- Simpler code in StatTrim itself: one helper for the checkboxes on the rows, one for hiding or showing a stat, fewer small wrappers; no visible change.
- List window: Profiles and Appearance (style, minimap button, window look) are sections under the list that you open and close, closed at first. In Profiles each label sits above its control and nothing overlaps; the active profile's name has its own two lines.

### Fixes

- Fix: the settings toolkit no longer taints the game's popups and Escape menu (blocked actions such as stopping a cast or opening the spellbook).
- Window with a bright background colour (silver grey and the like): the crest header now shows its dark gradient again (BencepoUI 27; it lay under the window's background).
- Fix: no Lua error in edit mode when the game hides a stat label's position as a secret value; that label then stays in place instead of moving right of its checkbox.
- Gear icon: its tooltip switches between "show/hide and reorder stats" and "finish editing" right after the click, not only when the mouse comes back.
- Edit mode: a category title such as "Primary Attributes" is no longer covered by its checkboxes, and a title or stat name too long for its room gets a smaller font instead of being cut.
- Fix: with some stats hidden, a stat could land in the wrong category (Intellect under General, Strength under Weapons) after the game refreshed the panel. If your list window still shows such a mix, click "Rescan list" once.

## 1.3.1

- Code cleanup, no change in behaviour. The minimap setting now lives only in LibDBIcon's own `minimap.hide` (migrated automatically).

## 1.3.0

- Minimap button (LibDBIcon), so minimap button collectors pick it up. It can be turned off in the settings.
- Settings window: "More from Bencepo" button in the footer links to all Bencepo addons (BencepoUI 6).
- Code cleanup, no change in behaviour.

## 1.2.1

- Fixed: Lua error "attempt to compare local 'lx' (a secret number value)" when the character window opens. WoW Forever sometimes hides frame positions and sizes as secret values; StatTrim now skips them instead of comparing them.

## 1.2.0

- Hidden categories/stats and custom stat order are now saved per character (`StatTrimCharDB`), so melee and caster characters keep their own setup. Existing settings from `StatTrimDB` are migrated once automatically.
- Fixed: switching tabs in the character window (Reputation, Currency, Pet) no longer triggers continuous frame scans or mistakes another tab's list for the stats panel, and the gear icon hides on other tabs.
- Fixed: closing the character window in edit mode now cleans up row controls and restores the ScrollBox when nothing is hidden or reordered; changes made in combat apply automatically once combat ends; row height stays accurate when the ScrollBox recycles rows.
- Much smoother scrolling and lower memory churn: mouse-wheel scrolling repositions cached rows directly instead of rescanning and re-sorting all stats, with O(1) rank lookups and fewer temporary tables.
- Shared settings window updated to BencepoUI 5.

## 1.1.0

- The list window has the look of the other Bencepo addons (BencepoUI): it can be dragged anywhere, remembers its place, and "Report a bug" sits in its footer.

## 1.0.6

- The list window (show/hide every stat, report a bug) opens with a right-click on the gear icon and from the addon menu at the minimap. No chat command needed.
- New button "Default order" in the list window: categories and stats back in the game's own order, hidden ones stay hidden.
- English only: the German description in the addon list is removed.

## 1.0.5

- New icon in the addon list and on the minimap button, part of the new Bencepo logo family.

## 1.0.4

- "Report a bug" button in the list window (`/stt list`): shows the link to the bug reports, ready to copy with Ctrl+C.
- Fix: stats with the same name in merged categories can each be moved with the arrows.
- Fix: when StatTrim gets switched off during combat, the stats panel is put back right after combat.
- Fix: shifted stat labels are set again when the game resets them while scrolling.
- Fix: saved positions anchored to the screen are restored completely.
- Fewer allocations while scrolling in edit mode; commands no longer error before the addon has loaded; `/stt dump` skips protected rows.
- README lists `/stattrim` and `/stt dump`.

## 1.0.3

- Brighter icon that stays readable on the round minimap button.

## 1.0.2

- New icon: gilded stat bars, one cut away, for the minimap button and the addon list.

## 1.0.1

- The stats panel is only laid out again when the game changed it, not ten times a second while the character window is open. Without any hidden or moved stats StatTrim does nothing at all.
- An error during the layout no longer stops StatTrim until a /reload.

## 1.0.0

- Hide whole categories or single stats in the character window's stats panel.
- Hide only a category's name: its stats join the category above.
- Reorder categories and stats with arrows.
- Edit mode right in the window: gear icon above the stats panel (or /stt) shows a checkbox and arrows on every row.
- Works in combat without errors: StatTrim never touches Blizzard's stat list, it only moves and fades the finished rows.
- /stt list: all categories and stats in one window. /stt reset shows everything again, /stt order restores the original order.
