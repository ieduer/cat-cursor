# Cat Cursor on this Mac

This is the operating guide for the local macOS branch of ieduer/cat-cursor.
The repository's [README](README.md) documents installation, controls, builds and settings.
The macOS 1.4.1 arm64 ZIP and SHA256SUMS.txt are distributed through ieduer/cat-cursor Releases.
Use the matching source tag and verify the checksum before installation.
Version v1.4.0 is the preceding arm64 recovery package. Keep application data in place.

## 2026-12-26 · Mouse presses and houses

Both AppKit monitors and the display link use the same button counters. A down event
renders at contact before the next scheduled frame. The display link still polls
if an event is unavailable. The extra listener observes mouse downs only while
the overlay runs and adds no new key monitoring or login configuration.

The nine styles in Sources/House.swift follow the names and visual motifs of
ieduer/bdfz-beasts 4017186. Geometry, articulation, shadows and lighting are
rendered locally. There is no network or asset dependency on the game.
To reproduce docs/houses.png, use the benchmark compile command below with
Tests/HouseViews/main.swift as the driver and run it with an output PNG path.
For the motion reel, substitute Tests/HouseMotion/main.swift, specify a new
output directory and encode f%04d.png at 30 fps. The footage shows the live
spring model in motion. Run --logictest in an isolated settings directory
to check all 144 guardian and action pairs. Export site rigs from the same
commit using the blog repository's scripts/midnight/render.zsh.
To publish, compare origin/main and the exact planned source, run the checks,
package the signed app with ditto, verify a fresh extraction and SHA-256,
push the exact commit, then create its release and read back both assets.
Check the downloaded archive against the local candidate.

## Build and check

Start from a clean checkout. Verify the remote, commit and intended local changes.
Use the Command Line Tools on macOS 14 or newer with Metal and a logged-in desktop.
Use a new absolute path under a private working directory for the local build.
Allow Metal to render the icons in a desktop session. A shell without a GPU
cannot complete the build. Universal builds recreate the project's build folder.

```zsh
# Set WORK to an empty private directory outside the checkout.
: "${WORK:?Set WORK before building}"
./build.sh --local "$WORK/native"
app="$WORK/native/Cat Cursor.app"
mkdir -m 700 "$WORK/settings" "$WORK/frames"
codesign --verify --deep --strict "$app"
CATCURSOR_DIR="$WORK/settings" "$app/Contents/MacOS/CatCursor" --logictest
CATCURSOR_DIR="$WORK/settings" "$app/Contents/MacOS/CatCursor" --selftest "$WORK/frames"
```

Confirm the bundle identifier is local.catcursor, verify the ad hoc signature with
codesign --verify --deep --strict, and compare the executable digest after copying.

The test preference domain is local.catcursor.test. Do not run tests concurrently.
The ten-second scripted overlay should exit and leave the real pointer alone.
Test normal startup, toggling, and quit separately. After verification, remove only
the generated working files. Retain any test data that predates this run.

To reproduce the CPU benchmark, use the same test driver for each source revision.
Run from that revision's root with the local branch's Tests directory as TESTS.

```zsh
swiftc -O -wmo -target "$(uname -m)-apple-macos14.0" -o "$WORK/bench" \
  Sources/{CatView,Effects,Follower,House,Model,Overlay,Pose,Powers,Renderer,Rig,Sounds,Still,Style}.swift \
  "$TESTS/FrameCost/main.swift"
"$WORK/bench"
```

## Use and recovery

Install in ~/Applications/Cat Cursor.app after checking for an existing instance and
installation. Keep any previous version separately before a manual replacement.
Use --background to start with just the menu bar icon. Control-Option-Command-C
toggles the overlay. Customize opens the window. Quit Cat Cursor restores the pointer.
Leave login registration to the user. Background arrow replacement uses private
WindowServer functions and may be unavailable on a future macOS version.

Keep ~/Library/Application Support/Cat Cursor/ and the local.catcursor preferences
when replacing or removing the app. Preserve styles.json and imported images.
When a saved file cannot load, closing the window leaves it intact. A subsequent
edit must first create a styles-unreadable-*.json backup. Quit the app before
restoring a known good file and keep both versions until verified.
For a first install, quit and move only the installed bundle to the Trash to revert.
To reproduce the original app use commit adaa24d51a9ce0a318a520942b54273c964d67bd
in an isolated checkout. Keep published tags and prior recovery packages intact.
