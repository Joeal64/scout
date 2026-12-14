# Troubleshooting

### "Dawnroles can't be opened because Apple cannot check it for malicious software"
This preview isn't notarized: that needs a paid Apple Developer ID. To open it:
1. Right-click Dawnroles in Applications and choose **Open**, then **Open** again; or
2. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.

You only need to do this once. You can also build it yourself from source (see CONTRIBUTING.md).

### Nothing happens in the morning
- Settings → Schedule: check that "Scan once a day" is on and the "Not before" hour has passed.
- The scan starts on your first login, wake or unlock after that hour, once the Mac is online.
- It runs once a day. Use **Run today's scan** from the menu for a manual run.

### A source shows as failed
A job board may be down or rate-limiting. The rest of the run still counts. Dawnroles tries again tomorrow.

### The AI review was skipped
Settings → AI review shows whether Claude Code and Codex were found. Install the tool, sign in once in Terminal, then click **Check again**.

### Start fresh
Quit Dawnroles and delete `~/Library/Application Support/Dawnroles`.
