# MarkTo - Mac App Store Submission Checklist

## ✅ Completed App Store Preparation Tasks

### 1. App Configuration & Metadata
- ✅ **Bundle Identifier**: Updated to `com.attachdesign.markto`
- ✅ **App Name**: Renamed from "MarkToRTF" to "MarkTo"
- ✅ **Version**: Managed in [Version.xcconfig](../MarkTo/Version.xcconfig)
- ✅ **Copyright**: Added "© 2025 Attach Design"

### 2. Info.plist Compliance
- ✅ **CFBundleIdentifier**: `com.attachdesign.markto`
- ✅ **CFBundleName**: MarkTo
- ✅ **CFBundleDisplayName**: MarkTo
- ✅ **CFBundleVersion and CFBundleShortVersionString**: Resolved when building the app
- ✅ **LSMinimumSystemVersion**: 13.0
- ✅ **LSUIElement**: false. The Dock icon preference controls the activation policy at runtime.
- ✅ **NSHumanReadableCopyright**: © 2025 Attach Design
- ✅ **ITSAppUsesNonExemptEncryption**: false
- ✅ **NSPrivacyAccessedAPITypes**: Configured for UserDefaults usage

### 3. Document Type Support
- ✅ **CFBundleDocumentTypes**: Configured for Markdown files
- ✅ **Supported Extensions**: .md and .markdown
- ✅ **Document Role**: Viewer

### 4. Entitlements Configuration
- ✅ **App Sandbox**: Enabled (`com.apple.security.app-sandbox`)
- ✅ **Hardened Runtime**: Configured for Release builds
- ✅ **Network**: Local conversion with Settings links opened in the default browser
- ✅ **File Access**: User-selected read/write files (`com.apple.security.files.user-selected.read-write`)
- ✅ **Development Entitlements**: Separate file for Debug builds
- ✅ **App Store Entitlements**: `MarkTo-AppStore.entitlements` for distribution

### 5. Privacy & Security
- ✅ **Privacy Policy**: Created comprehensive policy document
- ✅ **Data Collection**: Minimal - only local user preferences
- ✅ **Network Usage**: None - purely local processing
- ✅ **Privacy Manifest**: Bundled from [PrivacyInfo.xcprivacy](../MarkTo/PrivacyInfo.xcprivacy)

### 6. Build Configuration
- ✅ **Debug Build**: Working and tested
- ✅ **Release Build**: Working with optimizations
- ✅ **Code Signing**: Configured for both development and distribution
- ✅ **Symbol Generation**: dSYM files generated for Release builds

### 7. User Interface & Accessibility
- ✅ **Menu Bar Integration**: Custom icon with template rendering
- ✅ **Modern SwiftUI**: Form-based settings with native appearance
- ✅ **Dynamic Layout**: Proper window sizing and message display
- ✅ **About Section**: Version info, copyright, and developer links

### 8. Functionality Testing
- ✅ **Markdown Conversion**: RTF output working correctly
- ✅ **Clipboard Integration**: Copy to clipboard functionality
- ✅ **Settings Persistence**: User preferences saved locally
- ✅ **Menu Bar Behavior**: Proper show/hide and click handling

## 📋 Next Steps for App Store Submission

### 1. App Store Connect Setup
1. **Create App Record**:
   - Bundle ID: `com.attachdesign.markto`
   - App Name: "MarkTo"
   - Category: Productivity
   - Age Rating: 4+ (No objectionable content)

2. **App Information**:
   - **Description**: "MarkTo is a lightweight macOS menu bar app for quickly converting Markdown text to Rich Text Format (RTF). Simply paste your Markdown, click convert, and the RTF is automatically copied to your clipboard."
   - **Keywords**: markdown, rtf, converter, menubar, productivity, text, formatting
   - **Support URL**: Your support website
   - **Marketing URL**: Your product website (optional)

3. **Pricing**: Free (recommended for initial launch)

### 2. Required Assets
1. **App Icon**: Already configured - verify all sizes in Assets.xcassets
2. **Screenshots**: Create screenshots showing:
   - Menu bar integration
   - Markdown input window
   - Settings panel
   - Conversion process
3. **App Preview** (optional): Short video demonstration

### 3. Distribution Build
Follow the [App Store submission guide](APP_STORE_SUBMISSION_GUIDE.md) and use the sandboxed `MarkTo-AppStore` scheme.

### 4. Pre-Submission Testing
- [ ] Run the standalone and native unit tests and verify both unsigned builds.
- [ ] Test the signed App Store build, including permission fallback and cancellation.
- [ ] Verify that launch leaves the clipboard alone and explicit conversion writes rich text and plain text.
- [ ] Verify Finder, menu-bar picker, and drop exports preserve existing files and editor drafts.

### 5. Submission Checklist
- [ ] Upload build via Xcode or Transporter
- [ ] Complete App Store Connect metadata
- [ ] Add screenshots and descriptions
- [ ] Submit for review

## 🔧 Technical Specifications

**Minimum macOS Version**: 13.0 (Ventura)
**Architecture**: Apple Silicon (arm64) and Intel (x86_64)
**Size**: ~2-3 MB (estimated)
**Dependencies**: None (uses system frameworks only)
**Sandbox**: Full App Store sandbox compliance
**Network**: No network access required

## 📞 Support Information

**Developer**: Attach Design
**Privacy Policy**: See [PrivacyPolicy.md](PrivacyPolicy.md)
**Contact**: [Your support email]
