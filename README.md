# Cat Cursor

For this macOS edition, see the [build and recovery guide](OPERATIONS.md)
and [verification results](PROJECT_STATE.md). The Windows download is the upstream build.

Your mouse pointer, replaced by a little cat that runs after your mouse. Or a fox. Or a bunny.

![Characters running and talking](docs/demo.gif)

**[Download for Mac](https://github.com/ieduer/cat-cursor/releases/download/v1.4.3/Cat-Cursor-Mac-arm64.zip)** · macOS 14 or later, Apple Silicon. Ad hoc signed, without Apple notarization.

**[Download for Windows](https://github.com/brocketdesign/cat-cursor/releases/latest/download/Cat-Cursor-Windows.zip)** · Windows 10 or 11, new and a little less tested

[Watch the video](https://github.com/brocketdesign/cat-cursor/releases/latest/download/cat-cursor-square.mp4)

## Install on a Mac

1. Download and open the zip, then drag **Cat Cursor** to your Applications folder.
2. Open it. macOS blocks it the first time, because the app isn't registered with Apple (that needs a paid developer account).
3. Go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**. You only do this once.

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

## 九院爭鋒 · 9 house guardians on Mac

Open **Customize → Styles** and scroll past Emoji. The rows below Midnight show 格物雄獅、致知龍、誠意蜂鳥、正心鹿、明德蒼鷹、至善北極狼、新民獨角獸、熙敬虎鯨、弘毅鳳凰.

The Mac build carries the full painted sequences from [九院爭鋒](https://github.com/ieduer/bdfz-beasts/tree/4017186/public/cels). Each guardian has 144 transparent paintings. Metal projects each one onto a two-sided relief mesh. The silhouette determines thickness, while the head, wings, feet and tail respond to Midnight’s motion springs. Drag the preview to change the viewing angle. The opposite direction uses the mirrored painting. The original artwork supplies a profile view, so a separately painted back is unavailable.

The latest build follows the movement of paint between adjacent frames. Walking, running and stopping share one continuous cycle. On a reversal the neck leads the body through a curved turn. The wings bank and the tail follows. Interrupted rolls retain angular momentum, and adjacent actions blend over 180 ms. All 16 actions are available. Left, right and middle clicks start at three different contact frames. There is no added outline by default. The first three views below hold the same painting while the camera turns.

[Watch the nine guardians move](https://github.com/ieduer/cat-cursor/releases/download/v1.4.3/House-Motion.mp4) · 10 seconds, 60 fps, silent

![Three views of one exposure, movement and tap views](docs/houses.png)

## 12 original characters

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

The Windows version is in `windows/` (C#, no extra packages). `dotnet build windows` makes it on a Windows PC, and GitHub builds and tests every change.

On a Mac, your own styles are saved in `~/Library/Application Support/Cat Cursor/styles.json`. `CATCURSOR_DIR=$(mktemp -d) "build/Cat Cursor.app/Contents/MacOS/CatCursor" --logictest` runs the checks without moving your pointer. `promo/` draws the video and pictures, and `promo/sound.py` makes every sound and the music.

Inspired by the "Cat cursor" concept by [bitan paul (@bitan_builds)](https://x.com/bitan_builds/status/2136065279038029899). All code and drawings here were made from scratch.
