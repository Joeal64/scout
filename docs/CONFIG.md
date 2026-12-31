# Configuration file

Settings live in `~/Library/Application Support/Scout/config.json`. The app edits this file for you; this page is for people who prefer to edit it by hand.

```json
{
  "version": 1,
  "profile": { "looking_for": "Primary teaching in Leeds", "level": "graduate", "graduation": "July 2028", "available_from": "September 2028" },
  "locations": ["Leeds", "Manchester"],
  "exclude_locations": [],
  "remote_ok": true,
  "title_include": ["graduate", "junior", "entry", "new grad", "associate"],
  "field_keywords": ["software", "engineer", "developer", "data", "ai"],
  "title_exclude": ["senior", "staff", "principal", "lead", "manager"],
  "max_years_experience": 2,
  "exclude_rules": ["roles that need a Master's"],
  "sources": {
    "arbeitnow": true,
    "remotive": false,
    "companies": [
      { "name": "Stripe", "ats": "greenhouse", "id": "stripe" },
      { "name": "Palantir", "ats": "lever", "id": "palantir" }
    ]
  },
  "schedule": { "enabled": true, "earliest_hour": 7, "earliest_minute": 0 },
  "ai": { "mode": "none", "quick_review": true },
  "notify": { "summary_popup": true, "error_popup": true, "sound": true },
  "deadlines": [ { "company": "Example", "what": "Online assessment", "due": "2026-12-20", "url": "" } ]
}
```

- **Company board ids** come from the careers link: `boards.greenhouse.io/<id>`, `jobs.lever.co/<id>`, `jobs.ashbyhq.com/<id>`, `careers.smartrecruiters.com/<id>`, `apply.workable.com/<id>`. For Workday it is the start and end of the link, like `stryker.wd1/StrykerCareers`.
- **ai.mode** is one of `none`, `claude`, `codex` or `alternate`.

### LinkedIn options in 0.4.7

The built-in scanner uses sources.linkedin_counts (default true), sources.linkedin_sort (default false) and sources.linkedin_alert (default false) only when sources.linkedin is enabled. Usage sharing is a separate local preference that cannot be enabled by importing a scanner workspace.
