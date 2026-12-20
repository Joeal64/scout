# Privacy

Scout requires no account. Usage sharing in the app is off by default.

## Website totals

The Scout website counts page loads, clicks on Features and FAQ, and clicks through to GitHub downloads. It skips these counters when your browser signals Do Not Track or Global Privacy Control. No tracking cookies, visitor identifiers, URL parameters or referrers are sent by the counter. Counts are approximate and cannot tell us how many different people visited. GitHub separately provides aggregate download counts.

## Optional app usage

In builds with Share usage totals under Settings, you can opt in or turn it off at any time. Scout counts the first completed scan, each day with a completed scan and the first role you save or track after opting in. It sends a fixed event name including Mac or Windows to usescout.pages.dev. It sends no account, device ID, application details, job titles, CV, prompts or search terms. Local flags prevent repeat counts. Previous totals cannot be linked back to you.

Cloudflare handles network requests and sees normal connection information such as IP addresses. Scout’s private counters store only a UTC day, event name and total. They contain no individual visitor records.

## What stays on your Mac

Your settings, the roles it finds, your deadlines and the run history are saved in `~/Library/Application Support/Scout`. Delete that folder to remove everything.

## Who Scout talks to

| Destination | When | What is sent |
|---|---|---|
| Company job boards on Greenhouse, Lever, Ashby, SmartRecruiters, Workable and Workday (from your company lists) | every scan | an ordinary web request with the `Scout` User-Agent. No personal data. |
| GradIreland, Arbeitnow, Remotive, RemoteOK, Himalayas, Jobicy, Working Nomads | only the boards you turn on | the same. No personal data. |
| Claude Code or Codex, **only when you press Help me tell it, Find interview info or Find a recruiter** | to match your own jobs and projects to the role | the role, plus your experience, projects, education and skills from the CV you imported, without your name, email, phone, links or postcode |
| The job post's own page | when you open a role that was saved without its text | an ordinary page request, to read the pay and office days |
| usescout.pages.dev | once a day, to get newer company and interview guides | only the request for the file. Nothing about you or your search. |
| raw.githubusercontent.com (Simplify new-grad list) | only if you turn it on | the same. No personal data. |
| LinkedIn's public job search | only if you turn it on | your search keywords and locations, with no sign-in. Scout waits between pages. LinkedIn may still limit or block these requests. |
| api.github.com and github.com | once a day to check for updates, to download one you accept, and as a quick "are we online" check | an ordinary web request. No personal data. |
| usescout.pages.dev | when you open Feedback, to find the contact address | an ordinary web request. No message content. |
| Claude Code or Codex, **only if one runs the scan or the checks** | to check today's roles, search the sites you list under "Web search by your AI", and fill in Company & recruiter | runs your own installed tool, signed in with your own account. It gets your search preferences, today's roles and the sites to search, under that provider's terms. |
| Ollama or LM Studio, **only if you choose a local model** | to check today's roles | runs on your Mac at 127.0.0.1. Nothing leaves your Mac. |
| A hosted model you set up (for example Kimi, Qwen, DeepSeek or Mistral), **only if you choose it** | to check today's roles | your goal, locations, experience limit, ruled-out rules and up to 1,800 characters of each posting, sent over HTTPS to the address you entered with your API key. This costs money on your account and that provider's terms apply. |

Scout never signs in to job sites, never applies and never messages anyone for you. Sites like Indeed and IrishJobs block apps, so Scout doesn't read them directly. If you list them, your AI agent searches them on the web instead.

## Keys and stored data

- Hosted model API keys are saved in the macOS Keychain, tied to the HTTPS address you entered. They are never written to `config.json` or the logs. Scout refuses addresses that aren't HTTPS or that contain a username, password, query or fragment, and it doesn't follow redirects, so a key isn't sent to another server.
- AI agents run with limited permissions. Claude Code can only search and fetch web pages, and Codex runs in a read-only sandbox. Neither keeps a session, and neither can edit your files or run commands.
- `ai_usage.jsonl` records when each AI call ran, how long it took, the token count, whether it worked and a short note when it failed. It doesn't store prompts or replies. Error output is read only to spot usage limits and is not saved.

## Optional AI search setup

Choosing Send to Claude Code or Send to Codex sends the description and any CV text in the preview to your selected provider through its installed tool. This is separate from scan review. Your provider’s terms and account usage apply. Scout previews the proposed filters and asks for missing details locally. Cancel discards the suggestion in Scout. It cannot undo a request already sent.

Scout extracts CV text locally from PDF, DOCX or TXT. Review and remove personal information before sending. Scout does not save the original file or CV text in its search settings. Review the generated summary and selected keywords before saving, as they become part of your profile and may be used for later reviews.

## Workspace mode

If you point Scout at your own scanner folder, that scanner decides what it reads and sends. Scout only reads its progress and results and writes your settings to `scan_prefs.json` in that folder.

## CV drafts and side questions

**Tailor CV** compares your CV with role terms locally. CV text and editable drafts stay in Scout’s memory until cleared, replaced or the app quits. Files you export are saved in the folder you choose. Clicking a referral link opens Google with the company and school or job function, without your CV.

**Ask agent** sends your question, the recent chat and your latest scan (roles, ruled-out roles, deadlines, warnings, the report and your search settings) to the AI you picked. Turn off "Let it read this scan" to send only the chat. Gmail links and your CV are never included. Scout forgets the chat when you clear it, switch AI or quit. The chat can't control the scanner.

## Application Kit and extension preview

Application Kit extracts contact information locally, independently of optional AI setup. The editable fields stay in memory until cleared or Scout quits. Copying uses the system clipboard, which other apps, clipboard managers and synced devices may read. Scout tries to clear its unchanged clipboard entry after two minutes.

The extension requests activeTab and scripting when invoked. It keeps pasted data in the popup for that session. Preview checks field labels on supported sites without sending profile values to the page. Filling shares selected values with the site, which may process them immediately, even before submission. The extension has no background service or persistent profile storage.

## Applications, assessments and feedback

Scout keeps application stages, hidden roles, recruiter drafts, reminders and assessment links locally in marks.json. Assessment links can contain private invitation tokens. Do not share that file. A Gmail shortcut opens the URL you provide or searches Gmail using the company and task name. Scout does not request inbox access.

Opening Feedback checks the project website for an email address. No message content is included in that request. When an address is available you can review a message in your email client. GitHub issues are public and separate from email. Never include a CV, private invitation link or account credentials in a public issue.
