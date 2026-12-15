# Troubleshooting

### "Scout can't be opened because Apple cannot check it for malicious software"
Scout isn't notarised by Apple, because that needs a paid developer account. You only have to do this once:
1. Open Scout from Applications and click **Done** on the warning.
2. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.

You only need to do this once. You can also build it yourself from source (see CONTRIBUTING.md).

### Nothing happens in the morning
- Settings → Schedule: check that "Scan once a day" is on and the "Not before" hour has passed.
- The scan starts on your first login, wake or unlock after that hour, once the Mac is online.
- It runs once a day. Use **Run today's scan** from the menu for a manual run.

### A source shows as failed
A job board may be down or rate-limiting. The rest of the run still counts. Scout tries again tomorrow.

### The AI review was skipped
Settings → AI review shows whether Claude Code and Codex were found. Install the tool, sign in once in Terminal, then click **Check again**.

### Start fresh
Quit Scout and delete `~/Library/Application Support/Scout`.
