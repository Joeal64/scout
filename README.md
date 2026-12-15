<p align="center">
  <img src="docs/assets/icon.png" width="128" alt="Scout icon: a compass">
</p>

<h1 align="center">Scout</h1>

<p align="center">
  Fresh job openings every morning, right in your Mac's menu bar.<br>
  Free, open source and private: no account, no tracking.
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
  <a href="https://github.com/Joeal64/scout/releases/latest"><img src="https://img.shields.io/github/v/release/Joeal64/scout?label=release&color=e87942" alt="Latest release"></a>
  <a href="https://github.com/Joeal64/scout/releases"><img src="https://img.shields.io/github/downloads/Joeal64/scout/total?color=192a3a" alt="Downloads"></a>
  <a href="https://github.com/Joeal64/scout/actions/workflows/ci.yml"><img src="https://github.com/Joeal64/scout/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT licence"></a>
</p>

<p align="center">
  <img src="docs/assets/today.png" width="640" alt="Today page with a finished run, an upcoming assessment and new roles">
</p>

Job hunting means opening the same job boards every day to check for anything new. Scout does that for you. Each morning it checks the job boards and company career pages you choose, keeps only the roles that fit your settings, and shows you what's **new since yesterday**, along with your upcoming assessments and deadlines.

It was built for a graduate job search, but it works for any level: set the level, field and locations you want.

## Run a scan

Choose **Run Scan** at the top right of Today, use the button at the bottom of the sidebar on other pages, or press ⌘R. During a scan the button shows progress. Choose **Run Scan Again** to check for more openings. Built-in scans retain the day’s earlier matches. Workspace reruns move the previous run to `runs/archive` before starting a fresh scan. Scheduled scans still run once a day.

## What it does

- **A menu-bar progress bar.** A compass indicator shows today's scan as a percentage, then a ✓ when it's done or a red ! if something went wrong.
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

1. Download **Scout-0.2.2.dmg** from the [latest release](https://github.com/Joeal64/scout/releases/latest).
2. Open it and drag **Scout** into **Applications**.
3. The first time, **right-click Scout → Open → Open**. Or open it normally, then go to **System Settings → Privacy & Security** and click **Open Anyway**.
4. Choose whether to set up AI and browser integration, then review your filters and start a scan.

**You need:** macOS 14 Sonoma or later, on Apple silicon or Intel.

## Private by default

Scout stores your settings and results in `~/Library/Application Support/Scout`. Optional AI requests go to the provider you select. Scout does not run an analytics service. See [PRIVACY.md](docs/PRIVACY.md) and [PERMISSIONS.md](docs/PERMISSIONS.md).

## From a match to an interview

Save a match or mark it applied from Today or History. Applications lets you filter by Saved, Applied, Interview, Offer and Rejected. Hide a match with Undo or restore all hidden roles in Applications.

Use Recruiter draft on a role to prepare a connection note and an email. Add a recruiter and a relevant project, then review the wording. Scout can copy a draft, open a LinkedIn profile or open your email composer. You send it yourself.

In Assessments, add an invitation, its due time and an optional Gmail conversation URL. When no conversation is provided, Scout offers a Gmail search. It does not read your inbox. Reminders run while Scout is open, including in the menu bar, on the day before and the date of the deadline. Mark a task complete to stop reminders.

![Application stages with example data](docs/assets/applications.png)

## Search setup with a CV

Paste a description or import a text-based PDF, DOCX or TXT. Review the extracted text and remove identifiers before sending to Claude Code or Codex. Choose suggested titles, fill in missing preferences and review the proposed filters before saving. Without AI you can enter all filters manually.

## First launch and Application Kit preview

After Welcome, Scout offers optional AI setup and a Chrome or Edge extension before asking for job preferences. Skip either to scan without them. Existing users can open Settings for AI or Application Kit for the extension.

In Application Kit, expand the setup instructions and choose Show extension folder. Open your browser’s extensions manager, enable Developer mode and load the ScoutExtension folder as an unpacked extension. This preview is not distributed through a browser store. To update, reveal the folder again and reload the extension in your browser.

Import a CV locally or enter contact details. Review them and choose Copy profile for extension. On a supported hosted application, open Scout’s extension, paste, preview, select fields and fill. Only visible, empty, unambiguous contact inputs on supported Greenhouse, Ashby and Lever domains are eligible. Embedded forms, dropdowns, screening questions and document uploads require manual entry. Confirm each value before submitting yourself.

## Roadmap

- Add custom follow-up dates and saved searches.
- Expand the Application Kit to support education and experience.
- Test more hosted application layouts and prepare a browser store release.
- Saved filters, more public job sources, Homebrew install, notarized builds.

Ideas welcome in [issues](https://github.com/Joeal64/scout/issues/new/choose).

## Settings file

Everything in the app is also in a plain JSON file; see [docs/CONFIG.md](docs/CONFIG.md).

## Contributing and licence

See [CONTRIBUTING.md](CONTRIBUTING.md). Scout is [MIT licensed](LICENSE). © 2026 Joeal Joseph.

## Scan controls and review

Today shows the active source, counts and recent events. Pause takes effect between requests. Stop saves a partial report. Rerunning on the same day preserves earlier matches. External workspace scanners manage their own progress and controls.

Choose **AI → Runs the scan**. The default uses your filters without any AI. Claude Code and Codex can review up to 25 matches and search the web. If a review fails, retry it on the saved results. Check the AI page for recent usage.

- **Ollama** uses the local server on port 11434. Start it, choose an installed model or confirm the optional Qwen 3 8B download. Allow about 5 GB of disk space.
- **LM Studio** uses the local server on port 1234. Load a model, start the server and select it in Scout.
- **Hosted model** requires an HTTPS OpenAI-compatible base URL, a model with JSON support and your own API key. The key is saved in macOS Keychain for that endpoint. Providers can charge for requests. Selected job details, posting text and search preferences go to the server. Only send CV text you are happy to share.

Local and hosted model review works in batches of five. Scout saves short extracts from the downloaded descriptions in the run folder for retries. If evidence is missing, the match stays visible as unchecked. Results can be wrong. Check the original listing.

## Testing

Run `bash Tests/check.sh` for offline checks. The optional `bash Tests/integration.sh` exercises the dashboard model and real child scanner on public company boards using temporary data. `python3 Tests/live_scan.py build/Scout.app/Contents/MacOS/Scout` also tests a 20-second pause and the opt-in LinkedIn wait. These checks never apply or send messages.

## Tailor your CV

Choose **Tailor CV** on Today or in Application Kit. Import a text-based PDF, DOCX or TXT. Scout compares the available roles with terms from your CV. Hidden and already applied roles are skipped. The built-in scanner saves recognised terms from job descriptions. Older and workspace results use job titles and available match notes.

Scores measure overlap with a fixed vocabulary. Title terms count three times. Up to 70 points come from weighted coverage and up to 30 from the number of shared terms. Scores are not hiring probabilities. A missing term may simply use different wording.

The top ten matches with evidence get editable drafts. Scout adds an application heading and prioritises matching skills and adjacent bullets. Check text extraction and dates before exporting. Use XeLaTeX or LuaLaTeX for the source file. Direct PDF export needs no TeX installation. The original CV and draft text remain in memory until replaced, cleared or Scout quits. Files you explicitly export stay on disk.

Alumni and hiring team links open a Google search for public profiles. The search includes the company and school or job function, never your CV. Verify each result yourself. Nothing is sent to recruiters.

## Ask agent

Press **Command-J** or choose **Ask agent**. Type a question with or without **/btw**. The conversation is separate from the scan. The selected provider receives your message and up to nine preceding chat messages. The optional status line is shown before sending. Previous messages can include earlier status snapshots. The CV, full report and raw log are never automatically attached. Clear the chat to start fresh. The provider’s own usage charges and retention rules may apply.

**Scan log** shows recent status updates observed while Scout was open. It is read only. The percentage is an estimate based on work in earlier scans. A stage marker is not a guarantee that the scan has finished.
