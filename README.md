# Cat Cursor

For this macOS edition, see the [build and recovery guide](OPERATIONS.md)
and [verification results](PROJECT_STATE.md). The Windows download is the upstream build.

Your mouse pointer, replaced by a little cat that runs after your mouse. Or a fox. Or a bunny.

![Characters running and talking](docs/demo.gif)

**[Download for Mac](https://github.com/ieduer/cat-cursor/releases/download/v1.4.7/Cat-Cursor-Mac-arm64.zip)** · macOS 14 or later, Apple Silicon. Ad hoc signed, without Apple notarization.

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

## Orb Weaver — a full spider pet (Mac)

Choose **Orb Weaver** in the Styles gallery or menu. It is an articulated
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

**Weave a Web Now** sends only the selected spider to the corner to weave with
fixed strands. Or enable automatic weaving after 50 seconds without pointer
activity (respects Reduce Motion). Move or click to resume following; finished
strands remain fixed for 20 seconds without a second animated spider. Turn off
the automatic option to keep the spider following/napping like other pets.
The original independent Spider Web Companion remains a separate option.

## Spider Web Companion (Mac)

Choose **Spider Web** in the Styles gallery or menu. An independent eight-legged
spider weaves a web in the corner of your display. Threads stay anchored; the
spider actually traverses the web. Your normal arrow stays visible and clicks
pass through the companion. Clear the web or move it to the display containing
Customize (or the pointer when Customize is closed). Selecting an animal
returns to the original cursor mode.

![Spider web companion preview](docs/spider-web.png)

The web remains bounded, renews periodically and suspends while the display
sleeps or the session is inactive. The Cursor tab respects macOS Reduce Motion
and adapts animal frame pacing to Low Power Mode. Ordinary animals have
spring-based movement, faster waking and optional quiet idle grooming.
Existing guardians and all 16 actions remain available.
See [design audit](docs/desktop-pet-research.md) for the research and limits.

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
