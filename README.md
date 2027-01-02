# Cat Cursor

For this macOS edition, see the [build and recovery guide](OPERATIONS.md)
and [verification results](PROJECT_STATE.md). The Windows download is the upstream build.

Your mouse pointer, replaced by a little cat that runs after your mouse. Or a fox. Or a bunny.

![Characters running and talking](docs/demo.gif)

**[Latest Mac source · 1.5.4](https://github.com/ieduer/cat-cursor/tree/4ff4ce4749a56b1b19b8d5afcb715bcc4c8372a7)** · macOS 14 or later. Tested locally; a new downloadable release has not been published. **[Previous Mac preview · 1.5.3 RC1](https://github.com/ieduer/cat-cursor/releases/tag/v1.5.3-rc.1)** is not Apple-notarized. Gatekeeper may refuse this package; do not disable security protections. [Installation and trust status / 安裝及安全說明](docs/macos-install.md).
The old [1.4.7 release](https://github.com/ieduer/cat-cursor/releases/tag/v1.4.7) is a rollback, not the current Mac preview.

**[Download for Windows](https://github.com/brocketdesign/cat-cursor/releases/latest/download/Cat-Cursor-Windows.zip)** · Windows 10 or 11, new and a little less tested

[Watch the video](https://github.com/brocketdesign/cat-cursor/releases/latest/download/cat-cursor-square.mp4)

## Install on a Mac

The previously published download is an **unnotarized preview**. The latest 1.5.4 source can be reviewed and built locally. Read the [Mac installation guide](docs/macos-install.md) before opening it. It explains the actual Gatekeeper rejection, architecture, source-only local build alternative, and the future Developer ID notarization gate. If the system doesn't offer an official per-app choice, don't bypass its protections; wait for a notarized build.

## Install on Windows

1. Download the zip, right-click it and choose **Extract All**.
2. Open **Cat Cursor.exe**. Windows shows a blue warning, because the app isn't signed (that needs a paid certificate). Click **More info > Run anyway**.

There is nothing else to install. The cat's icon sits next to the clock, and Control-Alt-Shift-C turns it on or off. To remove the app, quit it from that icon and delete the file.

## Turning it off

The app asks for no permissions and never goes online. On a Mac, to turn the cat off, press Control-Option-Command-C or use its menu bar icon. Quitting brings your normal arrow back.

## What it does

![Every reaction](docs/reactions.png)

Clicks, scrolling, purring and dizzy falls have soft sound effects, and each animal has its own voice. Turn them on or off in the app's icon menu, or set the volume in the **Cursor** tab.

It also has a ball of yarn you can throw around the screen (in the same menu).

## Idle play, languages and themes (Mac)

New in 1.5.4: choose **Idle play** from the menu or Cursor tab. Yarn, a wind-up
mouse, feather, plush fish and Surprise are optional; the default is Off.
Supported ordinary pets may play after a quiet interval. Input, other
interactions and Reduce Motion stop play promptly; Spider, the nine guardians
and imported picture pets remain unchanged. The preview does not enable
background play. Use the Language and Theme menus in Customize to choose
system language or English, 繁體中文, 简体中文, 日本語, Français or Español,
and Golden, Rose yarn or Ocean mist. Import/export a local custom JSON
translation through the Language menu. No online translation or photo service.

A small **What's new / 新版本內容** panel appears once when a newer version
first runs, including after an update by an installer. It never interrupts
with a modal dialog, never requests notification permissions, and can be
reopened from the menu. **Check for Updates…** opens the official release
list only; automatic downloading and applying updates is deliberately
disabled until a verified notarized update channel exists.

![Four original idle toys in three poses](docs/toys-preview.png)

## Spider / 蜘蛛 — a full spider pet (Mac)

Choose **Spider / 蜘蛛** directly in the top menu or the Customize header.
It is also the second built-in pet, just after Midnight in the always-featured gallery. It is an articulated
eight-legged pet with the same 16 interactions as the original animals:
walk/run, sit, sleep/wake, loading, all three presses, drag, shake/fall,
affection, stretch, talk and scroll/roll. Eight independently posed legs,
two pedipalps and eight eyes use an independent real-time spring skeleton
with separate thorax, abdomen and head orientation; the main eyes have
glossy corneas and moving gaze. Four joints per leg are connected and used
by Show Bones. Supporting toes pin in screen space through ordinary pursuit;
strides blend into rest, and body turns lead and trail instead of rotating
as a single object. Original charcoal/gold styling is inspired by the
expressive anatomy of jumping spiders; orb-web weaving is a fantasy pet
behavior, not a natural-history claim. Colors, eyes and leg span remain editable.

![Orb Weaver's sixteen action poses](docs/spider-pet-actions.png)

**Weave a Web Now / 織網** sends only Spider to the corner to weave
fixed strands (14 spokes, 8 capture rings, 157 segments, approximately 14.5 seconds).
A manual weave gives a fifteen-second viewing window without suppressing input;
click to return immediately, or move to resume afterwards. Automatic idle weaving
after 50 seconds continues to respect Reduce Motion and wakes on input. Completed
strands remain anchored for 20 seconds after Spider returns, without a second
animal. The old separate Spider Web mode has been removed; existing users of it
are migrated to the full Spider pet. Clear the web from Spider's menu.

![Live-physics samples of fast corner weaving at 3, 6, 10 and 15 seconds](docs/spider-web-density.jpg)

The web remains bounded, renews periodically and suspends while the display
sleeps or the session is inactive. All original animals retain their interactions.

## 九院爭鋒 · 9 house guardians on Mac

Open **Customize → Styles** and scroll past Emoji. The rows below Midnight show 格物雄獅、致知龍、誠意蜂鳥、正心鹿、明德蒼鷹、至善北極狼、新民獨角獸、熙敬虎鯨、弘毅鳳凰.

The Mac build uses the [original 九院爭鋒 component paintings](https://github.com/ieduer/bdfz-beasts/tree/4017186/public/motion). The head, wings, fins, paws and tails have separate sockets and volumes. The dragon coils around a spine of 48 rings. Metal applies perspective, occlusion and light to the moving surfaces. Each part shares its painted texture on both sides. Drag the preview to turn the model.

The lion, wolf, deer and unicorn plant and lift their feet as the cursor travels. The hummingbird beats its wings faster than the eagle and phoenix. The orca drives its flukes from its spine. The neck leads each turn. Interrupted rolls retain angular momentum. All 16 actions are available. The three mouse buttons strike on the first frame. The first three views below hold the same pose at different angles.

[Watch the nine guardians move](https://github.com/ieduer/cat-cursor/releases/download/v1.4.7/House-Motion.mp4) · 10 seconds, 60 fps, silent

![Three views of one exposure, movement and tap views](docs/houses.png)

## 13 original characters

![The built-in characters](docs/characters.png)

## 6 superheroes (Mac only for now)

![Voltpaw, Emberfox, Frostbun, Bouldor, Duskclaw and Novahound](docs/heroes.png)

Move fast or click to see their powers: lightning, fire, ice, earthquakes, shadow smoke and stars. They're at the end of the **Styles** row. You can also give a cape, a hero suit or a power to your own characters.

[Watch them in action](https://www.youtube.com/shorts/15-0VEQwVsY)

## Make your own

Change the colours, pattern, eyes, ears, tail and accessories, use any emoji or your own picture, or press **Surprise me**. The app's icons change to match.

![The customize window](docs/make-your-own.png)

## Build it yourself

`./build.sh --local NEW_DIRECTORY` builds for this Mac without installing or zipping.
`./build.sh --package NEW_DIRECTORY` builds a universal ad hoc preview in a fresh
directory; it is not a notarized release. Public notarized distribution requires
`Scripts/notarize-release.sh` and the verified Developer ID prerequisites described
in [Mac installation and trust status](docs/macos-install.md).
`./build.sh` builds the universal app, zips it and installs it in `~/Applications`
on first install. It leaves any existing installation in place. Use
`./build.sh --no-install` for a universal build without installation.
Building icons requires access to Metal and Xcode's command line tools.

| File | What's in it |
|---|---|
| `Pose.swift` | The moves |
| `Rig.swift` | The bones |
| `Renderer.swift` | The GPU drawing |
| `Follower.swift` | Reactions to the mouse |
| `Style.swift` | The built-in characters |
| `Powers.swift` | The superheroes' powers |
| `SpiderWeb.swift` | Anchored silk, eight-leg gait, and independent corner panel |

The Windows version is in `windows/` (C#, no extra packages). `dotnet build windows` makes it on a Windows PC, and GitHub builds and tests every change.

On a Mac, your own styles are saved in `~/Library/Application Support/Cat Cursor/styles.json`. `CATCURSOR_DIR=$(mktemp -d) "build/Cat Cursor.app/Contents/MacOS/CatCursor" --logictest` runs the checks without moving your pointer. `promo/` draws the video and pictures, and `promo/sound.py` makes every sound and the music.

Inspired by the "Cat cursor" concept by [bitan paul (@bitan_builds)](https://x.com/bitan_builds/status/2136065279038029899). All code and drawings here were made from scratch.
