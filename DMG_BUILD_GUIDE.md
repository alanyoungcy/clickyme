# Clicky - DMG Release Build Guide

**Goal:** Create a distributable DMG for Clicky with computer control and intent detection features.

---

## Pre-Release Checklist

Before building, verify everything is ready:

### 1. Code Quality
- [x] ✅ Intent detection implemented
- [x] ✅ Computer control working
- [x] ✅ New app icon applied
- [x] ✅ Code cleanup done
- [x] ✅ Build succeeds

### 2. Version & Identity
- [ ] Update version number
- [ ] Update bundle identifier (if needed)
- [ ] Configure code signing
- [ ] Add release notes

### 3. User Documentation
- [ ] Add System & App Protection Override instructions
- [ ] Create README for users
- [ ] Prepare quick start guide

---

## Step 1: Update Version & Build Info

### Update Version Number

1. Open project in Xcode
2. Select project in Project Navigator
3. Select "leanring-buddy" target
4. Under "General" tab:
   - **Version**: `1.0.0` (or your version)
   - **Build**: `1` (increment for each release)

### Update App Name (Optional)

Currently the app is called "leanring-buddy" internally. If you want to rename it to "Clicky":

**In Xcode:**
1. Project Settings > General
2. **Display Name**: `Clicky`
3. **Bundle Name**: `Clicky`

This keeps the technical name but shows "Clicky" to users.

---

## Step 2: Configure Code Signing

### For Testing (No Distribution)

If you just want a DMG for yourself or friends (not public release):

1. Xcode > Project Settings > Signing & Capabilities
2. **Team**: Your Apple ID (free account works)
3. **Signing Certificate**: Development
4. **Automatically manage signing**: ✅ Checked

**Limitation:** Others will see "unidentified developer" warning

### For Public Distribution (Recommended)

Required: Apple Developer Account ($99/year)

1. Xcode > Project Settings > Signing & Capabilities
2. **Team**: Your paid Apple Developer Team
3. **Signing Certificate**: Developer ID Application
4. **Automatically manage signing**: ✅ Checked

**Benefit:** App will be notarized and users won't see warnings

**Don't have a Developer Account yet?** That's okay - you can still build and test. I'll show you how to distribute unsigned for now.

---

## Step 3: Build Release Version

### Archive the App

1. In Xcode, select **Product > Archive**
2. Wait for build to complete (2-3 minutes)
3. Organizer window opens automatically

### Export the App

**Option A: For Testing (No Developer Account)**

1. In Organizer, select your archive
2. Click **"Distribute App"**
3. Select **"Copy App"**
4. Choose export location
5. Click **"Export"**

You'll get: `Clicky.app` (ready to package in DMG)

**Option B: For Distribution (With Developer Account)**

1. In Organizer, select your archive
2. Click **"Distribute App"**
3. Select **"Developer ID"**
4. Select **"Export"** (not Upload)
5. Configure options:
   - ☑️ Re-sign: Developer ID Application
   - ☑️ Upload symbols: Yes (for crash reports)
   - ☑️ Manage version and build: Automatically
6. Click **"Next"** and **"Export"**
7. Choose export location

You'll get: `Clicky.app` + debug symbols (ready for notarization)

---

## Step 4: Create README for Users

Before packaging, create a README that explains the permissions:

**Create: `README.txt`**

```
CLICKY - AI Voice Companion for macOS

VERSION: 1.0.0

WHAT IS CLICKY?

Clicky is your friendly AI companion that lives in the macOS menu bar. 
Talk to Clicky using voice commands (Ctrl+Option) and it can:

• Answer questions by searching the web
• Control your Mac (click, type, open apps)
• See your screen and provide contextual help

INSTALLATION:

1. Copy Clicky.app to your Applications folder
2. Launch Clicky
3. Grant permissions when prompted:
   - Accessibility (required)
   - Screen Recording (required)
   - Microphone (required)

IMPORTANT - Enable Computer Control:

For Clicky to control your Mac (click buttons, type text, open apps), 
you must enable one additional permission:

1. Open System Settings
2. Go to Privacy & Security > System & App Protection Override
3. Find "Clicky" in the list
4. Turn ON the toggle next to Clicky
5. Restart Clicky

Without this permission, Clicky can see and talk, but cannot control your Mac.

USAGE:

1. Click the Clicky icon in the menu bar
2. Hold Ctrl+Option and speak your command
3. Release when done speaking

Examples:
- "what is TypeScript?" (searches and explains)
- "open Safari" (launches Safari)
- "explain this error" (analyzes your screen)

SETTINGS:

• Computer Control: Enable/disable Mac control
• Voice: Configure language (English, Cantonese, Mandarin)
• API Keys: Configure your LLM and voice services

FEEDBACK:

Have feedback? DM @farzatv on Twitter/X

---

Clicky v1.0.0
Built with ❤️ by [Your Name]
```

---

## Step 5: Create DMG

### Quick Method: Using create-dmg (Recommended)

Install create-dmg (if not already installed):

```bash
brew install create-dmg
```

Create DMG with background and app icon:

```bash
# Navigate to export folder
cd /path/to/exported/Clicky.app/..

# Create DMG
create-dmg \
  --volname "Clicky" \
  --volicon "Clicky.app/Contents/Resources/AppIcon.icns" \
  --window-pos 200 120 \
  --window-size 600 400 \
  --icon-size 100 \
  --icon "Clicky.app" 175 190 \
  --hide-extension "Clicky.app" \
  --app-drop-link 425 190 \
  --no-internet-enable \
  "Clicky-1.0.0.dmg" \
  "Clicky.app"
```

This creates a nice DMG with:
- Drag Clicky.app to Applications link
- Proper window size and icon placement
- Professional appearance

### Manual Method: Using Disk Utility

If you prefer manual control:

```bash
# 1. Create temporary DMG
hdiutil create -size 300m -fs HFS+ -volname "Clicky" /tmp/clicky-temp.dmg

# 2. Mount it
hdiutil attach /tmp/clicky-temp.dmg

# 3. Copy app
cp -R Clicky.app /Volumes/Clicky/

# 4. Copy README
cp README.txt /Volumes/Clicky/

# 5. Create Applications symlink
ln -s /Applications /Volumes/Clicky/Applications

# 6. Customize (optional)
# Open /Volumes/Clicky in Finder
# Arrange icons as you like
# Set background image (optional)

# 7. Unmount
hdiutil detach /Volumes/Clicky

# 8. Convert to compressed, read-only DMG
hdiutil convert /tmp/clicky-temp.dmg -format UDZO -o Clicky-1.0.0.dmg

# 9. Cleanup
rm /tmp/clicky-temp.dmg
```

---

## Step 6: Test Installation

**Critical: Test on a clean Mac or new user account**

### Create Test User (Recommended)

1. System Settings > Users & Groups
2. Add new user (Standard account)
3. Log out and log in as test user
4. Mount your DMG
5. Install and test Clicky

### Installation Test Checklist

- [ ] DMG mounts without errors
- [ ] Clicky.app can be dragged to Applications
- [ ] App launches without "damaged" warning
- [ ] Permission dialogs appear correctly
- [ ] Voice input works
- [ ] Computer control works (after enabling System & App Protection Override)
- [ ] Web search works
- [ ] No crashes

### Common Issues

**"Clicky is damaged and can't be opened"**
- **Cause**: App not code-signed or notarized
- **Fix**: Users can bypass: Right-click > Open (shows "Open" option)
- **Proper fix**: Get Developer ID and notarize

**"Clicky can't be opened because it is from an unidentified developer"**
- **Cause**: App not signed with Developer ID
- **Fix**: Right-click > Open (one-time bypass)
- **Proper fix**: Sign with Developer ID certificate

**Computer control doesn't work**
- **Cause**: System & App Protection Override not enabled
- **Fix**: Clear instructions in README and app UI

---

## Step 7: Notarization (Optional - Requires Paid Developer Account)

If you have Apple Developer account, notarize for best user experience:

### Store Credentials

```bash
xcrun notarytool store-credentials "notarytool-profile" \
  --apple-id "your-email@example.com" \
  --team-id "YOUR_TEAM_ID" \
  --password "xxxx-xxxx-xxxx-xxxx"
```

(Password is app-specific password from appleid.apple.com)

### Submit DMG for Notarization

```bash
xcrun notarytool submit Clicky-1.0.0.dmg \
  --keychain-profile "notarytool-profile" \
  --wait
```

Wait 5-10 minutes for Apple to scan and approve.

### Staple Notarization Ticket

```bash
xcrun stapler staple Clicky-1.0.0.dmg
```

### Verify

```bash
xcrun stapler validate Clicky-1.0.0.dmg
spctl -a -vv Clicky-1.0.0.dmg
```

Should show: "source=Notarized Developer ID"

---

## Step 8: Distribute

### Upload Options

1. **Your Website**
   - Upload Clicky-1.0.0.dmg
   - Provide download link
   - Add installation instructions

2. **GitHub Releases**
   ```bash
   gh release create v1.0.0 \
     --title "Clicky v1.0.0" \
     --notes "First public release with computer control!" \
     Clicky-1.0.0.dmg
   ```

3. **Direct Sharing**
   - Share DMG via Google Drive, Dropbox, etc.
   - Share with beta testers

### Marketing Materials

Prepare:
- Screenshots of Clicky in action
- Demo video showing voice commands
- Feature list
- System requirements (macOS 13.0+)

---

## Quick Start Script

Save this as `build-dmg.sh` for easy building:

```bash
#!/bin/bash

echo "🚀 Building Clicky DMG..."

# Configuration
APP_NAME="Clicky"
VERSION="1.0.0"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"

# Check if Clicky.app exists
if [ ! -d "$APP_NAME.app" ]; then
    echo "❌ Error: $APP_NAME.app not found!"
    echo "   Export from Xcode first (Product > Archive > Export)"
    exit 1
fi

# Check if create-dmg is installed
if ! command -v create-dmg &> /dev/null; then
    echo "📦 Installing create-dmg..."
    brew install create-dmg
fi

# Create README if doesn't exist
if [ ! -f "README.txt" ]; then
    echo "📄 Creating README.txt..."
    cat > README.txt << 'EOF'
CLICKY - AI Voice Companion

Installation:
1. Drag Clicky to Applications folder
2. Launch Clicky
3. Grant permissions when prompted
4. Enable System & App Protection Override in System Settings

Usage:
Hold Ctrl+Option and speak your command

For more info, visit: [your website]
EOF
fi

# Create DMG
echo "📀 Creating DMG..."
create-dmg \
  --volname "$APP_NAME" \
  --window-pos 200 120 \
  --window-size 600 400 \
  --icon-size 100 \
  --icon "$APP_NAME.app" 175 190 \
  --hide-extension "$APP_NAME.app" \
  --app-drop-link 425 190 \
  --no-internet-enable \
  "$DMG_NAME" \
  "$APP_NAME.app"

if [ $? -eq 0 ]; then
    echo "✅ DMG created successfully: $DMG_NAME"
    echo ""
    echo "📊 File size: $(du -h "$DMG_NAME" | cut -f1)"
    echo ""
    echo "Next steps:"
    echo "1. Test the DMG on a clean Mac/user account"
    echo "2. If you have Developer ID, notarize it"
    echo "3. Upload and share!"
else
    echo "❌ Failed to create DMG"
    exit 1
fi
```

Usage:
```bash
chmod +x build-dmg.sh
./build-dmg.sh
```

---

## Summary: Your Release Workflow

1. ✅ **Clean Build** - Cmd+Shift+K, then Cmd+B
2. ✅ **Archive** - Product > Archive
3. ✅ **Export** - Distribute App > Copy/Developer ID
4. ✅ **Create README** - Installation instructions
5. ✅ **Package DMG** - Use create-dmg or manual method
6. ⚠️ **Notarize** (optional) - If you have Developer ID
7. ✅ **Test** - On clean Mac or new user
8. ✅ **Distribute** - Upload and share!

---

## Need Help With?

- **Code Signing**: I can guide you through Apple Developer setup
- **Notarization**: I can help set up notarytool
- **DMG Customization**: I can help create custom backgrounds
- **Distribution Strategy**: Where and how to share your app

**Ready to build?** Let me know which approach you want to take:
1. **Quick release** (unsigned, for testing/friends)
2. **Professional release** (signed + notarized, for public)
