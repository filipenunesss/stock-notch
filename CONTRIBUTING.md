# Contributing

Thanks for your interest in Stock Notch. It is a personal project, adapted for my own use, but bug reports, ideas and pull requests are welcome. This guide covers how to report a problem, set up the project and get a change merged.

## Reporting a bug

Open an issue with the **Bug report** template and include:

- what you did, what you expected and what happened instead;
- your macOS version and Mac model (notch size varies between models);
- a screenshot or short video when the problem is visual.

## Suggesting a feature

Open an issue with the **Feature request** template and describe the problem the idea solves, not only the solution. For anything bigger than a small fix, open the issue before writing code, so we can agree on the approach first.

## Setting up the project

1. Install **macOS 26** and **Xcode 26** or later.
2. Clone the repository:

   ```sh
   git clone https://github.com/filipenunesss/stock-notch.git
   cd stock-notch
   ```

3. Optional, but recommended: create the local signing certificate described in the [README](README.md#keeping-permissions-between-builds). Without it, macOS treats every build as a new app and asks for Calendar, Automation and Accessibility again.
4. Build, install to `/Applications` and open the app:

   ```sh
   scripts/build.sh --install
   ```

   The first build also compiles the media adapter from the source in `Vendor/`, so it takes a little longer.

## Project structure

| Path | What lives there |
| --- | --- |
| `StockNotch/` | The app: SwiftUI views, managers and the notch window. |
| `StockNotch/components/` | Views grouped by feature: `Notch`, `Calendar`, `Focus` (timer), `Shelf` (AirDrop), `Setup` (intro and permissions), `Settings`. |
| `StockNotch/managers/` | Shared state and system access: music, calendar, battery, timer. |
| `StockNotchHelper/` | XPC helper used for Accessibility and the system HUDs. |
| `Packages/StockNotchKit/` | Logic without UI (timer text, event layout, setup order), covered by tests. |
| `Vendor/mediaremote-adapter/` | Source of the media adapter, built by `scripts/build-mediaremote-adapter.sh`. |
| `scripts/` | Build, install, snapshot and release scripts. |

## Checking your change

Before opening a pull request:

1. **It builds:** `scripts/build.sh` finishes with no errors.
2. **Tests pass:** `swift test --package-path Packages/StockNotchKit`.
3. **UI looks right:** for visual changes, run `scripts/build.sh --install`, then `scripts/build.sh --snapshot`. It relaunches the installed app and saves a PNG of every tab, the intro and the setup to `~/Downloads/StockNotchSnapshots`. Attach the relevant ones to the pull request.
4. **First run, if you touched it:** `open -a "Stock Notch" --args --first-run` plays the intro and the permission setup again without resetting anything.

## Code guidelines

- Follow the style of the code around your change.
- Logic that does not need UI goes in `Packages/StockNotchKit`, with tests written in Swift Testing.
- All text in the app, code and docs is in English.
- Comments explain why something is done, not what the code does.
- Keep secrets out of the repository. The app makes no network calls besides the optional lyrics lookup; new ones need a reason in the pull request and a line in the README's Privacy section.
- New animations should be short, interruptible and respect Reduce Motion.

## Commits and pull requests

- Commit messages are one line describing what changed, for example `Timer presets moved to Settings`.
- Keep each pull request focused on one change, and describe what it does and how you checked it.
- CI builds the app and runs the tests on every push and pull request; it has to pass before merging.

## License

Stock Notch is under the [GPL-3.0](LICENSE). By contributing, you agree that your contribution is released under the same license.
