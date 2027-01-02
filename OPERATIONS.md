# Cat Cursor on this Mac

This is the operating guide for the local macOS branch of ieduer/cat-cursor.
The repository's [README](README.md) documents installation, controls, builds and settings.
Mac 1.5.4 is the current tested source/local build; the 1.5.3 RC1 archive remains the published unnotarized preview. The 1.4.7 release and earlier
versions are recovery packages, not notarized alternatives. Use the matching
source revision and verify the checksum before installation. Keep user data in place.
See [installation and trust status](docs/macos-install.md) and the notarization gate below.

## 2026-12-26 10:16 UTC · Guardian movement

In 1.4.7 the dot and the effect register the actual press immediately.
The guardian keeps its path and velocity. Its claws, head or wings respond
locally without forcing the animal onto the target. Midnight still lands a paw
on the precise point. Front, midsection and tail respond in sequence through
damped springs. The orca stock extends continuously from the saddle to the
shared fluke notch. The dragon uncoils into low flight. Resample its 97-point
curve at 48 equal arc-length positions. The wave reaches the tail half a
cycle after the head. Tail extension also follows its own speed response. Inspect an entire turn and repeated taps with each button.
The web exporter must retain these material masks and response channels.

Version 1.4.6 uses separate damped acceleration and follow-through for
shoulders, tails and wings. A continuous angular target replaces the shoulder
switch during a turn. Front-facing heads use the cheek and snout regions of
the same original painting. All six source rectangles are preserved.
The orca uses five live mounts from four of them. Its two flippers move
independently. Keep water and the blue streamer off the swimming animal.
Only a short tap splash belongs to Effects. The blog exporter renders its
own clean orca fallback and no longer uses the original water-filled atlas.
Test both WebGL2 and Canvas after exporting the v3 tracks.

## Pointer recovery

In 1.4.5 (14) any mouse movement wakes a typing fade, including half a
point. Only the standard arrow is eligible for replacement. Other shapes
remain under macOS control. A screen display link keeps sampling while the
cat view is hidden. The first qualifying display frame primes the handoff.
A missing drawable, a marker outside the current Space, typing, suspension
or a stalled display link releases the app's hide. The timer only runs while
the overlay is on. Screen and session changes restart the display link.

For a live check, let typing fade the overlay and move a fraction of a point.
Check the mark on an arrow and the native shape in a text field. Check that
the native cursor returns on disabling the overlay and on quit. Scripted
mouse playback deliberately leaves the real arrow alone. The guardian
artwork, motion clip and tap animation are unchanged from 1.4.4.

## Mouse presses and houses

Both AppKit monitors and the display link use the same button counters. A down event
renders at contact before the next scheduled frame. The display link still polls
if an event is unavailable. The extra listener observes mouse downs only while
the overlay runs and adds no new key monitoring or login configuration.

Version 1.4.4 (13) uses the complete six-part motion sheets for all nine
guardians from ieduer/bdfz-beasts at 4017186. The checked-in Beasts directory
is the runtime authority. The Mac bundle only needs *-skin.webp, *-icon.webp
and *.mesh. The 144-cell sequences remain the web Canvas fallback. The older
flow and volume experiments are excluded from both release builds.

To regenerate in an isolated checkout, run Scripts/house-mesh.py with the
absolute path to the original public directory using NumPy and OpenCV.
The compiler copies the artwork verbatim and writes six UV rectangles and
six 64 × 64 radius fields. Scripts/house-atlas.py reproduces the legacy
paintings with Playwright. Never regenerate assets in a release transaction.

Anatomy.swift drives paired skins from individual sockets, with a 48-ring
swept spine for the dragon. Painted.swift maintains angular momentum and
uses a projected claw, bill or muzzle for a strike. PaintedRenderer.swift
performs depth testing, perspective projection and lighting. Each part uses
its own original painting on both sides. The reverse is inferred. The blog
exporter uses exportLocalTracks to sample joints for the same shader.

The ground gait converts follower travel into phase and solves the knee
from the planted toe. Wing strokes use the shoulder frame and a separate
wrist. The jaw and eye positions refer to the original six rectangles.
SurfaceMotion keeps the click mark independent of body motion. Keep it in sync with
the web renderer. The web exporter can set exportCycle for a closed loop.
The desktop overlay still uses live springs. The UI self-test needs an
unlocked display and no other running copy with the same bundle identifier.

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
  Sources/{Anatomy,CatView,Effects,Follower,House,Model,Overlay,Painted,PaintedRenderer,Pose,Powers,Renderer,Rig,Sounds,Still,Style}.swift \
  "$TESTS/FrameCost/main.swift"
"$WORK/bench"
```

## Use and recovery

Install in ~/Applications/Cat Cursor.app after checking for an existing instance and
installation. Keep any previous version separately before a manual replacement.
Start the menu bar app without activating the editor.

```zsh
open -g "$HOME/Applications/Cat Cursor.app" --args --background
```

Omit the launcher's -j flag. It can hide both panels even if the app reports
itself as unhidden. After launch, check the running process on a visible
desktop with the normal arrow and default settings. Both panels (layers 2001
and 2002) must be on screen, with a visible cat and click mark. Saved settings
and test screenshots alone cannot verify normal startup.

Control-Option-Command-C toggles the overlay. Customize opens the window. Quit Cat Cursor restores the pointer.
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


## Public release policy: notarization

The ad hoc preview passed local signature and logic verification but received
**rejected** from Gatekeeper on a clean extracted downloaded artifact. Do not
set that preview as an unqualified stable download, bypass security, or advise
an automatic per-app approval. The durable fix requires a Developer ID identity;
as of 2027-01-02, zero suitable valid Developer ID Application identities were
observed on the project Mac. That is an explicit release blocker, not an
application crash or a reason to lower system security.

Use `Scripts/notarize-release.sh NEW_DIRECTORY` after a legitimately authorized
owner supplies `CATCURSOR_DEVELOPER_ID_SHA1` (certificate fingerprint, not a
password) and `CATCURSOR_NOTARY_PROFILE` (existing notarytool Keychain profile).
Use Apple's official Keychain-profile setup; do not store passwords in a repo,
script, shell history, issue or release notes. The script preflights both before
building, enables Hardened Runtime without exception entitlements, requires the
Apple Accepted receipt, staples the ticket, re-archives, freshly extracts, and
runs `Scripts/check-notarized-release.sh` against the actual bundle. Verify a new
quarantined download on another supported Mac before promoting its tag to Latest.
Public package signing and user identity approval are separate from local builds.
