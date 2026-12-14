# Hush

A tiny macOS menu bar app for controlling **soundcore R60i NC** earbuds, so you don't need your phone to change settings.

- **Sound modes**: noise cancelling (adaptive, manual strength 1–5, or scene: transport/outdoor/indoor), normal, transparency (full or vocal), wind noise reduction, spatial audio (music/movie/gaming)
- **EQ**: 8 profiles tuned for the R60i NC's stock sound, all 22 built-in presets, and a draggable 8-band custom EQ
- **Touch controls**: remap single, double and triple tap and press & hold on each earbud
- **Settings**: dual connection, LDAC, touch tone, low battery prompt, auto power off, volume limit
- **Battery**: left, right and case levels in the panel and the menu bar
- **Two themes**: Clean, and Neo Brutal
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

## How it works

Hush talks to the earbuds over a Bluetooth RFCOMM channel (the vendor service `0cf12d31-fac3-4553-bd80-d6832e7xxxxx`) using IOBluetooth. Packets are framed as a 5-byte direction marker, a 2-byte command, a little-endian length, the body and an additive checksum.

The protocol details come from the excellent [OpenSCQ30](https://github.com/Oppzippy/OpenSCQ30) project by Oppzippy, which reverse-engineered soundcore devices.

| File | What it holds |
|---|---|
| `Sources/Hush/Protocol.swift` | Packet framing, state parsing, EQ encoding |
| `Sources/Hush/Bluetooth.swift` | RFCOMM channel discovery and IO |
| `Sources/Hush/Controller.swift` | Connection lifecycle and commands |
| `Sources/Hush/Views.swift`, `Theme.swift` | UI and the two themes |
| `Sources/Hush/ConnectHUD.swift` | The connect pop-up |
| `Sources/Hush/Profiles.swift` | Tuned EQ profiles |

Connection issues are logged to `~/Library/Logs/Hush.log`.

## Disclaimer

Hush is an independent project. It isn't affiliated with or endorsed by Anker or soundcore. soundcore is a trademark of Anker Innovations. Use it at your own risk.

## License

GPL-3.0, the same license as OpenSCQ30, which Hush's protocol code is ported from. The bundled fonts, Space Grotesk and JetBrains Mono, are under the SIL Open Font License (see `Fonts/`).
