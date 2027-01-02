# Desktop companion design audit (2027-01-02)

The [reference reel](https://www.instagram.com/reels/DgVMeI1uZsX/) shows a small spider weaving in a screen corner; most importantly, the silk endpoints remain attached. Our macOS Spider Web companion independently models anchored segments, a traversable web, swinging/stance feet, and finite renewal. No reference footage, assets or third-party software is incorporated.

| Project | Transferable design | Implementation / boundary |
|---|---|---|
| [Neco](https://github.com/winebarrel/Neco) | Idle grooming, wake and unobtrusive placement | Optional grooming while sitting; click-through spider and OS cursor retained |
| [Coco](https://github.com/vivekpahilwan/coco) | Sleep/wake state and lock awareness | Spider suspends on session/display sleep; animal wakes immediately on input |
| [OpenDesktopPets](https://github.com/bangadam/OpenDesktopPets) | Spring dynamics and motion accessibility | Critical damping across ordinary animals; system Reduce Motion |
| [OnekoMac](https://github.com/OnekoMac/OnekoMac) | Adaptive native frame rate | Existing native renderer retains active interaction, lowers resting frame budget |
| [Momo](https://github.com/RagavRida/momo-pet) | Affection and direct interaction without friction | Preserve existing callbacks, immediate press and user actions |
| [DesktopPets3D](https://github.com/vijaikrish/DesktopPets3D) | Joint-based gesture and contact | Preserve nine original articulated guardians; planted spider foot positions |
| [Pixel-Pet](https://github.com/diablovocado/Pixel-Pet) | State transition and energy management | Respect Low Power Mode and motion preferences; no added network or Electron dependency |
| [Original Cat Cursor](https://github.com/brocketdesign/cat-cursor) | User-defined companions | Preserve local custom image support; do not introduce external/potentially paid photo generation |

Borrowed design principles, not source code. No keyboard content, screenshots, AI session tracking, network services, third-party sprites, account requirements or new permissions. More animation is not assumed to improve comfort. Software checks and frame targets do not establish real battery savings, click-to-photon latency, or long-run comfort.


## Upstream main review · 2027-01-02

Reviewed [brocketdesign/cat-cursor at 20c7d7e](https://github.com/brocketdesign/cat-cursor/tree/20c7d7e03d6242704b7aaff8d894a4dd8baf7021), including idle toys, typing recovery, settings themes/languages, custom menu layout and Windows test timeout changes.

- Independently implemented idle toys, finite play/rest intervals, explicit stop
  on activity/accessibility settings, and preview using the existing articulated
  follower/pose/render engine. No new event monitor, extra pet window or activity
  content collection. Preserve Spider and the nine guardians.
- Native menus kept intentionally: reliable system positioning, keyboard
  semantics, direct Spider selector and native pointer handoff. Idle play is
  reachable in both native menu and settings.
- Six local languages plus system choice; custom packs accept only allowlisted
  UI strings and bounded local JSON, with unsafe control characters rejected.
  Three curated palettes; text controls use a darker tint.
- The upstream Jan 1 marketing change links to external photo generation and an
  affiliate service. Not integrated: existing local image import needs no
  account or network transfer. No upstream code or assets were copied wholesale;
  repository license metadata was not present at review time.
- Windows wait/timeout adjustments are specific to its separate upstream runner;
  do not claim Windows support for these Mac changes. Intel execution was tested
  with Rosetta on the existing Mac, not dedicated Intel hardware.
