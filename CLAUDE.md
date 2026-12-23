# Notes for Claude

StatTrim: hide, merge and reorder categories and stats in the character window of WoW Forever (Lua 5.1). Author and rights holder: Bencepo. All rights reserved, no open-source license.

## Layout

- `StatTrim.lua`: everything in the game.
- `Libs/`: LibStub and BencepoUI (the list window, as in the other Bencepo addons; `opts.bugUrl` gives "Report a bug"). BencepoUI must be the same file in each Bencepo addon (canonical: minor 28, Dec 2026: sections (centred titles), banner, styles, sound picks, crest header, tiles, switches, compact header, texts never cut, dropdowns kept inside the window, skin helpers for own frames, UI:RoundButton, UI:ArtTex, UI:Coins, buttons with icons, centred compact header, UI:SkinAHTabs, UI:SkinCloseButton, labels and slider bars fit their section, sections centred (top to bottom, one-column ones also left to right), window look per addon (UI:Look, sec:WindowLook, UI:Paint: opacity and background live, accent after reload), opts.addon required, own reload prompt and colour picker in the look of UI:ShowLink (StaticPopupDialogs and ColorPickerFrame untouched), UI:PickColor for an addon's own colours (optional opacity slider), UI:AskReload(T, text), a background colour of the window look also colours panels and wells (minor 23: kept dark by luminance for contrast on a bright colour; settings windows keep the style colours completely; no background colour with WindowLook noOpacity; minor 24: no discs behind the round buttons, header bars in theme.head (dark on a bright colour), the background colour applies fully live, UI:OnLook(owner, fn) for colours an addon sets itself; minor 25: with a background colour the header is a gradient from near black into it, UI:HeaderShade; minor 26: UI:SkinCloseButton shows only the X, no ring; minor 27: the header shade lies above the window's backdrop, UI:EditMode(frame, o) places an addon's own screen frames in the game's Edit Mode: mover with the addon's name, drag, Snap to the grid and other frames, a panel with the frame's size; UI:Snap(frame) the same snapping after a drag of the addon's own move mode; minor 28: skinned auction house tabs keep their text centred, also on the selected tab, UI:AHMovable(db, key) makes the whole auction house movable by its header (a handle on the game's title bar, UI:AHHandle(frame) for an addon's own header, right-click back to the game's place), one position shared by every addon that registers, the newest save wins); art in Libs/BencepoUI/art: icons, shapes, Cinzel font under OFL; the radar card art (radar_face*, arc*, glow_sq, sweep, donut*) only in Bonanza, the one addon using it). Change it in one repo, bump the LibStub minor, copy it to the others: two different copies with the same minor make the result depend on load order.
- `Icons/minimap.tga`: in-game icon from the Bencepo logo family. `media/logo.png`: logo for CurseForge, Wago and the website (not packaged).

## How it works

- Edit mode (gear icon above the stats panel): a checkbox and arrows on every row, right in the character window. Ben wanted this in the window itself, not in a separate list.
- Normal mode: unchecked rows are removed and the rest move up. A hidden category title lets its stats join the category above.
- Rows are identified by their visible text (`RowInfo`, `Clean`); colour codes and secret values are stripped.
- ScrollBox path is taint-safe: never touch Blizzard's data provider, only re-lay out after its `Update` (hooksecurefunc). Works in combat; layout changes that need it wait for `PLAYER_REGEN_ENABLED`.

## Rules

- English only: UI texts and descriptions, no translations, no `Notes-xxXX` in the .toc.
- Buttons instead of chat commands: the gear icon (click: edit mode, right-click: list window) and the addon menu entry open everything; the list window has Show all, Rescan list, Default order and Report a bug.
- CI runs luacheck and LuaLS with the WoW API annotations; LuaLS must report zero diagnostics or the release stops.
- Release: new version heading at the top of `CHANGELOG.md`, push to `main`; the workflow uploads to CurseForge and Wago. Test in game first.
- Release rhythm (Ben, Nov 2026): at most one release per addon per week. Tested changes are collected under `## Unreleased` at the top of `CHANGELOG.md` (the workflow only releases a numbered heading, so pushes to `main` with `## Unreleased` release nothing); the weekly release renames it to the version. Exception: hotfixes for Lua errors or a broken core feature go out at once.
- Comments (Ben, Dec 2026): before each release read the comments on CurseForge (and Wago, if any) and take open requests and bug reports into the release. After the release, reply to everyone whose topic it covers (what changed, which version). Every reply is drafted first and posted only after Ben's go.
