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
