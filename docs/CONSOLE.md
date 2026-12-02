# Console and gamepad

Owner, 2026-12-01: "do in depth run throughs on console and make sure there
are no bugs". The experience has console switched on (Creator Dashboard), and
until this pass nobody had played it with a controller alone. It stays on
for launch (owner, the same day: "Keep it on").

This page is how a gamepad plays the game, what the first run-through found,
how to run one again, and what a run-through in Studio cannot see.

## How a gamepad plays

| Where | Button | Does |
|---|---|---|
| Anywhere | Left stick | Walks. Steers the selection instead while a screen is open |
| A run | A (PlayStation: X) | Dash |
| A run | Y (triangle) | MENU: LEAVE THE RUN?, starting on KEEP PLAYING |
| The lobby | A | Jump |
| The lobby | X (square), or a click of the left stick | Sprint |
| The lobby | Y, near a station | Opens the station (the keyboard's E) |
| The lobby | D-pad | Puts the selection on the lobby's buttons, PLAY first |
| The lobby | Right stick | Turns Roblox's own camera |
| Any screen | D-pad or left stick, then A | Moves the selection, presses what it stands on |
| Any screen | B (circle) | The screen's way out: its X or back arrow; in the lobby's buttons, back to walking |
| The cards | D-pad or left stick, A, X | Move, choose, reroll |
| The three chests | A on the one selected; X, Y, B | Open it; the first, second, third outright |
| The tutorial | Hold B | SKIP TUTORIAL (it reads HOLD TO SKIP and fills along its foot); a tap does nothing, and neither does a hold under the cards |
| START | | Roblox's own menu; the game stands down while it is open |

Small pictures of the button show on what it presses, only while a gamepad is
in use: Y on MENU and on a station's prompt, B on every X and back arrow, the
D-pad on PLAY. They are Roblox's own glyphs for the controller in hand
(`GetImageForKeyCode`), so a PlayStation sees a triangle, not a Y. Words do
the same: the tutorial says PRESS X on a PlayStation (`PadFocus.word`).

## The rule: where the selection may stand

A console has no pointer. A button is pressed by having it selected and
pressing A, and Roblox moves that selection by rules of its own: when the
selected button goes, to the nearest one left, whatever is drawn over it.
And while anything is selected the left stick steers the selection, not the
character.

`UI/PadFocus` decides, every frame, by `Shared/Util/PadRules` (tested in
`tests/PadRules.spec`):

1. **A screen that is open has the selection**, the topmost if several are
   (by `DisplayOrder`, then a card inside its screen, then the newest). It is
   put on the screen's own first button, kept there if Roblox moves it off,
   and fenced in so the D-pad cannot carry it onto the HUD behind.
2. **With nothing open the selection is nothing**, so the stick walks and A
   jumps or dashes. A stray selection left by a closed screen is cleared the
   next frame.
3. **In the lobby the D-pad asks for the lobby's buttons**; B gives the
   character back.
4. Only while a gamepad is what the player last touched. A mouse or a finger
   never sees a selection box. A window coming to the front is not a change
   of device (`GetLastInputType` says Focus then, on a console too).

A screen takes part in one of two ways:

- It has the kit's X (`Chunky.close`) or is a station screen
  (`StationScreen`'s back arrow). Both tell `PadFocus` themselves: the frame
  the X is on is the screen, and B presses the X. Nothing else to do.
- It names its frame: `PadFocus.screen(root, { first = ..., cancel = ... })`.
  `first` is where the selection starts; without it, the first button in
  reading order that is not the way out, so a first A never closes what just
  opened.

**Where the selection starts matters.** A is the dash, and a player dashing
as a panel comes up presses whatever is selected:

- LEAVE THE RUN? starts on KEEP PLAYING.
- REVIVE? and the starter pack start on NO THANKS, and B is NO THANKS. The
  selection never starts on a button that asks Roblox for Robux.
- The STORE starts on a tab.
- Class select starts on CHOOSE (the class shown is taken; the D-pad goes up
  to the others).
- A portal's levels go back to PLAY each time a level is picked.

Things `PadFocus` makes unselectable as it meets them, because they are a
pointer's and never a selection's: a dimmer that fills half the screen or
more, and every scrolling list (the selection goes straight to the buttons in
it, and Roblox scrolls to the one selected).

A new screen with buttons: give it the kit's X, or name it with
`PadFocus.screen`. A screen that does neither cannot be used on a console,
because rule 2 clears any selection on it.

## What the first run-through found (2026-12-01)

Played in Studio as a PS5 with real controller presses (below), a new save:
title, story, tutorial, class select, the lobby and every lobby screen, a
level from PLAY, the run's menu, defeat and the REVIVE offer.

| Seen | Cause | Now |
|---|---|---|
| On the title, A did nothing. The selection was on the SETTINGS gear, hidden under the picture | The title asked for its button once, a frame before the button was visible; Roblox refused and gave the selection to the nearest button | `PadFocus` keeps it on BEGIN ADVENTURE for as long as the button shows. The story's SKIP had the same fault |
| After one push of the stick the character walked on by itself, into a wall, and never fired | A stick coming back to rest is reported as `InputEnded`; only `InputChanged` was listened to, so the last push was remembered for ever | The stick is read where it is each frame (`MoveController.padStick`) |
| No way to open a station, the run's MENU or any lobby button without a pointer | Nothing was bound to a gamepad; the lobby's buttons were only reachable through Roblox's SELECT | Y, and the D-pad (the table above) |
| No way to close most screens (Settings, Rewards, Party, Store, Badges, a station) | Only Escape closed them; B was handled on two screens | B is every screen's way out |
| In the Gear screen the selection stopped on the scrolling list, where A does nothing | A `ScrollingFrame` is selectable by default | Lists are not selectable |
| An item's card opened with the selection on the card's own click catcher | The catcher is a button | The catcher and the dimmer are not selectable; the selection starts on EQUIP |
| The tutorial said PICK A CARD WITH THE LEFT STICK, THEN PRESS A. Only the D-pad moved the cards, and a PlayStation has no A | The stick was never bound; the words were an Xbox's | The stick moves the cards; the word is the controller's own |
| A selected wide button hung out of its panel (KEEP PLAYING) | A selection reads as Hover for as long as it stands, and Hover swells a button 8% | 2% while selected |
| The cards came up in mouse mode on a controller after the game came back to the front | `GetLastInputType` says Focus then | `PadFocus.inUse` |

Each has its entry in `docs/FIXES.md`.

## A television's edge

A set may cut off the outer few percent of the picture. On the ten-foot
interface `UI/TvSafe` gives the screens with a piece at an edge a margin of
`PadRules.TV_MARGIN` (2.5%) on every side, as a `UIPadding` on the screen
itself: the lobby's pills and PLAY, MENU, SETTINGS, SKIP and SKIP TUTORIAL,
REWARDS, BADGES, the gift and PARTY. Their own layout is untouched; they
are drawn 5% smaller, inside the margin. Never a screen that must fill the
picture (a dimmer, a cutscene).

Measured at 1920 x 1080 (the PS5 emulation), the lobby's nearest button to
each edge: 55 pixels from the left (it was 8), 71 from the right (26), 39
from the bottom (17); the story's SKIP 63 from the right and 42 from the top (16, 16).

## Running one again

No console and no controller are needed, and no clicks in Studio.

1. In Studio's Device Simulator pick a console (PS5 is 1920 x 1080 and
   reports the ten-foot interface). `StudioDeviceSimulatorService` does it
   from the MCP too.
2. Open the Controller Emulator (the MCP's `open_plugin` with
   `ControlsEmulator` / `Toggle`) **after the Play has started**: opening it
   in a Play is what plugs the emulated gamepad in (`GamepadEnabled` goes
   true). Left open from before the Play it plugs nothing in and the keys
   below arrive as plain keyboard keys; close it and open it again.
3. Send keys with the MCP's `user_keyboard_input`. While the emulator is
   open they arrive in the game as **real gamepad input** (`Gamepad1`), by
   the emulator's own key map:

   | Key | Control | Key | Control |
   |---|---|---|---|
   | W A S D | Left stick | I J K L | Right stick |
   | 1 2 3 4 | D-pad up, left, down, right | 7 8 9 0 | Y, X, A, B |
   | Q | SELECT | U | START (Roblox's menu) |
   | E, R, F | L2, L1, L3 | O, H | R1, R3 |

   **Never send U and then a face button.** START opens Roblox's own menu,
   and the next presses there choose Leave: the Play ends ("Target is
   closed").
4. Read the selection and the buttons on screen from the client, not from
   screenshots: `GuiService.SelectedObject`, and every shown `GuiButton`
   with its place. A Studio capture draws the HUD but often not the 3D
   world.
5. Studio's own SANDBOX tab is a button the live game does not have, and
   Roblox's selection lands on it. Hide it for the run (its `start` is
   gated on `IsStudio`) and put it back after.
6. `Workspace:SetAttribute("SkipIntro", true)` skips the title, story and
   tutorial for the later runs. `Remotes.DebugRoom` jumps to a room and
   `Remotes.DebugDown` is a killing blow (the REVIVE offer needs room 4 or
   later).

A `DevPad` attribute on the Workspace (true, Studio only) plays as a gamepad
whatever is touched, to look at the hints and the selection box with a mouse.

## Not seen, and not settled

- **A real console and a real controller.** Everything above is Studio's
  emulation: its stick snaps between 0 and 1, where a real one sweeps.
- **A real television.** The corner pieces now keep 2.5% of the screen
  clear at each edge on a console (below), measured in Studio; whether a
  given set cuts off more than that is not known. The fight's own bars are
  centred and were left where they are (the skill bar's foot is about 29
  pixels from the bottom at 1080p).
- **A skill's detail card** in a run opens from a click on the skill bar,
  which a gamepad cannot reach.
- **The three chests, the Endless checkpoint, the party invite** were seen
  to take the selection, but from made-up messages over other screens; a
  real win, a real checkpoint and a second player were not played.
- **Text entry**: A on the CODES box focuses it; the console's own keyboard
  was not seen.
- **Roblox's purchase and invite prompts** are Roblox's own screens.
- **Co-op on consoles, and a phone with a controller.** VR was never tried and is switched
  off for the experience (owner, 2026-12-01).
- First-time tips that fade by themselves have an OK a gamepad cannot press;
  they go after six seconds.
