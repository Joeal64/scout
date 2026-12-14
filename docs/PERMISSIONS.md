# Permissions

Scout asks macOS for very little.

- **Network access** to read job postings and check for updates.
- **Login item** (optional) so it opens when you log in. Change it in Settings or in System Settings → General → Login Items.
- **Files**: its own folder in Application Support and files or workspaces you select.

It does **not** need Accessibility, Screen Recording, Full Disk Access, contacts, calendar or location.

If you turn on AI review, Claude Code or Codex runs as your user, with the access those tools normally have. Scout tells them to read and edit only today's run folder.

- **CV import** reads the file you choose. AI search setup sends reviewed text only after you select a provider.
- **Optional browser extension** uses activeTab and scripting for the page where you invoke Scout. Profile transfer uses the clipboard.
- **Feedback** reads the public contact configuration from the Scout project website. The email client handles sending.
