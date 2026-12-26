# Cat Cursor on this Mac

This is the operating guide for the local macOS branch of ieduer/cat-cursor.
The repository's [README](README.md) documents installation, controls, builds and settings.
The macOS 1.4.3 arm64 ZIP, House-Motion.mp4 and SHA256SUMS.txt are distributed through ieduer/cat-cursor Releases.
Use the matching source tag and verify the checksum before installation.
Version v1.4.2 is the preceding arm64 recovery package. Keep application data in place.

## 2026-12-26 · Mouse presses and houses

Both AppKit monitors and the display link use the same button counters. A down event
renders at contact before the next scheduled frame. The display link still polls
if an event is unavailable. The extra listener observes mouse downs only while
the overlay runs and adds no new key monitoring or login configuration.

Version 1.4.3 (11) uses the original transparent artwork from ieduer/bdfz-beasts
4017186. The checked-in Beasts directory is the runtime asset authority. The app
runs offline. Scripts/house-atlas.py reads the original public/cels and motion
files using local Chrome and Playwright. Run it with the absolute public path
and a fresh output directory. In an isolated checkout use that output as Beasts
and run Scripts/house-volume.py to compute each 768 × 768 depth atlas.
Run Scripts/house-flow.py with NumPy and OpenCV to compute the paired motion
vectors (480 × 480 RGBA byte fields). Each sequence wraps independently.
Compare the 144 paintings and depth coverage per house before accepting changes.
WebP compression can vary by Chrome version. Never rebuild in the release step.

Painted.swift maps the 16 actions to the six painted sequences, with measured
contacts at slots 11, 85 and 38. PaintedRenderer.swift deforms the two sides
of a 64 × 64 grid with a depth buffer, a moving light response and premultiplied
alpha. SurfaceMotion steers each relief through a near-side arc with a damped
angular response, delayed tail and a 180 ms bridge between sequences. Only
a planted strike bypasses easing. The web exporter sets exportLocalTracks
so the browser can integrate its own pointer history. The unpainted
back, hidden surfaces and any unrecorded poses are not reconstructed. The
bones button shows the main control guides. No login changes are required.
The Cat Cursor web exporter must copy the same paint, depth and flow files.

To reproduce docs/houses.png, use the benchmark compile command below with
Tests/HouseViews/main.swift as the driver and run it with an output PNG path.
For the motion reel, substitute Tests/HouseMotion/main.swift, specify a new
output directory, set CATCURSOR_REEL=1 for that offline executable to keep all nine textures resident, and encode f%04d.png at 60 fps. The footage shows the live
spring model in motion. Run --logictest in an isolated settings directory
to check all 144 guardian and action pairs. Export site rigs from the same
commit using the blog repository's scripts/midnight/render.zsh.
To publish, compare origin/main and the exact planned source, run the checks,
package the signed app with ditto, verify a fresh extraction and SHA-256,
push the exact commit, then create its release and read back all three assets.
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
  Sources/{CatView,Effects,Follower,House,Model,Overlay,Painted,PaintedRenderer,Pose,Powers,Renderer,Rig,Sounds,Still,Style}.swift \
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
