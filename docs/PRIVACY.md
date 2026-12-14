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

Choosing Send to Claude Code or Send to Codex sends the description shown in the preview to your selected provider through its installed tool. This is separate from scan review. Your provider’s terms and account usage apply. Scout previews the proposed filters and asks for missing details locally. Cancel discards the suggestion in Scout. It cannot undo a request already sent.

## Workspace mode

If you point Scout at your own scanner folder, that scanner decides what it reads and sends. Scout only reads its progress and results and writes your settings to `scan_prefs.json` in that folder.
