# Versioning

- The initial numbered release is `0.1.0`. `VERSION.txt` is the only version source.
- For each subsequent release that adds functionality, increment once using `build/bump-version.ps1`. Use decimal carry: `0.1.0 -> 0.1.1`, `0.1.9 -> 0.2.0`, `0.9.9 -> 1.0.0`.
- Rebuilds, tests and documentation-only edits do not automatically increment the version.
- The main window title must be exactly `LanTrans Ver. <version>`, with one space before `Ver.`.
- Generate managed assembly attributes and native version headers with `build/version.ps1`; do not hand-edit the generated files in `build/`.
- Verify EXE/DLL version consistency with `tests/branding.ps1` and decimal carry with `build/bump-version.ps1 -Check`.
- Release executables must be named `LanTrans-<version>.exe` directly inside `dist/`. Do not create a per-version subdirectory for a single executable.
- `assets/LanTrans.ico` is the user's official application icon. Preserve its seven frames and use it for EXE, native resources, WPF windows and tray branding. Do not regenerate the retired green L icon or depend on a Downloads path.

# Cross-platform development

- Read `docs/development.md` and `docs/handoff.md` before continuing work on another machine. Record the actual commands, results, remaining failures and next step in the handoff document.
- Keep Windows `app/`, `core/` and `win7/` working while introducing the portable engine. The first macOS target is Apple Silicon; initial scope is discovery, chat, file/folder and image transfer. Printing follows later.
- Keep the modified `upstream/ipmsg-master/` sources and license notices in Git. Do not replace this tree with an unmodified upstream checkout; LanTrans patches are already applied there.
- Document and test the existing on-wire protocol before changing it. The UI/native XML snapshots and local C ABI are distinct from the network protocol.
- New portable C interfaces must use explicit UTF-8 byte lengths and fixed-width types as appropriate; do not expose Windows `wchar_t`, handles or C++ standard-library objects across the boundary. Preserve the existing Windows ABI through adapters when migration reaches it.
- Test-only device identities must remain confined to test builds, never a production runtime override.
- `build/` is generated output except its checked-in `.ps1` and `.targets` source files. Put new fixtures in `tests/`, not `build/`.
- Use `tools/check-windows.ps1` for the Windows baseline. `bash tools/check-macos.sh` checks the minimal macOS C++ toolchain; add `--swift` to check Swift/C++ interoperability. Full Xcode is not a prerequisite for the C++ check. These checks do not establish network interoperability or a working Mac client.

# Local acceptance and CI cadence

- Follow the latest local-first process in docs/development.md. Push intermediate branches/PRs for synchronization and review without cloud CI. Do not add ci:full or dispatch full CI for each small change.
- Develop each platform on its own branch and verify local functionality plus cross-platform interactions. Combine both submissions into one integration branch/PR, share code where it actually helps, rebuild locally on both platforms and verify the combined result before final main integration. Record exact source SHA and runtime hash. Agents may inspect the other platform's unmerged branch directly.
- Integrate the locally accepted batch into main once; main push performs the single final dual-platform CI. Do not duplicate it with PR full CI. Manual workflow_dispatch is only for an explicitly requested final/environment check. Keep actual-device acceptance and CI results distinct.
