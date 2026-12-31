const { _electron } = require("playwright"),
  assert = require("node:assert/strict"),
  fs = require("node:fs"),
  path = require("node:path"),
  os = require("node:os");
const root = fs.mkdtempSync(path.join(os.tmpdir(), "scout-e2e-"));
const output = path.resolve("dist/screenshots");
fs.mkdirSync(output, { recursive: true });
const exe = process.env.SCOUT_EXE;
let app, p;
const errors = [];
async function launch() {
  app = await _electron.launch({
    ...(exe ? { executablePath: exe, args: [] } : { args: ["dist/app"] }),
    env: { ...process.env, SCOUT_DATA: root },
    timeout: 30000,
  });
  p = await app.firstWindow();
  p.setDefaultTimeout(7500);
  p.on("pageerror", (err) => errors.push(err.message));
  await app.evaluate(({ dialog }, root) => {
    global.fetch = async (url, options) => {
      await new Promise((resolve) => setTimeout(resolve, 700));
      if (url.includes("greenhouse"))
        return new Response(
          JSON.stringify({
            jobs: [
              {
                title: "Graduate Credit Analyst",
                absolute_url: "https://example.org/credit",
                content:
                  "Finance, analysis and Excel. Salary £30,000 - £35,000. 2 days a week in the office.",
                location: { name: "London, UK" },
              },
            ],
          }),
        );
      if (url.includes("api.github.com"))
        return new Response(
          JSON.stringify({
            tag_name: "v9.9.9",
            body: "Test notes",
            assets: ["x64", "arm64"].flatMap((a) =>
              ["-Setup.exe", "-SHA256SUMS.txt"].map((e) => ({
                name: "Scout-9.9.9-windows-" + a + e,
                browser_download_url: "https://example.org/" + a + e,
              })),
            ),
          }),
        );
      if (url.includes("lever.co")) return new Response("[]");
      if (url.includes("sitemap")) return new Response("<xml/>");
      return new Response('{"jobs":[],"content":[],"totalFound":0,"data":[]}');
    };
    dialog.showSaveDialog = async (_, opts) => ({
      filePath: root + "/" + opts.defaultPath,
    });
    dialog.showOpenDialog = async () => ({
      filePaths: [root + "/Scout-CV.pdf"],
    });
  }, root);
}
const button = (name) => p.getByRole("button", { name, exact: true }).first();
const click = (name) => button(name).click();
const see = (text) => p.getByText(text, { exact: true }).first().waitFor();
const top = async (t) =>
  (await p.getByText(t, { exact: true }).first().boundingBox())?.y;
const tab = (name) =>
  p.locator(".tabs button").filter({ hasText: name }).first();
const shot = (name) => p.screenshot({ path: output + "/" + name + ".png" });
(async () => {
  await launch();
  await see("Welcome to Scout");
  await shot("welcome");
  await click("Get started");
  await see("AI setup (optional)");
  await click("Skip for now");
  await click("Skip for now");
  // A new install starts blank and asks for a job title before it goes on.
  await see("What are you looking for?");
  assert.equal(await p.getByLabel("Job titles or keywords").inputValue(), "");
  assert.equal(await button("Continue").isDisabled(), true);
  await p.getByLabel("Job titles or keywords").fill("Credit Analyst, Nurse");
  await click("Continue");
  assert.equal(await p.getByLabel("Locations").inputValue(), "");
  await p.getByLabel("Locations").fill("United Kingdom, Berlin");
  await click("Continue");
  await click("Later");
  await click("Settings");
  for (const box of await p
    .locator("section")
    .filter({ has: p.getByText("Company lists", { exact: true }) })
    .locator("input:checked")
    .all()
    .then((a) => a.reverse()))
    await box.uncheck();
  await p.getByLabel("Company", { exact: true }).fill("Monzo");
  await p.getByLabel("Board ID").fill("monzo");
  await click("Add company");
  await p.getByLabel("Scan at").fill("18:25");
  assert.equal(await p.getByLabel("Scan at").inputValue(), "18:25");
  await p.getByLabel("Scan automatically each day").uncheck();
  assert.equal(await p.getByLabel("Scan at").isDisabled(), true);
  await p.getByLabel("Scan summary").uncheck();
  await click("Today");
  await click("Settings");
  assert.equal(await p.getByLabel("Scan summary").isChecked(), false);
  await see("Unsaved changes. Scans use your saved settings.");
  await click("Save");
  await see("Settings saved.");
  await click("Run Scan");
  await click("Start scan");
  await click("Pause");
  await see("Scan paused");
  await shot("paused");
  await click("Resume");
  await see("Scan complete");
  await see("Graduate Credit Analyst");
  await shot("today");
  // The guide is there straight away, with no AI connected.
  await click("Company & interview");
  await p
    .getByText(/Monzo.*bank/)
    .first()
    .waitFor();
  await shot("guide-company");
  await click("The job");
  await see("£30,000 to £35,000");
  await see("2 days a week in the office");
  await shot("job-facts");
  await click("Interview");
  await see("Credit and risk");
  await see("From the employer · 2026");
  await see("Case study, 60 minutes");
  await shot("guide-interview");
  await p.getByText("Practice questions", { exact: true }).click();
  await see(
    "Two sources disagree on a figure needed for a decision. How would you resolve it?",
  );
  await shot("offline-practice");
  await click("Recruiter");
  await see("Find people at Monzo");
  assert.equal(await p.getByText("TU Dublin").count(), 0);
  await click("Close");
  await click("Settings");
  assert.equal(await p.getByLabel("Share usage totals").isChecked(), false);
  await p.getByLabel("LinkedIn (slower)", { exact: true }).check();
  await click("Save");
  await click("Today");
  await app.evaluate(({ BrowserWindow }) => {
    const w = BrowserWindow.getAllWindows()[0];
    w.webContents.send("state", {
      summary: {
        roles: [
          {
            title: "Graduate Credit Analyst",
            company: "Monzo",
            location: "London, UK",
            url: "https://example.org/credit",
            jobTerms: ["excel", "finance"],
            linkedinUrl: "https://www.linkedin.com/jobs/view/123",
            why: [],
            flags: [],
          },
        ],
        errors: [],
        excluded: [],
        headline: "One matching role",
        date: new Date().toLocaleDateString("sv-SE"),
        deadlines: [],
        state: "Scan complete",
      },
    });
  });
  await click("Add count");
  await p.getByLabel("LinkedIn label").fill("12 applicants");
  await click("Save count");
  await p
    .getByText(/12 applicants/)
    .first()
    .waitFor();
  await shot("competition");
  await click("Settings");
  await p.getByLabel("LinkedIn (slower)", { exact: true }).uncheck();
  await click("Save");
  await click("Today");
  await p
    .getByText(/12 applicants/)
    .first()
    .waitFor({ state: "hidden" });
  await p.locator("select").first().selectOption("Applied");
  await click("Applications");
  await see("Graduate Credit Analyst");
  await click("Recruiter draft…");
  await click("Save draft");
  await click("Applications");
  await tab("Assessments").click();
  await click("Add assessment…");
  await p.getByLabel("Company", { exact: true }).fill("Test Labs");
  await p.getByLabel("What you have to do").fill("Coding test");
  await click("Save assessment");
  await click("Today");
  await see("Due soon");
  await see("Test Labs");
  await see("Assessment");
  // A company with no guide says so and offers searches, never a guess.
  await click("Prepare");
  await see("No interview guide for Test Labs yet.");
  await see(
    "Choose Claude Code or Codex on the AI page and it can look this up.",
  );
  await shot("guide-missing");
  await click("Close");
  assert.ok(
    (await top("Graduate Credit Analyst")) < (await top("Due soon")),
    "New roles should come before Due soon",
  );
  await shot("due-soon");
  // Dismiss takes it off the list, and Undo brings it back.
  const row = () => p.locator(".task").filter({ hasText: "Test Labs" });
  const pick = async (name) => {
    await row().click({ button: "right" });
    await shot("right-click");
    await p.getByRole("menuitem", { name }).click();
  };
  await pick("Dismiss");
  await p.getByText("Test Labs dismissed").waitFor();
  await row().waitFor({ state: "detached" });
  await click("Undo");
  await see("Coding test");
  // An application you've already sent still opens the company, interview and recruiter info.
  await click("Applications");
  await tab("Applications").click();
  await button("Open posting").waitFor();
  await p
    .locator("button.title")
    .filter({ hasText: "Graduate Credit Analyst" })
    .click();
  await p
    .getByText(/Monzo.*bank/)
    .first()
    .waitFor();
  await click("Close");
  await shot("applications-tab");
  await tab("Interviews").click();
  await see("No interviews yet. Add one or check back after a scan.");
  await tab("Assessments").click();
  await shot("assessments-tab");
  await pick("Mark complete");
  await click("Completed");
  await see("Coding test");
  await click("Application Kit");
  await p.getByText("Paste your CV instead").click();
  await p
    .getByLabel("CV text")
    .fill(
      "Example User\nSkills: Excel, analysis, finance\nExperience\n- Built Excel models for a student loan credit project",
    );
  await p.getByText("Experience · 1", { exact: true }).click();
  await p.getByText("Skills · 3", { exact: true }).waitFor();
  await shot("cv-read");
  // With a CV in, the Interview tab says which of your own work to talk about.
  await click("Today");
  await click("Company & interview");
  await click("Interview");
  await p
    .getByText("Built Excel models for a student loan credit project")
    .first()
    .waitFor();
  await shot("guide-cv");
  await click("Close");
  await click("Application Kit");
  await click("Tailor CV");
  await see("Tailored draft");
  await click("Export PDF");
  await p.waitForFunction(
    () => document.querySelector(".toast")?.innerText === "Draft saved.",
  );
  await click("Export LaTeX");
  await click("Close");
  assert(
    fs.readFileSync(root + "/Scout-CV.pdf").toString("ascii", 0, 4) === "%PDF",
  );
  assert.match(
    fs.readFileSync(root + "/Scout-CV.tex", "utf8"),
    /Graduate Credit Analyst/,
  );
  await click("Clear CV and fields");
  await click("Import CV…");
  await p.waitForFunction(() =>
    document.querySelector("textarea").value.includes("Excel"),
  );
  await click("Report");
  await see("Matches");
  await click("History");
  await click("Open report");
  await click("Ask agent");
  await see("/btw");
  await click("Scan log");
  await see("Clear chat");
  await click("Close");
  for (const name of [
    "Applications",

    "Application Kit",
    "Setup",
    "AI",
    "Settings",
    "Feedback",
    "About",
  ]) {
    await click(name);
    await p.locator("h1").filter({ hasText: name }).waitFor();
    await shot("page-" + name.toLowerCase());
  }
  await click("Check for updates");
  await see("Scout 9.9.9 is available");
  await see("Install and restart");
  await shot("update");
  await click("Today");
  if (await p.getByText("Due soon").count())
    assert.ok(
      (await top("Graduate Credit Analyst")) < (await top("Due soon")),
      "New roles should come before closing soon",
    );
  await click("Run Scan Again");
  await click("Start scan");
  await click("Stop");
  await see("Stopped");
  await app.close();
  await launch();
  await see("Run Scan Again");
  await click("Applications");
  await see("Graduate Credit Analyst");
  await click("Application Kit");
  assert.equal(await p.getByLabel("CV text").inputValue(), "");
  assert.deepEqual(errors, []);
  console.log(
    "PASS onboarding, updates, settings, scan, pause, resume, tracking, outreach, assessments, export, PDF import, report, history, agent, rerun, stop, restart, privacy",
  );
})()
  .catch(async (e) => {
    console.error(e.message, errors);
    if (p && !p.isClosed()) {
      console.error((await p.locator("body").innerText()).slice(-800));
      await shot("failure");
    }
    process.exitCode = 1;
  })
  .finally(async () => {
    await app?.close();
    fs.rmSync(root, { recursive: true, force: true });
  });
