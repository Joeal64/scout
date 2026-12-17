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
const c = defaults();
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
