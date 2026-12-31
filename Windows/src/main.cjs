const {
  app,
  BrowserWindow,
  Tray,
  Menu,
  shell,
  dialog,
  ipcMain,
  Notification,
  clipboard,
  safeStorage,
  powerMonitor,
  session: browser,
} = require("electron");
const fs = require("node:fs"),
  path = require("node:path");
const {
  day,
  due,
  startsAt,
  minuteOf,
  config,
  selected,
  validURL,
  heading,
  latex,
} = require("./core.cjs");
const agents = require("./agents.cjs"),
  { scan, session, short } = require("./scanner.cjs");
const workspace = require("./workspace.cjs"),
  updater = require("./updater.cjs"),
  guides = require("./guides.cjs"),
  cvs = require("./cv.cjs"),
  pace = require("./pace.cjs");
let trustedFolder;
const at = (f) => path.join(__dirname, f);
if (process.env.SCOUT_DATA)
  app.setPath("userData", path.resolve(process.env.SCOUT_DATA));
const root = path.join(app.getPath("userData"), "Local"),
  win = process.platform === "win32";
const data = (f) => path.join(root, f);
const read = (f, d) => {
  try {
    return JSON.parse(fs.readFileSync(data(f), "utf8"));
  } catch (e) {
    if (e.code !== "ENOENT")
      throw Error("Cannot read " + f + ". Your files have been preserved.");
    return d;
  }
};
function write(f, d) {
  const name = data(f);
  fs.mkdirSync(path.dirname(name), { recursive: true });
  fs.writeFileSync(
    name + ".tmp",
    typeof d === "string" ? d : JSON.stringify(d, null, 2),
    { mode: 0o600 },
  );
  fs.renameSync(name + ".tmp", name);
}
const packs = JSON.parse(fs.readFileSync(at("packs.json"))).packs;
let main,
  tray,
  current,
  quitting = false,
  chat,
  live = {},
  prefs,
  tracker,
  history,
  summary,
  usage,
  custom;
function send(d) {
  if (main && !main.isDestroyed()) main.webContents.send("state", d);
}
function show(page) {
  main.show();
  main.focus();
  if (page) send({ page });
}
function notify(title, body) {
  if (!Notification.isSupported()) return;
  const n = new Notification({
    title,
    body,
    silent: !prefs.config.notify.sound,
    icon: at("icon.png"),
  });
  n.on("click", () => show("Today"));
  n.show();
}
function restore() {
  prefs = read("settings.json", {});
  prefs.config = config(prefs.config);
  tracker = read("tracker.json", {
    entries: {},
    hidden: [],
    tasks: {},
    completed: [],
    dismissed: [],
    contacts: {},
    fields: {},
    cv: "",
    drafts: {},
  });
  history = fs.existsSync(data("runs"))
    ? fs
        .readdirSync(data("runs"))
        .filter(
          (f) =>
            /^\d{4}-\d\d-\d\d$/.test(f) &&
            fs.existsSync(data("runs/" + f + "/SUMMARY.json")),
        )
        .sort()
        .reverse()
    : [];
  summary = history.length
    ? read("runs/" + history[0] + "/SUMMARY.json")
    : null;
  usage = read("usage.json", []);
  custom = read("agents.json", {});
}
function key(ai) {
  const saved = read("key.json", null);
  if (saved?.endpoint === ai.endpoint)
    return safeStorage.decryptString(Buffer.from(saved.cipher, "base64"));
}
async function query(k, purpose, ai, prompt, signal, web) {
  const entry = { time: new Date().toISOString(), agent: k, purpose };
  try {
    const r = await agents.ask(k, ai, prompt, {
      custom,
      key: k === "hosted" ? key(ai) : undefined,
      signal,
      web,
    });
    if (!r.text) throw Error("No answer received.");
    entry.tokens = r.tokens;
    entry.cost = r.cost;
    return r.text;
  } catch (e) {
    entry.failed = true;
    throw Error(
      e instanceof SyntaxError
        ? "The agent returned an invalid answer."
        : e.message,
    );
  } finally {
    usage = [entry, ...usage].slice(0, 500);
    write("usage.json", usage);
    send({ usage });
  }
}
function share(scan) {
  try {
    if (process.env.SCOUT_DATA) return;
    const totals = read("totals.json", {}),
      events = require("./totals.cjs").events(totals, scan, day());
    if (!events.length) return;
    write("totals.json", totals);
    for (const name of events)
      fetch("https://usescout.pages.dev/count", {
        method: "POST",
        headers: { "X-Scout-Event": "windows-" + name, "User-Agent": "Scout" },
        redirect: "error",
        signal: AbortSignal.timeout(5000),
      }).catch(() => {});
  } catch {} // Optional metrics must never interrupt a scan.
}
function saveRun({ summary: r, seen }) {
  const dir = "runs/" + r.date + "/";
  write(dir + "SUMMARY.json", r);
  summary = r;
  history = [r.date, ...history.filter((x) => x !== r.date)];
  write("seen.json", seen);
  write(dir + "results.json", r.roles.map(short));
  write(
    dir + "REPORT.md",
    [
      "# Scout · " + r.date,
      r.state,
      r.headline,
      ...r.roles.map(
        (v) =>
          "## " +
          v.title +
          " — " +
          v.company +
          "\n" +
          v.location +
          "\n" +
          v.url +
          "\n" +
          [...v.why, ...v.flags].join("\n"),
      ),
      "## Deadlines",
      ...r.deadlines.map((d) => [d.due, d.company, d.what, d.url].join(" ")),
      "## Ruled out",
      ...r.excluded.map((v) => v.title + " · " + v.company + " · " + v.reason),
      ...r.errors,
    ].join("\n\n"),
  );
}
async function start(retry = false, manual = false) {
  if (current) return;
  const c = structuredClone(prefs.config);
  const timings = read("timings.json", {}),
    kind = c.workspace
      ? "workspace"
      : [
          "scan",
          selected(c),
          c.ai.second_check && "twice",
          c.sources.linkedin && "linkedin",
        ]
          .filter(Boolean)
          .join(" "),
    timer = pace.watch(timings[kind]);
  let cut = retry;
  const show = (l) => {
    const p = retry
      ? null
      : timer.observe(
          l.percent + (l.reviewing ? 100 : 0),
          l.paused,
          l.stopped || l.skipped,
        );
    if (l.stopped || l.skipped) cut = true;
    live = { ...l, pace: p && { ...p, words: pace.words(p) } };
    send({ live });
    if (tray)
      tray.setToolTip(
        "Scout · " + (p ? pace.words(p) + " · " : "") + l.message.slice(0, 60),
      );
  };
  current = session(show);
  const tick = setInterval(() => live.running && show(current.state), 2000);
  try {
    const r = c.workspace
      ? {
          summary: await workspace.run(c, current, manual),
          seen: read("seen.json", []),
        }
      : await scan({
          c,
          packs,
          previous: summary,
          seen: read("seen.json", []),
          s: current,
          retry,
          ask: (k, p, signal, web) => query(k, "Scan", c.ai, p, signal, web),
        });
    saveRun(r);
    const took = cut ? null : timer.finish();
    if (took)
      write("timings.json", {
        ...timings,
        [kind]: [...(timings[kind] || []), took].slice(-5),
      });
    if (
      !retry &&
      !live.stopped &&
      !c.workspace &&
      live.done > r.summary.errors.length
    )
      share(true);
    const interest = require("./interest.cjs"),
      s = c.sources;
    if (s.linkedin_alert && interest.enabled(s) && !retry && !live.stopped) {
      const notified = read("interest-alerts.json", {});
      const fresh = r.summary.roles.filter((role) => {
        const v = interest.read(role, tracker, s);
        return (
          v?.exact &&
          v.n < 25 &&
          !notified[role.linkedinUrl] &&
          !tracker.hidden.includes(role.url)
        );
      });
      if (fresh.length) {
        for (const role of fresh) notified[role.linkedinUrl] = day();
        write(
          "interest-alerts.json",
          Object.fromEntries(
            Object.entries(notified).filter(
              ([, date]) =>
                Date.parse(day()) - Date.parse(date) < 30 * 86400000,
            ),
          ),
        );
        notify(
          "Fewer than 25 applicants on LinkedIn",
          fresh.length === 1
            ? fresh[0].title + " · " + fresh[0].company
            : fresh.length + " matching roles",
        );
      }
    }
    if ((summary.agentProblem || summary.errors.length) && c.notify.error_popup)
      notify(
        summary.state,
        summary.agentProblem ||
          summary.errors.length + " sources could not be read.",
      );
    else if (
      c.notify.summary_popup &&
      (!c.notify.muteEmpty || summary.roles.length)
    )
      notify(summary.state, summary.headline);
  } catch (e) {
    send({ error: "Scan could not finish. " + e.message });
    if (c.notify.error_popup)
      notify("Scan could not finish", "Open Scout for details.");
  } finally {
    clearInterval(tick);
    current = null;
    live = { ...live, running: false };
    send({ summary, history, live });
    tray?.setToolTip("Scout");
  }
}
async function exportCV(format, text) {
  if (!["pdf", "tex", "txt"].includes(format) || !text.trim())
    throw Error("Enter a CV first.");
  const { filePath } = await dialog.showSaveDialog(main, {
    defaultPath: "Scout-CV." + format,
    filters: [{ name: format.toUpperCase(), extensions: [format] }],
  });
  if (!filePath) return;
  if (format !== "pdf")
    fs.writeFileSync(filePath, format === "tex" ? latex(text) : text);
  else {
    const pdf = new BrowserWindow({
      show: false,
      webPreferences: { sandbox: true, javascript: false },
    });
    try {
      const lines = text.split("\n").map((x, i) => {
        const tag = !i ? "h1" : heading(x) ? "h2" : "div";
        return (
          "<" +
          tag +
          ">" +
          (x
            .replaceAll("&", "&amp;")
            .replaceAll("<", "&lt;")
            .replaceAll(">", "&gt;") || "&nbsp;") +
          "</" +
          tag +
          ">"
        );
      });
      await pdf.loadURL(
        "data:text/html;charset=utf-8," +
          encodeURIComponent(
            "<meta charset=utf-8><style>@page{size:A4;margin:18mm}body{font:11pt/1.35 Arial;overflow-wrap:anywhere}h1,h2{break-after:avoid;margin:8pt 0 4pt}h2{font-size:13pt;border-bottom:1px solid #999}div{white-space:pre-wrap;break-inside:avoid}</style>" +
              lines.join(""),
          ),
      );
      fs.writeFileSync(
        filePath,
        await pdf.webContents.printToPDF({ preferCSSPageSize: true }),
      );
    } finally {
      pdf.destroy();
    }
  }
  return true;
}
let pending = null,
  checked = 0;
async function checkUpdate(manual) {
  checked = Date.now();
  try {
    pending = await updater.check(app.getVersion(), process.arch);
  } catch (e) {
    if (manual) throw e;
    return null;
  }
  send({
    update: pending && { version: pending.version, notes: pending.notes },
  });
  return pending && { version: pending.version, notes: pending.notes };
}
let book = null,
  asked = 0;
const guideBook = () => {
  if (!book) {
    let saved = null;
    try {
      saved = read("guides.json", null);
    } catch {}
    book = guides.newest(JSON.parse(fs.readFileSync(at("guides.json"))), saved);
  }
  return book;
};
// Asks the website for newer guides once a day. Nothing about the user is sent.
async function refreshGuides() {
  asked = Date.now();
  try {
    const r = await fetch("https://usescout.pages.dev/guides.json", {
      signal: AbortSignal.timeout(30000),
    });
    const text = r.ok ? await r.text() : "";
    if (!text || text.length > 8000000 || !guides.valid(JSON.parse(text)))
      return;
    write("guides.json", text);
    book = null;
  } catch {}
}
function tick() {
  if (
    app.isPackaged &&
    !process.env.SCOUT_DATA &&
    Date.now() - asked > 86400000
  )
    refreshGuides();
  if (app.isPackaged && Date.now() - checked > 86400000) checkUpdate(false);
  if (!prefs.ready || current) return;
  const c = prefs.config,
    today = day();
  if (summary?.date !== today && due(c.schedule)) start();
  if (
    c.notify.reminders &&
    prefs.reminded !== today &&
    new Date().getHours() >= 8
  ) {
    const n = [
      ...Object.values(tracker.tasks),
      ...(summary?.deadlines || []),
    ].filter(
      (t) =>
        t.due >= today &&
        Date.parse(t.due) - Date.parse(today) <= 86400000 &&
        !require("./core.cjs").inList(tracker.completed, t) &&
        !require("./core.cjs").inList(tracker.dismissed, t),
    ).length;
    if (n) {
      prefs.reminded = today;
      write("settings.json", prefs);
      notify("Deadlines approaching", n + " due today or tomorrow.");
    }
  }
}
const api = {
  init: () => ({
    ...prefs,
    tracker,
    history,
    summary,
    live,
    packs,
    usage,
    hasKey: !!read("key.json", null),
    version: app.getVersion(),
  }),
  save: (c, ready) => {
    const next = { ...prefs, config: config(c), ready: ready || prefs.ready };
    if (next.config.workspace) {
      if (
        next.config.workspace !== prefs.config.workspace &&
        next.config.workspace !== trustedFolder
      )
        throw Error("Choose a trusted folder first.");
      if (current)
        throw Error(
          "Wait for the scan to finish before changing workspace settings.",
        );
      workspace.sync(next.config);
    }
    if (win && app.isPackaged && next.config.login !== prefs.config.login)
      app.setLoginItemSettings({
        name: "Scout",
        openAtLogin: next.config.login,
        args: ["--background"],
      });
    write("settings.json", next);
    prefs = next;
    send(prefs);
  },
  workspace: async () => {
    const {
      filePaths: [dir],
    } = await dialog.showOpenDialog(main, {
      title: "Choose a trusted WSL-compatible scanner folder",
      properties: ["openDirectory"],
    });
    if (!dir) return;
    const c = config(workspace.prefs(dir));
    const { response } = await dialog.showMessageBox(main, {
      type: "warning",
      message: "Trust this scanner?",
      detail:
        dir +
        "\nSaving writes scan_prefs.json. Scans execute the scripts in this folder with your WSL account, including scheduled scans. Only continue if you trust these scripts.",
      buttons: ["Cancel", "Trust folder"],
      defaultId: 0,
      cancelId: 0,
    });
    if (response === 1) {
      trustedFolder = dir;
      return {
        ...c,
        workspace: dir,
        login: prefs.config.login,
        schedule: { ...c.schedule, enabled: false },
      };
    }
  },
  sharing: () => !!read("totals.json", {}).enabled,
  consent: (enabled) =>
    write("totals.json", {
      ...read("totals.json", {}),
      enabled: enabled === true,
    }),
  track: (t) => {
    write("tracker.json", t);
    if (
      Object.keys(t.entries).some(
        (k) =>
          !tracker.entries[k] ||
          t.entries[k].stage !== tracker.entries[k].stage,
      )
    )
      share(false);
    tracker = t;
    send({ tracker });
  },
  report: (d) =>
    history.includes(d) ? read("runs/" + d + "/SUMMARY.json") : null,
  run: (retry) => {
    if (!prefs.ready) return show("Setup");
    if (!current) start(!!retry, true);
  },
  control: (a) => current?.control(a),
  open: (u) => {
    if (!validURL(u) || u.length > 8000) throw Error("This link is invalid.");
    return shell.openExternal(u);
  },
  feedback: (subject, body) =>
    shell.openExternal(
      "mailto:scoutmacfeedback@gmail.com?subject=" +
        encodeURIComponent("Scout for Windows · " + subject) +
        "&body=" +
        encodeURIComponent(body),
    ),
  folder: async (kind) => {
    const err = await shell.openPath(
      kind === "extension" ? at("ScoutExtension") : root,
    );
    if (err) throw Error(err);
  },
  copy: (text) => {
    clipboard.writeText(text);
    setTimeout(() => {
      if (clipboard.readText() === text) clipboard.clear();
    }, 120000).unref();
  },
  export: exportCV,
  import: async () => {
    const {
      filePaths: [f],
    } = await dialog.showOpenDialog(main, {
      properties: ["openFile"],
      filters: [{ name: "CV", extensions: ["pdf", "docx", "txt", "md"] }],
    });
    if (!f) return;
    if (fs.statSync(f).size > 12000000)
      throw Error("Choose a file smaller than 12 MB.");
    const buffer = fs.readFileSync(f);
    if (/\.pdf$/i.test(f)) return { pdf: new Uint8Array(buffer) };
    if (/\.docx$/i.test(f))
      return {
        text: cvs.fromHTML(
          (await require("mammoth").convertToHtml({ buffer })).value,
        ),
      };
    return { text: buffer.toString("utf8") };
  },
  status: async () =>
    Object.fromEntries(
      await Promise.all(
        ["claude", "codex"].map(async (k) => [
          k,
          await agents.status(k, custom),
        ]),
      ),
    ),
  locate: async (k) => {
    if (!agents.cli(k)) return;
    const {
      filePaths: [f],
    } = await dialog.showOpenDialog(main, {
      title: "Choose " + k + " from a trusted installation",
      properties: ["openFile"],
      filters: [{ name: "Agent", extensions: ["exe"] }],
    });
    if (f && path.basename(f).toLowerCase() === k + ".exe") {
      custom[k] = f;
      write("agents.json", custom);
    } else if (f) throw Error("Choose " + k + ".exe.");
  },
  login: (k) => agents.signIn(k, custom),
  key: (ai, value) => {
    if (!value) {
      write("key.json", null);
      return;
    }
    agents.endpoint("hosted", ai);
    if (!safeStorage.isEncryptionAvailable())
      throw Error("Windows encryption unavailable.");
    write("key.json", {
      endpoint: ai.endpoint,
      cipher: safeStorage.encryptString(value).toString("base64"),
    });
  },
  models: (ai) =>
    agents.model(ai.mode, ai, ai.mode === "hosted" ? key(ai) : undefined),
  cancel: () => chat?.abort(),
  ask: async (purpose, text, include = false, ai = prefs.config.ai) => {
    const k = selected({ ai });
    if (k === "none") throw Error("Choose an agent on the AI page first.");
    const ctl = new AbortController();
    if (purpose === "Chat") {
      chat?.abort();
      chat = ctl;
    }
    const snapshot = include
      ? JSON.stringify({
          progress: live.running ? live.message : null,
          recent: live.recent,
          latest: summary && {
            date: summary.date,
            roles: summary.roles
              .slice(0, 40)
              .map((r) => ({ ...short(r), why: r.why })),
            excluded: summary.excluded.slice(0, 20),
            errors: summary.errors,
          },
        })
      : "";
    const answer = await query(
      k,
      purpose,
      ai,
      (purpose === "Chat"
        ? "Side question only (/btw). You cannot change the scan. "
        : "") +
        text.slice(0, 40000) +
        "\n" +
        snapshot,
      ctl.signal,
      purpose === "Research" && agents.cli(k),
    );
    return purpose === "Search" ? agents.json(answer) : answer;
  },
  // Everything already known about a role's company: the ready-made guide and anything the AI found before.
  guide: (r) => {
    const saved = read("insights.json", {}),
      g = guides.find(guideBook(), r.company, r.url);
    return {
      guide: g,
      interviews: guides.interviews(
        g,
        r.title,
        require("./core.cjs").word,
        r.location,
      ),
      found: Object.fromEntries(
        Object.keys(guides.prompts).map((k) => [k, saved[guides.slot(k, r)]]),
      ),
    };
  },
  // Pay and office days from the posting page, read once when a role is opened.
  facts: async (r) => {
    const f = require("./facts.cjs"),
      saved = read("facts.json", {});
    if (saved[r.url]) return saved[r.url];
    if (!validURL(r.url) || f.closed(r.url)) return {};
    const res = await fetch(r.url, {
      headers: { "User-Agent": "Scout/" + app.getVersion() },
      signal: AbortSignal.timeout(20000),
    });
    if (!res.ok) throw Error("Scout couldn’t read the job post.");
    const html = await res.text();
    if (!html || html.length > 6000000)
      throw Error("Scout couldn’t read the job post.");
    const v = {
      ...f.page(html, r.location),
      terms: require("./core.cjs").tokens(f.strip(html)),
    };
    write("facts.json", { ...read("facts.json", {}), [r.url]: v });
    return v;
  },
  // Looks further with the user's AI, only when they ask. The result is kept.
  research: async (kind, r, cv = "") => {
    if (!guides.prompts[kind]) throw Error("Unknown request.");
    if (!agents.cli(selected(prefs.config)))
      throw Error(
        "This needs Claude Code or Codex, because it searches the web. You can choose one on the AI page.",
      );
    const answer = await api.ask(
      "Research",
      guides.prompts[kind] +
        "\n" +
        JSON.stringify({
          company: r.company,
          role: r.title,
          location: r.location,
          posting: r.url,
          ...(kind === "prep" && { skills: r.jobTerms, stages: r.stages }),
        }) +
        (["prep", "recruiter"].includes(kind)
          ? "\nCV:\n" +
            (guides.anonymous(cv) || "none") +
            "\nProjects: " +
            (prefs.config.portfolio || "none listed")
          : ""),
    );
    const v = guides.clean(kind, agents.json(answer));
    if (!v) throw Error("Your AI couldn't find anything reliable.");
    write("insights.json", {
      ...read("insights.json", {}),
      [guides.slot(kind, r)]: v,
    });
    return v;
  },
  updates: () => checkUpdate(true),
  install: async () => {
    if (current) throw Error("Wait for the scan to finish first.");
    send({ updating: true });
    try {
      const file = await updater.download(
        pending,
        path.join(app.getPath("temp"), "scout-update"),
      );
      updater.launch(file);
      quitting = true;
      app.quit();
    } catch (e) {
      send({ updating: false });
      throw e;
    }
  },
};
function boot() {
  restore();
  browser.defaultSession.setPermissionRequestHandler((_, __, cb) => cb(false));
  Menu.setApplicationMenu(null);
  main = new BrowserWindow({
    title: "Scout",
    width: 1000,
    height: 742,
    minWidth: 820,
    minHeight: 590,
    show: false,
    backgroundColor: "#fafafa",
    icon: at("icon.png"),
    webPreferences: {
      preload: at("preload.cjs"),
      sandbox: true,
      contextIsolation: true,
      nodeIntegration: false,
    },
  });
  main.webContents.setWindowOpenHandler(() => ({ action: "deny" }));
  main.webContents.on("will-navigate", (e) => e.preventDefault());
  ipcMain.handle("scout", async (e, k, ...args) => {
    if (e.senderFrame !== main.webContents.mainFrame || !Object.hasOwn(api, k))
      throw Error("Unknown action");
    try {
      return { value: await api[k](...args) };
    } catch (e) {
      return { error: e.message };
    }
  });
  main.once("ready-to-show", () => {
    if (!process.argv.includes("--background") || !prefs.ready) show();
    tick();
  });
  main.loadFile(at("index.html"));
  if (win) {
    tray = new Tray(at("Scout.ico"));
    tray.setToolTip("Scout");
    tray.on("click", () => show());
    tray.setContextMenu(
      Menu.buildFromTemplate([
        { label: "Open Scout", click: () => show("Today") },
        {
          label: "Run Scan",
          click: () => {
            show("Today");
            if (prefs.config.workspace) send({ confirmRun: true });
            else api.run();
          },
        },
        { label: "Report", click: () => show("Report") },
        { type: "separator" },
        { label: "Quit Scout", click: () => app.quit() },
      ]),
    );
    main.on("close", (e) => {
      if (!quitting) {
        e.preventDefault();
        main.hide();
      }
    });
  }
  powerMonitor.on("resume", tick);
  powerMonitor.on("unlock-screen", tick);
  setInterval(tick, 300000).unref();
  // Start on the chosen minute, not up to five minutes after it.
  setInterval(() => {
    if (minuteOf(new Date()) === startsAt(prefs.config.schedule)) tick();
  }, 60000).unref();
}
if (!app.requestSingleInstanceLock()) app.quit();
else {
  app.on("second-instance", () => {
    if (main) show();
  });
  app.on("window-all-closed", () => app.quit());
  app.on("before-quit", () => {
    quitting = true;
    current?.control("stop");
    chat?.abort();
  });
  app
    .whenReady()
    .then(boot)
    .catch((e) => {
      dialog.showErrorBox("Scout could not open", e.message);
      app.quit();
    });
}
