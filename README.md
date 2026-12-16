# Hush

A tiny app for controlling **soundcore R60i NC** earbuds: a macOS menu bar app, plus a matching Android app.

- **Sound modes**: noise cancelling (adaptive, manual strength 1–5, or scene: transport/outdoor/indoor), normal, transparency (full or vocal), wind noise reduction, spatial audio (music/movie/gaming)
- **EQ**: 8 profiles tuned for the R60i NC's stock sound, all 22 built-in presets, and a draggable 8-band custom EQ
- **Touch controls**: remap single, double and triple tap and press & hold on each earbud
- **Settings**: dual connection, LDAC, touch tone, low battery prompt, auto power off, volume limit
- **Battery**: left, right and case levels in the panel and the menu bar
- **Three themes**: Clean, Neo Brutal, and Vintage (1930s cartoon: sepia, hand-inked outlines, squashy buttons)
- **Connect pop-up**: an AirPods-style banner with battery levels when the earbuds connect

> Only the R60i NC (model D1202) is supported. Other soundcore models use different packet layouts, so Hush would misread them.

## Build

Requires macOS 14+ and the Swift toolchain (Command Line Tools are enough).

```sh
./build.sh
```

This builds a release binary, wraps it in `Hush.app`, ad-hoc signs it, installs it to `/Applications` and launches it. On first launch macOS asks for Bluetooth access.

Pair the earbuds in System Settings → Bluetooth first. Hush finds them, opens their control channel, and reconnects automatically whenever they connect. Close the soundcore app on your phone if Hush can't connect, because the earbuds accept only one controller at a time.

To regenerate the app icon: `swift scripts/make_icon.swift`

## Android

The same app, with the same features, the Clean and Neo Brutal themes and an in-app connect banner, is in `android/` (Kotlin + Jetpack Compose, Android 12+).

**Install:** download `Hush.apk` from the [latest release](https://github.com/Zeerik4545/hush/releases/latest) and open it on your phone. You'll need to allow installs from that source. Grant Bluetooth access on first launch.

**Build:** `cd android && ./gradlew :app:assembleRelease`, which writes `app/build/outputs/apk/release/app-release.apk`.

The earbuds accept only **one controller at a time** on their control channel. Dual connection covers audio, not control. If the phone says "Earbuds are busy", quit Hush on your Mac (or close the soundcore app) and tap Connect.

To regenerate the Android icon: `swift scripts/make_android_icon.swift`

## How it works

Hush talks to the earbuds over a Bluetooth RFCOMM channel (the vendor service `0cf12d31-fac3-4553-bd80-d6832e7xxxxx`) using IOBluetooth. Packets are framed as a 5-byte direction marker, a 2-byte command, a little-endian length, the body and an additive checksum.

The protocol details come from the excellent [OpenSCQ30](https://github.com/Oppzippy/OpenSCQ30) project by Oppzippy, which reverse-engineered soundcore devices.

| File | What it holds |
|---|---|
| `Sources/Hush/Protocol.swift` | Packet framing, state parsing, EQ encoding |
| `Sources/Hush/Bluetooth.swift` | RFCOMM channel discovery and IO |
| `Sources/Hush/Controller.swift` | Connection lifecycle and commands |
| `Sources/Hush/Views.swift`, `Theme.swift` | UI and the themes |
| `Sources/Hush/ConnectHUD.swift` | The connect pop-up |
| `Sources/Hush/Profiles.swift` | Tuned EQ profiles |
| `android/app/src/main/java/dev/hush/` | Android port: `Protocol.kt`, `Earbuds.kt` (RFCOMM + commands), `Ui.kt`, `Theme.kt` |

Connection issues are logged to `~/Library/Logs/Hush.log`.

## Disclaimer

Hush is an independent project. It isn't affiliated with or endorsed by Anker or soundcore. soundcore is a trademark of Anker Innovations. Use it at your own risk.

## License

GPL-3.0, the same license as OpenSCQ30, which Hush's protocol code is ported from. The bundled fonts Space Grotesk, JetBrains Mono, Old Standard TT and Courier Prime are under the SIL Open Font License, and Ultra is under the Apache License 2.0 (see `Fonts/`).
