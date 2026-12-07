# Controller support (NGM Addon 3.1, more in 3.4, fixes in 3.5.5)

Goal: use the whole NGM Addon with a gamepad. That means opening the window, moving between tabs, buttons, lists and fields, selecting, editing and closing.

## What WoW: Forever gives us

Checked in Blizzard's Forever UI source (Gethe/wow-ui-source, branch `forever`). Forever's game type is `camelot` (the packager names Forever TOCs `_Camelot`).

- **Blizzard's gamepad interface loads on Forever.** That's `Blizzard_Gamepad`, `Blizzard_GamepadSmartNavigation` and `Blizzard_GamepadSharedUtility` (`AllowLoadGameType: camelot`). The game switches to it when the player uses a controller: `C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad`, which is what `InputUtil.IsGamepadUIEnabled()` checks.
- **Smart navigation** (`SmartNavigation`) finds a window's Buttons, CheckButtons, EditBoxes, frames with mouse scripts, and ScrollBox lists by itself (`Utility.FindButtons`).
  - The D-pad moves between them.
  - A (`PAD1`) clicks.
  - B (`PAD2`) closes.
  - It runs a control's OnEnter when it's selected, so tooltips show.
- **Joining it.** `GamepadMode.FrameControlsManager` handles windows. Blizzard's own note: a frame joins "by either being a part of ShowUIPanel or by manually calling FrameShown on their OnShow event". `FrameShown` and `FrameHidden` are wrapped by Blizzard's `SecureHelper`, so addons may call them outside combat. The triggers (`PADLTRIGGER` / `PADRTRIGGER`) move between open windows.
- **Markers for addons**, also wrapped to be safe from addon code:
  - `SmartNavigation_MarkFrameIgnored` (skip a control and its children)
  - `SmartNavigation_MarkFrameFocusable` (make a non-button selectable)
  - `SmartNavigation_SetButtonFrame` (send selection to another control)
  - `SmartNavigation_AddJumpNavigationOverride` (where a direction goes)
  - `SmartNavigation_MarkFrameSubSection` (a focus group)
- **The low-level API** also exists: `frame:EnableGamePadButton` / `EnableGamePadStick` (protected: out of combat only), the `OnGamePadButtonDown` script, `C_GamePad`, and the `GAME_PAD_CONNECTED` / `GAME_PAD_ACTIVE_CHANGED` events. Button names: `PAD1`-`PAD4`, `PADDUP`/`PADDDOWN`/`PADDLEFT`/`PADDRIGHT`, `PADLSHOULDER`/`PADRSHOULDER`, `PADLTRIGGER`/`PADRTRIGGER`, `PADBACK`/`PADFORWARD`.
- **Not open to addons.** Most of `SmartNavigationMixin` runs only from secure code (`EnsureIsSecure`), and so do Blizzard's binding groups for its own windows. We can't change what A and B do inside smart navigation.

## Approach

Use Blizzard's navigation rather than building our own. Our windows join it the same way Blizzard's do, and we only add what it can't work out by itself. Everything stays off with keyboard and mouse.

## Button map

| Button | Does | From |
|---|---|---|
| D-pad | Move between controls | Blizzard |
| A | Click / tick / start typing in a field | Blizzard |
| B | Close the window (or back out of a field) | Blizzard |
| Triggers | Switch between open windows (main window, profile, Do Not Whisper...) | Blizzard |
| Shoulders | Previous / next tab | NGM Addon (step 3) |
| X | The right-click menu of the selected row (Find, Audit, Play Together, Recruitment) | NGM Addon (step 3) |
| Y | Jump to the tab's search box | NGM Addon (step 3) |

Opening the window works today: the game's Key Bindings has a key for the window and each tab (3.0.14), and a controller button can be bound to them there.

Typing: an edit box takes focus on A. Text then needs a keyboard or the system's on-screen keyboard (Steam Deck, Windows). Forever's UI source has no on-screen keyboard of its own.

## Steps

1. **Windows join the gamepad interface** (`UI/Gamepad.lua`, done). All nine windows register: the main window, profile, Do Not Whisper, Who Can Craft, recruiting messages, the welcome tour, and the member picker, NGM Peon paste and NGM Peon setup popups. Checked in game (3.1.0); since then the event form, Get Connected and the confirm window joined too.
2. **In-game audit, tab by tab, with a controller.** Note what can't be reached or does the wrong thing. Likely suspects:
   - list rows that only react to right-click
   - the resize grip and dragging (ignore them)
   - Hall of Fame cards and Overview bars, which are hover-only frames (make them focusable)
   - the heatmap grid
   - old `UIDropDownMenu` pickers
3. **Our own buttons** (built for 3.4): shoulders for tabs, X for row menus, Y for search.
   - Checked in the Forever source: smart navigation binds only the D-pad, A, B and the right stick; the frame manager binds the triggers. The shoulders, X and Y are free inside a window.
   - `GamepadMode.CreateBindingGroup` is not used. Its groups live in Blizzard's shared binding stack (`InputBindingManager`), which secure code reads, so calling it from the addon could spread taint.
   - `EnableGamePadButton` is not used either. It would catch every button on our window, and whether the D-pad, A and B would still reach smart navigation depends on input propagation, which Blizzard's docs don't say.
   - Used instead: the same thing Blizzard's binding stack does underneath, `SetOverrideBindingClick(owner, true, key, button)`, on our own owner frame (`NootropicGMPadOwner`) and only for those four keys. They're bound while one of our windows has the controller: the frame manager's focus (`FrameControlsManager.focusedFrame` and `isUIFocused`, only read) is on it. A light check (five times a second, only while one of our windows is open in gamepad style) follows the focus, so with a StaticPopup in front (its X and Y are its own buttons), another window or the game itself, the keys go back to the game (3.5.5). Polling rather than hooking Blizzard's code keeps us out of it. They're cleared when the last window closes and at `PLAYER_REGEN_DISABLED` (just before combat lockdown), then bound again after combat if a window still has the controller.
   - X right-clicks the selected control (`SmartNavigation:GetCurrentButton()`) only when it's a row marked with `Gamepad:Menu` inside the open window: Find, Audit and Recruitment rows, column headers, Do Not Whisper rows, profession rows in the profile.
   - **Right-click menus are our own in gamepad style** (`W.ShowMenu` in `UI/Widgets.lua`, 3.5.5): a small window (`NootropicGMPadMenu`, a popup registered here) with the same items. A picks, B closes, a submenu opens in place with a Back row on top, check boxes stay open. Blizzard's context menu (`MenuUtil.CreateContextMenu`) is used only with keyboard and mouse. Why: Blizzard's frame manager takes in every menu through `EventRegistry` "MenuProxy.OnShow" / "MenuProxy.OnClose" and calls `SuspendFrame` / `UnsuspendFrame` there without a taint barrier. A menu opened by addon code runs those tainted, the manager's focus state is tainted, and a later StaticPopup (whose close handler reads it) carries the taint into the binding stack. From then on the game's action bar (`Blizzard_GamepadActionBars/MainActionBarFrame.lua`, `UpdateInteractIcons`) called the protected `SetPreferredGamepadInteractTarget` from tainted code on every target change (3.5.4 bug report, x6, StaticPopup1 open). The menus Blizzard opens itself (the guild roster's, names in chat) stay Blizzard's: we only add entries through `Menu.ModifyMenu`, which Blizzard calls through `securecallfunction`.
   - Y focuses the tab's search box (Find, Audit; Do Not Whisper and Who Can Craft windows).
   - A legend along the bottom (in gamepad style only) shows the buttons that work on the current tab, using the game's own button icons (`InputIconTextureSetUtility`) with LB / RB / X / Y as the fallback. In the main window it takes the version number's place.
   - Also done: the resize grip is left out (`SmartNavigation_MarkFrameIgnored`); Hall of Fame cards and the profile's raid readiness rows can be selected for their tooltips (`SmartNavigation_MarkFrameFocusable`). Play Together heatmap blocks are buttons already, and A toggles one (smart navigation sends a mouse down and up).
4. **Polish:** a selection that's easy to see on every tab, a sensible first control per tab, a scroll position that follows the selection.
5. **Taint check** with `/console taintLog 1` through a full session: opening, every tab, combat, closing.

## Beta test notes (3.4)

We don't have a controller to test with, so players test this for us. For a tester, with a controller and the game in gamepad style:

1. Open the window. A line along the bottom shows LB / RB, X and Y.
2. LB / RB walk through the tabs both ways and wrap around. After closing the window, LB / RB do their usual thing in the game again.
3. On Find, select a row with the D-pad and press X: the row's menu opens. Same on a column header (Columns menu).
4. Y on Find and Audit puts the cursor in the search box; B gets out of it.
5. Hall of Fame: the D-pad reaches each card and shows its tooltip.
6. Options, your Play Together hours: A toggles a block.
7. The resize corner is skipped.
8. Get into combat with the window open: it closes, and LB / RB / X / Y work as normal in the fight.
9. Do Not Whisper and Who Can Craft: Y jumps to the search box; X opens a Do Not Whisper row's menu.
10. (3.5.5) X on a Find row opens the NGM Addon's own menu: the D-pad moves, A picks, B closes, Rank opens in place with Back on top. Then, with the window still open, get a game popup (a party invite, say): its X and Y do the popup's buttons, and no "blocked" message follows when you change targets afterwards.
10. Anything that can't be reached or does the wrong thing, on any tab (step 2): what, where, and a screenshot. `/ngm bug` has any errors.

If a tester can, `/console taintLog 1`, a session through every tab and one fight, then the `Logs/taint.log` file (step 5).

## Risks

- **Taint:** calling Blizzard's wrapped functions is meant to be safe, but anything we hand to secure code (frames, callbacks) can spread taint. Every step gets a taint-log pass before release. Rule from the 3.5.4 report: in gamepad style, never open a Blizzard frame that the gamepad code takes in without a barrier (context menus; Blizzard's StaticPopup, which our own dialog already replaces) from our code. What we call is checked: `FrameShown` / `FrameHidden` and the `SmartNavigation_Mark*` functions are wrapped by `SecureHelper`; `SmartNavigation:GetCurrentButton`, `InputIconTextureSetUtility` and the frame manager's focus are only read.
- **Combat:** our windows close in combat, and step 1 never calls in during combat.
- **No controller to test with on our side:** players beta test each step (notes above).
