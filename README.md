# Blob Heist 🫧

Buy blobs from the conveyor, earn cash from them in your base, steal other players' blobs, and bonk thieves with your bat.

## How to play
- **Buy:** walk up to a blob on the conveyor and hold **E**. It goes onto a pad in your base.
- **Earn:** every blob on your pads earns cash every second. Your base sign shows your income to everyone.
- **Steal:** walk into someone else's base and hold **E** on a blob. You'll be slow, glow red, and an arrow points you home. Make it back to your base and the blob is yours!
- **Defend:** **bonk** thieves with your **Bat** (press 1, then click) and they drop the blob. Touching a thief also catches them. When you're being robbed, your screen flashes red and an alarm goes off.
- **Lock:** press the red button in your base to put up a shield for 45 seconds. It needs 90 seconds to recharge, and the shield throws intruders out.
- **Sell:** hold **E** on your own blob to sell it for half price.
- **Unlock pads:** you start with 4 pads. Hold **E** on the glowing **UNLOCK** pad to buy more (up to 10).

## Features
| Feature | What it does |
| --- | --- |
| **11 blobs, 6 rarities** | From Common to Mythic. Rare ones glow, have halos and sparkle. Legendary and Mythic spawns are announced to everyone. |
| **Mutations** | Gold (x2), Diamond (x3) and Rainbow (x5) versions of every blob. Rainbow blobs cycle through colors. |
| **Bat** | Everyone gets one. Bonks send people flying, and thieves drop what they're carrying. |
| **Events** | Every 5 minutes: Luck Surge, Golden Hour (more mutations), Cash Frenzy (2x cash) or Blob Rush (a super fast conveyor). |
| **Rebirth** | Reset cash and blobs for +50% income forever. Pads, Index and passes stay. |
| **Index** | A collection book with 44 entries (11 blobs x 4 variants). Each one you discover gives you +1% income. |
| **Daily rewards** | A login streak from day 1 to 7 that gets bigger every day. |
| **Free gifts** | A free cash gift every 8 minutes of playing. |
| **Offline earnings** | Blobs earn 25% while you're away, for up to 3 hours. |
| **Friend boost** | +10% income for each friend in your server, up to +50%. |
| **Codes** | `RELEASE`, `BLOBS` and `HEIST`. Add more in `Config.Codes`. |
| **Tutorial** | New players get a 3-step guide with an arrow pointing where to go. |
| **Shop** | Gamepasses (2x Cash, VIP, Fast Thief, Super Bat) and products (cash packs, instant lock, server luck). |

## Setup (one time)
1. ✅ Done: Rokit, Rojo 7.7.1 (pinned in `rokit.toml`) and the Rojo Studio plugin are installed. On a new PC, run `rokit install` and then `rojo plugin install`.
2. Build the game file with `rojo build -o BlobHeist.rbxl` and open it in Studio. It already contains everything, and the whole map is built by code.
3. **Before publishing:** turn on **Game Settings → Security → Enable Studio Access to API Services** (needed for saving), and set **Max Players to 8** (there are 8 bases).

## Every time you work on it
1. Run this in a terminal in this folder:
   ```
   rojo serve
   ```
2. In Studio, open the **Plugins** tab and click **Rojo → Connect**. Code changes now show up live.
3. Press **Play** (F5). To test stealing and bonking, use **Test → Clients and Servers → 2 players**.

## Making money 💰
1. Publish the game, then create the gamepasses and developer products on the Creator Dashboard.
2. Paste their IDs into `Config.GamePasses` and `Config.Products` in `src/shared/Config.luau`.
3. Items with `id = 0` show **SOON** in the shop. Once an ID is set they become buyable.

## Files
| File | What it does |
| --- | --- |
| `src/shared/Config.luau` | **All the numbers**: blobs, prices, mutations, events, rewards, codes, shop IDs and sounds |
| `src/shared/BlobModel.luau` | Builds how blobs look (body, eyes, halo, mutation effects, name tag) |
| `src/server/init.server.luau` | Starts everything and handles players joining and leaving |
| `src/server/Map.luau` | World, lighting, decorations and the 8 bases |
| `src/server/BaseService.luau` | Pads, unlocks, income, selling and locking |
| `src/server/ConveyorService.luau` | Random blob spawns, mutations and buying |
| `src/server/StealService.luau` | Stealing, carrying, alarms and getting caught |
| `src/server/BatService.luau` | The bat: swinging, knockback and bonks |
| `src/server/EventService.luau` | Timed server events |
| `src/server/ProgressService.luau` | Multipliers, rebirth, Index, friend boost, tutorial and head tags |
| `src/server/RewardService.luau` | Daily streaks, gifts, offline earnings and codes |
| `src/server/DataService.luau` | Saving and loading |
| `src/server/MonetizationService.luau` | Gamepasses and developer products |
| `src/client/*` | HUD, menus, sounds, world effects and prompt filtering |

## Self-test (for checking changes)
`selftest.project.json` builds a test copy of the game that adds `tests/SelfTest.server.luau`, which runs 78 checks (buying, unlocking, income, selling, stealing, locking, events, codes, gifts and rebirth) and prints PASS/FAIL to the Output window. It also adds `tests/TestCamera.client.luau`, which flies the camera around for screenshots. The real game (`default.project.json`) never includes the `tests` folder.
```
rojo build selftest.project.json -o SelfTest.rbxl
```
Open `SelfTest.rbxl` in Studio, press Play and watch the Output window for `[SelfTest] DONE passed=78 failed=0`.

## Ideas for next
A global leaderboard, more blobs and worlds, trading, a base skin shop, music, seasonal events and a pet-follow system.
