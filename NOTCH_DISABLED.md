# Notch Mode Disabled

## Issue
Notch mode was causing multiple sheet presentation conflicts:
```
Currently, only presenting a single sheet is supported.
The next sheet will be presented when the currently presented sheet gets dismissed.
```

## Fix
1. ✅ Disabled NotchManager initialization in AppDelegate
2. ✅ Set isNotchModeEnabled = false by default
3. ✅ Commented out setupNotchWindow()

## Impact
- Notch indicator will not show
- App uses menu bar only (original design)
- No sheet presentation conflicts
- Settings still has notch toggle (but won't activate)

## Future
Notch can be re-enabled once sheet conflicts are resolved by:
1. Using different presentation style (not sheet)
2. Or managing sheet presentation queue
3. Or using separate window hierarchy

For now: **Menu bar mode only** ✅
