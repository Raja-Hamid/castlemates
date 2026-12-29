# Castlemates

Chess for two people sharing one phone. Make your move, watch the board turn, and hand it over.

There is no account, no internet connection and no computer opponent.

<p align="center">
  <img src="docs/screenshots/play.webp" width="300" alt="The camera rises from the main menu to the board. White and Black take turns; each time, the board turns round and day changes to night.">
</p>

## What it does

- **Day and night.** The board stands in a landscape of hills, with a castle for each player. White plays by day and Black by night, so a glance tells you whose turn it is.
- **Every rule.** Castling, en passant, promotion, check, checkmate and stalemate, plus draws by threefold repetition, the 50-move rule and too few pieces to win.
- **Help when you want it.** Tap a piece to see where it can go. The last move stays marked, and you can take moves back.
- **Your game waits for you.** Close the app halfway and continue later.
- **3D or flat.** Prefer the classic symbols? Switch to the flat board. You can also stop the board from turning, or turn the sounds off.
- **Accessible.** Squares and pieces are labelled for screen readers, and the app follows the phone's reduced-motion setting.

## Screenshots

| Main menu | White plays by day | Black plays by night |
| :---: | :---: | :---: |
| <img src="docs/screenshots/menu_day.webp" width="240" alt="Main menu by day: the board among orange hills, with Play and Settings"> | <img src="docs/screenshots/game_day.webp" width="240" alt="White to move, with dots showing where the chosen bishop can go"> | <img src="docs/screenshots/game_night.webp" width="240" alt="Black to move at night, seen from Black's side"> |

| Continue a game | Checkmate | Flat board |
| :---: | :---: | :---: |
| <img src="docs/screenshots/menu_night.webp" width="240" alt="Main menu at night, with Continue, New game and Settings"> | <img src="docs/screenshots/mate.webp" width="240" alt="White wins: the black king has fallen over"> | <img src="docs/screenshots/flat.webp" width="240" alt="The same game on the flat board, with classic chess symbols"> |

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install). The app is developed with version 3.50.4.

```sh
git clone https://github.com/Raja-Hamid/castlemates.git
cd castlemates
flutter pub get
flutter run
```

The first build takes several minutes and prints nothing while it prepares the 3D engine.

Castlemates is made for iPhone and Android. The folders for web, macOS, Windows and Linux are there, but those versions have not been tested.

## How it is built

| Folder | What is in it |
| --- | --- |
| `lib/game/` | The rules of chess, in plain Dart without Flutter |
| `lib/scene/` | The 3D board, pieces, landscape and camera, drawn with [flutter_scene](https://pub.dev/packages/flutter_scene) |
| `lib/ui/` | The screen, menus, flat board and texts |
| `lib/sound/`, `lib/storage/` | Sounds, saved games and settings |
| `tool/` | Python scripts that make the 3D pieces and the sounds |

Check your changes with:

```sh
flutter analyze
flutter test
```

The tests compare the number of possible moves with published figures, and play whole games by tapping the real app. They use the flat board, because Flutter's tests cannot draw the 3D one.

## Credits

The typeface is [Gabarito](https://fonts.google.com/specimen/Gabarito), used under the [SIL Open Font License](assets/fonts/OFL.txt).
