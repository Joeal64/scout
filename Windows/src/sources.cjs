const { parseFragment } = require("parse5");
const { day, word, validURL, match } = require("./core.cjs");
const { setTimeout: wait } = require("node:timers/promises");
function plain(html = "") {
  if (!html) return "";
  const visit = (n) =>
    n.value ||
    (["style", "script"].includes(n.tagName)
      ? ""
      : (n.childNodes || []).map(visit).join(" "));
  let s = String(html).slice(0, 120000);
  if (/[<&]/.test(s)) s = visit(parseFragment(s));
  if (/<\/?\w/.test(s)) s = visit(parseFragment(s));
  return s.replace(/\s+/g, " ").trim();
}
const date = (v) =>
  v && !isNaN(new Date(v * 1 || v))
    ? day(new Date(typeof v === "number" && v < 1e11 ? v * 1000 : v))
    : undefined;
async function request(url, signal, body, raw = false) {
  for (let attempt = 0; ; attempt++) {
    try {
      const res = await fetch(url, {
        signal: AbortSignal.any([signal, AbortSignal.timeout(18000)]),
        headers: {
          "User-Agent": "Scout/0.4.2 (personal job search)",
          ...(body ? { "Content-Type": "application/json" } : {}),
        },
        ...(body ? { method: "POST", body: JSON.stringify(body) } : {}),
      });
      if (!res.ok) throw Error("HTTP " + res.status);
      if (+res.headers.get("content-length") > 70000000)
        throw Error("Feed is too large");
      return await (raw ? res.text() : res.json());
    } catch (e) {
      if (signal.aborted || attempt || /HTTP 4/.test(e.message)) throw e;
      await wait(800, null, { signal });
    }
  }
}
const boards = {
  arbeitnow: "Arbeitnow",
  gradireland: "GradIreland",
  remotive: "Remotive",
  remoteok: "RemoteOK",
  himalayas: "Himalayas",
  jobicy: "Jobicy",
  workingnomads: "Working Nomads",
  linkedin: "LinkedIn",
  simplify: "Simplify new-grad list",
};
function sources(c, packs) {
  const s = c.sources,
    out = new Map();
  for (const [ats, name] of Object.entries(boards))
    if (
      s[ats] &&
      (ats !== "gradireland" ||
        word(c.locations.join(" "), [
          "Ireland",
          "Dublin",
          "Cork",
          "Galway",
          "Limerick",
          "Waterford",
          "Belfast",
        ]))
    )
      out.set(ats, { name, ats });
  for (const a of [
    ...packs.filter((p) => s.packs.includes(p.id)).flatMap((p) => p.companies),
    ...s.companies,
  ])
    out.set(a.ats + "/" + a.id, a);
  return [...out.values()];
}
async function collect(
  { ats, name, id },
  c,
  get,
  pause = async () => {},
  delay = wait,
) {
  const out = [];
  const push = (
    j,
    title,
    location,
    url,
    posted,
    description,
    remote = false,
    company = name,
    provider_url = url,
    closes,
  ) => {
    if (title && validURL(url))
      out.push({
        ...(ats === "linkedin" && { interest: j.interest }),
        title: plain(title),
        company: plain(company),
        location: plain(location),
        provider: boards[ats] || ats,
        provider_url,
        url,
        posted: date(posted),
        description: plain(description),
        remote: !!remote,
        closes,
        source: boards[ats] ? "board" : "direct",
      });
  };
  if (id && !/^[\w.-]+(?:\/[\w.-]+)?$/.test(id))
    throw Error("Check the board ID");
  switch (ats) {
    case "greenhouse":
      for (const j of (
        await get(
          "https://boards-api.greenhouse.io/v1/boards/" +
            id +
            "/jobs?content=true",
        )
      ).jobs)
        push(
          j,
          j.title,
          j.location?.name,
          j.absolute_url,
          j.first_published || j.updated_at,
          j.content,
          /remote/i.test(j.location?.name),
        );
      break;
    case "lever":
      for (const j of await get(
        "https://api.lever.co/v0/postings/" + id + "?mode=json",
      ))
        push(
          j,
          j.text,
          j.categories?.allLocations?.join("; ") || j.categories?.location,
          j.hostedUrl,
          j.createdAt,
          j.descriptionPlain,
          j.workplaceType === "remote",
        );
      break;
    case "ashby":
      for (const j of (
        await get("https://api.ashbyhq.com/posting-api/job-board/" + id)
      ).jobs)
        push(
          j,
          j.title,
          [
            j.location,
            ...(j.secondaryLocations || []).map((x) => x.location),
          ].join("; "),
          j.jobUrl,
          j.publishedAt,
          j.descriptionPlain,
          j.isRemote,
        );
      break;
    case "workable":
      for (const j of (
        await get(
          "https://apply.workable.com/api/v1/widget/accounts/" +
            id +
            "?details=true",
        )
      ).jobs)
        push(
          j,
          j.title,
          [j.city, j.state, j.country].filter(Boolean).join(", "),
          j.url,
          j.published_on,
          j.description,
          j.telecommuting,
        );
      break;
    case "smartrecruiters":
    case "workday": {
      const wd = ats === "workday",
        [host, site] = id.split("/"),
        origin = "https://" + host + ".myworkdayjobs.com";
      if (wd && !/^[\w-]+\.wd\d+\/[\w.-]+$/.test(id))
        throw Error("Use employer.wd1/Careers");
      const base = wd
        ? origin + "/wday/cxs/" + host.split(".")[0] + "/" + site
        : "https://api.smartrecruiters.com/v1/companies/" + id + "/postings";
      const queries = [""],
        seen = new Set();
      let details = 0;
      for (const q of queries)
        for (
          let offset = 0;
          offset < (wd ? 100 : 1000);
          offset += wd ? 20 : 100
        ) {
          await pause();
          const d = wd
            ? await get(base + "/jobs", {
                appliedFacets: {},
                limit: 20,
                offset,
                searchText: q,
              })
            : await get(
                base +
                  "?limit=100&offset=" +
                  offset +
                  (q ? "&q=" + encodeURIComponent(q) : ""),
              );
          for (const j of wd ? d.jobPostings : d.content) {
            const key = wd ? j.externalPath : j.id;
            if (seen.has(key)) continue;
            seen.add(key);
            const t = wd ? j.title : j.name,
              l = wd
                ? j.locationsText
                : j.location?.fullLocation ||
                  [j.location?.city, j.location?.country].join(", ");
            let detail = {};
            if (details < 15 && match({ title: t, location: l }, c) != null) {
              details++;
              await pause();
              try {
                detail = await get(base + (wd ? key : "/" + key));
              } catch {}
            }
            const info = detail.jobPostingInfo || {};
            push(
              j,
              t,
              info.location || l,
              wd
                ? origin + "/" + site + key
                : "https://jobs.smartrecruiters.com/" + id + "/" + key,
              info.startDate || j.releasedDate,
              wd
                ? info.jobDescription
                : Object.values(detail.jobAd?.sections || {})
                    .map((v) => v.text)
                    .join(" "),
              j.location?.remote || /remote/i.test(l),
            );
          }
          const total = d.total ?? d.totalFound;
          if (!q && total > (wd ? 100 : 1000) && c.title_include.length) {
            queries.push(...c.title_include.slice(0, 4));
            break;
          }
          if (offset + (wd ? 20 : 100) >= total) break;
        }
      break;
    }
    case "gradireland": {
      const root = "https://gradireland.com/",
        xml = await get(root + "sitemap-0.xml", null, true);
      const slugs = [
        ...new Set(
          Array.from(
            xml.matchAll(
              /<loc>https:\/\/gradireland.com\/jobs\/([^<]+-\d+)<\/loc>/g,
            ),
            (m) => m[1],
          ),
        ),
      ];
      const number = (s) => +s.split("-").at(-1);
      let failed = 0;
      for (const s of slugs
        .filter(
          (s) =>
            !c.field_keywords.length ||
            word(s.replaceAll("-", " "), c.field_keywords),
        )
        .sort((a, b) => number(b) - number(a))
        .slice(0, 120)) {
        await pause();
        await delay(250);
        let j;
        try {
          j = (
            await get(
              root +
                "page-data/jobs/" +
                encodeURIComponent(s) +
                "/page-data.json",
            )
          ).result.data.opportunity;
        } catch {}
        if (!j) {
          if (++failed >= 8 && !out.length)
            throw Error("GradIreland did not answer");
          continue;
        }
        const r = j.relationships || {},
          url = j.field_application_url?.uri,
          page = root + "jobs/" + s;
        if (
          r.field_opportunity_type?.map((v) => v.label).join() ===
            "Internship" &&
          c.profile.level !== "student" &&
          !c.big_firm_internships
        )
          continue;
        const cities = [
          ...(r.field_city || []).map((v) => v.label),
          ...(r.field_address || []).map((v) => v.field_city_label),
        ].filter(Boolean);
        if (!cities.length && j.field_location) cities.push(j.field_location);
        if (!cities.join().includes(" - ")) cities.push("Ireland");
        push(
          j,
          j.title,
          cities.join("; "),
          validURL(url) && new URL(url).pathname.length > 1 ? url : page,
          j.created,
          j.body?.processed,
          /remote/i.test(r.field_location_type?.label),
          r.field_organisation?.title || j.field_source_organisation_name,
          page,
          j.field_application_deadline?.slice(0, 10),
        );
      }
      break;
    }
    case "linkedin": {
      let first = true;
      for (const query of c.field_keywords.length
        ? c.field_keywords.slice(0, 3)
        : [""])
        for (const start of [0, 25]) {
          await pause();
          if (!first) await delay(8000);
          first = false;
          const params = new URLSearchParams({
            keywords: [c.title_include[0], query].filter(Boolean).join(" "),
            location:
              c.sources.linkedin_location ||
              c.locations.find((x) => x.toLowerCase() !== "remote") ||
              "Worldwide",
            ...(c.posted_within_days > 0 && {
              f_TPR: "r" + c.posted_within_days * 86400,
            }),
            start,
          });
          let html;
          for (let attempt = 0; ; attempt++) {
            try {
              html = await get(
                "https://www.linkedin.com/jobs-guest/jobs/api/seeMoreJobPostings/search?" +
                  params,
                null,
                true,
              );
              break;
            } catch (e) {
              // Wait out "too many requests" (45 s, 90 s, 180 s). Never try to get round a block.
              if (!/HTTP (429|999)/.test(e.message) || attempt === 3) throw e;
              await delay([45000, 90000, 180000][attempt]);
              await pause();
            }
          }
          for (const card of html.split("</li>")) {
            const field = (key) =>
              plain(
                card.match(
                  new RegExp(
                    'class="[^"]*' +
                      key +
                      '[^"]*"[^>]*>([^<]*(?:<a[^>]*>[^<]*)?)',
                  ),
                )?.[1],
              );
            push(
              {
                interest: c.sources.linkedin_counts
                  ? require("./interest.cjs").observation(card)
                  : undefined,
              },
              field("base-search-card__title"),
              field("job-search-card__location"),
              card.match(/href="(https:\/\/[^"]+\/jobs\/view\/[^"?]+)/)?.[1],
              card.match(/datetime="([^"]+)/)?.[1],
              "",
              false,
              field("base-search-card__subtitle"),
            );
          }
        }
      break;
    }
    default: {
      const urls = {
        arbeitnow: "https://www.arbeitnow.com/api/job-board-api?page=",
        remotive: "https://remotive.com/api/remote-jobs?limit=300",
        remoteok: "https://remoteok.com/api",
        himalayas: "https://himalayas.app/jobs/api?limit=20&offset=",
        jobicy: "https://jobicy.com/api/v2/remote-jobs?count=100",
        simplify:
          "https://raw.githubusercontent.com/SimplifyJobs/New-Grad-Positions/dev/.github/scripts/listings.json",
        workingnomads: "https://www.workingnomads.com/api/exposed_jobs/",
      };
      for (
        let i = 0;
        i < (ats === "arbeitnow" ? 3 : ats === "himalayas" ? 15 : 1);
        i++
      ) {
        await pause();
        const d = await get(
          urls[ats] +
            (ats === "arbeitnow" ? i + 1 : ats === "himalayas" ? 20 * i : ""),
        );
        for (const j of d.jobs || d.data || d) {
          if (j.active === false || j.is_visible === false) continue;
          push(
            j,
            j.title || j.position || j.jobTitle,
            j.location ||
              j.candidate_required_location ||
              j.locationRestrictions?.join("; ") ||
              j.jobGeo ||
              j.locations?.join("; ") ||
              "",
            j.url || j.applicationLink,
            j.created_at ||
              j.publication_date ||
              j.date ||
              j.pubDate ||
              j.date_posted ||
              j.publishedAt ||
              j.pub_date,
            j.description || j.jobDescription,
            !["arbeitnow", "simplify"].includes(ats) || j.remote,
            j.company_name || j.company || j.companyName,
            urls[ats],
          );
        }
      }
    }
  }
  return out;
}
module.exports = { sources, collect, request, plain };
