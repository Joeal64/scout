# Contributing

Thanks for helping. Issues and pull requests are welcome.

## Build from source

You need macOS 14 or later and Xcode or the Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Joeal64/dawnroles.git
cd dawnroles
Scripts/build.sh 0.1.0          # builds build/Dawnroles.app, a zip and a DMG
open build/Dawnroles.app
```

To run only the scan engine: `build/Dawnroles.app/Contents/MacOS/Dawnroles --scan --data /tmp/dawnroles-test`. Add a `config.json` there first; see `docs/CONFIG.md`.

## Guidelines

- Keep it local-first: no accounts, no analytics, no tracking.
- Add new job sources only if they publish a public API or feed that allows this use. No scraping of sites whose terms forbid it.
- Pace requests and send the `Dawnroles` User-Agent.
- SwiftUI note: the project builds with plain `swiftc`, which has no SwiftUI macro plugin. Use `ObservableObject` + `@Published` + `@ObservedObject` instead of `@State` or `@Observable`.
- Update `CHANGELOG.md` in your pull request.
