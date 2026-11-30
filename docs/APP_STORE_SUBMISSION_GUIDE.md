# MarkTo - Mac App Store Submission Guide

## ✅ Pre-Submission Checklist

### 📋 **Project configuration**

#### 1. **Info.plist Configuration**
- ✅ **Bundle Identifier**: `com.attachdesign.markto` (registered domain)
- ✅ **Version Numbers**: Set in [Version.xcconfig](../MarkTo/Version.xcconfig) and checked in the built app
- ✅ **App Category**: `public.app-category.productivity`
- ✅ **Minimum System Version**: macOS 13.0
- ✅ **Privacy API Usage Declaration**: UserDefaults usage declared
- ✅ **Document Types**: Markdown file support (.md, .markdown)
- ✅ **Copyright**: Proper Attach.design attribution
- ✅ **Encryption Declaration**: ITSAppUsesNonExemptEncryption = false

#### 2. **App Sandbox & Entitlements**
- ✅ **App Sandbox**: Enabled (`com.apple.security.app-sandbox`)
- ✅ **File Access**: User-selected read/write files
- ✅ **Network Access**: Settings links open in the default browser. Conversion runs offline.
- ✅ **Security Settings**: Hardened runtime compatible

#### 3. **Assets & Icons**
- ✅ **App Icon**: Complete icon set (16px to 1024px)
- ✅ **Menu Bar Icon**: Custom branded icon
- ✅ **High-Resolution Support**: NSHighResolutionCapable = true

#### 4. **Privacy & Compliance**
- ✅ **Privacy Policy**: Created and accessible
- ✅ **Data Collection**: None (explicitly documented)
- ✅ **Local Processing**: All operations happen offline
- ✅ **No Third-Party Services**: No analytics or tracking

### 🚀 **Next Steps for App Store Submission**

#### 1. **Apple Developer Account Setup**
- Ensure you have an active Apple Developer Program membership
- Sign into the Apple Developer team that owns `com.attachdesign.markto` in Xcode Settings → Accounts.
- Compare the build number in [Version.xcconfig](../MarkTo/Version.xcconfig) with the latest uploaded build.

#### 2. **Code Signing & Provisioning**
Select the owning team in the App Store configuration. Validate the signed archive in Xcode Organizer before uploading.

#### 3. **Build for Distribution**
Use the [App Store archive command in the README](../README.md#build-from-source). In Xcode Organizer, select the signed archive, run Validate App, and use Distribute App → App Store Connect when ready to upload.

#### 4. **App Store Connect Configuration**
- **App Name**: MarkTo
- **Category**: Productivity
- **Keywords**: markdown, rtf, converter, text, editor, productivity
- **Description**: "A lightweight, fast Markdown to RTF converter for macOS"
- **Screenshots**: Required in multiple sizes
- **Privacy Policy URL**: https://MarkTo.attach.design/privacy.html

#### 5. **Testing Requirements**
- [ ] Test the signed sandboxed build through Finder, the menu-bar picker, and both editor drop targets.
- [ ] Exercise the Save panel fallback and cancellation from a source folder that requires destination permission.
- [ ] Verify that existing exports and editor drafts survive file conversion.
- [ ] Verify clipboard conversion and draft retention after reopening the popover.

### 📱 **App Store Listing Information**

#### **Suggested App Description**
```
MarkTo - Effortless Markdown to RTF Conversion

Transform your Markdown documents into Rich Text Format (RTF) with just one click. MarkTo is designed for writers, developers, and anyone who works with Markdown and needs clean RTF output.

Features:
• Lightning-fast Markdown to RTF conversion
• Clean, distraction-free interface
• Menu bar integration for quick access
• Supports standard Markdown syntax
• Automatic clipboard copying
• Privacy-focused - all processing happens locally
• No internet connection required

Perfect for:
- Converting documentation for word processors
- Preparing formatted text for presentations
- Cross-platform document compatibility
- Quick text formatting tasks

MarkTo respects your privacy. No data is collected, tracked, or transmitted. All conversions happen entirely on your device.
```

#### **Keywords**
```
markdown, rtf, converter, text, editor, productivity, writer, developer, format, document
```

#### **Support Information**
- **Support URL**: https://attach.design
- **Marketing URL**: https://MarkTo.attach.design
- **Privacy Policy**: https://MarkTo.attach.design/privacy.html

### 🔧 **Technical Specifications**
- **Supported Architectures**: Apple Silicon (arm64), Intel (x86_64)
- **Minimum macOS**: 13.0 (Ventura)
- **App Size**: ~2MB (estimated)
- **Languages**: English (primary)

### 📋 **Final Checklist Before Submission**

- [ ] Test app thoroughly on clean macOS installation
- [ ] Verify all menu bar functionality
- [ ] Test Markdown file opening/processing
- [ ] Confirm privacy policy is accessible
- [ ] Check app icons display correctly at all sizes
- [ ] Verify app works without internet connection
- [ ] Test on both Apple Silicon and Intel Macs (if supporting both)
- [ ] Review App Store Review Guidelines compliance
- [ ] Prepare app screenshots for App Store listing
- [ ] Set up TestFlight for beta testing (optional but recommended)

### 🎯 **Revenue & Pricing Strategy**
Consider these pricing models:
- **Free**: Build user base, simple conversion tool
- **Paid ($2.99-$4.99)**: Premium utility pricing
- **Freemium**: Basic free, premium features paid

### 📞 **Support & Contact**
- **Developer**: Attach.design
- **Support Email**: support@attach.design
- **Website**: https://attach.design
