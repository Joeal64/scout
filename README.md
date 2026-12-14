<p align="center">
  <img src="docs/assets/icon.png" width="128" alt="Scout icon: a sunrise inside a progress ring">
</p>

<h1 align="center">Scout</h1>

<p align="center">
  Fresh job openings every morning, right in your Mac's menu bar.<br>
  Free, open source and private: no account, no tracking.
</p>

<p align="center">
  <a href="https://joeal64.github.io/scout/">Website</a> ·
  <a href="#install">Install</a> ·
  <a href="#what-it-does">Features</a> ·
  <a href="docs/PRIVACY.md">Privacy</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="#roadmap">Roadmap</a>
</p>

<p align="center">
  <a href="https://github.com/Joeal64/scout/releases/latest"><img src="https://img.shields.io/github/v/release/Joeal64/scout?label=release&color=34d6cc" alt="Latest release"></a>
  <a href="https://github.com/Joeal64/scout/releases"><img src="https://img.shields.io/github/downloads/Joeal64/scout/total?color=9478ff" alt="Downloads"></a>
  <a href="https://github.com/Joeal64/scout/actions/workflows/ci.yml"><img src="https://github.com/Joeal64/scout/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT licence"></a>
</p>

<p align="center">
  <img src="docs/assets/today.png" width="640" alt="Today page with a finished run, an upcoming assessment and new roles">
</p>

Job hunting means opening the same job boards every day to check for anything new. Scout does that for you. Each morning it checks the job boards and company career pages you choose, keeps only the roles that fit your settings, and shows you what's **new since yesterday**, along with your upcoming assessments and deadlines.

It was built for a graduate job search, but it works for any level: set the level, field and locations you want.

## What it does

- **A menu-bar progress bar.** A small gradient bar shows today's scan as a percentage, then a ✓ when it's done or a red ! if something went wrong.
- **Runs itself.** It scans once a day on your first login, wake or unlock after an hour you pick. It never runs twice in one day unless you ask.
- **Only what's new.** Roles you have already seen don't come back. Each role shows where it came from ("via Greenhouse") with a link to the original posting.
- **Your filters.** Level words (graduate, junior, new grad), field words (software, data, AI), titles to skip, locations, remote roles, and a maximum years of experience. Matching is by whole word, so "AI" doesn't match "paid".
- **Deadlines at a glance.** Add your online assessments and closing dates. Anything due within 2 days goes to the top in red.
- **A summary popup** when the run finishes, and an **error popup** if a source or review fails.
- **Today and History.** Follow the live run, or look back at earlier runs and their reports.
- **Optional AI review.** If you use [Claude Code](https://docs.claude.com/en/docs/claude-code/setup) or [Codex](https://github.com/openai/codex), Scout can ask one of them to open each posting and remove roles that don't really fit. They can also alternate, with the other giving a quick second check. It uses your own signed-in tool; Scout never sees a password.
- **Workspace mode** for power users: point Scout at your own scanner folder and it shows that scanner's progress and results, and writes your settings back to it.

<p align="center">
  <img src="docs/assets/summary.png" width="300" alt="Summary popup with urgent deadline and new roles">
  <img src="docs/assets/onboarding.png" width="330" alt="First-run setup">
</p>

## Where the jobs come from

Scout only reads **public job-posting APIs** that are meant to be read:

| Source | Covers | Default |
|---|---|---|
| [Arbeitnow](https://www.arbeitnow.com) | jobs across Europe | on |
| Company boards on **Greenhouse** and **Lever** | any company you add (e.g. Stripe, Palantir) | on (3 examples) |
| Company boards on **Ashby** | any company you add | off: add one in Settings |
| [Remotive](https://remotive.com) | remote software jobs | off: its terms ask for credit and limit reuse; Scout shows "via Remotive" and links back |

It does **not** scrape LinkedIn, Indeed or other sites whose terms forbid it. Requests are paced and identify themselves as `Scout`.

## Install

> **Preview build:** Scout is not yet notarized by Apple, because that needs a paid developer account. The app is open source, so you can read the code or [build it yourself](CONTRIBUTING.md#build-from-source).

1. Download **Scout-0.1.0.dmg** from the [latest release](https://github.com/Joeal64/scout/releases/latest).
2. Open it and drag **Scout** into **Applications**.
3. The first time, **right-click Scout → Open → Open**. Or open it normally, then go to **System Settings → Privacy & Security** and click **Open Anyway**.
4. Follow the short setup. Your first scan takes about a minute.

**You need:** macOS 14 Sonoma or later, on Apple silicon or Intel.

## Private by default

Everything stays on your Mac in `~/Library/Application Support/Scout`. There's no account, no analytics and no server. See [PRIVACY.md](docs/PRIVACY.md) and [PERMISSIONS.md](docs/PERMISSIONS.md).

## How it compares

Most job-search tools are browser extensions or web dashboards that need an account. Scout is a small Mac app that does one thing: tells you each morning what's new.

| | Scout | Autofill extensions (e.g. Simplify) | Trackers (e.g. Teal, Huntr) | Aggregators (e.g. Hiring Cafe) |
|---|---|---|---|---|
| Finds new roles for you daily | ✓ menu bar + popup | – | some | ✓ website |
| Works without an account | ✓ | – | – | ✓ |
| Data stays on your device | ✓ | – | – | n/a |
| Open source | ✓ | – | – | – |
| Autofills application forms | planned | ✓ | some | – |
| Application tracker | planned | ✓ | ✓ | – |

Based on the products' public descriptions at the time of writing; features change, so check them yourself.

## Roadmap

- **0.2: Save, hide, applied.** Save a role, hide it with undo, mark it as applied, and a Saved view with next steps and deadlines.
- **0.2: Application kit.** Upload your CV and Scout pulls out your details (name, contact, links, education, experience) as one-click copy fields, to speed up forms. Stored only on your Mac.
- **0.3: Autofill extension.** A browser extension that fills Greenhouse, Lever and Ashby application forms from your application kit. It always leaves the final submit to you.
- Saved filters, more public job sources, Homebrew install, notarized builds.

Ideas welcome in [issues](https://github.com/Joeal64/scout/issues/new/choose).

## Settings file

Everything in the app is also in a plain JSON file; see [docs/CONFIG.md](docs/CONFIG.md).

## Contributing and licence

See [CONTRIBUTING.md](CONTRIBUTING.md). Scout is [MIT licensed](LICENSE). © 2026 Joeal Joseph.
