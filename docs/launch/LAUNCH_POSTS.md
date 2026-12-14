# Scout launch posts

Ready to copy. Joeal posts these himself. Replace `<link>` with `https://joeal64.github.io/scout/` once the site is live.

---

## GitHub release notes (v0.2.0)

**Scout 0.2.0: first public preview**

Scout is a small, free, open-source Mac menu-bar app that checks job boards every morning and shows you only the new roles that fit you, plus your upcoming assessments and deadlines.

- Runs itself once a day, on your first login, wake or unlock
- Only new roles, each linked to the original posting with its source
- Filters for level, field, location, remote and years of experience
- Summary popup when the run finishes, and an error popup if something breaks
- Optional AI double-check with your own Claude Code or Codex
- No account, no tracking: applications are stored locally and optional AI uses your chosen provider

**Install:** download the DMG, drag Scout to Applications, then right-click → Open the first time. This preview isn't notarized by Apple yet; see the README.

---

## Reddit

Check each subreddit's self-promotion rules before posting. r/macapps and r/SideProject allow your own projects with a clear disclosure. r/opensource prefers a focus on the code. Don't post the same text everywhere on the same day.

### r/macapps

**Title:** I made Scout, a free open-source menu-bar app that checks job boards every morning and shows only new roles

**Body:**
I'm a final-year CS student, and I got tired of opening the same job boards every morning to see whether anything new had appeared. So I built Scout.

What it does:
- Once a day, on your first login, wake or unlock, it checks job boards and the company career pages you choose (Greenhouse, Lever, Ashby and Arbeitnow)
- It keeps only roles that match your level, field, locations and years of experience
- It shows **only what's new since yesterday**, plus any assessments or deadlines you've added
- A small compass and percentage in the menu bar while it runs, then a summary popup

It's free and open source (MIT), with no account and no tracking. Your data stays on your Mac. Optionally, it can ask Claude Code or Codex (your own install) to open each posting and drop roles that don't really fit.

It's a preview: not notarized yet, so you need right-click → Open the first time. Feedback is very welcome, especially on which job sources to add next.

GitHub + download: <link>

*Disclosure: I built this.*

### r/SideProject

**Title:** Scout: I turned my daily job-board refreshing into a Mac menu-bar app

**Body:**
During my graduate job search I was checking dozens of career pages every morning. I automated it for myself, and then decided to make it usable for anyone.

Scout is a native macOS menu-bar app (Swift/SwiftUI). Each morning it reads public job-posting APIs (Greenhouse, Lever, Ashby and Arbeitnow), filters by your criteria and shows only new roles plus your upcoming deadlines. It runs itself on first wake, and it's private, free and open source.

Things I learned building it:
- Public ATS APIs make this possible without scraping
- Whole-word matching matters ("AI" shouldn't match "paid")
- Most job sites forbid scraping, so Scout only uses sources meant to be read

Next on the roadmap: save, hide and mark-applied, a CV "application kit", and later a form-autofill browser extension that never submits for you.

<link>

### r/opensource

**Title:** Scout (MIT): a local-first job-search digest for macOS, built on public ATS APIs

**Body:**
Scout is a small Swift app that pulls postings from public job-board APIs (Greenhouse, Lever, Ashby and Arbeitnow), applies your filters and shows a daily digest of new roles in the menu bar. There's no server and no telemetry; config is a plain JSON file. Contributions welcome: more public job sources, a Windows/Linux port of the engine, and accessibility.

Repo: https://github.com/Joeal64/scout

---

## YouTube

**Title:** Scout: never refresh job boards again (free Mac app)

**Description:**
Scout is a free, open-source Mac menu-bar app that checks job boards every morning and shows only the new roles that fit you, plus your upcoming assessments and deadlines.

0:00 The problem: checking job boards every day
0:10 Scout in the menu bar
0:20 Today's summary: new roles and deadlines
0:35 Setting your filters
0:45 Private by default, and how to download

Download (free): <link>
Source code: https://github.com/Joeal64/scout

**Tags:** job search, mac app, menu bar app, graduate jobs, job hunting, open source, swift, productivity, career, entry level jobs

---

## Instagram (Reel caption)

Stop refreshing job boards 🧭

Scout checks them for you every morning and shows only what's new, right in your Mac's menu bar.

✓ New roles only, with links
✓ Assessments and deadlines up front
✓ Free, open source, no account

Link in bio 🔗

#jobsearch #gradjobs #macapps #productivity #opensource #careertips #jobhunting #studentlife #techjobs #buildinpublic

---

## LinkedIn (optional, from Joeal's account)

During my graduate job search I kept checking the same career pages every morning, so I built a tool to do it for me. Now it's free and open source for anyone: **Scout**, a Mac menu-bar app that shows only the new roles that fit you, plus your upcoming deadlines.

Built with Swift/SwiftUI on public job-board APIs, local-first, with no account and no tracking. Feedback welcome! <link>
