# The Daily Run

The owner asked on 2026-12-05: "add the daily run with a twist too". After seeing the twist list, the entry and the prize, they said "Build as proposed".

**What it is:** one run a day, the same for every player, with a twist rule and its own board. A day runs from 00:00 UTC to the next.

**Where the code is:**
- Numbers: `Config/Daily`.
- Rules: `Util/DailyRules`, which is pure and pinned by `tests/DailyRules.spec`.
- The run's twist as both sides read it: `Util/DailyTwist`.
- The board, its store and the prize: `Run/DailyRun`.
- The stages: `Balance.Stages` 85-90, the ones with `daily = true`.

## The day's run

Each daily stage belongs to one built area. Its numbers are the same in every area: health ×1.1 and damage ×0.8, about what an early glade level has. So whichever area the day falls on, a player past 1-10 can clear it. The twist is the challenge.

The date decides everything, so two players on the same day play the same run:

- **The area.** The six areas are shuffled for each block of six days. Every area comes round once a block and never on two days in a row, not even across the edge of a block (`DailyRules.stageFor`).
- **The rooms.** There are 12 in all:
  - ten fight rooms, drawn by the date from every Rooms level of the area (no encounter rooms, no bosses) and kept in the levels' order so the run climbs;
  - the area's first Angel, placed after the fifth fight;
  - the room the area's last level ends on, which has its boss (`DailyRules.rooms`).
- **The stand-in rooms.** A daily stage's `rooms` in `Balance` is only a stand-in of the right length. The server plays `DailyRules.config`, and the run's fetch and first room read the same through `DailyTwist.stage`.
- **The twist.** The ten are shuffled for each block of ten days, in the same way (`DailyRules.twistOf`).
- **The card draws.** Each player's `Random` is seeded by the day (`RunSession.dailyStart`), so the same picks are dealt the same cards.

**How a run is started:**
1. DAILY RUN on the PLAY screen sends `Remotes.DailyStart`.
2. The server checks that the player is in the lobby and off the title, and that the Endless portal's gate is open to them (`DailyRun.open`: beat 1-10 at launch).
3. `Party.startDaily` sends the player alone to a reserved server, with `daily = true` in the teleport data.
4. The run's server picks today's stage by its own clock and publishes the day on Workspace before it fetches anything.
5. `RoomController.beginStage` takes the day's stage and publishes the twist (`Workspace.DailyDay`, `Workspace.DailyTwist`).

In Studio the same happens in place.

**Ending a run:**
- TRY AGAIN replays the same day.
- A win goes to the lobby, since there is no next level. The Victory button says so (`EndScreenRules.goesOn`).
- The lobby takes the twist off again, and gives back a lent weapon and the pets.

## The twists

| Key | Name | What it does | Where |
|---|---|---|---|
| Fast | FAST FORWARD | You, enemies and every shot 1.5x faster. Your walk, attacks and shot speed (shot range kept). Enemies' walk and clips, attack cooldowns and shots | `RunSession.applyLoadout`, `EnemyManager.step`/`difficulty`, `EnemyFiring.release` |
| Glass | GLASS CANNON | Any hit that lands (after dodges and shields) is all of your health; you deal 3x damage | `RunSession.applyDamage`, `applyLoadout` |
| OneCard | NO CHOICE | A level-up deals one card; no redeals | `Loadout.offerSize`, `dailyStart` |
| Double | DOUBLE TROUBLE | Twice the enemies in every fight without a boss; the kills pay their own coins and XP, so twice of both | `EnemyManager.spawnWave` |
| Mythic | MYTHIC LOAN | The run is played with a Mythic of your class: the day's area's (else the date's pick of them), not a set's or an earned one. The weapon you held comes back when the daily run ends | `DailyRules.mythicFor`, `dailyStart` |
| Giants | GIANTS | Every fight's enemies 1.8x the size (a boss 1.25x), 1.5x health, 0.85x walk. A body is fitted to its hitbox, so a bigger box is a bigger enemy | `EnemyManager.spawnWave` (`giant`) |
| LoneWolf | LONE WOLF | No pets at heel or fighting (their slots are cleared for the run) | `dailyStart` |
| Lucky | LUCKY DRAFT | A hand with no Legendary or Mythic gets one in its first place | `Loadout.rollOffer` |
| HeadStart | HEAD START | Three cards before the first room, the day's own | `dailyStart` |
| Bloodthirst | BLOODTHIRST | Nothing heals (hearts, heal cards, regen) but a kill, which heals 3% of your most health | `RunSession.heal`, `restore`, `applyLoadout` |

The run says its twist on the toast 3 seconds after the first room is up.

## The board: TODAY'S RUNNERS

**Not in the lobby since 2026-12-06** (owner: "There should be farthest adventurer, and highest endless room reached. only 2 leaderboards"). The day's bests are still recorded and written as below, and the first clear still pays; only the board is gone. `DailyRun.attach` still draws it on any face it is given.

The board stood past FARTHEST ADVENTURERS, mirroring THIS WEEK'S DELVERS (`Config/Lobby.dailyLeaderboard`). It had a heading, "RESETS IN 5H 12M", the top ten with rank, name, rooms and time, and the YOU row (`DailyYouRank`, `DailyYouBest`).

**The score** is the weekly tournament's shape. It is the rooms cleared times `Tournament.timeSpan`, plus how many tenths of a second the run was under that span. More rooms always win, and with the same rooms the faster run wins. The time is the server's, measured from the stage's start.

**Recording:**
- Every room cleared is recorded, so a death still counts the rooms reached.
- A run whose day is over counts for nothing.
- The Studio sandbox and a jumped start record nothing.

| | |
|---|---|
| Kind | `OrderedDataStore` |
| Name | `DailyRun_v1` (`Config/Daily.storeName`) |
| Scope | the day's date, `"2026-12-05"`: every day its own board |
| Key | `tostring(userId)` |
| Value | `DailyRules.score` |

**Write cost:** the same as the other boards. A best is written only when it improves, at most every 30 s per player, when they leave, and as the server closes. The top is read every 60 s. A player's own best today comes from their save, so joining costs no read.

**Board places pay nothing.** The weekly tournament has place prizes.

## The prize

The prize is paid for a player's first clear of the day: **30 gems, 1,500 coins, and an egg one day and a weapon crate the next**. The egg or crate is the best open to the player, the same as the quests' chest (`RewardRules.bonusKind`, `Rewards.pay`, analytics source `Daily`).

It is marked in the save and paid in one step, with nothing yielding in between (`DailyRules.claim`), so a clear sent twice pays once. The run's toast says "DAILY RUN CLEARED: +30 GEMS, +1500 COINS", and the egg or crate opens as the quests' chest does. The PLAY card then reads CLEARED TODAY (`Player.DailyCleared`).

**The save** (version 33): `daily` holds the day of the player's best, that best, and the last day they cleared the run.

## The PLAY card

The card is DAILY RUN, the last card on the PLAY screen (`UI/AreaScreen`):
- the vortex tinted sunrise orange;
- the twist's name on the pill;
- the day's area and what the twist does, on two lines;
- "NEW IN 5H 12M" over the window, or CLEARED TODAY;
- PLAY in the kit's action colour (purple).

It is locked as Endless is, with the same words. The day and Studio's clock shift come from the lobby server (`Workspace.DailyToday`, `DailyShift`), so the card never trusts the device's clock.

## Studio

`Remotes.DebugDaily` takes three commands:
- `("shift", s)` moves the clock on by `s` seconds; with no seconds, it moves to the next day.
- `("rooms", n, s)` records a run of `n` rooms taking `s` seconds.
- `("clear", n, s)` reports a won run of `n` rooms, and pays the prize as a real win does.
- `("rival", n)` puts `n` made-up players on today's board.

Studio never writes the store (`Leaderboard.writeFromStudio`).

**Seen in Studio Play, 2026-12-05 (by probe):**
- Bloodthirst in Thornwood.
- Giants in the Mossy Glade, at room 10/12: hitboxes 1.8x and health 1.5x. A split's babies keep their own size.
- Mythic Loan: the Skyrender Bow, then the Twig Bow again in the lobby.
- No Choice: one-card hands.
- Fast Forward: walk 20.2, which is 13.5 × 1.5.
- Double Trouble: 7 enemies in the first room.
- Lone Wolf: no pet in the run, the pet back in the lobby.
- Head Start: three cards at room 1, with the twist's toast.
- Lucky Draft: a Legendary in the first hand.
- The PLAY card, CLEARED TODAY, the board's rows and the YOU row, and a room clear recorded.
- A reported win paid +1,500 coins, +30 gems and a free egg once; the second paid nothing.
- The in-Roblox suite: 1,605 pass.

**Not seen:**
- Glass Cannon's one-hit death.
- A whole run won by play.
- A real teleport.
- The live store.
- A phone.
