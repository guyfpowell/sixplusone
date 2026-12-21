# Six Plus One: product plan

Status: design complete (v3.9), 21 December 2026. Ready for the build.
Rules for each edition: see `RULES.md` (signed off).
Design canvas: https://claude.ai/artifact/FuYe3yMcfry7Ljo1HztV4i

## The product

- **Name:** Six Plus One. App Store name: *Six Plus One: 2 Player Games*. Subtitle: *Pass & play board games, no ads*.
- **What it is:** seven classic two-player board games on one device, made to be played face to face. No accounts, no ads, no tracking.
- **Platforms:** one universal app for iPhone and iPad, SwiftUI, iOS 17 minimum. Ported to Kotlin later.
- **The set is fixed at seven.** New games become separate apps. A More Games screen to promote them comes in a later update, once there is another game to promote.

## The seven editions

| No. | Game | Material |
|---|---|---|
| 1 | Four in a Row | Enamel |
| 2 | Dots and Boxes | Paper |
| 3 | Mancala (Kalah) | Brass |
| 4 | Reversi | Baize |
| 5 | Nine Men's Morris | Slate |
| 6 | Draughts (Checkers on the US store) | Walnut |
| 7 | Hex | Basalt |

- Never use "Connect Four", "Connect 4" or "Othello" anywhere.
- "Reversi" is a registered trademark in Germany and is enforced on the App Store. The word is used in the app, but never in the app name, subtitle, icon, screenshots or preview video. The Reversi title art uses a mirrored S, drawn as part of the logo. Its text stays "Reversi".

## Ways to play

- **Table mode:** the device lies flat between two players. Each player's name and controls face them.
- **Pass mode:** the device is handed over. Nothing is upside down.
- **Solo:** against the computer at Easy, Medium or Hard, in all seven editions. No table mode in solo.
- **Board orientation:** any board that isn't square runs its long side along the screen's long side. Four in a Row, Mancala and Hex are rotated on iPhone. Four in a Row has a full-height base strip on the side pieces fall towards. Mancala players sit at the left and right.
- **Player names sit at the edges where the players sit.**

## Pricing

- Free to download. No ads, no tracking, aiming for the "Data Not Collected" privacy label.
- Every edition has one free game (a try). A try is used when a game finishes, two-player or solo.
- After a free game, the player can keep that edition as **their One**, free forever. The choice is final and the confirmation says so plainly, with the price.
- **Get the other six:** one-off in-app purchase, $2.99 / £2.99. Family Sharing on. Restore Purchases in Settings.
- The One choice is stored in iCloud so it survives reinstalling and carries across devices.

## Players, rivalries and records

- **Players** are names on the device, 12 characters maximum, unique (ignoring capitals). A name taken shows "Already a player".
- **A rivalry** is any pair of players, with its own record, draws included ("14–11, 3 drawn").
- **Solo** is played as "You", with records by level.
- **Records are computed from a log of finished games**, never stored as running totals. Resigning counts as a loss. Abandoned games never count.
- **Deleting a player** removes them, their rivalries, records and saved games, after a plain confirmation.
- **iCloud sync** (SwiftData with CloudKit, private database), on by default, toggle in Settings. Players with the same name arriving from two devices are the same person and merge.

## Game rules for the app

- **First move:** Settings › First move: *Take turns* or *Random*. Take turns alternates per edition per rivalry. Whoever moves first plays black.
- **Undo:** one move, available to the player who just moved until the other player moves. Solo: Easy and Medium only.
- **Saved games:** one per edition per rivalry, for editions you own (your One, or all after purchase). Free tries are not saved. Resume or New game is offered; New game discards the saved game, which never counts.
- **Before each game:** one sheet: who's playing (recent pairings first, Choose players, or You v Computer with a level), Table or Pass, Play.
- **In the game:** Menu (Resume, Rules, Save and leave, Resign) sits with the player to move. Undo sits with the player who just moved.

## Settings

Appearance: Automatic, Light, Dark. First move: Take turns, Random. Sounds. Haptics. Sync with iCloud. Purchases: Get the other six, Restore Purchases.

## Design

- **Direction: The Collection.** Seven numbered editions, each made in its own material (real CC0 texture scans). One typeface, Bodoni Moda. Black lacquer and bone pieces in every edition. Almost no interface: no icons, no cards. The main action on any screen is a button made of the pieces' materials: black lacquer with bone text in light mode, bone with dark text in dark mode. Brass belongs to Mancala, the dark-mode board edges and the icon.
- **Light and dark** for every screen. In dark mode, slate and basalt boards get a brass edge. In light mode, paper gets a crisp edge.
- **Rotation:** iPhone is portrait only. On iPad and the open iPhone Duo, a game locks to the screen's shape when it starts and never rotates mid-game, so lying flat or leaning over it can't flip the board (Apple's scene orientation lock, TN3192; don't use the deprecated UIRequiresFullScreen). The app chooses the layout from that shape using the board-orientation rule. Screens outside a game rotate freely. The iPad app supports every orientation and resizable windows. Test the lock on the Duo inner screen early.
- **Bigger screens:** iPad and the open iPhone Duo use the iPhone screens set larger. The board always lies along the screen's longest side, so in landscape Mancala and Hex run across with the players at top and bottom. On iPad the pre-game sheet is a centred panel with Cancel. The closed iPhone Duo shows the shelf only (with Players and Settings); tapping a spine shows "Open to play."; closing mid-game saves and shows "Open to keep playing." with Done back to the shelf. Designed at iPad 11 inch (820 by 1180 points) and iPhone Duo outer 466 by 678 and inner 890 by 626 points, assuming 3x scale; check the Duo sizes in Xcode's simulator.
- **Smallest screen:** iPhone SE, 375 by 667 points. Boards scale to fit the space they get (Hex cells 33 points, Mancala at 92 per cent on SE), and names and status text step down a size. On iPad the smallest window is set to the same 375 by 667 points (scene size restrictions), so no game is ever smaller than the SE.
- **Landscape home:** score and Last played on the left, the shelf filling the right, on iPad and the open iPhone Duo.
- **Game-state language:** a lifted piece is selected; hollow rings or dots mark where it can go; a bone ring marks the move just made, a mill or a winning line; a red ring marks a piece about to be taken; everything else dims when a game is won. Kings stand on a second piece.
- **Voice:** plain, with cheek only in the rivalry moments (the streak line, the winner screen).
- **Home:** the score for the current rivalry, your One as a plate pulled from the shelf (once everything is owned: the edition played last), the other editions as spines on a walnut shelf.
- **App icon:** six spines on a shelf with the brass spine tilted out. Built in Icon Composer as layers.
- **Not in version 1:** VoiceOver play, larger text sizes, the half-folded mode, the More Games screen.

## Design still to do (before the build starts)

None. The design is complete.

## Screens

Every screen is a PNG at 2x in `Six Plus One screens/` at the project root, named `NN Name - light.png` and `NN Name - dark.png`. Phone screens are drawn at 390 by 844 points; iPad at 820 by 1180; iPhone Duo outer 466 by 678 and inner 890 by 626; iPhone SE 375 by 667. Each image includes the device's bezel. Where two screens disagree on a detail, the later-numbered screen in a group and PLAN.md win. The Rules screens (17 to 23) replace the earlier Draughts rules sketch.

- 01 App icon (dark, default, tinted)
- 02 App icon (120, 40, 60)
- 03 First launch home (light, dark)
- 04 Home - One chosen (light, dark)
- 05 Home - day 746 (light, dark)
- 06 Players (light, dark)
- 07 Settings (light, dark)
- 08 Settings - all bought (light, dark)
- 09 Delete a player (light, dark)
- 10 Before a game - day 1 (light, dark)
- 11 Before a game - day 746 (light, dark)
- 12 Choose players (light, dark)
- 13 Add a player (light, dark)
- 14 Before a game - You v Computer (light, dark)
- 15 Resume a saved game (light, dark)
- 16 Free game already played (light, dark)
- 17 Rules - Four in a Row (light, dark)
- 18 Rules - Dots and Boxes (light, dark)
- 19 Rules - Mancala (light, dark)
- 20 Rules - Reversi (light, dark)
- 21 Rules - Nine Mens Morris (light, dark)
- 22 Rules - Draughts (light, dark)
- 23 Rules - Hex (light, dark)
- 24 No.1 Four in a Row (light, dark)
- 25 No.1 Four in a Row - winning line (light, dark)
- 26 No.1 Four in a Row - solo (light, dark)
- 27 No.2 Dots and Boxes (light, dark)
- 28 No.2 Dots and Boxes - box completed (light, dark)
- 29 No.3 Mancala (light, dark)
- 30 No.3 Mancala - go again (light, dark)
- 31 No.3 Mancala - capture (light, dark)
- 32 No.3 Mancala - pass mode (light, dark)
- 33 No.4 Reversi (light, dark)
- 34 No.4 Reversi - pass mode (light, dark)
- 35 No.4 Reversi - discs turned (light, dark)
- 36 No.4 Reversi - no move (light, dark)
- 37 No.5 Nine Mens Morris (light, dark)
- 38 No.5 Nine Mens Morris - mill (light, dark)
- 39 No.5 Nine Mens Morris - moving (light, dark)
- 40 No.5 Nine Mens Morris - flying (light, dark)
- 41 No.6 Draughts (light, dark)
- 42 No.6 Draughts - table mode (light, dark)
- 43 No.6 Draughts - piece selected (light, dark)
- 44 No.6 Draughts - multi-jump (light, dark)
- 45 No.6 Draughts - king (light, dark)
- 46 No.7 Hex (light, dark)
- 47 No.7 Hex - swap (light, dark)
- 48 No.7 Hex - winning chain (light, dark)
- 49 No.7 Hex - pass mode (light, dark)
- 50 Menu (light, dark)
- 51 Resign (light, dark)
- 52 Result (light, dark)
- 53 Result - drawn (light, dark)
- 54 Result - solo (light, dark)
- 55 End of a free game (light, dark)
- 56 Keep as your One (light, dark)
- 57 Get the other six (light, dark)
- 58 iPad - home (light, dark)
- 59 iPad - before a game (light, dark)
- 60 iPad - Draughts table mode (light, dark)
- 61 iPad - Mancala portrait (light, dark)
- 62 iPad - home landscape (light, dark)
- 63 iPad - Mancala landscape (light, dark)
- 64 iPhone Duo closed - shelf (light, dark)
- 65 iPhone Duo closed - open to play (light, dark)
- 66 iPhone Duo closed - open to keep playing (light, dark)
- 67 iPhone Duo open - Hex landscape (light, dark)
- 68 iPhone Duo open - Hex portrait (light, dark)
- 69 iPhone Duo open - home (light, dark)
- 70 iPhone SE - Hex (light, dark)
- 71 iPhone SE - Mancala (light, dark)

## Build

- Xcode, Xcode Cloud, git, set up the same way as MahjTally.
- **Project location:** the Xcode project lives directly in `~/Documents/ios-projects/sixplusone/`, laid out like MahjTally: `SixPlusOne.xcodeproj`, the app folder, the tests folder, and the engine package as one more folder at the same level, alongside `docs/` and `Six Plus One screens/`. Don't create a further `sixplusone/` or `SixPlusOne/` folder above the `.xcodeproj`.
- **Repository:** https://github.com/guyfpowell/sixplusone
- Full test coverage from the start.
- **Engine sources:** read and understand the well-known public engines for each game (move generation, search, evaluation, tuning), then write our own Swift code that behaves the same way: the same rules, legal moves and playing strength, not the same code. Never copy or translate an engine's code, whatever its licence. rapid-draughts (MIT, TypeScript) is the benchmark for Draughts strength and speed.
- **Engine:** a pure Swift package with no UI: one protocol for every game (state, legal moves, apply a move, result), generic alpha-beta search (six editions) and Monte Carlo tree search (Hex), all written from the rules and standard algorithms. No GPL code. This is the part ported to Kotlin.

**Order:**

- **Step 0, foundations:** engine contract and search, the shared game screen (names, turn, table and pass, controls, result), players, rivalries and the game log, iCloud sync, entitlements, theme, plain edition selector.
- **Steps 1–7, one edition at a time,** each built, tested and made great before the next: Four in a Row, Dots and Boxes, Mancala, Reversi, Nine Men's Morris, Draughts, Hex. Review the shared game screen after the second.
- **Step 8, the wrapper:** home, first launch, free tries and choosing your One, purchase, Players, Settings, Rules.
- **Step 9, release:** playtesting on iPhone and iPad, TestFlight, listing and screenshots. App Review Notes include a demo screen recording and answers to Apple's Guideline 2.1 questions.
