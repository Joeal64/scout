# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.5.5] - 2026-12-31

### Added
- **Choose when your daily scan runs.** Set any time under Settings, to the minute. If your computer is off or asleep then, Scout scans when you're back.

### Changed
- Interview guides for Visa and Flow Traders.

## [0.5.4] - 2026-12-21

### Fixed
- **Changed settings now apply to roles you already have.** If you change your locations, titles or level and scan again the same day, earlier roles that no longer fit move to Ruled out with the reason. They come back if you change the settings back and scan again.

## [0.5.3] - 2026-12-20

### Added
- **See how long a scan has left.** Scout remembers how long your last few scans took and shows the time left beside the bar, in the menu bar or system tray tip, and in Ask agent.

### Changed
- The progress bar follows the time, not the number of sources checked, so it no longer sits at 90% for half the scan. Your next scan sets the timings.

## [0.5.2] - 2026-12-20

- Settings drafts stay available as you navigate. Scans use the saved configuration.
- Scout keeps saved results visible during a rerun and offers to show new matches when updating the list would interrupt you.
- Scout retains more of your place in results and reports. Windows dialogs return focus to the control that opened them.
- Role stage changes have Undo. Deadline actions are accessible by keyboard.
- Scan controls show pending actions, job details distinguish loading errors from missing information, and logs let you return to the latest entry.

## [0.5.1] - 2026-12-20

### Changed
- **Scout reads your whole CV.** It now picks up each job, project, course and skill with the dates and what you did, from PDF, Word and text files. Application Kit shows what it read, and you can edit the text if something is missing.
- **Interview prep uses that experience.** It names the job or project to talk about and the line that fits the role. Finding a recruiter with AI uses it too. Your name and contact details are left out.

### Fixed
- Bullets that run over two lines are read as one.
- Word CVs keep their bullets on Windows.

## [0.5.0] - 2026-12-20

- **Company and interview info is ready when you open a role.** Guides for 257 companies, 36 of them with the interview stages and how to prepare. No AI needed. If a company has no guide, your AI can look it up when you ask, and Scout keeps the answer.
- **Free interview practice.** Open Interview to practise with prompts matched to the title and skills. Search candidate experiences by role and location. Saved research stays with the relevant posting.
- **One Applications page**, split into applications, assessments and interviews. Click any of them, including ones you've already applied for, to see the company, its interviews and who to contact.
- **Interview prep from your CV.** The Interview tab shows which of your own projects to talk about. Your AI can suggest how to tell each one, using only what your CV says.
- **Pay and office days.** When a job post gives the pay, days in the office, contract or holiday, Scout shows it on the role. If the post doesn't say, Scout doesn't guess.
- Today shows the three things due soonest. Right-click one to mark it complete or dismiss it.
- Fixed: "3d" and "TODAY" labels now change at midnight.
- Works for any job. New installs start blank, job titles match more ways they're written ("Primary Teacher" finds "Primary School Teacher"), "Staff Nurse" is no longer skipped as senior, and places in the US and Canada are recognised.
- There's an "Any level" option.

## [0.4.8] - 2026-12-18

- Mac: Scout stays in the menu bar unless you quit it from there. Closing the window, ⌘Q or Quit in the Dock keep it running, so the morning scan still happens. The Dock icon only shows while a Scout window is open.

## [0.4.7] - 2026-12-18

- LinkedIn applicant counts. When LinkedIn shows how many people applied, Scout shows it too, and you can sort by fewest applicants or get told about roles with under 25. Off by default. You can also add a count yourself.
- Share usage totals, off by default. If you turn it on, Scout sends a count of your scans and saved roles, with no IDs or job details.

## [0.4.6] - 2026-12-17

- Today shows assessments and application closing dates together under "Due soon", soonest first.

## [0.4.5] - 2026-12-17

- Run Scan is in the same top-right spot on every page.
- Tidier pages. Everything lines up with the page title, and empty settings show an example.

## [0.4.4] - 2026-12-17

- LinkedIn waits when it gets too many requests and tries again, instead of giving up. If it still blocks Scout and you use Claude Code or Codex, your AI searches LinkedIn instead.
- LinkedIn follows your "Posted within" setting. On Windows, the separate "Days" box is gone.
- Discord, X and YouTube links on the About page.

## [0.4.3] - 2026-12-17

- Scout for Windows. Same app, for Windows 10 and 11 on Intel, AMD and ARM PCs. It sits in the system tray and updates itself.
- Today shows new roles first. Applications closing soon are further down.

## [0.4.2] - 2026-12-15

- Places work however they're written. "United Kingdom" now also finds "Sheffield, UK", and "Western Europe" covers its countries. "Dublin" no longer finds Dublin, California.
- GradIreland is built in, with closing dates and the employer's own link. It's on when you search in Ireland.
- Closing dates show on Today and stay there until they pass. Your AI adds them too when a posting gives one.
- A second AI check, if you want it. The other AI looks for mistakes and for roles the first one missed.
- Claude Code and Codex can take turns, one each day.
- Software searches skip civil, mechanical and other engineering jobs, and find programmes just called "Technology Graduate".
- If you use your own scanner, Scout's company lists and job boards now work with it, and you can pause, resume or stop it.

## [0.4.1] - 2026-12-15

- New icon: a trail in the shape of an S.
- Ask agent can read your latest scan. Ask what to apply to first, why a role was ruled out or what went wrong. It can't change the scan, your results or your settings.

## [0.4.0] - 2026-12-15

- Scout is black and white now, to match the new icon, in light and dark mode. Red and orange are only used for warnings.
- Took the logo out of the sidebar.
- Less text. Screens now show the steps and only explain settings that aren't obvious.
- Today no longer says sources were unavailable when only the AI check didn't finish.

## [0.3.9] - 2026-12-15

- New Setup page, with a short video and steps for each part: opening Scout, connecting Claude Code or Codex, adding the browser extension and running your first scan. It's on the website too.
- Skip review. If you don't want to wait for the AI, click it and you get your matches straight away. You can have them checked later.
- Workday job boards, with a new list of 39 big employers like Salesforce, Stryker, Analog Devices, Citi and LSEG. It's off by default because it adds about 10 minutes.
- If an AI is out of usage for days, Scout shows the date it's back.

## [0.3.8] - 2026-12-15

- The AI can now check every match. It used to look at the first 25 only, and trying again sent the same 25. It now checks up to 100 in one go and carries on from there when you choose Check the rest.
- Scout only uses the AI you picked. Company and recruiter research used to switch to the other one without saying so.
- Setup and the AI page show whether Claude Code and Codex are ready, signed out, out of usage or not installed. If yours is somewhere unusual, choose Locate.
- If an agent is out of usage, you see when it resets before you start a scan. The message goes away by itself after that.
- Added SmartRecruiters and Workable job boards, and a new list of large European employers like Bosch, Experian and Sopra Steria. The lists now cover 221 companies.
- Stopping during an AI check keeps the roles it already checked.
- The browser extension setup has buttons that open the right page in Chrome or Edge.
- Ask agent is simpler. Just type your question, even during a scan.

## [0.3.7] - 2026-12-15

- Scout has a simpler compass icon with a wider needle and a matching menu bar symbol.
- Today shows plain progress and the number of LinkedIn pages checked. The raw scanner output is available in Scan log.
- Ask agent opens a separate read-only window. Ask a side question with /btw and optionally share the current progress summary. Replies cannot steer the scan.
- Tailor CV compares your CV with today’s roles on your Mac. Review up to ten drafts, export PDF or LaTeX, and search for alumni or hiring teams.

## [0.3.6] - 2026-12-15

- Settings is laid out like the Mac's own System Settings, with shorter labels and fewer explanations.
- Who runs the scan, the model setup and extra instructions are now on the AI page. Ollama and LM Studio show whether they're installed, with a link to get them.
- Plainer wording across the app.
- The menu bar shows a red "!" only when a scan fails. If a few job boards couldn't be read, it shows a tick and says so when you hover.

## [0.3.5] - 2026-12-14

- Application closing dates are back on Today, in their own list above the new roles. The Assessments tab is back and shows only assessments: tests, tasks and interviews.

## [0.3.4] - 2026-12-14

- Today shows only jobs. Assessments and deadlines are off Today completely.
- The Assessments tab is now Deadlines, with two lists side by side that scroll on their own: assessments to do, and applications about to close. When you add a deadline, pick which kind it is.
- Privacy page now lists every site Scout can contact, local and hosted models, and how API keys are stored.

## [0.3.3] - 2026-12-14

- Watch live board, posting and match counts. Pause or resume built-in scans from Today or the menu bar. Stop early and keep a partial report.
- Keep matches when a review fails. Retry just the review or switch to another signed-in agent. Removed the duplicate review step.
- Added optional Ollama and LM Studio review, plus a compatible hosted endpoint with credentials in Keychain. Local checks use downloaded posting text. Unverified matches stay visible.
- Today shows jobs only. Assessments and deadlines live on the Assessments page. Empty pages are centred and the Assessments filter lines up with the rest.

## [0.3.2] - 2026-12-14

- Scout checks for updates once a day, not every hour. The orange "Update to…" button still appears on its own when there's a new version.

## [0.3.1] - 2026-12-14

- **Updates show up on their own.** Scout checks every hour, and when you come back to it or wake your Mac, instead of every 6 hours. When there's a new version, an orange "Update to…" button appears in the sidebar, and the menu-bar menu says "Install update…".

## [0.3.0] - 2026-12-14

- **New website: https://usescout.pages.dev.** The Website, What's new and feedback links in the app now use it. The old GitHub address still works.

## [0.2.10] - 2026-12-14

- **Only one Scout at a time.** Opening Scout while it's already running now brings the open one to the front instead of putting a second icon in your menu bar.

## [0.2.9] - 2026-12-14

- **Simplify's new-grad list.** A new source with thousands of graduate tech roles worldwide, kept up to date by hand. In testing it found 117 roles in Ireland and the UK on its own. It's off by default, so turn it on under Where Scout looks.
- **Heads-up on remote boards.** If you turn them on, Scout tells you they rarely have graduate roles.
- docs/JOB_SOURCES.md explains where Scout gets jobs from, what's been tested and what's next.

## [0.2.8] - 2026-12-14

- **Pick who runs the scan.** No AI (fastest, free), Claude Code or Codex. With an AI picked, Scout still downloads the listings, then the AI opens each one, drops the ones that don't really fit and tells you why, and quotes the posting for why the rest match.
- **Web search by your AI.** Indeed, IrishJobs, GradIreland, Jobs.ie and Glassdoor block apps from reading them, so your AI can search them instead, the way you would. It's slower and can miss roles, and Settings explains the difference.
- **More job boards.** RemoteOK, Himalayas, Jobicy and Working Nomads. They're mostly experienced remote roles, so Scout tells you not to expect many graduate jobs from them.
- **New AI page.** It shows whether Claude Code and Codex are installed and signed in, with a button to sign in, and how much Scout has used them in the last 30 days and on what.
- **Settings explain themselves.** The less obvious settings now have a line saying what they do.

## [0.2.7] - 2026-12-14

- **Company lists.** Tick ready-made lists instead of typing board names: big tech, AI companies, fintech and banking, trading and quant, Ireland, UK and Europe startups, and more. That's 196 company job boards, each checked to be live.
- **Why it matched.** Every role shows two reasons it fits, plus warnings for real dealbreakers in the posting, like a graduation window or no visa sponsorship.
- **No more duplicates.** The same job on two sites shows once, with the employer's own link, and says where else it's listed and when Scout last saw it open.
- **Posted within.** Only show roles from the last 24 hours, 7 days, 30 days, or any time. If a posting says how many people they're hiring, Scout shows that too.
- **LinkedIn, if you want it.** It's off by default. Turning it on makes scans slower and LinkedIn may limit it, so read the warning first.
- **Company & recruiter.** Each role has tabs for applying, what the company does, and a recruiter you could contact, with project ideas that start from what you've already built.
- **Gmail links open the right account.** Add your Gmail address in Settings and invitation links open in that account, even if another one is your browser's default.
- **Application Kit reads more of your CV.** Your name, address, university, degree and graduation date. There are more fields, you can add your own, and the extension fills them in.
- **Setup covers more.** Company lists, how recent roles should be, LinkedIn and your Gmail address. You can run it again from Settings.
- **Easier clicking.** Sidebar rows, History rows and section headers like "Ruled out" react anywhere you click on them, not just on the text or arrow.

## [0.2.6] - 2026-12-14

### Fixed
- "View invitation" now opens the exact email. Links saved from the Gmail API's thread ID used to land on the inbox; Scout now converts them to the form Gmail opens directly.

## [0.2.5] - 2026-12-14

### Added
- **In-app updates.** Scout checks for new versions (at launch and every few hours). The update window shows what's new and has an **Install and Relaunch** button. The download is checked against its published SHA-256 and the app's identity before it replaces itself. Your settings and history are kept. Use **Check for Updates…** in the menu at any time.
- A **What's new** page on the website lists every release with its notes and download.

## [0.2.4] - 2026-12-14

### Fixed
- Applications and the other pages now use the same header and left margin as Today, so titles, filters and rows line up.
- The Applications list keeps a stable order.
- "Search Gmail" now searches broadly (the company name, in all mail, from the last 3 months) instead of the deadline's wording, so emails that don't use words like "closes" are still found.

## [0.2.3] - 2026-12-14

### Added
- Today now presents the analysed results: roles to **apply** to (Apply button), **assessments and deadlines** with direct links, and a **Ruled out** list showing each role that was checked and rejected, with the reason and a link to double-check it. The full report is kept as the detailed backup.
- The built-in engine lists near misses (right title, but wrong location or too many years) as ruled out, with the reason.

### Fixed
- The same deadline no longer shows twice when two reviews word it differently. Scout keeps the one with a direct link.
- Coverage notes such as rate limits no longer show as a "sources unavailable" warning.

## [0.2.2] - 2026-12-14

- Normal launches open the dashboard even when macOS supplies extra arguments. Reopening restores a minimised window.
- Added standard Mac window and editing commands.
- Today shows a fixed scan action, the latest scan summary, coverage warnings and upcoming deadlines.

## [0.2.1] - 2026-12-14

- Run Scan stays visible in the Today header and on every other page in the sidebar. Press ⌘R to start a scan.
- Confirm a repeat scan to keep earlier matches in built-in mode or archive the previous workspace results. Active runs block duplicates.

## [0.2.0] - 2026-12-14

First public Mac preview. Requires macOS 14 or later. Ad-hoc signed and not notarized by Apple.

- Applications with five stages, Hide and Undo, plus editable recruiter drafts.
- Assessment links, Gmail shortcuts and reminders while Scout is running.
- Optional CV-based search setup with Claude Code or Codex.
- Local Application Kit and an optional unpacked Chrome or Edge extension for selected contact fields.
- In-app reports, first-launch setup, a Feedback page and light and dark appearances.

## [0.1.0] - 2026-12-14

Development preview. The app is ad-hoc signed, not notarized; see the README for how to open it.

### Added
- Menu-bar progress bar that shows today's scan as a percentage, then a tick or a warning.
- Daily scan on your first login, wake or unlock each day, from an hour you choose.
- Built-in engine for public job APIs: Arbeitnow, and company boards on Greenhouse, Lever and Ashby. Remotive is optional.
- Filters for level words, field words, excluded titles, locations, remote roles and years of experience. Matching is by whole word.
- Today page with live progress and results. History page with past runs.
- Summary popup with new roles, links and your deadlines. Error popup when a source or review fails.
- Optional AI review with your own Claude Code or Codex command-line tool: one agent reviews, or they alternate with a quick second check.
- Workspace mode, which shows progress and results from your own scanner folder and writes settings back to it.
- First-run setup, launch at login and an update check against GitHub Releases.
