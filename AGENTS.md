# Working on MarkTo

MarkTo is a native macOS 13+ utility for converting Markdown to RTF. It uses SwiftUI and AppKit, with no third-party dependencies. Conversion happens locally. Preserve the keyboard-first clipboard workflow and keep launch free of clipboard reads.

## Repository map

- `MarkTo/MarkToApp.swift` defines the editor scene and Settings command and handles Finder document opens.
- `MarkTo/Services/MarkdownFileExportCoordinator.swift` owns the Finder, drop, and open-panel export flow. It serializes picker and status presentation and handles permission fallback.
- `MarkTo/Models/MarkdownFileConverter.swift` prepares RTF and writes it to an authorized location. Preserve existing destinations, including concurrent sibling writes.
- `MarkTo/Models/MarkdownParser.swift` handles block structure. `InlineProcessor`, `ListProcessor`, `TableProcessor`, and `BlockProcessor` own their respective syntax and formatting.
- `MarkTo/ViewModels/MainViewModel.swift` owns editor text and clipboard conversion. Main windows have their own drafts. `MenuBarManager` retains the menu-bar draft across popover dismissals and owns the shared Settings window.
- `MarkTo/Models/FormattingPreferences.swift` stores formatting settings and provides immutable snapshots for conversion.
- `MarkToTests/` contains XCTest and XCUITest coverage. `docs/test_files/` contains manual fixtures. `scripts/run_test_suite.swift` is the standalone regression runner.

## Implementation guidelines

Use [the design system](design.md) for visual and interaction decisions. The specification identifies current behavior and known gaps.

- Keep AppKit and SwiftUI window interactions on the main actor. Use immutable formatting snapshots and keep mutable parser state local to each conversion.
- Keep parsing and file preparation separate from AppKit panels and editor state. Use explicit, user-selected file and clipboard actions. Retain source and destination security scopes only while accessing their URLs.
- Reuse native controls, SF Symbols, and system colors. Use custom window or shape code for menu-bar positioning and its anchor. Preserve keyboard access and VoiceOver names for interactive controls.
- Keep launch side effects in the app lifecycle. Apply activation and login-item changes after initialization or in response to an explicit setting change.
- Keep the macOS 13 deployment target. Use `MarkTo/Version.xcconfig` for the version and build, and the built bundle for version display.

## Validation

From the repository root, run the same checks as the pull-request workflow:

```bash
bash scripts/check-macos.sh
```

This runs the standalone suite and native unit tests and builds unsigned Apple Silicon and Intel archives for both distribution schemes. Compiler warnings fail the checks. Outputs default to `scratch/check-macos/`. Set `MARKTO_CHECKS_DIR` to use another directory.

Use the shared `MarkTo` scheme for interactive XCUITest runs. Two existing UI tests write to the system clipboard, so use a test session where its contents are disposable. For file-export changes, test Finder, the menu-bar picker, and both drop targets in a signed sandboxed build. See the [App Store checklist](docs/APP_STORE_SUBMISSION_CHECKLIST.md) for the manual cases.

## Distribution

- `MarkTo` / `Release` is the Developer ID build. The [release workflow](.github/workflows/release.yml) signs, notarizes, and publishes from the `release` branch after the macOS checks pass.
- `MarkTo-AppStore` / `AppStore` uses [App Sandbox entitlements](MarkTo/MarkTo-AppStore.entitlements). Follow the [App Store submission guide](docs/APP_STORE_SUBMISSION_GUIDE.md) for signing and upload.
- See the [contribution guide](docs/CONTRIBUTING.md) for the review workflow and the [release setup](.github/CI_CD_SETUP.md) for production credentials.
