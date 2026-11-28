# The four fake players: their reports as they came in (2026-11-28)

The owner asked for four fake players to try to break the game "before a real player does": a
speedrunner who skips everything, a hacker after free things from the shop, a little kid who mashes
every button, and a bored player who quits the second nothing is happening. There is one Studio, so
each played by reading the code as its persona. These are their four reports, word for word.

Read them with three things in mind:

- **They are reports, not the record of what was done.** Every finding was read again against the
  code before anything was changed. What was real, what was fixed and what was left as meant is in
  `docs/FIXES.md`, "The four-playtester pass" (thirteen fixes, PR #704, live in version 1222) and the
  entry above it for co-op's idle clock (PR #705, version 1226).
- **Their line numbers are from before those fixes** (main as of 2026-11-28, before #704).
- **One CONFIRMED claim was wrong.** The kid's first finding says no `TeleportInitFailed` handler
  exists; `Party.init` has one. The rest of that finding (the PLAY screen left on STARTING...) was real.

What each one's findings came to:

| Player | Found | Fixed | Left as they are |
|---|---|---|---|
| Speedrunner | 4, and 4 smaller | 3, and the idle teammate by the clock | a teammate's BACK TO LOBBY ends the run for both (meant); the boss paid twice after a death in the pause (very rare) |
| Hacker | 5 | 2 | BACK TO LOBBY and BANK & LEAVE are anyone's (meant); the invite reward by a made-up link and the code-guess limit (worth little) |
| Kid | 7, and 3 smaller | 7 | screens that close only by their X |
| Bored quitter | 10 | 7, the idle teammate by the clock among them | no fail-safe for a stuck enemy (none found that can get there); chests unopened at a quit are not owed (meant); the waits on the way in (tuned) |

---

## The speedrunner

*Tries to skip everything.*

Speedrunner pass, code reading only. I found 4 issues, none a hard progression bypass. The run logic is server-authoritative and held up well on every skip I traced. Nothing was edited, and no Studio, browser or computer-use tools were used.

**1. A fresh joiner sitting on the title freezes portal-walking for everyone in the lobby. CONFIRMED.**
- Steps: a fresh join (not by teleport) starts with `atTitle = true`. While that player sits on the title, or is AFK there, other players walk into a portal.
- What goes wrong: the portal level screen never opens for them. The server never sends `PortalOpen`, and the "Portal" attribute for party reads goes stale. The PLAY button still works.
- Proof:
  - `src/server/Run/RunSession.luau:452` and `:300` set `atTitle` for every non-teleport join.
  - `src/server/Main.server.luau:~936` has the Heartbeat `if RunSession.anyAtTitle() then return end`. It sits before the lobby block at `:~948`, which does `Lobby.portalAt` and `FireClient(PortalOpen)`.
  - `src/client/UI/PortalScreen.luau:973` is the only opener for a portal walk-in.
- Fix: in the `anyAtTitle` branch, run the lobby portal block when `RoomController.inLobby()`. Or move the lobby block above the title hold.

**2. Co-op end screen: a refused TRY AGAIN kills both buttons for good. SUSPECTED.**
- Steps: in co-op, A dies and a revive prompt opens. B presses TRY AGAIN or NEXT LEVEL on the end screen.
- What goes wrong:
  - The server silently refuses while the revive hold is active, up to 30s (`RoomController.luau:1535`, `reviveHeldUntil`; `RobuxStore.luau:236`).
  - The client set `pressed = true` before sending and never resets it (`EndScreen.luau:1262-1275`). The LOBBY button shares that flag (`:1283`).
  - The screen only hides on a Fighting or Lobby state (`Main.client.luau:~598`). B is stuck until a teammate restarts or leaves.
- Not read: how the HUD MENU behaves on that screen, which could be an escape for B.
- Fix: let `RunRestart` return its result, for example through a remote reply. Or reset `pressed` after a timeout if the state is still Dead or Complete.

**3. Resetting your character mid-run is a free full heal and escape. CONFIRMED on the server side; SUSPECTED on the client side.**
- Steps: mid-boss, press Esc then Reset Character.
- What goes wrong:
  - `CharacterRemoving` calls `unbindCharacter` (`Main.server.luau:425`, `RunSession.luau:1672`), which sets `alive=false` and never fires `onDeath`.
  - Roblox respawns the body. `bindCharacter` then sets `session.health = session.maxHealth` and `alive = true` (`RunSession.luau:~1630`).
  - The run goes on with full health. The Cleared-state health feeds the star score (`RoomController.luau:1020`).
  - There is no `ResetButtonCallback` and no `Humanoid.Died` handler anywhere in `src`.
- Not checked: whether the client's reset replicates a kill to the server given `Humanoid.Health = math.huge`, and any place-level reset setting.
- Fix: on `bindCharacter` during a run, keep the session's health and alive state. Or treat a mid-run body loss as a death and call `onDeath`. Or disable the reset button during runs.

**4. Any member's stale RunLobby tears down a new run for the whole party. SUSPECTED.**
- Steps: in co-op, A taps LOBBY on the end screen. Its path runs through `StoryBeat.after` and `RobuxOffer.after`, so it can be delayed by a cutscene or starter offer. B has just tapped NEXT LEVEL and the new level has started.
- What goes wrong:
  - `requestLobby` only checks `state ~= "Lobby"` (`RoomController.luau:1520-1526`).
  - `Main.server.luau:754` accepts the remote from any session.
  - The new run is abandoned and nothing is credited. Everyone is sent back, since `leaveServer` teleports all players.
- Not checked: whether this is intended, because any member quitting mid-run for everyone looks deliberate.
- Fix: accept `RunLobby` mid-run only from the lobby HUD. Or have the client send which end screen it was on and have the server ignore it unless the state is Complete or Dead.

**Minor**
- **Endless checkpoint:** an AFK teammate who never picks holds the party forever. `endlessPick` only continues when every living player has picked (`RoomController.luau:1378-1383`), with no timeout.
- **Draft screen:** one player AFK on the open draft freezes the world for the party (`anyChoosing`), also with no timeout. The comment at `RunSession.luau:566` calls it a deliberate placeholder. In both cases others can escape with `RunLobby`.
- **Boss pay before the win:** it is paid at the kill, before `complete()` (`RoomController.luau:1768`, `RunSession.payBoss`). A death during the Cleared pause followed by a paid revive re-enters the boss room and pays it again. That needs damage inside the pause and is very rare.
- **Stale chest offer:** `VictoryChests` offers are not cleared on leaving or restarting, which contradicts the file header. A chest can be picked later from the lobby. There is no dupe, because each offer is consumed once.

**Tried and held up**
- **`RunRestart` before the end:** needs `isOver`, past `resumeAt`, and no revive hold (`RoomController.luau:1529`).
- **`RunLobby` in the lobby:** refused.
- **Next level and next area:** `requestRestart` unlocks them only through a win. `nextAreaLevel` checks `portalOpen` for every member.
- **`PortalStart`:**
  - It needs lobby state, off the title, and `Lobby.levelOpen` or `hardOpen` against the server profile.
  - `levelOpen` rejects non-integers.
  - `busy[]` stops double teleports. A failed teleport clears `busy` and shows a notice.
  - The run server re-validates the leader's level before starting.
- **Going through a door early:** `stepRooms` only runs in the Cleared state, after `resumeAt` and the crystal collection. There is no remote for "next room" or "run complete".
- **Card draft:**
  - `Loadout.choose` rejects NaN, inf and fractional indexes, and an index with no open offer.
  - Rerolls are capped by the count.
  - `offersHeld` is released in `startStage`.
- **Chests and rewards:**
  - A chest pick consumes the offer first, so it can't be taken twice.
  - `Wallet.pickReward`, `beatLevel` and `beatHard` pay once.
  - Class XP resets `classClears` on each payment, so `toLobby` can't pay it twice.
- **Holds from client remotes:** NEW ENEMY is off (`card=false`). Tip holds are first-time only and capped at 60s. The menu hold has a budget. The title hold clears only through `IntroBegin`, which is idempotent.
- **Loading screen:** the area loading screen is bounded on both the server (20s) and the client (about 18s plus 6s).
- **Tutorial:** skipping through `RunLobby` mid-tutorial only forgoes the first-egg top-up, and the tutorial is owed again next join.
- **Teleports and saves:**
  - A teleport failure at join falls back to playing the story in place.
  - A late arrival at a started run server is teleported out.
  - Save session locking in `PlayerData` covers a lobby-to-run handover.
- **Hatch and crate remotes:** payment and grant are atomic, and a dropped request leaves no client wait state.
- **Endless bank:** a double `complete()` is blocked by the state check.
- **Revive:** the claim is set before the yield and refunded when the run moves on.

---

## The hacker

*Tries to get free things from the shop.*

HACKER AUDIT of Arrowborne (read-only). Very little is exploitable: one real progression bypass and a few grief or low-value gaps.

Every grant, spend, claim and merge remote I traced follows the same pattern. Types are checked first, prices come from the server's config, the claimed flag is set before anything yields, and `Wallet.pay` is atomic.

FINDINGS, most serious first

1. SoulstoneBuy buys crates from areas the player has not unlocked (CONFIRMED)
- Sends: `SoulstoneBuy("Crate", "4", 5)` (or "2" or "3"), repeatable at the 0.35 s GAP, with a few thousand Soulstones from Endless.
- Gets: 1 or 5 crates of Thornwood, Drowned Village or Bogheart. These are rolled with the full odds, Legendaries and the Mythic included, and the weapons are granted and put in hand. No boss needs to be beaten. `Config/Launch.locks = true` is meant to stop exactly this.
- Proof:
  - `src/shared/Net/Remotes.luau:442` declares the remote.
  - The handler is `src/server/Data/SoulstoneShop.luau:40-74`. It calls `SoulstoneShopRules.find` and then `EndlessPrizes.crates` (`src/server/Data/EndlessPrizes.luau:60`).
  - The missing check is in `src/shared/Util/SoulstoneShopRules.luau:75-83`. The crate loop only tests `#ShopRules.cratePool(index, class) > 0`. The egg loop right above it does call `EggRules.open`.
  - The coin-crate handler does it right: `src/server/Data/Shop.luau:106` calls `ShopRules.crateOpen(index, profile.bossesBeaten)`.
  - `EndlessPrizes.crates` itself checks no gate.
- Limit: it costs Soulstones. Prices are 100 × 2^(index−1) per crate, and a run pays at most 525.
- Fix: in `SoulstoneShopRules.offers`, change the crate condition to `ShopRules.crateOpen(index, bossesBeaten) and #cratePool(index, class) > 0`.

2. Any one player can end a co-op run for everyone (CONFIRMED)
- Sends: `RunLobby()` at any time, or `EndlessPick(0)` at an Endless checkpoint.
- Gets: the whole run is ended for every teammate, mid-boss or just before a win, so their level-win and chest rewards are lost. At an Endless checkpoint, one player's pick of 0 calls `complete()` for all, without waiting for the others' picks.
- Proof:
  - Declarations: `Remotes.luau:133` (RunLobby), `Remotes.luau:465` (EndlessPick).
  - `src/server/Main.server.luau:754-759` accepts any player with a session.
  - `RoomController.requestLobby` (`src/server/Run/RoomController.luau:1520-1527`) only refuses in the Lobby state or the sandbox. It checks no leader or vote.
  - `RoomController.endlessPick` choice 0 (`RoomController.luau:1336-1340`) calls `complete()` without waiting for the others.
- This gives the hacker nothing, but a hostile party member costs teammates real progress.
- Fix: for a party of more than one, let only the party leader trigger `requestLobby`. For `EndlessPick(0)`, treat it as that player's own exit, or wait for all living players like the other picks do.

3. A dead player can stall teammates' TRY AGAIN indefinitely (CONFIRMED, low)
- Sends: `StoreBuy("Revive", "Defeat")` about every 25 s while DEAD.
- Gets: the run's restart is held for 30 s each time.
- Proof:
  - `src/server/Data/Purchases.luau:289-300` handles the revive branch.
  - It calls `hooks.hold(RobuxStore.reviveHold)`, which is `RoomController.holdForRevive` (`RoomController.luau:1617`).
  - `requestRestart` refuses while `reviveHeldUntil` is in the future (`RoomController.luau:1537`).
- BACK TO LOBBY still works, so teammates are not trapped.
- Fix: call `hold` only if the player has no hold open already, or cap total holds per death.

4. Invite reward farming with alt accounts (SUSPECTED, low)
- Sends: a fresh alt joins with LaunchData `PREFIX<mainId>` (a spoofable deep link), and the alt is friends with the main account.
- Gets: the alt gets `welcome` (500 coins and 25 gems). The main gets `inviter` (500 coins and 1 egg), up to `cap` = 3 a day.
- Proof:
  - `src/shared/Util/InviteRules.luau:87-100` accepts LaunchData as the inviter.
  - `src/server/Data/Invites.luau:171-193` gates it only on `IsFriendsWithAsync` and a new save.
- Not read: how PREFIX is formed. I assumed it is guessable.
- Fix: accept only `ReferredByPlayerId` (Roblox-set), or drop the LaunchData path.

5. The code-guess limit resets on rejoin (SUSPECTED, very low)
- The bucket is in memory (`src/server/Data/Codes.luau:39-50`) and is cleared on PlayerRemoving (`Codes.luau:109`). Each rejoin or alt gets a fresh burst of 4 tries.
- The like-goal codes in `src/server/Data/CodeList.luau` (MOSSYGLADE, SLIMEKING and so on) answer "Unknown" until the likes are reached. The three codes with an expiry date (ARROWBORNE, BULLSEYE, WILFPACK) and WANTED have no like gate, but they are plain words, so a dictionary guess can find them. Each is once per account, so there is no reuse.
- Fix: only if wanted, keep the try counter per UserId in a MemoryStore.

Nothing I read gave free currency, pets or weapons through a client-sent amount or price, a double claim, a Robux-only item or a dev door.

TRIED AND HELD UP
- Dev doors: every `Debug*` remote goes through `Inbound.debug`. It connects nothing outside Studio, and each handler also checks `RunService:IsStudio()`. `Inbound.on` asserts that no `Debug*` name uses it. Nothing else listens (no `OnServerEvent` outside Inbound, no RemoteFunction). `Boosts.isOwner` is checked on the server by UserId; `LiveEvents.ownerIds` is empty, so only the game's creator qualifies.
- Shop (`src/server/Data/Shop.luau`):
  - ShopOpenCrate: index, count and class are validated, the crate gate is applied, and the price is computed from config.
  - ShopBuy: not for set weapons off rotation, earned weapons or Mythics.
  - ShopEquip: owned and same class only.
  - ChooseClass, SwitchClass: open-class check and ownership.
  - MergeItem: needs 3 copies at the tier, and a weapon with no merge tiers is refused.
- Hatchery: HatchEgg (egg open, counts, atomic pay, server-side roll and pity) and EquipPet (whole slot, owned pet, pass-gated third slot, NaN guarded).
- Trails: TrailBuy only for gem-priced trails whose area is open. TrailEquip only for held trails.
- Purchases and receipts:
  - `ProcessReceipt` is idempotent: the PurchaseId is checked in `purchases.receipts`, the grant and the write happen in one step, `saveNow` follows, and a failed save returns NotProcessedYet.
  - StoreBuy only opens Roblox prompts. Nothing Robux-only is granted by any remote. Season premium comes only from the receipt (`grantPremium`). Passes come from `UserOwnsGamePassAsync` or `PromptGamePassPurchaseFinished`.
  - VIP daily gems are marked before they are paid.
- Rewards: RewardClaim for login, quest, bonus, goal, page, stars, playtime, gift, starter and all. Each is marked before payout with no yield, and the day and clock are the server's. Quest progress comes only from server events.
- SeasonClaim and SeasonTitle: tier must be a whole number, XP reached, and premium must be true for the premium track.
- CodeRedeem: normalised, used-marked before payment, rate-limited, and the like-goal gate answers "Unknown".
- Other Data and run remotes:
  - Soulstone eggs: egg-open check, count whitelist, atomic pay.
  - VictoryChest: the offer is consumed first and the pick is validated.
  - TournamentPick, RewardPick: picks owed plus a pickable-weapon check.
  - Tournament payout: atomic, and nothing yields between the check and the clearing of `tournamentWeeks`.
  - EndlessPick: checkpoint state, one pick per player, and soulstones capped per run. Floors, milestones and the weekly record are all server-driven.
  - PortalStart: integer index and level, `Lobby.levelOpen` and `hardOpen` check the unlocks, and the stage start is server-side.
  - AbilityChosen, AbilityReroll, DashStarted (heading validated and rate-gated), NewEnemySeen (only clears an open card), and StorySeen.
  - The Dex payout is server-side per entry.
- Smaller remotes: TipSeen, FunnelStep, ScreenOpened, SettingSet (cleaned), NotifyAnswer (requires an ask in flight), FavouriteAsked, ProfileRequest, MenuOpen, IntroBegin, TipClosed, PartyInvite/Answer/Leave, and AreaLoaded.
- Rate limits: all inbound remotes go through `Inbound.on`, a 10-burst, 5-per-second bucket per player and remote. The shop and hatchery add a 0.35 s gap.
- Saves: profiles are session-locked in `PlayerData`.

COVERAGE
- I read 54 of the 54 non-debug inbound remotes (counting `AreaLoaded`, `ProfileRequest` and `LiveEventStart`). In my count: StoreBuy, SoulstoneBuy, the 6 Shop remotes (including ChooseClass and SwitchClass), 2 Hatchery, 2 Trails, RewardClaim, 2 Season, CodeRedeem, VictoryChest, TournamentPick, RewardPick, EndlessPick, PortalStart, and the rest as listed above.
- I also read 21 Debug remotes (Studio-gated).
- Not read: the internals of `RoomController.complete`, `Party.start` and `PartyRules`; the exact `RunSession.payEarned` coin maths; `QuestChest`; the `Analytics.opened` and `clientStep` whitelists (assumed to match their doc comments).

---

## The little kid

*Mashes every button.*

KID PLAYTEST (code-read only, nothing edited). Seven findings, most serious first. I read about 22 UI modules in full or in the relevant parts.

1. PLAY level screen stays on "STARTING..." with its back paths blocked after a refused or failed start. SUSPECTED for the trigger, CONFIRMED for the client logic.
- Kid: AREAS list, then a level, then PLAY, with a character that is respawning, or a teleport that fails.
- Client: `PortalScreen.start` sets `starting = true` and fires the remote (`PortalScreen.luau:565-567`). `goBack` (`:207`), `setHard` (`:575`), `PLAY` and the `< AREAS` button (`:772`) all refuse while `starting` is true.
- The only places that reset `starting` are `close()` (`:200`) and `open()` (`:947`). Nothing resets it on a refusal or on the server's "COULD NOT START" notice. `CoopHud` only prints that text.
- Server: `Main.server.luau:849-882` returns silently when `session.root` is nil or the area/level check fails. `Party.luau:203` returns if `busy[starter]`.
- No `TeleportInitFailed` handler exists anywhere in `src/server` (grep). `Party.luau:154` sets `busy[member]` and `Party.luau:289` sets `travelling[id]` for every member, and they are cleared only in the pcall-failure branch (`:176-181`). If the teleport call itself succeeds but the teleport then fails asynchronously, that player can never PLAY again on that server, can't be invited, and the screen stays on STARTING.
- I did not check whether Roblox actually raises that failure in this setup.
- Fix: reset `starting` after about 8 s, or when `PartyNotice` says "COULD NOT START". Also connect `TeleportService.TeleportInitFailed` to clear `busy` and `travelling`.

2. DEFEAT/Victory buttons go dead for good when the server refuses the press. CONFIRMED logic, but co-op only.
- Kid presses TRY AGAIN while a teammate's REVIVE prompt is open, then the teammate declines.
- Client: `EndScreen.luau:1260-1290`. `pressed = true` is set before anything is sent and never reset. `pressed` is shared by TRY AGAIN and BACK TO LOBBY, so both die.
- Server: `RoomController.luau:1537` refuses a restart while `reviveHeldUntil` is open. `Purchases.luau:236-242` sets that hold on the buyer's prompt. In `Main.server.luau:745-751` the refusal is silent.
- The screen only clears when the state becomes Fighting or Lobby (`Main.client.luau:597`). If the teammate walks away, this kid has no way out.
- Fix: reset `pressed` about 3 s after the delayed `onRestart` fires, or clear it on any `RunStateChanged` that is not Fighting or Lobby.

3. SOULSTONE SHOP has no single-flight guard on the client. CONFIRMED.
- Kid mashes "10 FOR n".
- Client: `SoulstoneShop.luau:195-200` fires on every tap. There is no `Reveal.request`, unlike the egg and crate screens.
- Server: `SoulstoneShop.luau:31-62` has only a 0.35 s gap, so roughly 3 buys a second, each paid and each granted.
- `EndlessPrize.show` (`EndlessPrize.luau:84-87`) calls `close()` first, so each new result replaces the previous one. Its shade is a plain Frame (`:97`), so taps go through it to the buy buttons.
- Result: a kid with enough stones buys several times and sees only the last prize. Items are granted, not lost.
- Fix: wrap the press in `Reveal.request`, or ignore presses while `EndlessPrize` is showing. Make the shade a TextButton.

4. Accidental Robux prompt: the REVIVE and STARTER BUY buttons pop up under mashing fingers. SUSPECTED.
- Kid mashes TRY AGAIN or BACK TO LOBBY on DEFEAT or Victory.
- REVIVE (15 Robux, big green, centred) pops in 1.2 s after the summary (`Main.client.luau:612`). The STARTER BUY appears on a LOBBY press (`RobuxOffer.luau:252-285`).
- `Chunky.pop` (`Chunky.luau:1185`) has no input delay.
- The starter BUY has no `waiting` guard (revive has one), so each tap calls `StoreBuy`. Server `Purchases.ask` (`Purchases.luau:299-330`) calls `PromptProductPurchase` every time and has no "prompt already open" flag.
- A tap only opens Roblox's own prompt, which still needs a confirm. I did not check how Roblox handles a second prompt call.
- Same pattern: `RobuxStore.luau:305` BUY and `SeasonTab.luau:370`.
- Fix: ignore taps for about 0.6 s after the offer appears, add a `waiting` flag to the starter BUY, and add a server per-player "prompting" flag cleared on `PromptProductPurchaseFinished`.

5. One co-op player can end everyone's run and discard the others' chest pick. CONFIRMED, though it may be intended.
- Kid on the Victory screen with chests still unpicked; a teammate presses NEXT LEVEL or BACK TO LOBBY.
- `RoomController.requestRestart` (`:1529`) and `requestLobby` (`:1520`) take any run member's press. `toLobby` loops over all sessions (`:1438-1456`).
- Neither checks pending `offers[player]` (`VictoryChests.luau:51`), so the unpicked chest is lost. The ControlMenu text only says "the run ends here".
- Fix: hold the restart until every player has picked or `VictoryChests.ANSWER` has elapsed. Or let only the leader press.

6. Reveal has no watchdog. SUSPECTED, since it needs an error in `play`.
- `Reveal.present` (`Reveal.luau:1312-1321`) sets `showing = true` and calls `play` with no pcall.
- If `play` throws before the close hook is wired, `Reveal.busy()` is true forever.
- That blocks station close and open (`StationScreen.luau:118,156`), the EndScreen buttons (`EndScreen.luau:1258`), and every hatch (`Reveal.request`).
- Fix: pcall `play` and clear `showing` on error, plus a timeout.
- Related: `Reveal.request` (`:164`) leaves everything "busy" for 5 s if the server drops the ask, such as the 0.35 s shared gap in `Hatchery.luau:51`. A free weapon BUY (`ShopScreen.luau:329`) has no reveal at all, so it locks the back button for 5 s.

7. Draft: stale delayed callbacks after a death. SUSPECTED, minor.
- Kid picks a card (`DraftScreen.luau:688-737`) or rerolls (`:757-787`), and dies inside the 0.5-1 s delay.
- `DraftScreen.hide()` (`:2237`) does not bump `dealToken` and does not clear `shown`.
- The reroll fallback at `:781` can then re-show the old hand with no pause set.
- The delayed `onChosen` fires `AbilityChosen` with a stale index. The server's `Loadout.choose` checks against the open offer, so the worst case is a ghost screen or a pick in a new offer the kid never saw.
- Fix: bump `dealToken` in `hide`, and have both delayed callbacks check it.

Smaller notes:
- Escape handling covers `StationScreen`, `AreaScreen`, `PortalScreen` and `EndlessCheckpoint`. Gamepad B is handled only in `AreaScreen`, `PortalScreen`, `StoryBeat` and `VictoryChests`. `SettingsScreen`, `RewardsScreen`, `PartyScreen`, `RobuxStore` and `BadgeCase` have only their X button, with no Escape or B (grep). I did not check whether they are gamepad-selectable.
- A portal walked into has no close button on a phone. You leave it by walking out, which sends `PortalOpen 0`.
- `ClassScreen.choose` (`:207-212`) destroys itself after firing. If the server drops `ChooseClass` (silent gap or nil profile), the look is never saved and the screen does not come back that session.

Tried and held up:
- `EndScreen` double-press: `pressed`, `readyAtTap` and `busyAtTap` cover it, apart from #2.
- `RunRestart` and `RunLobby`: the server checks `isOver` and the state, so a second press is a no-op. A mashed RunLobby on a run server is a no-op once the state is "Lobby" (`Party.sendToLobby`).
- `VictoryChests` server pick: the offer is removed before it is given.
- `VictoryChests` client: 0.5 s guard, `asked` flag, 6 s timeout.
- `Draft confirm` and `reroll`: the `locked` flag plus a tap guard.
- The server holds (menu, tip) are bounded and `RunPaused` keeps separate flags.
- Hatch and crate: `Reveal.request` plus the 0.35 s server gap.
- `ShopBuy`, `TrailBuy` and `MergeItem`: an owns check and a gap.
- `RewardClaim`: marked before it pays.
- `RewardPick` and `CodeRedeem`: marked or taken before they pay.
- `EndlessPick`: a `picked` flag and a state check.
- `PortalStart` server: the `busy` and `areaLoading` guards.
- `useRevive`: `paidReviveUsed` is claimed before anything yields.
- `IntroBegin` (`atTitle` check), `IntroCutscene.press` and `StoryCutscene` skip.
- `PartyAnswer` and the `PartyAsk` timer.
- `AreaLoading` has deadlines.
- `Thumbstick` and `MoveController` release on TouchEnded and on focus loss.
- `ControlMenu`: `setOpen` is idempotent, with a timeout.
- `Inbound`: a throttle on every remote.

Modules read: about 22 of the roughly 60 UI modules (full or relevant sections), plus `RunPaused`, `Input/Thumbstick`, `LobbyButtons`, `MoveController` and the server handlers `Inbound`, `Main.server`, `Party`, `Parties`, `Purchases`, `Shop`, `Hatchery`, `Trails`, `SoulstoneShop`, `Codes`, `VictoryChests` and `RoomController`.

Not read: `GearScreen` internals, `DexScreen`, `BadgeCase`, `SeasonTab`, `PartyScreen`, `TutorialPrompts`, `StoryBeat`, `Kit`, and the `Fx` modules.

---

## The bored quitter

*Quits the second nothing is happening.*

FINDINGS (read-only, code only; nothing run). Line numbers are from `C:\Dev\ArcheroRoblox\src\...`.

1. Quitting while the save loads leaves the save locked for up to 10 minutes. CONFIRMED.
- Player: joins and closes the game at the loading screen. A veteran can also be teleported away before the profile loads (see finding 3).
- Result: `load()` runs `tryLoad`, whose `UpdateAsync` writes this server's lock (`server/Data/PlayerData.luau:118`). Then `if not player.Parent then return end` (`:137`) returns without saving or releasing. `entries[player]` was never set, so the leave handler's `save(player,true)` does nothing (`:274`, and `save` returns at once when there is no entry).
- The window is wider than it looks. A retry loop waits `LOAD_WAIT` (4 s) between tries (`:135-152`), and the next `tryLoad` still runs after the player has left.
- No autosave refreshes the orphaned lock. Another server may take it only after `SaveLock.STALE` = 600 s (`server/Data/SaveLock.luau:25-31`). A rejoin on another server retries about 40 s, then is kicked with "still saving... rejoin in a minute" (`PlayerData.luau:151`). Repeat rejoins keep failing for up to 10 minutes.
- Fix: after `tryLoad` returns a profile for a player who is gone, write the record back with `lock = nil`. Better, check `player.Parent` before the `UpdateAsync` too.

2. The leave save is single-shot. CONFIRMED.
- Player: leaves, and the DataStore call fails or is throttled.
- Result: `PlayerRemoving` calls `save(player,true)` once, then `entries[player] = nil` (`PlayerData.luau:266-276`). On failure, `save` only sets `entry.dirty` (`:195`), which nothing reads again because the entry is deleted. The latest progress is lost and the lock stays until the 600 s stale time, so a quick rejoin is kicked as in finding 1.
- Fix: retry the release save 3 to 4 times with a short wait, inside the leave handler.

3. A veteran who rejoins fast can be sent back through the whole tutorial. CONFIRMED path, SUSPECTED how often.
- Player: closes the game and rejoins while the old server still holds the profile lock.
- Result: `tutorialOwed` waits `PROFILE_WAIT` = 8 s for the profile (`server/Main.server.luau:130, 387-397`). With no profile it treats the player as owing the tutorial (`shared/Util/LevelUnlocks.luau:139-141`: "A profile not loaded owes it"). `routeJoin` then calls `Party.startTutorial(story=true, seen=false)` (`Main.server.luau:402-418`).
- The veteran gets a loading screen, a teleport to a fresh server, the title, the story, and tutorial rooms 1 to 5, with the lock still contested on the new server.
- Fix: when the profile is not loaded after 8 s, route to "Lobby" and let `IntroBegin` decide later. `IntroBegin` already re-asks (`Main.server.luau:817-838`).

4. In the public lobby, one player on the title screen stops portal walk-in screens for everyone. CONFIRMED.
- Player: a returning player joins the lobby server and sits on the title, or goes AFK there.
- Result: the Heartbeat returns at `Main.server.luau:945` (`if RunSession.anyAtTitle() then ... return`). That is before the lobby block that opens portal screens (`:951-963`). Nobody else's `PortalOpen` or `Portal` attribute updates, so walking into a portal does nothing. The PLAY button still works, so the player gets no feedback, not a hard lock. The hold lasts at least 6.25 s per title (`Config/Intro` buttonAt 5.8 + buttonIn 0.45), and forever for an AFK joiner.
- Fix: apply the title hold only when `not RoomController.inLobby()`, or run the lobby block first.

5. In co-op, an idle player stalls the other player's run. CONFIRMED. The code and `docs/FIXES.md` call this a known caveat, so you may be treating it as by design.
- Player: one party member opens a level-up draft, an Angel or Valkyrie draft, or a first-time hold tip, and goes AFK.
- Result: `Main.server.luau:931` (`anyChoosing`) freezes the world for everyone. A draft has no timeout (`RunSession.luau:564-586`; `Loadout.offer` is cleared only by a pick). A tip hold is capped at 60 s (`Config/Tips.holdMax`) and the menu hold is a budget, but drafts are not capped. The other player stands in a frozen room indefinitely. They can only press BACK TO LOBBY, which takes the whole party.
- Fix: put a 20 to 30 s timeout on an open offer that auto-picks the middle card.

6. Endless checkpoint: a party member leaving or idling strands the other player. CONFIRMED for leaving, and for idling.
- Player: A picks first, then B (who has not picked) leaves. Or B is simply AFK.
- Result: the advance check runs only inside `endlessPick` (`server/Run/RoomController.luau:1368-1372`). `RoomController.step` returns at once in `Checkpoint` (`:1723`). Nothing re-checks when B's session is destroyed (`RunSession.destroy`, `:1552`). A has already picked, so nothing more can happen. State stays `Checkpoint` forever. Idle B stalls the same way with no timeout.
- Fix: in the `Checkpoint` branch of `step`, re-run the "everyone alive has picked" test every frame, and force `picked` after about 30 s.

7. No fail-safe for a stuck or unreachable enemy. SUSPECTED. I did not read the whole 3620-line `EnemyManager` or the enemy-and-cover collision.
- Player: an enemy stays alive somewhere the player cannot hit.
- Result: `Fighting` ends only when `EnemyManager.aliveCount() == 0` (`RoomController.luau:1747-1750`). I found no timer, no cull and no straggler kill in `EnemyManager`, `Waves` or `RoomController` (grep for stuck, stall, straggler, cull). Enemies are server-positioned and clamped to the walls (`Arena.clampToWalls`), so wall-clipping is unlikely. A burrower or flyer surfacing out of reach is the remaining risk. The only escape is MENU, then BACK TO LOBBY.
- Fix: after about 90 s in `Fighting` with 3 or fewer enemies left, mark them targetable and move them to the player's side, or kill them.

8. Closing the game with Victory chests unopened loses them. CONFIRMED for the server, SUSPECTED that it matters.
- Result: `Run/VictoryChests.luau` keeps the three chests in memory only, including a possible free egg, and drops them on leave (`:114-117`). The file says "nothing is owed for a chest nobody opened". The end-screen buttons wait for the pick (`client/UI/EndScreen.luau:1254-1258`), so a normal player cannot skip them. A bored quitter closing the game loses them.
- Fix: persist the offer, or open one chest for them on `PlayerRemoving`.

9. Per-player tables left behind after a player quits. CONFIRMED, minor.
- `Combat/PetCombat.luau:71, 719`: `states[player]` is only cleared inside the per-session step. `PetCombat.forget` has no callers, so a player who leaves with pets out in a run keeps their `Player` object alive.
- `RoomController.luau:179, 182, 194` (`endlessBanked`, `endlessBestBefore`, `picked`) are cleared only at the next stage start (`:605-611`).
- Fix: call `PetCombat.forget` and clear these three in a `PlayerRemoving` handler.

10. Forced waits on the way in. CONFIRMED values, tuned by design.
- A party run server waits up to 20 s for late arrivals (`Util/Coop.arrivalWait` = 20).
- The first level of an area holds on a loading screen up to 20 s for one slow client (`Run/Party.luau:104`, `AREA_LOAD_LIMIT`).
- The client loading screen holds up to 40 s (`client/Main.client.luau:306`, `RUN_ARRIVAL_WAIT`).
- A boss freezes everyone for 4.9 s on every entry (`Config/BossBanners.hold`), including after a revive.
- Also: the Robux revive prompt holds TRY AGAIN for 30 s (`Config/RobuxStore.reviveHold`).

JOIN TO FIRST FIGHT TIMELINE (seconds)
- Profile wait 0 to 8 (`Main.server:130`), then route wait up to 12 (`Main.client:241`), then travel wait up to 30 (`:242`).
- Teleport to the tutorial server: about 20 live (code comment at `Main.client:297`).
- Intro art/music wait 0 to 3 (`Config/Intro` artWait and musicWait), then a button after 6.25. The story can be skipped after 1 s (`Config/Story.skipAt`) and runs 20-odd seconds unskipped; black lead 0.9 and tail 0.8.
- Tutorial rooms 1 to 5, then class pick (a one-time screen), then lobby, then PLAY. After PLAY: teleport about 20, area load up to 20, first room.
- Best case about 30 s plus the tutorial. Worst case about 100 s plus the tutorial before any fight.

TRIED AND HELD UP
- Robux purchase then leave: the grant is saved before the receipt is answered, and `NotProcessedYet` is returned if the player is gone (`Data/Purchases.luau:244-262`).
- Egg hatch: rolled and granted on the server at once, so there is nothing to lose between pay and reveal (`Data/Hatchery.luau`).
- Reward pick (`Wallet.pickReward`): saved until taken.
- Server shutdown: `BindToClose` saves every profile with a 25 s cap (`PlayerData.luau:277-290`).
- Same-server rejoin: `mayTake` accepts a lock held by the same job id.
- Dead and Complete states: each waits on a button, not a timer, and the 2.5 s death pause is short.
- Party run server: the leader never arriving sends the others to the lobby after deadline + 5 s (`Party.luau`). A late arrival is sent to the lobby. The area load drops players who left.
- Co-op wipe: the last standing player leaving ends the run (`RunSession.stepDowned`).
- Menu hold: it is a budget, not an open-ended hold.
- Tutorial quit: `tutorialDone` is set only on a win, so a rejoin replays the tutorial safely.
- Pending purchases and invites: their per-player tables are cleared on `PlayerRemoving`.

Not checked: the lobby station screens and "come back later" timers, `PartyScreen` and `CoopHud` client behaviour, and `SaveSchema` migrations.
