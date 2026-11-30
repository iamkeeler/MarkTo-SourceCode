# MarkTo Mac App Store release checklist

Use the existing [MarkTo listing](https://apps.apple.com/us/app/markto/id6748564673?mt=12) for the macOS app with bundle ID `com.attachdesign.markto`. The release version and build come from [Version.xcconfig](../MarkTo/Version.xcconfig). MarkTo targets macOS 13 Ventura or later. Use the `MarkTo-AppStore` scheme and [App Store sandbox entitlements](../MarkTo/MarkTo-AppStore.entitlements).

## Verify the release candidate

- [ ] Run `bash scripts/check-macos.sh` and record the commit, test results, version, build and architectures. This verifies the two unsigned archives.
- [ ] Test the signed sandboxed app on a disposable clipboard. Verify that launch leaves the clipboard untouched, ⌘R offers both rich text and plain text, and the draft remains editable.
- [ ] Enable Convert on Paste, paste into each editor, and verify the clipboard output and selection undo. Disable the setting and confirm that pasting waits for manual conversion.
- [ ] Export through Finder, the menu-bar picker and both editor drop targets. Verify that existing RTF files and drafts survive.
- [ ] Exercise Save recovery, a collision at a chosen destination, cancellation and mixed-batch feedback. Follow the closed-editor result case in the [design review checks](../design.md#reviewing-a-change).

## Prepare the existing app record

- [ ] Sign into the owning Apple Developer team in Xcode. Check the newest uploaded build in App Store Connect before choosing the build number.
- [ ] Review the existing app’s description, screenshots, privacy disclosures and support details. Confirm that the [published privacy policy](https://markto.attach.design/privacy.html) responds and that the [marketing site](https://markto.attach.design/) states the same minimum macOS version as the app bundle.
- [ ] Use [CHANGELOG.md](../CHANGELOG.md) for the version’s “What’s New” copy.
- [ ] Sign and validate the App Store archive in Xcode Organizer. Follow the [submission guide](APP_STORE_SUBMISSION_GUIDE.md) for the distribution steps.
- [ ] Upload the validated archive, wait for processing, and attach that build to the macOS version. Check the release option and version metadata before submitting for review.

The [release workflow](../.github/workflows/release.yml) covers the Developer ID DMG distributed through GitHub Releases.
