// Optional trusted workspace. No user-controlled command strings are sent to a shell.
const fs = require("node:fs"),
  path = require("node:path"),
  { execFile } = require("node:child_process"),
  { promisify } = require("node:util"),
  { randomUUID } = require("node:crypto");
const { day, validURL } = require("./core.cjs");
const execute = promisify(execFile);
const read = (f) => (fs.existsSync(f) ? fs.readFileSync(f, "utf8").trim() : "");
function prefs(dir) {
  if (!fs.existsSync(path.join(dir, "morning.sh")))
    throw Error("Choose a workspace containing morning.sh.");
  return JSON.parse(read(path.join(dir, "scan_prefs.json")) || "{}");
}
function sync(c) {
  const dir = c.workspace,
    old = prefs(dir),
    file = path.join(dir, "scan_prefs.json");
  const merged = { ...old, ...c, workspace: "" };
  for (const k of ["sources", "notify", "ai", "profile", "schedule"])
    merged[k] = { ...old[k], ...c[k] };
  const tmp = file + "." + randomUUID();
  fs.writeFileSync(tmp, JSON.stringify(merged, null, 2));
  if (fs.existsSync(file) && !fs.existsSync(file + ".before-scout"))
    fs.copyFileSync(file, file + ".before-scout", fs.constants.COPYFILE_EXCL);
  fs.renameSync(tmp, file);
}
const strings = (a) =>
  Array.isArray(a) ? a.filter((s) => typeof s === "string") : [];
function normalize(d, date) {
  const rows = (a) =>
    Array.isArray(a)
      ? a
          .filter((x) => x && typeof x === "object")
          .map((x) =>
            Object.fromEntries(
              Object.entries(x).filter(([, v]) => typeof v === "string"),
            ),
          )
      : [];
  const roles = (d.roles || [])
    .filter((r) => r && validURL(r.url))
    .map((r) => ({
      ...rows([r])[0],
      why: strings(r.why),
      flags: strings(r.flags),
      jobTerms: strings(r.jobTerms),
      also: strings(r.also)
        .filter(validURL)
        .map((url) => ({ url })),
    }));
  const errors = strings(d.errors);
  return {
    date,
    roles,
    deadlines: rows(d.deadlines).filter((x) => x.due),
    excluded: rows(d.excluded),
    errors,
    found: roles.length,
    headline:
      typeof d.headline === "string" ? d.headline : roles.length + " matches",
    state: errors.length ? "Some sources unavailable" : "Scan complete",
  };
}
async function run(c, s, manual, invoke) {
  const dir = c.workspace,
    date = day(),
    root = path.join(dir, "runs"),
    name = date + "_full_rescan",
    base = date + "_morning.",
    marker = ".morning_" + date;
  const file = (x) => path.join(root, x);
  const command =
    invoke ||
    ((program, args = []) =>
      execute(
        path.join(process.env.SystemRoot, "System32", "wsl.exe"),
        ["--cd", dir, "--exec", program, ...args],
        { windowsHide: true, maxBuffer: 16000000 },
      ));
  prefs(dir);
  await command("bash", ["-c", "test -r ./morning.sh"]);
  fs.mkdirSync(root, { recursive: true });
  if (
    [".running", ".launching"].some((x) =>
      fs.existsSync(file(name + "/" + x)),
    ) ||
    (fs.existsSync(file(marker)) &&
      !read(file(base + "status")).startsWith("done"))
  )
    throw Error(
      "A workspace scan is already running. Check its status before retrying.",
    );
  const summary = () =>
    normalize(JSON.parse(read(file(name + "/SUMMARY.json"))), date);
  if (!manual && fs.existsSync(file(marker))) return summary();
  if (fs.existsSync(path.join(dir, "apply_prefs.py")))
    await command("python3", ["./apply_prefs.py"]);
  if (manual) {
    const archive = file("archive/" + date + "-" + randomUUID()),
      moved = [];
    fs.mkdirSync(archive, { recursive: true });
    try {
      for (const f of [
        name,
        marker,
        ...["status", "errors", "log", "skip", "control"].map((k) => base + k),
      ])
        if (fs.existsSync(file(f))) {
          fs.renameSync(file(f), path.join(archive, f));
          moved.push(f);
        }
    } catch (e) {
      for (const f of moved.reverse())
        fs.renameSync(path.join(archive, f), file(f));
      throw e;
    }
  }
  const script = read(path.join(dir, "morning.sh"));
  s.emit("Starting workspace scan", {
    workspace: true,
    canControl: script.includes("_morning.control"),
    canSkip: script.includes("_morning.skip"),
  });
  s.control = (a) => {
    if (a === "skip" && s.state.canSkip)
      fs.writeFileSync(file(base + "skip"), "");
    else if (s.state.canControl && ["pause", "resume", "stop"].includes(a)) {
      fs.writeFileSync(file(base + "control"), a);
      s.emit(
        a === "pause"
          ? "Pausing scan"
          : a === "resume"
            ? "Resuming scan"
            : "Stopping scan",
        { paused: a === "pause" },
      );
    }
  };
  let finished = false,
    polling = false;
  const timer = setInterval(async () => {
    if (polling) return;
    polling = true;
    try {
      const status = read(file(base + "status")),
        raw = (await command("bash", ["./scan_progress.sh", date])).stdout;
      if (finished) return;
      const percent = Math.min(100, Number(raw.match(/(\d+)%/)?.[1] || 0)),
        reviewing = status.includes("review");
      const pages = raw.match(/LinkedIn (\d+)\/(\d+)/);
      s.emit(
        reviewing
          ? "Reviewing your matches"
          : pages
            ? "Checking LinkedIn · " + pages[1] + " of " + pages[2] + " pages"
            : "Checking your job sources",
        { percent, paused: status === "paused", reviewing },
      );
    } catch {
    } finally {
      polling = false;
    }
  }, 4000);
  try {
    await command("bash", ["./morning.sh", date]);
    const result = summary();
    s.emit(result.state, { percent: 100 });
    return result;
  } catch {
    throw Error(
      "Workspace scan failed. Check WSL, the scripts and the workspace log.",
    );
  } finally {
    finished = true;
    clearInterval(timer);
  }
}
module.exports = { prefs, sync, run, normalize };
