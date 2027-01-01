# Changelog

## Unreleased

- Settings: the tooltips of window opacity and background colour say what they change here.

## 2.1.0

- German translation: on a German client the addon speaks German.
- Role templates work on every client language; one that matches no stat is no longer applied.
- One talent change reads the talents once instead of once per event (with "One profile per spec").
- The "Remove a profile" question and the import offer for a new character show profile names without the trailing dash, like the rest of the settings.
- Settings: the small page switch is easier to read, with larger and brighter text.

## 2.0.1

- Fixed: with the average item level row switched off and nothing hidden or reordered, the list window stayed empty (on a new character or after "Rescan list").
- "One profile per spec" works on WoW Forever: the talent tree is read from the game's new talent system (before, every spec used the same profile). Profile names no longer end in a dash.
- Settings window: Cancel in the colour picker no longer saves a colour, and imported looks keep working without a reload; the version shows only once.

## 2.0.0

StatTrim 2.0: item levels on your gear, profiles per character or spec with role templates, a new look with tabs, and fixes for taint and stats in the wrong category.

### New

- Item levels: every equipped slot in the character window shows its item level in the item's quality colour. Optional on the inspect window, in your bags (also Baganator's), at merchants and on loot. Choose where the number sits on the icon; it moves aside while a cooldown counts down. Replaces Simple Item Level.
- Average item level: a new stat row in General; hide or move it like any other stat.
- Profiles: your hidden stats and order are a profile, saved for all characters. Copy another character's, remove old ones, or give each talent tree its own profile ("One profile per spec").
- Role templates: Tank, Healer, Melee, Caster and Hunter show only the few stats that role needs and hide the rest; a category with nothing left loses its title too.
- New characters: StatTrim offers to copy the profiles of another character of the same class.
- Settings in tabs: Stats, Item levels and Look, with Export and Import at the bottom.
- Share settings: Export gives your settings as one line of text; Import shows every change before anything is applied.
- What's new: after an update a window lists the changes once; the sparkle button in the settings header opens it any time.
- Report a bug: the bug button in the settings header gives the link for a new issue and a report to copy (version, client, the errors the addon caught). When the addon causes a Lua error, a small message says so once (never in combat).
- Window look: opacity, background colour (or none) and an accent colour of your own.
- Short commands: /st, /stt menu, /stt list. /stt alone still switches edit mode.

### Look

- New list window in StatTrim green (styles Logo, Slate, Graphite), with tiles, icons and switches; categories fold open with +/- and the list is only as tall as it needs to be.
- No text is cut off any more: long titles and stat names get a smaller font.

### Fixes

- No more taint: the game's popups and Escape menu stay untouched (no more blocked actions).
- With some stats hidden, a stat could land in the wrong category after the game refreshed the panel. If your list still shows such a mix, click "Rescan list" once.
- No Lua error in edit mode when the game hides a stat label's position.
- Edit mode: category titles are no longer covered by their checkboxes.
- The gear icon's tooltip changes right after the click.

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
