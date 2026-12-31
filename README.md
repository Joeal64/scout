<p align="center">
  <img src="docs/assets/icon.png" width="128" alt="Scout Jobs icon">
</p>

<h1 align="center">Scout Jobs</h1>

<p align="center">
  Fresh job openings every morning, on your Mac or PC.<br>
  Free and open source. No account required. Usage sharing is off by default.
</p>

<p align="center">
  <a href="https://usescout.pages.dev/">Website</a> ·
  <a href="#install">Install</a> ·
  <a href="#what-it-does">Features</a> ·
  <a href="docs/PRIVACY.md">Privacy</a> ·
  <a href="https://usescout.pages.dev/updates.html">What's new</a> ·
  <a href="#roadmap">Roadmap</a>
</p>

<p align="center">
  <a href="https://github.com/Joeal64/scout/releases/latest"><img src="https://img.shields.io/github/v/release/Joeal64/scout?label=release&color=111111" alt="Latest release"></a>
  <a href="https://github.com/Joeal64/scout/releases"><img src="https://img.shields.io/github/downloads/Joeal64/scout/total?color=111111" alt="Downloads"></a>
  <a href="https://github.com/Joeal64/scout/actions/workflows/ci.yml"><img src="https://github.com/Joeal64/scout/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Windows-10%2B-black" alt="Windows 10 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT licence"></a>
</p>

<p align="center">
  <img src="docs/assets/today.png" width="640" alt="Today page after a scan, with new roles">
</p>

Checking the same career pages every morning takes time, and most days nothing has changed. Scout checks them for you.

It reads the job boards you pick once a day and shows only what's new, with links to apply. You set the job titles, level and places, so it works for a nurse in Manchester as well as a designer in Berlin.

## What it does

- **Scans once a day, at the time you choose.** If your computer is off or asleep then, it scans when you're back. Press ⌘R on a Mac to run one yourself.
- **Shows what it's doing.** You can see which board it's on and how many matches it has, and pause or stop it. If you stop early, it keeps what it found.
- **Tells you why a role matched.** You get two reasons, and a warning if the posting says something like "graduating by Summer 2026" or no visa sponsorship.
- **Shows what it ruled out,** with the reason, so you can check it didn't get one wrong.
- **Keeps track of applications.** Mark a role as saved, applied, interview, offer or rejected. Online assessments and closing dates show up before they're due.
- **Helps you apply.** It can compare your CV with today's roles and make drafts you edit and export. A browser extension copies your contact details into forms.
- **Tells you about the company and its interviews.** Guides for 257 companies open straight away, and 38 of them cover the interview stages and how to prepare. For any other company, your AI can look it up when you ask.
- **Helps you find someone to message.** It shows a contact if the job post names one, and links to the company's recruiters. Your AI can suggest one and write a short draft.

Scout never applies for a job or sends a message. You always do that part.

## Where the jobs come from

| Source | What it covers | Default |
|---|---|---|
| Company job boards | 260 companies in lists you tick, like big tech, banking, AI, startups and large European employers. You can add your own too | on, 3 lists |
| [GradIreland](https://gradireland.com) | Graduate jobs in Ireland, with closing dates | on, if you search in Ireland |
| [Arbeitnow](https://www.arbeitnow.com) | Jobs across Europe | on |
| [Simplify's new-grad list](https://github.com/SimplifyJobs/New-Grad-Positions) | Graduate tech roles worldwide, updated by hand | off |
| [Remotive](https://remotive.com), RemoteOK, Himalayas, Jobicy, Working Nomads | Remote jobs, mostly for experienced people | off |
| LinkedIn | Its public job pages, with no login | off |

Company boards are read from Greenhouse, Lever, Ashby, SmartRecruiters, Workable and Workday. These are the systems companies use to post jobs, and they have public feeds for this.

LinkedIn is off because it's slow, it often blocks repeated requests, and its terms don't allow automated access. Scout explains this before you turn it on.

Indeed and IrishJobs block apps, so Scout doesn't read them. If you use Claude Code or Codex, they can search those sites for you instead. [More on sources](docs/JOB_SOURCES.md).

## Do you need AI?

No. Without it, Scout filters by title, location, date and years of experience. That takes about a minute and it's free.

The filters can't catch everything though, like a "graduate" role that really wants three years. If you pick an AI, it reads each role and drops the ones that don't fit. You can use:

- **Claude Code or Codex**, with your own account. They can also search the web, so you need one of them for company and recruiter research. Scout checks up to 100 roles at a time, so one scan doesn't use up your plan.
- **Ollama or LM Studio**, which are free and run on your Mac. They can't search the web.
- **A hosted model** like Kimi or Qwen, with your own API key. The key is kept in your Mac's Keychain.

Scout only uses the one you pick. If it's signed out or runs out of usage, your matches are kept and you can try again later. AI can get things wrong, so check the posting before you apply.

You don't have to wait for the AI either. Click **Skip review** and you get the matches straight away.

You can also press ⌘J to ask it a question while a scan is running. Your questions can't change the scan.

## Install

1. Download the `.dmg` from the [latest release](https://github.com/Joeal64/scout/releases/latest).
2. Open it and drag **Scout** into **Applications**.
3. The first time, open Scout, then go to **System Settings → Privacy & Security** and click **Open Anyway**.

The [setup page](https://usescout.pages.dev/setup) has a short video for each step.

Questions or bugs? Join the [Discord](https://discord.gg/znR86vvJeS).

You need macOS 14 or later, on Apple silicon or Intel. Scout updates itself after that.

### Windows

1. From the [latest release](https://github.com/Joeal64/scout/releases/latest), download `windows-x64-Setup.exe`. On an ARM laptop, get `windows-arm64-Setup.exe`.
2. Open it. If Windows says it protected your PC, click **More info**, then **Run anyway**.

You need Windows 10 or 11. The code is in [`Windows/`](Windows).

## Browser extension

The extension fills in your name, email and other details on Greenhouse, Lever and Ashby forms. It works in Chrome and Edge, but it isn't in their stores yet, so you load it yourself. **Setup** in Scout shows the steps.

It shows you what it will fill first, only uses empty boxes, and never submits the form. It skips dropdowns, screening questions and file uploads.

## Privacy

There is no account. Optional usage sharing is off by default. Your settings, results and applications stay in `~/Library/Application Support/Scout`. If you use an AI, your search preferences and the roles go to the one you picked. [PRIVACY.md](docs/PRIVACY.md) lists everything Scout connects to.

## What's next

- Put the extension in the Chrome store.
- Get Scout notarised, so the warning goes away.
- Add saved searches and follow-up dates.

Found a problem or have an idea? [Open an issue](https://github.com/Joeal64/scout/issues/new/choose).

## For developers

- [Build and contribute](CONTRIBUTING.md) and the [settings file](docs/CONFIG.md).
- `bash Tests/check.sh` runs the offline tests. `Tests/integration.sh` uses real public job boards. `Tests/live_agents.sh` uses your own Claude Code and Codex, so it uses a little of your plan.
- You can point Scout at your own scanner folder in **Settings → Advanced**, and it shows that scanner's progress and results.

[MIT licence](LICENSE).
