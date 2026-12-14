# Privacy

Scout has no account, no analytics and no tracking. The developer receives nothing from your Mac.

## What stays on your Mac

Your settings, the roles it finds, your deadlines and the run history are saved in `~/Library/Application Support/Scout`. Delete that folder to remove everything.

## Who Scout talks to

| Destination | Why | What is sent |
|---|---|---|
| Arbeitnow, Greenhouse, Lever, Ashby (and Remotive if you turn it on) | to read public job postings | an ordinary web request with the `Scout` User-Agent. No personal data. |
| api.github.com | to check for a newer version, and as a quick "are we online" check | an ordinary web request. No personal data. |
| Claude Code or Codex, **only if you turn on AI review** | to double-check today's results | runs your own installed tool, signed in with your own account. It reads today's results and the job postings, under that provider's terms. |

## Optional AI search setup

Choosing Send to Claude Code or Send to Codex sends the description and any CV text in the preview to your selected provider through its installed tool. This is separate from scan review. Your provider’s terms and account usage apply. Scout previews the proposed filters and asks for missing details locally. Cancel discards the suggestion in Scout. It cannot undo a request already sent.

Scout extracts CV text locally from PDF, DOCX or TXT. Review and remove personal information before sending. Scout does not save the original file or CV text in its search settings. Review the generated summary and selected keywords before saving, as they become part of your profile and may be used for later reviews.

## Workspace mode

If you point Scout at your own scanner folder, that scanner decides what it reads and sends. Scout only reads its progress and results and writes your settings to `scan_prefs.json` in that folder.

## Application Kit and extension preview

Application Kit extracts contact information locally, independently of optional AI setup. The editable fields stay in memory until cleared or Scout quits. Copying uses the system clipboard, which other apps, clipboard managers and synced devices may read. Scout tries to clear its unchanged clipboard entry after two minutes.

The extension requests activeTab and scripting when invoked. It keeps pasted data in the popup for that session. Preview checks field labels on supported sites without sending profile values to the page. Filling shares selected values with the site, which may process them immediately, even before submission. The extension has no background service or persistent profile storage.

## Applications, assessments and feedback

Scout keeps application stages, hidden roles, recruiter drafts, reminders and assessment links locally in marks.json. Assessment links can contain private invitation tokens. Do not share that file. A Gmail shortcut opens the URL you provide or searches Gmail using the company and task name. Scout does not request inbox access.

Opening Feedback checks the project website for an email address. No message content is included in that request. When an address is available you can review a message in your email client. GitHub issues are public and separate from email. Never include a CV, private invitation link or account credentials in a public issue.
