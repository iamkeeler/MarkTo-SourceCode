# MarkTo design system

MarkTo is a native macOS 13+ utility with two outputs. A writer pastes Markdown, presses **⌘R**, then pastes the rich text into another app. A writer who opens or drops a Markdown file gets an **RTF file** and keeps their editor draft. The main window and menu-bar popover serve the same editing task. The interface should make the destination of each conversion clear.

**Scope.** The baseline below describes the 1.1.1 (18) source. A **requirement** is intended product behavior, including where the current implementation falls short. Items marked **gap** identify those differences. Dimensions are macOS points. System controls retain the metrics, focus behavior and appearance appropriate to the running macOS version. [Version](MarkTo/Version.xcconfig) · [Repository guidance](AGENTS.md)

## Interaction contract

| User action | Required result |
| --- | --- |
| Launch or reveal an editor | Start a new editor empty. Read the pasteboard only on an explicit paste. Keep drafts independent between main windows. Restore the menu-bar draft when its popover reopens during the same run. |
| Type, paste or edit | Keep standard macOS editing, selection, undo and paste commands. Update the optional character count using Swift string character count. Editing clears stale inline feedback. |
| Invoke Convert to RTF or ⌘R in an editor | Convert a snapshot of the current draft with the current output preferences. On success place both RTF and its plain-text representation on the pasteboard. Keep the draft. Report a write failure if either representation fails. |
| Open files in Finder, drop a file or use the file picker | Export UTF-8 local `.md` and `.markdown` files, case-insensitively. Preserve source files, existing destinations, both drafts and the pasteboard. Handle user-authorized files locally. |
| Close the main window or hide the Dock icon | Keep the menu-bar entry available. Hide on Startup applies to editor windows. A Finder-initiated export must still be able to present its Save panel or result. If an editor is already open, a file-open request reuses that scene and preserves its draft. |

Conversion must work offline. Keep preferences local and keep document content out of telemetry, logs and network requests. Settings may open an external link when the user chooses it. [Editor state](MarkTo/ViewModels/MainViewModel.swift) · [Application lifecycle](MarkTo/MarkToApp.swift) · [Privacy policy](docs/PrivacyPolicy.md)

## Visual foundations

| Role | Specification |
| --- | --- |
| Surfaces | The editor and its outer container use SwiftUI `.ultraThinMaterial`. Feedback uses `.regularMaterial`. Use AppKit `windowBackgroundColor`, `controlBackgroundColor`, `textBackgroundColor` and `separatorColor` for windows, grouped controls, editable samples and dividers. Keep opaque system backgrounds available when transparency is reduced. |
| Text and tint | Primary for content and values, secondary for labels, tertiary for low-emphasis supporting text, quaternary for subtle edges and fills. Use the app/system accent for the main action and drop target. The accent asset supplies no fixed RGB value. A setting, selection, warning or required instruction must remain identifiable with a different system accent. |
| Type | Use the macOS system UI font. Use headline for section actions, medium subheadline for editor labels, regular subheadline for status and caption for hints and counts. Use monospaced digits for changing numbers. The editor uses the system monospaced face at 14 pt by default, adjustable from 10 to 24 pt in whole points. Output styles are independent of editor size. |
| Spacing | Pair a symbol and label at 8 pt. Use 12 pt between elements within the editor section, 16 pt inside the editor, 20 pt between the editor, action and feedback, and 24 pt at the editor surface edges. Use 32 pt at the popover top and at the bottom of either surface when feedback is present. Use the native grouped form’s own spacing in Settings. |
| Shape | Main surface radius 20, editor 16, main action 14, feedback 12 and gear hover 6. Use a 0.5 pt quaternary editor stroke and a subtle 0.5 pt action stroke. Formatting samples and preset buttons use radius 8 within radius-16 sections. Reserve the pointed outline and floating shadow for the menu-bar popover. |
| Symbols | Use SF Symbols with a text label or accessible name. Editor label `text.alignleft`. Gear `gearshape` at 13 medium in a 26 × 26 control. Main action `doc.text.fill` and status glyphs at 16 medium. Drop indicator `doc.badge.arrow.up` at 28 medium. The menu-bar asset is a template image so macOS provides the foreground. |
| Feedback | Use `checkmark.circle.fill` in green for success, `info.circle.fill` in secondary color for information such as cancellation, and `exclamationmark.triangle.fill` in orange for failure. Set the message in the primary foreground and name the outcome in text. |

**Accessibility requirements.** Use native roles and visible keyboard focus for every action. Keep focus distinguishable from selection in the element list. A VoiceOver user must be able to identify each control, hear its value or selected state and discover the conversion result while the draft retains editing focus. Decorative symbols and overlays should produce no duplicate stops. With Keyboard Navigation enabled, both Tab directions must reach and leave each group. Preserve the native editor’s handling of text input. Keep essential text legible in Light, Dark, Increase Contrast and Reduce Transparency. For custom colors, target a contrast ratio of at least 4.5:1 for ordinary text and 3:1 for large text, focus indicators and meaningful control outlines against their actual rendered backgrounds. Choose a stronger semantic foreground or opaque backing when needed.

**Motion.** The baseline scales the busy button to 0.98 with a 0.3-second spring, animates status insertion/removal with scale and opacity over 0.3 seconds, and wraps appearance changes in a 0.2-second animation. With Reduce Motion enabled, the editor changes its button and banner states immediately. The label, symbol and enabled state carry the meaning. **Gap.** Status announcement, focus visibility and contrast on composited materials require runtime inspection. Verify Reduce Motion in Settings as well. [Editor components](MarkTo/Views/ContentView.swift) · [Editor state](MarkTo/ViewModels/MainViewModel.swift) · [Accent asset](MarkTo/Assets.xcassets/AccentColor.colorset/Contents.json)

## Editor window and menu-bar popover

**Anatomy.** Both surfaces use the same editor view. Its reading order is Markdown label, optional count, Settings gear, multiline editor, file-drop hint, Convert to RTF and optional status. The count uses a capsule with 8 pt horizontal and 4 pt vertical insets. The editor has a 160 pt minimum text area before padding. The primary button fills the content width at 44 pt high, with 15 pt medium text. The gear reveals a subtle hover background and has the accessible name “Settings”. Keep essential actions visible with a long draft or a wrapped result.

| State | Baseline presentation and behavior |
| --- | --- |
| Empty | Blank editing area, zero count when enabled, disabled action with secondary fill at 35% opacity. |
| Ready | Accent fill, white label “Convert to RTF”. Accessible name identifies the clipboard destination. Whitespace alone currently enables the button and invoking it asks for Markdown text. |
| Converting | Disable repeat activation, replace the document glyph with a spinner and display “Converting...”. Keep the underlying draft editable. |
| Copied or failed | Insert an inline status below the button with a symbol and message. A clipboard success names the clipboard and includes elapsed milliseconds. Clear after four seconds or on edit. A newer message replaces the previous timer. |
| Drag over editor or surrounding surface | Show a 14% tinted overlay, a 2 pt dashed outline, the upload document glyph and “Convert Markdown File”. The overlay passes hit testing through. Dropping invokes file export. The editor must never insert the file URL as draft text. |

**Main window.** The SwiftUI scene is titled “MarkTo” with 420 × 380 content and content-size resizability. The menu command “Show Main Window” brings an existing main editor forward or constructs a titled, resizable AppKit window initially at 420 × 380. Its draft belongs to that window. Use the shared component and preserve the same command, count and feedback in both implementations.

**Menu bar.** Primary click toggles the 420 × 410 borderless, key-capable popover. Position it 4 pt below the status item on that item’s display, with at least 8 pt inset from the visible horizontal edges when space permits. Its arrow is 16 × 8, offset toward the icon while its center stays at least 24 pt from either side. Dismissal releases the window and retains the draft. Secondary click presents Show Main Window, Convert Markdown File..., Settings... and Quit MarkTo. The file picker command has a ⌘O equivalent in this context menu. ⌘R is scoped to an editor.

**Keyboard and focus requirement.** Opening the popover must provide a path to immediate text entry. The status item must identify MarkTo to VoiceOver. A keyboard user must be able to reach the item, invoke an editor or file command, dismiss the popover with Escape and return to an appropriate focus target. Clicking outside should dismiss the popover across both app and other-app windows. **Gap.** The status-item action requests mouse-up events and branches on the current event. No explicit accessible name, initial editor focus or Escape handler is present. The global click monitor dismisses outside clicks in other apps. The local monitor passes same-app clicks through without checking their location. Verify actual AppKit and VoiceOver behavior before claiming keyboard or dismissal coverage. [Menu-bar windows and commands](MarkTo/Services/MenuBarManager.swift) · [Editor view](MarkTo/Views/ContentView.swift)

## File export and destination recovery

1. **Choose input.** Finder and the native “Convert Markdown Files” open panel accept multiple files. Each drop handles the first file-URL provider. Handle the drop on both the text editor and the surrounding surface. Reject unsupported extensions and unreadable UTF-8 with a specific result.
2. **Write beside the source.** For `Notes.md`, use `Notes.rtf`, then `Notes 2.rtf`, `Notes 3.rtf` and so on as needed. Even simultaneous attempts must preserve existing bytes. Use a single formatting snapshot per batch.
3. **Recover from a permission or read-only-volume error.** Present the native “Save RTF Export” panel with the suggested directory and RTF filename. If the chosen destination already exists, ask for a different name and keep the existing file intact. Surface other read, conversion and write failures directly. Serialize export work and panels so separate requests cannot compete for attention.
4. **Cancel.** Canceling the initial picker ends the request silently. Canceling Save records “Export canceled” for that file and allows the batch to continue. Use informational styling in both the inline banner and the native alert.
5. **Report the result.** Show a single drop result inline only when the receiving editor is still attached to its original visible, non-minimized window. Otherwise show a native alert. A native success alert includes the saved path. Inline success names the file. Batch results show saved, canceled and failed counts, with a scrollable, selectable list of per-file outcomes labeled “Export results”. An actual failure warrants a warning.

[Export coordination and panels](MarkTo/Services/MarkdownFileExportCoordinator.swift) · [File formats and collision handling](MarkTo/Models/MarkdownFileConverter.swift)

## Settings and rich-text formatting

**Settings.** Preserve the native grouped form with App Behavior, Appearance, Editor, About MarkTo and Open Source sections. Hide Dock Icon and Hide on Startup default off. Start at Login reflects macOS registration, including approval and failure feedback next to the switch. The default appearance is System. Light and Dark override it. Show Character Count defaults on. Font Size applies to the source editor. Customize Formatting opens the output-style editor. Obtain version and build from the running bundle. Links in About and Open Source are explicit user actions.

**Window and appearance requirement.** The Settings command (⌘,), the main-window gear, the popover gear and the status menu should bring the same Settings window forward. A saved Light or Dark choice should apply to the first visible surface at launch and all subsequent surfaces. **Gap.** The application declares a SwiftUI Settings scene. The status menu, popover gear and primary scene’s gear route to a separately retained AppKit window. The fallback editor gear sends a Settings selector. Each Settings view owns a theme manager that loads and applies the stored choice on initialization. Opening Settings through different paths and launching into a saved override require verification. [Settings form](MarkTo/Views/SettingsView.swift) · [System settings](MarkTo/Services/AppSettings.swift) · [Appearance](MarkTo/Models/ThemeManager.swift)

**Formatting workspace.** Keep Back and Reset All in the header. The sidebar offers search within the selected category, a category picker, element selection and Reset Current Element. The detail title must identify which element will change. Keep the sample, four presets, size and weight, line spacing and code-specific character spacing reachable. Body Text is the initial element. A change saves locally and applies to subsequent conversions. The editor font-size setting and rich-text output preferences must be independently adjustable. Reset Current Element asks for confirmation. Reset All currently applies immediately.

| Output control | Baseline |
| --- | --- |
| Elements | Body, headings 1–6, bold, italic, code, blockquote and list item. Element defaults come from `TextFormatting.defaultFormatting(for:)`. Body defaults to 14 pt regular, line spacing 1.4. Code defaults to 11 pt regular, line spacing 1.3 and character spacing 0.5 pt. |
| Controls | Size stepper 8–72 pt by 1. Line spacing stepper 0.8–3.0 by 0.1. Code character spacing stepper −2.0–5.0 pt by 0.1. Editable fields sit beside steppers. Name each field and stepper by the property it changes and expose its current value. |
| Presets | Compact, Standard, Spacious and Large act on the selected element. Some adjust its current size incrementally. Preserve their actual effects when changing their presentation. |
| Selection and grouping | Baseline has a fixed blue selected row and tinted cards for preview/typography (blue), presets (purple), spacing (green) and advanced (orange). Use headings and an accessible selected state to communicate structure. Prefer semantic selection/tint for changes to these controls. |

**Layout and preview requirements.** On opening Customize Formatting, both the selection and active controls must be reachable at the actual window size, including Back. The user should be able to predict exported typography from the preview, including code’s monospaced face and italic text’s slant. **Gaps.** The Settings form is fixed at 500 × 600. Formatting requests at least 750 × 500, with a 280 pt sidebar and a detail minimum of 450 pt. Test the transition in both Settings hosts for clipping. The sample uses a SwiftUI system-font approximation with size, weight, spacing and kerning. It does not render the converter’s attributed output. Selected rows rely on visual styling, and the steppers have empty labels. Inspect spoken roles, names and values when reviewing this screen. [Formatting UI](MarkTo/Views/FormattingCustomizationView.swift) · [Formatting actions](MarkTo/ViewModels/FormattingViewModel.swift) · [Element defaults](MarkTo/Models/FormattingPreferences.swift) · [Conversion typography](MarkTo/Models/ParsingContext.swift)

## Reviewing a change

Use the cases that exercise the affected surface. Record the app build, macOS version, entry point, observed outcome and anything that could only be inspected in source.

| Exercise | Observable pass condition |
| --- | --- |
| Launch with a known disposable clipboard, paste a heading and press ⌘R | New editor is empty on launch. Paste is explicit. A rich-text destination receives the heading and a plain-text destination receives its text. The draft survives. |
| Give the main editor and popover different drafts, dismiss and reopen the popover, then export a file | Each surface retains its own text. The file action creates an RTF without changing either draft or the pasteboard. |
| Open a Markdown file while the editor already contains a draft, then cancel Save if shown | The original draft remains visible and the number of editor windows stays the same. |
| Open Settings successively using the Settings shortcut and both gears. Choose Dark, quit and reopen with the system in Light | One Settings window comes forward on each path. The first editor and the popover use the saved appearance before Settings is opened. |
| Navigate the editor and formatting controls with the keyboard and VoiceOver | Controls have distinct names and visible focus. Selection, values and results are discoverable. Escape dismisses the popover. Both editor sizes (10 and 24 pt), a long result and the Settings-to-formatting transition leave actions reachable. |
| Change appearance, accent, Increase Contrast, Reduce Transparency and Reduce Motion | The button label, drop message, result and focus remain legible against the rendered surface. Color conveys no exclusive meaning. Reduced motion suppresses the custom scaling. |
| Convert a sample using italic and code after adjusting formatting | Compare the preview with rich text pasted into a native rich-text document at the same settings. Check slant, font face, point size and spacing. |
| Export through Finder, the picker and each editor’s drop target in the signed sandbox | Existing RTFs survive sibling and selected-destination collisions. Save fallback accepts a new name. Cancel creates no file for that input. A mixed batch reports separate counts and an outcome for every source. |
| Drop a file that triggers Save recovery. Cancel once with the receiving editor visible, then repeat after closing or minimizing that editor while another stays open | The visible editor displays a neutral “Export canceled” banner. With the receiving editor closed or minimized, an informational alert displays the result. The other editor’s draft and feedback remain intact. |

Follow the existing [repository checks](AGENTS.md), [UI test cases](MarkToTests/MarkToUITests.swift) and [signed-build checklist](docs/APP_STORE_SUBMISSION_CHECKLIST.md) for their stated scopes. Update this document when a visible behavior, reusable component or interaction requirement changes. Move a gap into the baseline once the implementation and the relevant observation agree. Keep source links relative to the repository so the contract travels with a checkout.
