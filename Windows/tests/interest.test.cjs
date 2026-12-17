const test = require("node:test"),
  a = require("node:assert/strict"),
  I = require("../src/interest.cjs"),
  { events } = require("../src/totals.cjs");
const s = { linkedin: true, linkedin_counts: true, linkedin_sort: true };
const job = {
  title: "Developer",
  company: "Example",
  location: "Dublin",
  url: "https://example.org/a",
};
const post = {
  ...job,
  url: "https://www.linkedin.com/jobs/view/123",
  interest: I.observation("<span>12 applicants</span>"),
};
test("LinkedIn only, exact role and city, direct URL preserved", () => {
  const r = { ...job };
  I.attach([r], [{ ...post, location: "London" }]);
  a.equal(r.linkedinUrl, undefined);
  I.attach([r], [post]);
  a.equal(r.url, job.url);
  a.equal(I.read(r, {}, s).n, 12);
  a.equal(I.read(r, {}, { ...s, linkedin: false }), undefined);
  a.equal(I.order([job, r], {}, s)[0], r);
});
test("Clicks, bounds and stale observations never rank as exact counts", () => {
  for (const label of [
    "12 people clicked apply",
    "Over 100 applicants",
    "12+ applicants",
  ])
    a.equal(
      I.read(
        { linkedinUrl: post.url, interest: { label, at: Date.now() } },
        {},
        s,
      ).exact,
      false,
    );
  a.equal(I.parse("Be among the first 25 applicants"), null);
  a.equal(
    I.read(
      { linkedinUrl: post.url, interest: { label: "4 applicants", at: 1 } },
      {},
      s,
    ).exact,
    false,
  );
});
test("optional counters", () => {
  const prefs = {};
  a.deepEqual(events(prefs, true, "a"), []);
  prefs.enabled = true;
  a.deepEqual(events(prefs, true, "a"), ["first_scan", "scan_day"]);
  a.deepEqual(events(prefs, true, "a"), []);
  a.deepEqual(events(prefs, false, "b"), ["first_save"]);
  a.deepEqual(events(prefs, true, "b"), ["scan_day"]);
});
test("scan keeps direct Apply link when a LinkedIn card supplies an exact count", async () => {
  const c = require("../src/core.cjs").defaults();
  c.sources = {
    ...s,
    linkedin_location: "Ireland",
    packs: [],
    companies: [{ name: "Example", ats: "greenhouse", id: "example" }],
  };
  c.field_keywords = ["software"];
  const title = "Graduate Software Engineer",
    location = "Dublin, Ireland";
  const { collect } = require("../src/sources.cjs");
  const html =
    '<li><a href="' +
    post.url +
    '"></a><h3 class="base-search-card__title">' +
    title +
    '</h3><h4 class="base-search-card__subtitle">Example</h4><span class="job-search-card__location">' +
    location +
    "</span><span>12 applicants</span></li>";
  const rows = await collect(
    { name: "LinkedIn", ats: "linkedin" },
    c,
    async () => html,
    async () => {},
    async () => {},
  );
  const r = { ...job, title, location };
  I.attach([r], rows);
  a.equal(r.linkedinUrl, post.url);
  a.equal(r.url, job.url);
  a.equal(I.read(r, {}, s).n, 12);
});
