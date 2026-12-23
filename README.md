# Stock Notch

[![CI](https://github.com/filipenunesss/stock-notch/actions/workflows/ci.yml/badge.svg)](https://github.com/filipenunesss/stock-notch/actions/workflows/ci.yml)

A macOS app that turns the MacBook notch into a panel: media player, today's events, a timer and AirDrop.

<p align="center"><img src="docs/demo.gif" alt="Stock Notch opening and permission setup" width="720"></p>

## Features

- **Home**: media player (Apple Music, Spotify and browsers) and today's events.
- **Timer**: 5, 15, 25 and 45 min presets, with the countdown visible while the notch is closed.
- **AirDrop**: pick files, review the list and send them all at once.
- **HUDs**: volume, brightness and battery in place of the system indicators.

## Technical highlights

- **Liquid intro**: metaballs drawn in a SwiftUI `Canvas` (blur plus an alpha threshold) flow together and settle into the logo, timed to the startup sound.
- **Setup inside the notch**: permissions are asked one at a time in a carousel. Access granted in System Settings is picked up live, and a skipped permission is never asked again at launch.
- **Live calendar**: events reload on EventKit changes (coalesced, since syncs arrive in bursts), at midnight and after sleep, with no polling.
- **Tested logic**: timer text, event layout and the setup order live in the `StockNotchKit` package, covered with Swift Testing.

## Requirements

- macOS 26 or later
- Xcode 26 or later, to build

## Install

Download the `.dmg` from [Releases](https://github.com/filipenunesss/stock-notch/releases/latest), open it and drag Stock Notch to Applications.

The app is not notarized by Apple. The first time you open it, macOS blocks it: go to System Settings > Privacy & Security and click "Open Anyway". The notch then asks for each permission. To review them later: Settings > Stock Notch > "Review permissions in the notch".

## Build

```sh
git clone https://github.com/filipenunesss/stock-notch.git
cd stock-notch
scripts/build.sh --install
```

The script builds in Release, copies the app to `/Applications` and opens it. `scripts/release.sh` creates the `.dmg` in `build/`.

### Keeping permissions between builds

macOS ties permissions to the app's signature. Without a certificate, each build gets a new signature and the permissions are asked again. To avoid that, create a free local signing certificate:

1. Open **Keychain Access**.
2. Go to **Keychain Access > Certificate Assistant > Create a Certificate…**
3. Name: **Notch Local**. Identity Type: **Self-Signed Root**. Certificate Type: **Code Signing**.

`scripts/build.sh` uses that certificate automatically when it exists. To use another one, set `SIGN_IDENTITY="Certificate name"`.

## Tests

```sh
swift test --package-path Packages/StockNotchKit
```

## Privacy

- **Calendar**: read through EventKit, on your Mac.
- **Lyrics** (off by default): the track title and artist are sent to [LRCLIB](https://lrclib.net).

No other data leaves your Mac.

## License

GPL-3.0. See [LICENSE](LICENSE).

Stock Notch started as a fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch), © TheBoredTeam and contributors, also under GPL-3.0. For now it is adapted for personal use; upcoming work includes real-time agents and other new features.
