# Cat Cursor for macOS: installation and trust status
# macOS 安裝及安全狀態

**macOS 14 or later. Latest tested source: 1.5.4.** The previously published 1.5.3 RC1 preview is
ad hoc signed, **not Apple Developer ID signed or notarized**. A successful
local test or SHA-256 match does not mean Gatekeeper will accept a downloaded
app. We reproduced an actual Gatekeeper rejection on a Mac. Do not disable
Gatekeeper, SIP, or remove security quarantine attributes to make the app run.

**macOS 14 或以上。1.5.4 已完成本機驗證，尚未發布下載包。已發布的 1.5.3 RC1 預覽包不是 Apple 公證版。**
本機編譯、簽名完整性和 SHA-256 檢查不代表 Apple 已確認該軟件。
我們已重現下載包被 Gatekeeper 拒絕的情況。請勿關閉安全防護或刪除隔離屬性。

## Select the correct download

- [Previously published Mac preview](https://github.com/ieduer/cat-cursor/releases/tag/v1.5.3-rc.1) — universal arm64/x86_64 preview only; verify the supplied SHA256SUMS before opening.
- 1.4.7 is the previous non-preview release, **also not notarized**. It is
  retained for rollback; it does not fix Gatekeeper. The Windows package is separate.
- The preview assets and SHA-256 hashes are separate from any future
  notarized distribution. Only use the release explicitly labeled
  **Developer ID signed and Apple notarized** when that release exists.
- On a Mac, About This Mac identifies the chip. Apple Silicon is arm64;
  Intel is x86_64. A universal package contains both. A binary for the wrong
  architecture will not work unless supported translation is installed.

## If a downloaded app is blocked

If you decide to run a preview you independently trust, use only
[Apple's per-app instructions](https://support.apple.com/en-us/102445).
Open the actual extracted app from Finder once, then look in **System
Settings → Privacy & Security**. Apple may present **Open Anyway** after a
blocked attempt; the option can be time-limited and absent on managed Macs.
Do not ask an assistant to bypass security settings if the option isn't
present. Use a verified future notarized release instead. Never approve an
app reported as malware, damaged, or with an invalid signature.

若你確實信任來源並自行決定測試預覽版，先從 Finder 嘗試打開該 App，
再參照 Apple 的[逐 App 安全放行說明](https://support.apple.com/en-us/102445)。
若「仍要打開」不存在、設備受機構管理或報告惡意軟件／簽名有問題，不要強制繞過，
等待公證版。這個選項不是全機關閉 Gatekeeper，且不保證每台 Mac 都提供。

## Alternative for users who already have the Apple command-line tools

A local source build is intended for developers or users who can independently
review and trust the source and have Xcode Command Line Tools and a logged-in
Metal-capable macOS desktop. No third-party package manager, network service,
security-policy modification, or downloaded prebuilt executable is needed.
The local build is still *not* Apple-notarized; organizational policy may
restrict it. This is not the zero-friction distribution solution.

已安裝 Xcode Command Line Tools 的使用者可自行審查源碼並本機構建，
而非執行預先下載的未公證 App。沒有編譯工具或受管制設備的普通用戶，
應等待正式 Developer ID 公證包。

For an automated installer, verify the selected release and architecture
first. If a download is rejected, report that it is not running; do not
change the machine's security policy. A source build requires the user to
trust the actual source and to have an existing compiler.

The following is a pinned, source-only example for the 1.5.4 source build.
Choose a fresh working directory; inspect the checked-out source and
`build.sh` before running it. Verify the pinned commit:

```sh
git clone https://github.com/ieduer/cat-cursor.git
cd cat-cursor
git checkout --detach 4ff4ce4749a56b1b19b8d5afcb715bcc4c8372a7
git rev-parse HEAD
# Compare the resolved commit to the pinned source above.
git status --short
# Review the code, then:
xcode-select --print-path
out="$(mktemp -d)/local-build"
./build.sh --local "$out"
codesign --verify --deep --strict "$out/Cat Cursor.app"
```

Once the local build completes, inspect the bundle and drag it to Applications
if desired. Quit any existing Cat Cursor before changing versions, back up
the old app, and preserve its settings and styles. This procedure does not
install or grant an application any additional permissions automatically.

## 正式公開發行 / Public distribution gate

A real fix for first-launch rejection on ordinary Macs is
[Apple Developer ID signing and notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).
It requires an eligible developer identity and authenticated notary service.
A Developer ID certificate can expose the developer's legal identity;
do not borrow credentials or an institution's identity. No personal certificate,
password or key should be put in source code or a GitHub release.

For maintainers, the repository includes `Scripts/notarize-release.sh` and
`Scripts/check-notarized-release.sh`. The former builds a fresh universal
archive, applies Developer ID + Hardened Runtime + secure timestamp,
submits to Apple, requires Accepted status, staples the ticket and tests the
final archive. The latter refuses any ad hoc or unstapled distribution.
After success, test the truly downloaded app on an independent Mac, particularly
launch, pointer restoration, click-through overlays and quitting. Only then
promote it to Latest. A signed notarized app is not immune to later macOS or
IT-policy changes; protect Gatekeeper and user control.

See [Apple's notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)
and [Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/).
