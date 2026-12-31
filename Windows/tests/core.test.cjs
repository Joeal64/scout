const test = require("node:test"),
  assert = require("node:assert/strict"),
  fs = require("node:fs"),
  path = require("node:path");
const {
  defaults,
  match,
  rank,
  tailor,
  latex,
  validURL,
  selected,
  isOA,
} = require("../src/core.cjs");
const { sources, collect, plain } = require("../src/sources.cjs");
const { session, scan } = require("../src/scanner.cjs");
const agents = require("../src/agents.cjs");
const packs = require("../../Engine/packs.json").packs;
const job = {
  title: "Graduate Software Engineer",
  company: "Example",
  location: "Dublin, Ireland",
  url: "https://example.org/a",
  description: "Python and JavaScript",
};
const c = {
  ...defaults(),
  field_keywords: ["software", "engineer"],
  locations: ["Ireland", "United Kingdom"],
};
test("default packs, manual company deduplication", () => {
  const list = sources(c, packs);
  assert(list.length > 50);
  assert.equal(list.filter((a) => a.id === "stripe").length, 1);
});
test("match explains exclusions and respects seniority, age and scheme titles", () => {
  assert(match(job, c).why.length);
  assert.equal(match({ ...job, title: "Senior Software Engineer" }, c), null);
  assert.match(
    match({ ...job, description: "Requires 5+ years of experience" }, c),
    /5\+/,
  );
  assert.match(match({ ...job, location: "Dublin, Ohio" }, c), /location/i);
  assert(match({ ...job, title: "Technology Graduate" }, c).why);
  assert.equal(match({ ...job, closes: "2000-12-12" }, c), null);
  assert(isOA({ what: "Online coding assessment" }));
});
test("CV matches, deduplication, safe export and URI checks", () => {
  const cv =
    "Example\nSkills: Java, Python\n- Worked on projects\n- Python systems";
  const [best] = rank(cv, [{ ...job, ...match(job, c) }]);
  assert(best.shared.includes("python"));
  assert(tailor(cv, best).includes("Skills: Python, Java"));
  assert(latex("A&B 90%").includes("A\\&B 90\\%"));
  assert(!validURL("javascript:alert(1)"));
  assert(!validURL("file:///etc"));
  assert.equal(plain("&lt;p&gt;Test&lt;/p&gt;"), "Test");
});
const config = () => ({
  ...defaults(),
  sources: {
    companies: [{ name: "Example", ats: "greenhouse", id: "example" }],
    packs: [],
  },
});
const fetcher = async () => ({
  jobs: [
    {
      ...job,
      location: { name: job.location },
      absolute_url: job.url,
      content: job.description,
    },
  ],
});
test("same-day repeats retain jobs, next-day suppresses seen jobs", async () => {
  const opts = { c: config(), packs, fetcher, today: "2026-03-01" };
  const { summary, seen } = await scan(opts);
  assert.equal(summary.roles.length, 1);
  assert.equal(
    (await scan({ ...opts, previous: summary, seen })).summary.roles.length,
    1,
  );
  assert.equal(
    (await scan({ ...opts, previous: summary, seen, today: "2026-03-02" }))
      .summary.roles.length,
    0,
  );
});
test("changed settings apply to roles found earlier the same day", async () => {
  const opts = { c: config(), packs, fetcher, today: "2026-03-01" };
  const { summary, seen } = await scan(opts);
  const c = { ...config(), locations: ["Tokyo"], remote_ok: false };
  const moved = await scan({ ...opts, c, previous: summary, seen });
  assert.equal(moved.summary.roles.length, 0);
  const out = moved.summary.excluded.filter((r) => r.url === job.url);
  assert.equal(out.length, 1);
  assert.match(out[0].reason, /location/i);
  // Switching back finds it again.
  const back = await scan({
    ...opts,
    previous: moved.summary,
    seen: moved.seen,
  });
  assert.equal(back.summary.roles.length, 1);
});
test("partial failure and cancelled scans stay distinct", async () => {
  const s = session();
  s.control("stop");
  assert.equal(
    (await scan({ c: config(), packs, s, fetcher })).summary.state,
    "Stopped",
  );
  assert.equal(
    (
      await scan({
        c: config(),
        packs,
        fetcher: () => {
          throw Error("HTTP 429");
        },
      })
    ).summary.errors.length,
    1,
  );
});
for (const k of ["codex", "claude"])
  test(k + " selected, failure retained, review retried offline", async () => {
    const c = config();
    c.ai.mode = k;
    const { summary } = await scan({
      c,
      packs,
      fetcher,
      ask: async () => {
        throw Error("limit");
      },
    });
    assert(summary.roles[0].unchecked);
    assert.equal(summary.failedAgent, k);
    const result = await scan({
      c,
      packs,
      previous: summary,
      retry: true,
      fetcher: () => assert.fail(),
      ask: async (agent) => {
        assert.equal(agent, k);
        return '{"reviews":[{"id":0,"keep":true,"reason":"Graduate role"}]}';
      },
    });
    assert.equal(result.summary.roles[0].reviewed, k);
  });
test("second agent review and alternate date", async () => {
  const c = config(),
    order = [];
  c.ai.mode = "alternate";
  c.ai.second_check = true;
  assert.notEqual(selected(c, "2026-01-01"), selected(c, "2026-01-02"));
  await scan({
    c,
    packs,
    fetcher,
    ask: async (agent) => {
      order.push(agent);
      return '{"reviews":[{"id":0,"keep":true,"reason":"Graduate role"}]}';
    },
  });
  assert.equal(new Set(order).size, 2);
});
test("hosted keys require a secure destination", () => {
  assert.throws(() =>
    agents.endpoint("hosted", { endpoint: "http://example.org/v1" }),
  );
  assert.equal(
    agents.endpoint("hosted", { endpoint: "https://example.org/v1/" }),
    "https://example.org/v1",
  );
});
test("six direct board adapters normalize jobs", async () => {
  const j = {
    ...job,
    name: job.title,
    id: 42,
    text: job.title,
    jobUrl: job.url,
    hostedUrl: job.url,
    absolute_url: job.url,
    location: { name: job.location, fullLocation: job.location },
    locationsText: job.location,
    externalPath: "/job/1",
  };
  for (const ats of [
    "greenhouse",
    "ashby",
    "workday",
    "lever",
    "smartrecruiters",
    "workable",
  ]) {
    const rows = await collect(
      {
        ats,
        id: ats === "workday" ? "company.wd1/Careers" : "company",
        name: "Test",
      },
      c,
      async () =>
        ats === "lever"
          ? [j]
          : { jobs: [j], content: [j], jobPostings: [j], total: 1 },
    );
    assert.equal(rows[0].title, job.title);
    assert(validURL(rows[0].url));
  }
});

const updater = require("../src/updater.cjs");
const wsp = require("../src/workspace.cjs");
test("updates: version compare, right asset, checksum enforced", async () => {
  const os = require("node:os"),
    crypto = require("node:crypto");
  assert.equal(updater.newer("0.4.10", "0.4.9"), true);
  assert.equal(updater.newer("0.4.2", "0.4.2"), false);
  assert.equal(updater.newer("0.4.1", "0.4.2"), false);
  const exe = Buffer.from("fake installer"),
    hash = crypto.createHash("sha256").update(exe).digest("hex");
  const release = {
    tag_name: "v0.4.3",
    body: "Notes",
    assets: [
      "Scout-0.4.3.zip",
      "Scout-0.4.3-windows-arm64-Setup.exe",
      "Scout-0.4.3-windows-x64-Setup.exe",
      "Scout-0.4.3-windows-x64-SHA256SUMS.txt",
    ].map((name) => ({ name, browser_download_url: "https://x.test/" + name })),
  };
  const res = (body) => ({
    ok: true,
    json: async () => body,
    arrayBuffer: async () => Buffer.from(body),
  });
  let sums = hash + "  Scout-0.4.3-windows-x64-Setup.exe\n";
  const get = async (u) =>
    u.endsWith(".exe")
      ? res(exe)
      : u.endsWith(".txt")
        ? res(sums)
        : res(release);
  const u = await updater.check("0.4.2", "x64", get);
  assert.equal(u.name, "Scout-0.4.3-windows-x64-Setup.exe");
  assert.equal(await updater.check("0.4.3", "x64", get), null);
  assert.equal(await updater.check("0.4.2", "arm64", get), null);
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "scout-up-"));
  const file = await updater.download(u, dir, get);
  assert.deepEqual(fs.readFileSync(file), exe);
  sums = "0".repeat(64) + "  Scout-0.4.3-windows-x64-Setup.exe\n";
  await assert.rejects(updater.download(u, dir, get), /checksum/);
  sums = hash + "  Other.exe\n";
  await assert.rejects(updater.download(u, dir, get), /checksum/);
  fs.rmSync(dir, { recursive: true });
});
test("workspace: syncs prefs with backup, runs morning.sh, reads summary", async () => {
  const os = require("node:os");
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "scout-ws-"));
  fs.writeFileSync(
    path.join(dir, "morning.sh"),
    "# _morning.control _morning.skip",
  );
  fs.writeFileSync(
    path.join(dir, "scan_prefs.json"),
    JSON.stringify({ keep: 1, sources: { a: true } }),
  );
  assert.throws(() => wsp.prefs(os.tmpdir()), /morning.sh/);
  wsp.sync({ workspace: dir, roles: ["x"], sources: { b: true } });
  const saved = JSON.parse(fs.readFileSync(path.join(dir, "scan_prefs.json")));
  assert.equal(saved.keep, 1);
  assert.deepEqual(saved.sources, { a: true, b: true });
  assert.equal(saved.workspace, "");
  assert.ok(fs.existsSync(path.join(dir, "scan_prefs.json.before-scout")));
  const { day } = require("../src/core.cjs"),
    date = day(),
    calls = [],
    events = [];
  const invoke = async (program, args) => {
    calls.push([program, ...args].join(" "));
    if (args[0] === "./morning.sh") {
      const out = path.join(dir, "runs", date + "_full_rescan");
      fs.mkdirSync(out, { recursive: true });
      fs.writeFileSync(
        path.join(out, "SUMMARY.json"),
        JSON.stringify({
          headline: "2 new",
          roles: [
            {
              title: "Graduate Engineer",
              company: "A",
              url: "https://a.test/1",
              why: ["fits"],
            },
            { title: "Bad", company: "B", url: "javascript:alert(1)" },
          ],
          errors: [],
        }),
      );
      fs.writeFileSync(path.join(dir, "runs", ".morning_" + date), "");
      fs.writeFileSync(
        path.join(dir, "runs", date + "_morning.status"),
        "done",
      );
    }
    return { stdout: "50%" };
  };
  const s = { emit: (m, x) => events.push([m, x]), state: {} };
  const r = await wsp.run({ workspace: dir }, s, true, invoke);
  assert.equal(r.roles.length, 1);
  assert.equal(r.headline, "2 new");
  assert.ok(calls.some((c) => c.startsWith("bash ./morning.sh " + date)));
  assert.equal(events[0][1].canControl, true);
  // A manual rerun archives the earlier run first.
  await wsp.run({ workspace: dir }, s, true, invoke);
  assert.equal(fs.readdirSync(path.join(dir, "runs", "archive")).length, 2);
  fs.rmSync(dir, { recursive: true });
});
test("linkedin follows Posted within and needs no AI", async () => {
  const { collect } = require("../src/sources.cjs");
  const { config } = require("../src/core.cjs");
  for (const [days, want] of [
    [7, "f_TPR=r604800"],
    [0, null],
  ]) {
    const c = config({ posted_within_days: days, ai: { mode: "none" } });
    c.sources.linkedin = true;
    const urls = [];
    await collect(
      { ats: "linkedin", name: "LinkedIn" },
      c,
      async (u) => (urls.push(u), ""),
      async () => {},
      async () => {},
    );
    assert.ok(urls.length > 0);
    for (const u of urls)
      assert.equal(u.includes("f_TPR"), !!want) ||
        (want && assert.ok(u.includes(want)));
  }
});
test("linkedin waits out limits, stops on access denied", async () => {
  const { collect } = require("../src/sources.cjs");
  const { config } = require("../src/core.cjs");
  const c = config({ ai: { mode: "none" } });
  c.sources.linkedin = true;
  c.field_keywords = ["software engineer"];
  const run = async (codes) => {
    const waits = [];
    let i = 0;
    const get = async () => {
      const code = codes[i++] ?? 200;
      if (code !== 200) throw Error("HTTP " + code);
      return "";
    };
    try {
      await collect(
        { ats: "linkedin", name: "LinkedIn" },
        c,
        get,
        async () => {},
        async (ms) => waits.push(ms),
      );
      return { ok: true, waits };
    } catch (e) {
      return { ok: false, waits, error: e.message };
    }
  };
  const once = await run([429]);
  assert.equal(once.ok, true);
  assert.ok(once.waits.includes(45000));
  const always = await run([429, 429, 429, 429]);
  assert.equal(always.ok, false);
  assert.deepEqual(
    always.waits.filter((w) => w > 8000),
    [45000, 90000, 180000],
  );
  const denied = await run([403]);
  assert.equal(denied.ok, false);
  assert.equal(denied.error, "HTTP 403");
  assert.equal(denied.waits.filter((w) => w > 8000).length, 0);
});

test("made-up job seekers match the same jobs as on Mac", () => {
  const { config, levelPreset } = require("../src/core.cjs");
  const file = path.join(__dirname, "../../Tests/people.json");
  const wrong = [];
  for (const p of JSON.parse(fs.readFileSync(file)).people) {
    const c = config({
      ...levelPreset(p.level),
      profile: { level: p.level },
      field_keywords: p.titles,
      locations: p.locations,
      remote_ok: p.remote_ok,
    });
    const keeps = (j) => {
      const r = match(
        {
          provider: "Example",
          company: "Example",
          url: "https://example.org",
          description: "",
          ...j,
        },
        c,
      );
      return !!r && typeof r !== "string";
    };
    for (const j of p.show)
      if (!keeps(j))
        wrong.push(p.name + ": should show " + j.title + " · " + j.location);
    for (const j of p.hide)
      if (keeps(j))
        wrong.push(p.name + ": should hide " + j.title + " · " + j.location);
  }
  assert.deepEqual(wrong, []);
});
test("nothing personal ships as a default", () => {
  const d = defaults();
  assert.deepEqual(
    [
      d.field_keywords,
      d.locations,
      d.sources.companies,
      d.profile.looking_for,
      d.sources.linkedin_location,
    ],
    [[], [], [], "", ""],
  );
});

test("guides match the right company and role, like on Mac", () => {
  const g = require("../src/guides.cjs"),
    { word } = require("../src/core.cjs"),
    file = JSON.parse(
      fs.readFileSync(path.join(__dirname, "../../Engine/guides.json")),
    );
  const has = (n, u) => !!g.find(file, n, u);
  assert(
    g.valid(file) && has("Monzo") && has("Monzo Ltd") && has("Deliveroo "),
  );
  assert(
    !has("Nobody Example Ltd") &&
      !has("Runway") &&
      !has("Solaris", "https://example.org"),
  );
  assert(
    !has("Runway", "https://example.org/runway") &&
      has("Runway", "https://jobs.ashbyhq.com/runway/123"),
  );
  assert(has("Visa", "https://visa.wd5.myworkdayjobs.com/Visa/job/1"));
  const m = (t) => g.interviews(g.find(file, "Monzo"), t, word);
  assert.equal(m("Senior Credit Risk Analyst").best.role, "Credit and risk");
  assert.equal(m("Backend Engineer").best.role, "Engineering");
  assert.equal(m("Office Manager").best, null);
  assert.equal(m("Office Manager").others.length, 2);
  assert.equal(g.newest({ ...file, updated: "2020-01-01" }, file), file);
  assert.equal(g.newest(file, { version: 1 }), file);
});
test("AI research is cleaned before it is saved", () => {
  const g = require("../src/guides.cjs");
  assert.equal(g.clean("interview", { stages: [] }), null);
  assert.equal(g.clean("company", { summary: 5 }), null);
  const v = g.clean("interview", {
    stages: [["Call", "Short"], "bad", [3]],
    by: "someone",
    year: "2026",
    extra: 1,
  });
  assert.deepEqual(v.stages, [["Call", "Short"]]);
  assert.equal(v.by, "candidates");
  assert(!("extra" in v));
  assert.equal(
    g.contact("Email anna.smith@example.com today"),
    "anna.smith@example.com",
  );
  for (const t of [
    "Need an adjustment? Write to jane.doe@example.com",
    "Send to talent.team@example.com",
    "careers@example.com",
  ])
    assert.equal(g.contact(t), "");
});

test("finished and dismissed deadlines survive rewording", () => {
  const { inList, taskKeys } = require("../src/core.cjs");
  const t = { company: "Example", what: "Online test", due: "2026-12-14" };
  const list = taskKeys(t);
  assert(inList(list, { ...t, company: "EXAMPLE", what: "Four online tests" }));
  assert(!inList(list, { ...t, due: "2026-12-15" }));
  assert(!inList(undefined, t));
  const { without } = require("../src/core.cjs");
  assert.deepEqual(
    without([...list, "Other|x|2026-12-14|"], { ...t, what: "Reworded" }),
    ["Other|x|2026-12-14|"],
  );
});

test("one page, three lists, and the three soonest on Today", () => {
  const { category, dueSoon } = require("../src/core.cjs");
  for (const [what, kind, want] of [
    ["Online test, 40 minutes", , "Assessment"],
    ["Take-home task for the interview", , "Assessment"],
    ["Sam | Lee Follow On, 2:30 pm UK", , "Interview"],
    ["Recorded video interview", "assessment", "Interview"],
    ["Welcome day", "interview", "Interview"],
    ["Welcome day", "assessment", "Assessment"],
    ["Staff Nurse, Manchester", , "Application"],
    ["Call Centre Adviser, interviews in May", "application", "Application"],
  ])
    assert.equal(category({ what, kind }), want, what);
  const all = [
    "2026-12-31",
    "2026-12-14",
    "2026-12-21",
    "2026-12-20",
    "2026-12-29",
  ].map((due) => ({ due }));
  assert.deepEqual(
    dueSoon(all, "2026-12-20").map((t) => t.due),
    ["2026-12-20", "2026-12-21", "2026-12-29"],
  );
});

test("pay, office days, contract and holiday come only from the post", () => {
  const { facts, page, closed } = require("../src/facts.cjs");
  for (const c of JSON.parse(
    fs.readFileSync(path.join(__dirname, "../../Tests/facts.json")),
  ).cases)
    assert.deepEqual(facts(c.text, c.location), c.expect, c.text);
  const html =
    '<script type="application/ld+json">{"@type":"JobPosting","description":"&lt;p&gt;Come in 2 days a week in the office&lt;/p&gt;","baseSalary":{"currency":"GBP","value":{"minValue":28000,"maxValue":32000,"unitText":"YEAR"}}}</script>';
  assert.deepEqual(page(html, "Leeds, UK"), {
    pay: "£28,000 to £32,000",
    office: "2 days a week in the office",
  });
  assert(
    closed("https://www.linkedin.com/jobs/view/1") &&
      !closed("https://jobs.lever.co/a/1"),
  );
});

test("interview prep uses the CV without contact details", () => {
  const g = require("../src/guides.cjs"),
    { tokens } = require("../src/core.cjs");
  const cv =
    "Alex Example\nalex@example.org | +44 7700 900123\nLeeds LS1 4AP\nExperience\n- Built a Python API with automated testing for a library app\n- Organised the summer fair for two hundred people\n- Wrote SQL reports in Excel for the finance team";
  const sent = g.anonymous(cv);
  for (const x of ["Alex", "@", "7700", "LS1"]) assert(!sent.includes(x), x);
  assert(sent.includes("Built a Python API"));
  const picks = g.fromCV(
    cv,
    { title: "Backend Engineer", jobTerms: ["python", "api", "sql"] },
    null,
    tokens,
  );
  assert(
    picks[0].line.startsWith("Built a Python API") &&
      !picks.some((p) => p.line.includes("summer fair")),
  );
  assert.equal(
    g.origin({ by: "candidates", reports: 2, year: 2026 }),
    "Reported by 2 candidates · 2026",
  );
  assert.equal(
    g.origin({ by: "candidates", reports: 1 }),
    "Reported by 1 candidate",
  );
  assert.equal(
    g.origin({ by: "candidates", year: 2026 }),
    "Reported by candidates · 2026",
  );
  assert.equal(
    g.clean("interview", { stages: [["Call", ""]], reports: "lots" }).reports,
    undefined,
  );
  assert.deepEqual(
    g.clean("prep", {
      yours: [["Library app", "Explain the design"], ["bad"]],
    }),
    { yours: [["Library app", "Explain the design"]] },
  );
});
test("local prep, city cache and regional sources", () => {
  const { word } = require("../src/core.cjs");
  const g = require("../src/guides.cjs"),
    r = {
      company: "Deloitte",
      title: "Graduate Software Engineer",
      location: "Dublin, Ireland",
      jobTerms: ["sql"],
    },
    f = require("../../Engine/guides.json");
  const company = g.find(f, r.company);
  assert(g.interviews(company, r.title, word, r.location).best);
  assert.equal(g.interviews(company, r.title, word, "London").best, null);
  assert.equal(g.interviews(company, r.title, word, "Dublin, Ohio").best, null);
  assert(g.practice(r).some((x) => x[1].includes("join")));
  assert(g.searches(r).some(([, q]) => q.includes("DevelEire")));
  assert(g.searches(r)[0][1].includes("glassdoor.ie"));
  assert.notEqual(
    g.slot("interview", r),
    g.slot("interview", { ...r, location: "London" }),
  );
  assert(g.practice({}).length >= 3);
});

test("made-up CVs are read into jobs, projects and skills", () => {
  const c = require("../src/cv.cjs"),
    { tokens } = require("../src/core.cjs");
  for (const t of require("../../Tests/cvs.json")) {
    const raw = t.lines.join("\n"),
      d = c.digest(raw),
      sent = c.asText(d);
    assert.deepEqual(
      d.entries.map((e) => [e.kind, e.title, e.dates, e.points.length]),
      t.entries,
      t.name,
    );
    assert.deepEqual(d.skills, t.skills, t.name);
    for (const x of t.contains) assert(sent.includes(x), t.name + ": " + x);
    assert.equal(c.picks(d, t.role, null, tokens)[0]?.title || "", t.best);
    assert(
      !/example\.com|07700|353|sampledev|M1 1AA|Sample /.test(sent),
      t.name,
    );
    assert.deepEqual(c.digest(c.clean(raw)), d, t.name);
  }
});

test("Word CVs keep their bullets", () => {
  const c = require("../src/cv.cjs");
  const d = c.digest(
    c.fromHTML(
      "<p>Sample Person</p><p><strong>EXPERIENCE</strong></p><table><tr><td><p><strong>Barista</strong> | Example Cafe</p></td><td><p>2022 – 2024</p></td></tr></table><ul><li>Ran the till &amp; trained two staff</li><li>Ordered stock</li></ul>",
    ),
  );
  assert.equal(d.entries.length, 1);
  assert.equal(d.entries[0].title, "Barista, Example Cafe");
  assert.equal(d.entries[0].dates, "2022 – 2024");
  assert.deepEqual(d.entries[0].points, [
    "Ran the till & trained two staff",
    "Ordered stock",
  ]);
});

test("time left follows the clock, not the number of sources", () => {
  const pace = require("../src/pace.cjs");
  for (const t of require("../../Tests/pace.json")) {
    const e = pace.estimate(t.runs, t.mark, t.inMark, t.elapsed, t.shown);
    assert.deepEqual(
      e && { ...e, words: pace.words(e) },
      t.left === null
        ? null
        : { left: t.left, percent: t.percent, late: t.late, words: t.words },
      t.name,
    );
  }
  let now = 0;
  const run = (w) => {
    const seen = {};
    for (now = 0; now <= 600; now += 2)
      seen[now] = w.observe(now < 60 ? now * 1.5 : 90);
    return seen;
  };
  const first = pace.watch(undefined, () => now);
  assert.equal(run(first)[300], null);
  const again = run(pace.watch([first.finish()], () => now));
  for (const t of [100, 300, 500])
    assert(
      Math.abs(again[t].percent - t / 6) <= 2 &&
        Math.abs(again[t].left - (600 - t)) <= 5,
    );
  const stopped = pace.watch(undefined, () => now);
  now = 0;
  stopped.observe(0);
  now = 50;
  stopped.observe(40, false, true);
  assert.equal(stopped.finish(), null);
});

test("the daily scan starts at the chosen minute", () => {
  const { due, startsAt, config } = require("../src/core.cjs");
  const at = (h, m) => new Date(2027, 0, 4, h, m);
  const s = config({
    schedule: { enabled: true, earliest_hour: 18, earliest_minute: 25 },
  }).schedule;
  assert.equal(due(s, at(18, 24)), false);
  assert.equal(due(s, at(18, 25)), true);
  assert.equal(due(s, at(23, 0)), true);
  assert.equal(due({ ...s, enabled: false }, at(23, 0)), false);
  // Settings saved before minutes existed keep their hour.
  const old = config({ schedule: { enabled: true, earliest_hour: 6 } });
  assert.equal(startsAt(old.schedule), 360);
  assert.equal(startsAt({ earliest_hour: 99, earliest_minute: -5 }), 1380);
});
