# The Robux store

What the game sells for Robux (owner, 2026-11-13: "Yes, build them"). Prices are starting numbers, to tune after launch. The numbers live in `src/shared/Config/RobuxStore.luau`; the rules in `src/shared/Util/StoreRules.luau` (pinned by `tests/RobuxStore.spec.luau`).

**Never sold:** boss items, Starfall, boss badges, and Mythics anywhere but a class bundle (owner, 2026-12-06: "there should be a mythic weapon bundle for each class"; until then no Mythic was sold at all). No energy and no timers.

## The FREE CHEST (2026-12-07)

Owner: "make sure that i have a free chest that gives double luck for the next 10 eggs and chests and 5000 coins and 100 gems for liking, favoriting, and joining the community". It costs nothing and is on the STORE because that is where a player looks for what they can get: the first banner on the strip, until it is opened. Once a player.

**It is switched off until the community exists.** `Config/FreeChest.communityId` is 0, and while it is 0 the chest is not in the game at all (no banner, and both remotes do nothing). The owner's account owns no Roblox community yet (checked 2026-12-07). To switch it on: create the community on Roblox, keep it open for anyone to join (one that asks for approval leaves a player waiting, with the chest shut), and put its id (the number in its page's address) in `communityId`.

**What Roblox lets a game know**, which decides how each step works:

| Step | On the chest | Checked? |
|---|---|---|
| Like the game | Words only: LIKE THE GAME | **No.** Roblox shows no game who liked it, and has no prompt for it. The chest asks and cannot tell |
| Favorite | A button that opens Roblox's favourite prompt; green FAVORITED when accepted | The client says the prompt was accepted (`Remotes.FreeChestFavourite`). The server cannot see a favourite, so a cheat could say so untruthfully, for this one chest |
| Join the community | A button that opens Roblox's join prompt; green JOINED when in | **Yes, by the server**, when OPEN is pressed (`GroupService:GetGroupsAsync`, a fresh question each time; `Player:IsInGroupAsync` keeps its first answer for the whole visit and would miss a join made from the chest) |

OPEN goes to the server, which answers with what came or with why not (FAVORITE THE GAME FIRST, JOIN THE COMMUNITY FIRST, TRY AGAIN IN A MOMENT). The chest is marked opened before anything is given.

**What it gives** (`Config/FreeChest`): 5,000 coins, 100 gems, and 10 lucky opens.

**Lucky opens** (`Util/LuckRules`, `Data/Luck`, the save's `luckOpens`). While a player has some, each egg hatched or chest opened by chance, bought or free, is rolled at double luck and uses one:

- An egg: the Legendary and Mythic chances are doubled, on top of any boost running (a 2x weekend makes it 3x), and the other rarities give up the difference.
- A chest: the same doubling of its Legendary and Mythic shares. Chests have no other luck, so this is the only time the Mythic's 1% is not 1%.
- One that is not left to chance uses none: the hundredth's sure Mythic, a prize's guaranteed rarity.

The odds on the Hatchery, the Blacksmith's chests and the ODDS panels are the next open's, so they show the doubled chances while any are left, with "2x LUCK: 7 LEFT" at the card's head.

Roblox's Community Standards (read 2026-12-07) say nothing against a reward for a like, a favourite or a join. If that changes, or Roblox objects, set `communityId` to 0 and the chest is gone.

## Deals and class bundles (2026-12-06)

Owner: "come up with cheap robux bundles", "they need to scale with the farthest arena reached", "Yes, build them", "a mythic weapon bundle for each class as well that it a starter bundle for 99 robux", "a 1 time purchase", "make the bundles look special". The rules are `src/shared/Util/BundleRules.luau` (pinned by `tests/BundleRules.spec.luau`).

**What scales.** Gems never do. Eggs and crates are the buyer's best egg and the best crate for the class they play, the same two a free prize gives (`Util/PrizeRules`, by the launch's gates whichever way the launch switch is). Coins are counted in that best egg's price, so a bundle buys as many eggs in every area.

| Deal | R$ | Gives | Limit |
|---|---|---|---|
| Daily Deal | 19 | 40 gems, coins for 2 eggs | once a UTC day |
| Coin Sack | 25 | coins for 3 eggs | none |
| Egg Pack | 29 | 4 of the best egg, hatched on the spot | none |
| Crate Pack | 29 | 4 of the best crate, opened on the spot | none |
| Hunter's Bundle | 39 | 60 gems, 2 eggs, 2 crates, coins for 1 egg | none |

| Furthest area | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Coins for 1 egg | 500 | 1,000 | 2,000 | 4,000 | 10,000 | 20,000 |
| Coins for 3 eggs | 1,500 | 3,000 | 6,000 | 12,000 | 30,000 | 60,000 |

- Every deal costs less than the cheapest gem pack (49), and the ones sold without limit give fewer gems a Robux than it does. The Egg Pack beats the Coin Sack for eggs; the Coin Sack can buy anything.
- Eggs and crates are random, so the Egg Pack, the Crate Pack and the Hunter's Bundle are `paidRandom`: never offered to a player PolicyService restricts, and the DEALS banner's EGG ODDS and CRATE ODDS show what that egg and that crate can give before one is bought (`UI/EggOdds.open`, `.openCrate`).
- An egg or crate that cannot be given (no crate has weapons for the class) is paid as 25 gems, as a goal's is.

**Class bundles**: Ranger, Arcanist, Warden and Assassin Bundle, 99 Robux each, **bought once a player** (`purchases.once`, save v36). Each gives that class's Mythic from the furthest area's crate the buyer has reached (`BundleRules.mythic`), 150 gems and coins for 3 eggs. The Mythic is fixed, not rolled, so they are not paid random items. One already held is one more copy to merge. A bought bundle leaves the shelf.

**On the screen**: DEALS is a red banner of cards (picture over turning rays, what it gives this player, a shine sweeping across); CLASS BUNDLES is a dark banner ringed in the Mythic rainbow, each card with the Mythic's 2D art in its rainbow tile, sparkling. The banners scroll inside the panel now.

**On Roblox since 2026-12-06** (owner: "Use the dashboard"; created on the Creator Dashboard, on sale, managed pricing off, names, prices and descriptions as in `Config/RobuxStore`): Daily Deal 3740892206, Coin Sack 3740892540, Egg Pack 3740892813, Crate Pack 3740892891, Hunter's Bundle 3740892959, Ranger Bundle 3740893289, Arcanist Bundle 3740893353, Warden Bundle 3740893411, Assassin Bundle 3740893475. **They have no dashboard icons yet**, so Roblox's purchase prompt shows its blank picture. Not bought with real Robux by anyone yet.

## On the Creator Dashboard

**Created 2026-11-14** (the Server Luck 2026-11-19) in "Archer Legends [TEST]" (universe 10772468005), all on sale, **managed pricing off** so these prices hold (turn it on per item to let Roblox tune them). Every icon is a 512 x 512 PNG in `assets/ui/robux/dashboard/`, centred with room for Roblox's circle crop. The ids are in `Config/RobuxStore`. A new item: create it there, then put its id in the config.

If the game is ever published to another universe, these twenty must be made there too and the ids changed: an id belongs to one universe.

### Developer products (Monetization → Developer Products → Create)

| Name | Id | Price (R$) | Description | Icon |
|---|---|---|---|---|
| Handful of Gems | 3731091948 | 49 | 120 gems. | `Gems.png` |
| Pouch of Gems | 3731092230 | 99 | 325 gems. | `Gems.png` |
| Bag of Gems | 3731092299 | 199 | 750 gems. | `Gems.png` |
| Chest of Gems | 3731092363 | 499 | 2,300 gems. | `Gems.png` |
| Vault of Gems | 3731092429 | 999 | 5,500 gems. | `Gems.png` |
| Starter Pack | 3731092480 | 99 | 500 gems, 3 Mossy Eggs and 2,000 coins. Once per player. Its eggs are paid random items: `paidRandom`, never offered to a player PolicyService restricts, and ODDS on its tile and offer shows the Mossy Egg's pets and chances (`UI/EggOdds`, 2026-11-19). | `StarterPack.png` |
| Revive | 3731092534 | 15 | Back into the room you fell in, with your build. Once per run. | `Revive.png` |
| Server Luck | 3733414190 | 49 | 2x egg luck for everyone in the server for 15 minutes. Buy again to add time. | `ServerLuck.png` |
| Season Pass | 3733524465 | 299 | This season's premium track: gems, coins, its trail and its title. This season only. | `SeasonPass.png` (the Wish Ribbon's picture) |

### Game passes (Monetization → Passes → Create a Pass, then put it on sale)

| Name | Id | Price (R$) | Description | Icon |
|---|---|---|---|---|
| 2x Coins | 2089910820 | 199 | Double the coins from every kill and every clear. | `DoubleCoins.png` |
| Extra Pet Slot | 2089742794 | 249 | A third pet slot: take three pets into every run. | `PetSlot.png` |
| VIP | 2089826773 | 399 | A gold name tag, 10% more coins and 25 gems every day. | `VIP.png` |

The Season Pass (owner, 2026-11-18: 299 Robux) was created on 2026-11-19 at the owner's word, on sale, managed pricing off. How it works: `docs/SEASON.md`.

## How it works

- **Server grants, exactly once.** `MarketplaceService.ProcessReceipt` is `Server/Data/Purchases.processReceipt`. A receipt's `PurchaseId` is looked up in the save (`SaveSchema` v15 `purchases.receipts`, the newest 100 kept); a new one is granted and written down in the same change, then saved at once. Only a save that landed answers `PurchaseGranted`; anything else answers `NotProcessedYet` and Roblox asks again, when only the save is retried.
- **Prompts are the server's.** The client sends `Remotes.StoreBuy(key, where)`; the server checks the product can be sold to this player (`StoreRules.canPrompt`) and opens Roblox's prompt.
- **Passes** (`Server/Data/Passes`): `UserOwnsGamePassAsync` on join, `PromptGamePassPurchaseFinished` on a purchase here. Never saved: Roblox is the record. The `Pass<Key>` Player attributes only tell the screens.
- **2x Coins and VIP** scale a run's kill and clear coins (`RunSession.payEarned`): the bonuses add, 2x Coins and VIP together make 2.1x, and the part under a whole coin is carried to the next payment. The tutorial's top-up to the first egg is not scaled.
- **The STORE screen** (2026-12-06, owner: "it should look like the shop from the game"): one panel of wide banners, all on show at once (`Util/StoreLayout`): STARTER PACK until it is bought, GEMS with a column a pack, PASSES with a column a pass. It opens from the + by the gems and, on a phone, from SHOP in the bottom bar.
- **Extra Pet Slot**: PET 3 on the Gear sheet. Without the pass it shows a lock and opens the STORE on PASSES. The server fills the `Pet3` attribute only for the pass's owner (`Hatchery.apply`), and `Wallet.equipPet` refuses slot 3 without it.
- **VIP**: a gold name tag ("VIP" before the name, `UI/NameTags`), +10% coins, and 25 gems a day, paid on join, on buying the pass and every five minutes for a day that turns over mid-session (`purchases.vipDay`).
- **Starter pack**: offered once, as the player leaves a Victory for the lobby with two levels won (`RobuxStore.starterAfterWins`; never over NEXT LEVEL, since 2026-11-14) (`RunSummary.starter`, `UI/RobuxOffer`); always on the STORE's GEMS tab until bought. Its eggs hatch on the spot and show as a prize.
- **Revive, Robux only** (owner: "the revive should only be robux not diamonds and it should be 15"): offered over DEFEAT once a run (not in the tutorial, and not for sale in a run's first three rooms, `RobuxStore.reviveFromRoom`, since 2026-11-14). The room, wave or floor the player fell in starts over with their level and cards kept, full health behind the revive's shield. While its prompt is open, TRY AGAIN waits up to 30 s. A revive bought when the run has already moved on is kept in the save (`purchases.reviveCredits`) and DEFEAT offers it free next time.
- **Revive in co-op**: it stands up only the buyer. Everyone else sits that room out, as a teammate who bled out does, and is back for the next room (`RunSession.sitOut`, `returnTheDowned`).
- **Server Luck** (owner, 2026-11-18; [LIVE-EVENTS.md](LIVE-EVENTS.md)): 15 minutes of 2x egg luck for the whole server, more time for each one bought, thanked on every player's lobby banner. Sold from the Hatchery's odds card, never the STORE's shelves. It touches random rewards (`paidRandom`), so a player PolicyService restricts paid random items for, or whose answer is not in, is never offered it and the server refuses it (`Data/Policy`, `StoreRules.offered`).
- **Analytics**: every grant is a custom "Purchase" event (value: Robux; fields: key, Product or Pass, where it was offered). A revive reopens the run's progression record so its real end is still logged.

## Testing in Studio

- **Test purchases**: Studio's prompts are test purchases (no Robux charged) and `ProcessReceipt` runs for real. Without DataStore access in Studio the grant lives in memory only. Seen 2026-11-14: Handful of Gems, Revive (from DEFEAT, back into the room) and Starter Pack. **The owner's account owns every pass as its creator**, so the STORE shows them OWNED for that account and a pass cannot be test-bought with it; use `Remotes.DebugPass` or a second account.
- **Without ids**: from a client probe, `Remotes.DebugReceipt:FireServer(key, id)` sends a made-up receipt (send the same id twice: granted once), and `Remotes.DebugPass:FireServer(key, true/false)` gives or takes a pass. Both are Studio only (`Inbound.debug`).
