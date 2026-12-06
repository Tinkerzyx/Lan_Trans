# Windows 0.4.2 UI delivery and macOS adaptation

User request: upload the Windows UI/material changes and have the macOS endpoint adapt its client to the same accepted materials and behavior. This is a development/review handoff, not authorization to publish an update or claim Mac acceptance.

Base: `43b3581154857682e66e236c9833305b9438082d` (main, Windows production release 0.3.5). This branch collects locally accepted Windows 0.3.6–0.4.2 changes into one reviewable batch. `VERSION.txt` is now `0.4.2`; do not bump again merely to rebuild, review or implement the Mac counterpart of this same batch. Keep Windows and Mac application versions aligned for integration.

## Materials and mapping

All six attachment icons are real vectors, with matching SVG and WPF DrawingImage paths. No embedded PNG inside SVG. The approved family uses a 512-unit square canvas, approximately 32-unit outline width and rounded joins.

| Role | Image | File | Folder |
| --- | --- | --- | --- |
| Composer action, icon only | `assets/ImageAdd.svg` | `assets/FileAdd.svg` | `assets/FolderAdd.svg` |
| Message/card type identifier | `assets/Image.svg` | `assets/File.svg` | `assets/Folder.svg` |

Composer icons retain their plus marks. FolderAdd copies the exact FileAdd plus geometry/size and centers it within the folder body. Message type icons contain no plus; Image restores the closed upper-right rounded outline. Do not reuse Add icons for received/sent items, image placeholders/captions or pending-item type labels. Use 18 logical-pixel glyphs in a 32×32 logical-pixel action target, with matching spacing and tooltips/accessibility labels. SVG viewBox whitespace is deliberate; scale the full canvas consistently.

Additional approved vectors: `assets/AddContact.svg`, `assets/Refresh.svg`, `assets/Settings.svg`. Contact add/refresh have equal action geometry. Settings replaces the footer text button and retains its existing action. Official `assets/LanTrans.ico` and its seven frames remain unchanged; these toolbar icons do not replace application/tray branding.

`docs/reviews/attachment-icon-families.png` illustrates the exact two families. Runtime entry points are explicit: Windows `RuntimeAssets.AddImageIcon/AddFileIcon/AddFolderIcon` versus `ImageIcon/FileIcon/FolderIcon`. `tools/vectorize-icon.py` and `tools/split-attachment-icons.py` preserve a reproducible derivation; they use Pillow only for authoring, not at application runtime. The split tool is idempotent and keeps approved FileAdd/ImageAdd sources.

## Required macOS work

1. Import the approved SVG geometry as native scalable vector assets/SwiftUI paths or build-time vector resources. Do not rasterize once at 1× and upscale at Retina resolutions. Keep assets included in the standalone app bundle and offline package. Preserve both dark/light-mode legibility without changing the shapes; use suitable template tint if needed on Mac.
2. Composer: image/file/folder are icon-only buttons with localized tooltip/accessibility labels. Add/refresh/settings use the new materials. Hover means a subtle dark translucent rounded-square backing behind the icon, no border and no blurred drop shadow. Windows final backing is black alpha `0x18/255`, corner radius 6 logical pixels; pressed alpha `0x28/255`. Keep keyboard focus visible and disabled state distinguishable. Other buttons use consistent hover backing while preserving selected/contact/status semantics.
3. Chat bubbles: remove per-bubble sender/time above the bubble. Keep one bottom line `localized status · HH:mm`; retain real queued/sending/delivered/received/error semantics. Do not label pending or failed messages as received. Existing date separators and transfer progress/error information remain.
4. Scrolling: light, narrow thumb with transparent track and no arrow buttons throughout contact list, conversation, bubble content, composer and secondary windows, both orientations. Keep native wheel/trackpad and keyboard usability. Contact scroll thumb reaches the sidebar's inner right edge, while contact card left/right blank space is equal. Scrollbar visibility must not shrink only the right content margin. Contacts scroll in pixels/continuous offsets rather than snapping one item per step; preserve virtualization for large lists.
5. Attachment/card type: native file-mode metadata is authoritative for folders, even a folder named `folder.png`; regular `README` is a file. Regular image names use the plain image identifier (case insensitive). A file intentionally sent through the ordinary-file route can still display an image-type identifier without converting its transfer mode, enabling automatic previews, or imposing image limits. Preserve per-item types across completion, cleared shares, history save/reload and mixed-item batches. For old completed received history with no type data, inspect the actual saved top-level target's attributes when available; do not guess folder from absent extension. If target is missing, use conservative fallback. Existing metadata must win over filesystem fallback. Do not treat the generic “Open directory” action as proof an item is a folder: ordinary files also open their containing directory.
6. Mac receiver must derive folder type from its own existing received offer/FileInfo mode; do not wait for a new Windows network field. The Windows change below is additive *local snapshot XML* only. Do not alter crypto, grants, packet format, transfer size limits, idle timeout/drain-progress behavior or file finalization rules for this UI task.

Suggested Mac starting points: `macos/LanTransApp.swift`, `macos/ChatModel.swift`, `macos/OriginalCoreTransport.swift` and the existing original-core adapter's attachment fields. Verify actual code before deciding where to implement. Windows `.xaml` files are reference rendering resources, not Mac runtime requirements.

## Windows implementation and compatibility

- `app/app.manifest` + `build.ps1`: PerMonitorV2 / PerMonitor with older-system DPI fallback, asInvoker. WPF DPI change scaling enabled; layout rounding/pixel alignment and Display text formatting. Offline render uses actual physical DPI. Official tray ICO frames are retained; fractional requested tray sizes use a larger official frame downsampled to exact requested size.
- `app/MainWindow.xaml`: shared rounded hover underlay, global lightweight horizontal/vertical scrollbars, contact overlay scrollbar with symmetric content margins and `VirtualizingPanel.ScrollUnit=Pixel`.
- `core/EngineService.cpp`: caches per-item `FileInfo` mode on receipt/Track and emits optional local `<attachments><attachment name="..." type="file|folder"/></attachments>` in the existing api4 snapshot; retains it when live shares disappear. Existing `<files>` remains compatible. Network protocol and exported C ABI are unchanged.
- `app/AttachmentState.cs`: persists copied metadata on terminal snapshot updates with the same filenames; new metadata wins. Old completed incoming history uses an existing saved target to recover directory icons. It does not modify user history or targets during classification.
- `app/Program.cs` / `app/ImageMessages.cs`: per-item type icons in pending items, sent/received cards, image waiting/error/caption states; explicit Add family only in composer.

## Windows validation already performed

Final local package 0.4.2 was built from the base archive with only this batch overlaid; original dirty checkout's unrelated engine/transfer changes were not staged or included. `build/` generated binaries, logs, signing material, user logs, private paths and release executables are not part of this source submission.

Executed with Windows PowerShell 5.1 and existing Python 3.9/cryptography dependencies:

```powershell
powershell -NoProfile -File build.ps1
powershell -NoProfile -File build/installer.ps1
powershell -NoProfile -File tests/ui-smoke.ps1
powershell -NoProfile -File tests/branding.ps1
powershell -NoProfile -File package.ps1
powershell -NoProfile -File build/bump-version.ps1 -Check
powershell -NoProfile -File tests/attachment-state.ps1
powershell -NoProfile -File tests/attachment-types.ps1
python -X faulthandler tests/attachment-types.py
```

All relevant final checks passed. UI tests cover composer Add-family isolation plus incoming/outgoing × offered/complete mixed cards. Native loopback offer test covers per-item modes, a directory named `.png`, extensionless file and XML escaping. History tests include metadata deep-copy/reload and old completed targets, absent targets, outgoing and pending boundaries. The old-history fix was additionally applied read-only to the three user-reported records, correctly yielding ordinary file / folder / folder; no user content or path is included here.

`tests/DpiPreview.cs` is an offline-only entry point. It verifies actual PerMonitorV2 and matching native/WPF DPI, both scrollbar orientations, and emits 96/120/144/192 DPI renders. The long-list fixture measured contact margins 12/11.8 DIP at 125% scaling, stable when thumb is hidden; thumb right edge 243.2 vs sidebar inner right 243 DIP. Requested 7 DIP offset produced 7.2 DIP after physical pixel rounding; mouse wheel moved 16 DIP, not one item. These synthetic checks do not establish physical mixed-monitor movement acceptance. `build/compile-ui-probe.ps1 -SourceDirectory <checkout>` compiles the offline fixture after the product build; modes include `--dpi-report <file>`, `--interaction-preview <png>` and `--attachment-preview <png>`. Do not run Windows-specific DPI probes on Mac or claim them as Mac tests.

Final local artifacts (reference evidence only, not uploaded):

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| LanTrans-0.4.2.exe | 4323328 | `8c25a58b12a1d0b89b3780a461c8dcb5e2e3e6992791eff835d9785fec6101a4` |
| LanTrans-Setup-0.4.2.exe | 5124608 | `7e4b244bc6bd650385b22bd951214034565ccb9004dca008fee5c6bcc4fe5975` |
| LanTrans.Engine.dll | 5307904 | `184eae1c3dc4a6b212f2fe9fdde9db612c31581f89166dd6a4ae55f15bfa3022` |

EXE/DLL/Setup ProductVersion `0.4.2`, FileVersion `0.4.2.0`. Installed-user auto-update, Mac build/runtime, fresh 0.4.2 two-device transfer and Win7 hardware acceptance are NOT_RUN. Online production remains 0.3.5; do not publish this branch merely because Windows local tests passed.

## Mac receipt and integration gate

Mac owner: read this branch/PR directly, review Windows changes and implement on a separate `codex/` branch based on this exact delivery commit (record full SHA). Reply in the linked adaptation issue and PR with ACCEPTED or concrete requested changes, source SHA, local commands/results, app hash/version, Retina/normal-scale screenshots, mixed file/folder/image card behavior before/after completion and history reopening, sidebar symmetric margins and continuous scroll, hover/focus behavior and remaining limits. Preserve own unrelated local edits and user files.

Follow local-first cadence: no per-step `ci:full` / workflow_dispatch or main merges. Once both platforms locally accept the same integration source, arrange user device acceptance as needed, then one combined integration and one final main dual-platform CI. No immediate transfer, forced client replacement, CloudBase publication or closure of unrelated old tasks is required for this handoff.
