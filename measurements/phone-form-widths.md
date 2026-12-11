# Screen sizes of the iPhone 18 Pro and Pro Max simulators

This record holds the portrait size of the two plain phone forms of `phone-forms-and-mockup-size`. Re-measure after a new Xcode adds or changes a device type.

**Status:** read 2026-12-09 at about 20:25 CST from the simulator device types of Xcode 27.2 (build 27B52). No simulator was booted, and no app window was read.

## How to re-measure

Each device type states its screen in pixels and its scale. Points are pixels divided by the scale.

```
cd /Library/Developer/CoreSimulator/Profiles/DeviceTypes
plutil -p "iPhone 18 Pro.simdevicetype/Contents/Resources/capabilities.plist" | grep main-screen
plutil -p "iPhone 18 Pro Max.simdevicetype/Contents/Resources/capabilities.plist" | grep main-screen
```

## Figures

| Device type | Pixels | Scale | Points |
| --- | --- | --- | --- |
| iPhone 18 Pro | 1206 by 2622 | 3 | 402 by 874 |
| iPhone 18 Pro Max | 1320 by 2868 | 3 | 440 by 956 |

Xcode 27.2 has no device type named plain "iPhone 18". The Duo's sizes are in `duo-fold-and-keyboard`.

**Holds while:** Xcode's two device types state these pixels and this scale.
