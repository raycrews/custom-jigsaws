# Custom Jigsaws

Make a jigsaw from a favorite photo and put it together anywhere on the table. Start with the six-piece Alpine Lake puzzle or choose a JPEG, PNG or WebP. Drop a picture into the window to change it. Set each dimension from 1 to 30 for a total of 2 to 900 pieces.

![Custom Jigsaws with the six-piece Alpine Lake preview](docs/setup.png)

## Play

1. Pick your picture, adjust the rows and columns, and select **Start puzzle**. A new game replaces the current save. **Back to puzzle** keeps it.
2. **Randomly rotate pieces** starts checked. Uncheck it to start with all pieces upright. The game remembers your choice when you select **Start puzzle**, even after a restart. Either way, you can right-click a piece or hover and press **R** to turn it. Drag neighbors together when they face the same way. Pick up either piece to move or rotate a joined group. The final join shows the picture upright and stops the clock.
3. Quit normally whenever you like. The next launch restores your table automatically, even if you move the source file.

| Action | Control |
| --- | --- |
| Move a piece or group | Left drag |
| Rotate clockwise | Right-click a piece, or press R while hovering or dragging |
| Rotate counterclockwise | Hold Shift while rotating |
| Pan the table | Drag a blank area or use the middle mouse button |
| Zoom around the pointer | Scroll or pinch |
| Zoom around the center | + or − |
| Bring all pieces into view | F |
| Toggle the reference picture | V |
| Pause or resume | P |
| Start another puzzle | N |
| Dismiss a panel or pause | Esc |

![Six face-up pieces in different orientations](docs/rotation.png)

## Desktop builds

Choose your platform on the [GitHub Releases page](https://github.com/raycrews/custom-jigsaws/releases/latest).

* **Windows x64** — Download **CustomJigsaws.exe** and double-click it. All game data is inside the EXE. The executable is unsigned.
* **macOS, Apple silicon and Intel** — Extract `CustomJigsaws-macos-universal.zip` and open `Custom Jigsaws.app`. The app is ad-hoc signed for testing. It has no Apple notarization. See [Godot's macOS export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html) for distribution signing.
* **Linux x86-64** — Open the Flatpak in a software manager or use the commands below with Flatpak and Flathub configured. The game uses the Freedesktop 25.08 runtime and the desktop file picker. Its only direct access to personal files is read-only access to Pictures.

```sh
flatpak install --user ./CustomJigsaws-linux-x86_64.flatpak
flatpak run io.github.raycrews.CustomPuzzles
```

The game appears as **Custom Jigsaws** in your applications menu. The launch command uses the original Flatpak ID, `io.github.raycrews.CustomPuzzles`, so existing installations can update in place and keep their saved puzzles.

## Local saves

The game works offline. One active puzzle includes a PNG copy of the photo, the cut parameters, group membership, rotations and positions, stacking order, zoom, center, and active play time. Images larger than 4,096 pixels on their longest side are reduced proportionally. The original file stays untouched.

The timer runs while the table is active. It stops for help, setup, pause, minimization, focus loss and completion. The game saves at the start, on every drop, on pause or focus loss, every 15 seconds during play and on normal exit. A checksum protects each checkpoint and the previous checkpoint provides recovery. Two alternating photo slots can retain the preceding picture. To clear all local puzzles and picture copies, close the game and remove its `table` folder.

New installations use the folders below. If you played Custom Puzzles before the rename, the game continues to use the existing `Custom Puzzles/table` folder. The macOS and Flatpak identifiers stay the same so installed versions can update in place.

| Platform | Save folder |
| --- | --- |
| Windows | `%APPDATA%\Godot\app_userdata\Custom Jigsaws\table` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Custom Jigsaws/table` |
| Linux Flatpak | `~/.var/app/io.github.raycrews.CustomPuzzles/data/godot/app_userdata/Custom Jigsaws/table` |

## Develop and test

Open `project.godot` with [Godot 4.6.3 Standard](https://godotengine.org/download/archive/4.6.3-stable/) and press F5. The game uses GDScript and the compatibility renderer. Run the tests from the repository root with Godot on the PATH.

```sh
godot --headless --import
godot --headless --script res://tests/run.gd
```

Tests use an isolated temporary save. They exercise rotation, saved orientations, legacy upright saves, mouse input, snap tolerance, mismatched neighbors, group movement, scene close and reopen after a photo move, active time, completion, recovery, panoramic and portrait layouts, and a 900-piece puzzle.

To reproduce the exports on macOS or Linux, install the matching Godot export templates and `zip`. Set `GODOT` to the absolute path to the editor executable if needed.

```sh
bash packaging/export.sh
# On Linux with the flatpak CLI, package the exported Linux game.
bash packaging/flatpak.sh
```

The scripts put intermediate files in `build/` and downloads in `dist/`. The Windows export embeds the PCK and license notices in `dist/CustomJigsaws.exe`. The [workflow](.github/workflows/desktop.yml) verifies download hashes and exercises the desktop exports. For an interactive check, join the two top corners to the top middle piece, move the group, pause, minimize and quit. Move the source picture, open the game, and check that all three pieces still move as one and the clock resumes from the prior session.

## Credits

Game code is [MIT licensed](LICENSE). [Alpine Lake](docs/ARTWORK.md) is an original generated illustration. DM Sans and Fraunces ship with their SIL Open Font Licenses in `assets/fonts/`. Godot's [license](assets/licenses/Godot-LICENSE.txt) and [third-party notices](assets/licenses/Godot-COPYRIGHT.txt) are in `assets/licenses/`.
