# Clicky - Packaging & Distribution Guide

## Overview

This guide covers how to package and distribute Clicky as a production macOS app with computer control capabilities.

---

## Prerequisites

### 1. Apple Developer Account
- **Required for**: Code signing and notarization
- **Cost**: $99/year
- **Sign up**: https://developer.apple.com/programs/

### 2. Developer Certificates
You need two certificates in Xcode:
- **Developer ID Application** - For distribution outside the Mac App Store
- **Developer ID Installer** (optional) - For creating signed .pkg installers

**To create certificates:**
1. Xcode > Settings > Accounts
2. Select your Apple ID
3. Click "Manage Certificates"
4. Click "+" and select "Developer ID Application"

---

## Step 1: Prepare for Release

### Update Version Numbers

1. Open `leanring-buddy.xcodeproj` in Xcode
2. Select the project in the navigator
3. Select the "leanring-buddy" target
4. Update:
   - **Version**: `1.0.0` (or your version)
   - **Build**: `1` (increment for each release)

### Configure Code Signing

1. In Xcode, select the target
2. Go to "Signing & Capabilities"
3. Set:
   - **Team**: Your Apple Developer Team
   - **Signing Certificate**: Developer ID Application
   - **Provisioning Profile**: Automatic

### Verify Entitlements

Check `leanring-buddy.entitlements` includes:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- Required for screen recording -->
    <key>com.apple.security.device.camera</key>
    <false/>
    
    <!-- Required for microphone access -->
    <key>com.apple.security.device.audio-input</key>
    <true/>
    
    <!-- Required for computer control -->
    <key>com.apple.security.automation.apple-events</key>
    <true/>
    
    <!-- Hardened runtime -->
    <key>com.apple.security.cs.allow-jit</key>
    <true/>
    <key>com.apple.security.cs.allow-unsigned-executable-memory</key>
    <true/>
    <key>com.apple.security.cs.disable-library-validation</key>
    <true/>
</dict>
</plist>
```

### Update Info.plist Descriptions

Ensure these keys are user-friendly:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>Clicky needs microphone access for voice commands.</string>

<key>NSScreenCaptureUsageDescription</key>
<string>Clicky needs to capture your screen to see what you're working on and provide contextual help.</string>

<key>NSAppleEventsUsageDescription</key>
<string>Clicky needs to control applications to perform actions you request via voice commands.</string>

<key>NSSystemAdministrationUsageDescription</key>
<string>Clicky needs system control to click, type, and manage applications on your behalf.</string>
```

---

## Step 2: Archive the App

### Create Archive

1. In Xcode, select **Product > Archive**
2. Wait for the build to complete
3. The Organizer window will open automatically

### Validate Archive

1. In the Organizer, select your archive
2. Click **Validate App**
3. Choose:
   - **App Store Connect**: NO (we're distributing outside Mac App Store)
   - **Developer ID**: YES
4. Click **Validate**
5. Wait for validation to complete

---

## Step 3: Export for Distribution

### Export Archive

1. In the Organizer, click **Distribute App**
2. Select **Developer ID**
3. Choose **Export** (not Upload)
4. Select:
   - ☑️ **Re-sign**: Developer ID Application
   - ☑️ **Include bitcode**: NO
   - ☑️ **Strip Swift symbols**: YES
   - ☑️ **Upload your app's symbols**: YES (for crash reports)
5. Choose export location: `/path/to/export/folder`
6. Click **Export**

You'll get a folder containing:
```
Clicky.app
Clicky.app.dSYM (debug symbols)
ExportOptions.plist
```

---

## Step 4: Notarize the App

**Why**: macOS Gatekeeper requires notarization for apps distributed outside the Mac App Store.

### Method 1: Using Xcode (Recommended)

Xcode 13+ automatically submits for notarization during export if you:
1. Enable "Notarize App" during export
2. Sign in with your Apple ID in Xcode

### Method 2: Manual Notarization (Advanced)

```bash
# 1. Create app-specific password
# Go to appleid.apple.com > Security > App-Specific Passwords

# 2. Store credentials
xcrun notarytool store-credentials "notarytool-profile" \
  --apple-id "your-email@example.com" \
  --team-id "YOUR_TEAM_ID" \
  --password "xxxx-xxxx-xxxx-xxxx"

# 3. Create a ZIP of the app
cd /path/to/export/folder
ditto -c -k --keepParent Clicky.app Clicky.zip

# 4. Submit for notarization
xcrun notarytool submit Clicky.zip \
  --keychain-profile "notarytool-profile" \
  --wait

# 5. If successful, staple the notarization ticket
xcrun stapler staple Clicky.app

# 6. Verify
xcrun stapler validate Clicky.app
spctl -a -v Clicky.app
```

Expected output:
```
Clicky.app: accepted
source=Notarized Developer ID
```

---

## Step 5: Create Distribution Package

### Option A: DMG Installer (Recommended)

**Using create-dmg (easiest):**

```bash
# Install create-dmg
brew install create-dmg

# Create DMG
create-dmg \
  --volname "Clicky" \
  --volicon "path/to/AppIcon.icns" \
  --window-pos 200 120 \
  --window-size 600 400 \
  --icon-size 100 \
  --icon "Clicky.app" 175 190 \
  --hide-extension "Clicky.app" \
  --app-drop-link 425 190 \
  --background "path/to/background.png" \
  "Clicky-1.0.0.dmg" \
  "Clicky.app"

# Notarize the DMG
xcrun notarytool submit Clicky-1.0.0.dmg \
  --keychain-profile "notarytool-profile" \
  --wait

# Staple
xcrun stapler staple Clicky-1.0.0.dmg
```

**Manual DMG creation:**

```bash
# Create temporary DMG
hdiutil create -size 200m -fs HFS+ -volname "Clicky" temp.dmg

# Mount it
hdiutil attach temp.dmg

# Copy app
cp -R Clicky.app /Volumes/Clicky/
ln -s /Applications /Volumes/Clicky/Applications

# Unmount
hdiutil detach /Volumes/Clicky

# Convert to compressed, read-only DMG
hdiutil convert temp.dmg -format UDZO -o Clicky-1.0.0.dmg
rm temp.dmg

# Notarize and staple (same as above)
```

### Option B: ZIP Archive (Simplest)

```bash
# Create ZIP
cd /path/to/export/folder
ditto -c -k --keepParent Clicky.app Clicky-1.0.0.zip

# Notarize
xcrun notarytool submit Clicky-1.0.0.zip \
  --keychain-profile "notarytool-profile" \
  --wait

# Note: ZIP files can't be stapled, but notarization is enough
```

### Option C: PKG Installer (Advanced)

```bash
# Build installer package
productbuild --component Clicky.app /Applications \
  --sign "Developer ID Installer: Your Name (TEAM_ID)" \
  Clicky-1.0.0.pkg

# Notarize
xcrun notarytool submit Clicky-1.0.0.pkg \
  --keychain-profile "notarytool-profile" \
  --wait

# Staple
xcrun stapler staple Clicky-1.0.0.pkg
```

---

## Step 6: Test Installation

### Test on a Clean Mac

1. Create a new macOS user account (System Settings > Users & Groups)
2. Log in as that user
3. Download/copy your distribution package
4. Install Clicky
5. Launch and verify:
   - App launches without warnings
   - Permission dialogs appear correctly
   - Computer control works
   - No crashes

### Common Issues

**"Clicky is damaged and can't be opened"**
- App wasn't notarized or notarization ticket wasn't stapled
- Solution: Re-notarize and staple

**"Clicky can't be opened because it is from an unidentified developer"**
- App wasn't code-signed with Developer ID
- Solution: Re-sign with Developer ID certificate

**Computer control doesn't work**
- System & App Protection Override permission not granted
- Solution: User needs to enable in System Settings

---

## Step 7: Distribution

### Self-Hosting

Upload to your server and provide download link:

```html
<a href="https://yoursite.com/downloads/Clicky-1.0.0.dmg">
  Download Clicky for macOS
</a>
```

### GitHub Releases

```bash
# Create release on GitHub
gh release create v1.0.0 \
  --title "Clicky v1.0.0" \
  --notes "Release notes here" \
  Clicky-1.0.0.dmg
```

### Sparkle Auto-Updates (Optional)

For automatic updates, integrate Sparkle framework:

1. Add Sparkle to your project (already included via SPM)
2. Configure in `Info.plist`:

```xml
<key>SUFeedURL</key>
<string>https://yoursite.com/appcast.xml</string>
<key>SUPublicDSAKeyFile</key>
<string>dsa_pub.pem</string>
<key>SUEnableAutomaticChecks</key>
<true/>
```

3. Generate appcast:

```bash
# Generate signing keys
./Sparkle.framework/Resources/generate_keys

# Create appcast.xml
./Sparkle.framework/Resources/generate_appcast /path/to/releases
```

---

## Step 8: Post-Release

### Monitor Crashes

1. Download crash reports from Xcode Organizer
2. Symbolicate using the .dSYM file you exported
3. Fix critical issues and release updates

### Analytics

Clicky includes PostHog analytics. Monitor:
- User adoption
- Feature usage (computer control, voice commands)
- Error rates

### User Feedback

Monitor feedback channels:
- GitHub Issues
- Twitter/X DMs (@farzatv)
- Email support

---

## Checklist

Before releasing:

- [ ] Version number updated
- [ ] Code signing configured (Developer ID)
- [ ] All entitlements correct
- [ ] Info.plist descriptions user-friendly
- [ ] Archive validates successfully
- [ ] App exported and notarized
- [ ] DMG/ZIP created and notarized
- [ ] Tested on clean Mac
- [ ] All permissions work correctly
- [ ] Computer control tested
- [ ] Release notes written
- [ ] Download page ready
- [ ] Analytics configured
- [ ] Sparkle updates configured (optional)

---

## Troubleshooting

### Notarization Failed

Check the logs:

```bash
xcrun notarytool log <submission-id> \
  --keychain-profile "notarytool-profile"
```

Common issues:
- **Hardened runtime**: Enable in Xcode > Signing & Capabilities > Hardened Runtime
- **Code signing issues**: Ensure all frameworks and plugins are signed
- **Entitlements**: Remove unused entitlements

### App Won't Launch

```bash
# Check code signature
codesign -dvvv Clicky.app

# Check notarization
spctl -a -vv Clicky.app

# Check for issues
codesign --verify --deep --strict --verbose=2 Clicky.app
```

### Computer Control Permission Issues

The app requires:
1. **Accessibility** permission (automatically prompted)
2. **Screen Recording** permission (automatically prompted)
3. **System & App Protection Override** permission (manual enable in System Settings)

Add clear instructions in your README for enabling these permissions.

---

## Resources

- [Apple Code Signing Guide](https://developer.apple.com/support/code-signing/)
- [Notarization Documentation](https://developer.apple.com/documentation/security/notarizing_macos_software_before_distribution)
- [Sparkle Framework](https://sparkle-project.org/)
- [create-dmg Tool](https://github.com/create-dmg/create-dmg)

---

## Summary

Your app is now ready for distribution! The key steps are:

1. **Sign** with Developer ID certificate
2. **Notarize** with Apple
3. **Package** as DMG or ZIP
4. **Test** on a clean Mac
5. **Distribute** via your chosen method

The computer control features work perfectly once users enable the System & App Protection Override permission in System Settings.
