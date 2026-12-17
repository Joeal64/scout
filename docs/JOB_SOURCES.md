# Where Scout gets jobs from

Checked on 14 December 2026. "Tested" means I called the source from a script and got real listings back. "Reported" means I read about it but couldn't confirm it myself.

## What Scout reads now

| Source | How | Tested | Good for grads? |
|---|---|---|---|
| Company boards on Greenhouse, Lever, Ashby, SmartRecruiters, Workable and Workday (260 companies in the lists) | Official public job APIs | Yes. 10,983 postings in 68 s from the first 196 companies, all result links live | Yes. This is where most big tech, AI and trading firms post their grad roles |
| Simplify's new-grad list on GitHub | Public JSON file, updated daily by hand | Yes. 3,052 active roles, 117 matched Ireland and the UK | Best single source for grad tech roles. It has no licence file, so it's opt-in and credited |
| Arbeitnow | Public API | Yes | A few, mostly Germany |
| Remotive, RemoteOK, Himalayas, Jobicy, Working Nomads | Public APIs | Yes. 437 listings, only 3 entry-level and none in software | Hardly ever. They're experienced remote roles |
| LinkedIn | Public guest job pages, paced | Yes. 4 Dublin and Cork grad roles in 68 s | Yes, but slow, rate limited and against LinkedIn's terms, so it's opt-in with a warning |
| Indeed, IrishJobs, GradIreland, Jobs.ie, Glassdoor | Searched by the user's AI agent through web search | Claude Code ran it; nothing extra found that day | Indeed and IrishJobs refuse automated requests (HTTP 403), so Scout doesn't read them directly |

## What similar tools do

- **HiringCafe** says it watches tens of thousands of employer career pages and ATSs (applicant tracking systems) several times a day. Third parties list Greenhouse, Lever, Workable, Workday, SuccessFactors and BambooHR among them. *Reported, not tested.* ([Crunchbase](https://www.crunchbase.com/organization/hiringcafe), [Jobright review](https://jobright.ai/blog/hiringcafe-review-2026-features-pros-cons-and-alternatives/))
- **Simplify** says it checks career pages at tech companies every hour. Its New-Grad-Positions list is what Scout now reads. *The list was tested; their own collection method is reported.* ([repo](https://github.com/SimplifyJobs/New-Grad-Positions))
- **Adzuna** has a free self-serve API that covers Ireland (`ie`). Each user would need their own app ID and key. *Reported.* ([Adzuna developer](https://developer.adzuna.com/overview))

So the tools that work well mostly read employers' own systems directly. That's the same approach as Scout's company lists, just at a bigger scale.

## What to add next, in order

1. **SmartRecruiters and Workable company boards.** Done on 15 December 2026. This added Bosch, Version 1, Wise, Experian, Sopra Steria and others.
2. **Workday boards.** Done on 15 December 2026, as its own list because it's slower. Scout searches each site a few times and stops if Workday refuses. It found graduate roles at Stryker in Cork, Analog Devices in Limerick and LSEG.
3. **Adzuna as an optional source**, where users paste in their own free key. It's the only aggregator found with a proper free API that covers Ireland.
4. **Simplify's internship list** for students. It's the same format as the new-grad list.

## What not to do

- Don't scrape Indeed, IrishJobs or Glassdoor. They block apps on purpose, and getting around that means beating their bot protection. Web search through the user's own AI is the honest route.
- Don't turn on the remote boards by default for graduate users. They add time and almost never match.

## LinkedIn applicant counts in 0.4.7

Enable LinkedIn in Settings to see the count options. Scout uses an explicit label from an existing listing when available. Many job cards have no count. For those, open the LinkedIn link in the role, choose **Add count** and paste the full label, such as “12 applicants” or “35 people clicked apply”. Choose **Update count** to replace or remove a manual entry.

Low means 25 or fewer applicants, moderate means 26 to 75 and high means more than 75. These bands describe reported interest on LinkedIn only. A click does not confirm that an application was submitted. Scout keeps lower bounds such as “100+ applicants” separate from exact counts. It cannot see the employer’s total applicant pool.

The optional sort and alerts use exact counts less than 24 hours old. Alerts are for fewer than 25 applicants. Missing counts never count as zero. Turn off LinkedIn or its count option to hide these details.
