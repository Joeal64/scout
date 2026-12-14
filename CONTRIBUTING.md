# Contributing

Thanks for helping. Issues and pull requests are welcome.

## Build from source

You need macOS 14 or later and Xcode or the Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Joeal64/scout.git
cd scout
Scripts/build.sh 0.2.0          # builds build/Scout.app, a zip and a DMG
open build/Scout.app
```

To run only the scan engine: `build/Scout.app/Contents/MacOS/Scout --scan --data /tmp/scout-test`. Add a `config.json` there first; see `docs/CONFIG.md`.

## Guidelines

- Keep it local-first: no accounts, no analytics, no tracking.
- Add new job sources only if they publish a public API or feed that allows this use. No scraping of sites whose terms forbid it.
- Pace requests and send the `Scout` User-Agent.
- SwiftUI note: the project builds with plain `swiftc`, which has no SwiftUI macro plugin. Use `ObservableObject` + `@Published` + `@ObservedObject` instead of `@State` or `@Observable`.
- Update `CHANGELOG.md` in your pull request.
