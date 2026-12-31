import React, { useEffect, useMemo, useState, useRef, useId } from "react";
import { createRoot } from "react-dom/client";
import {
  Network,
  BriefcaseBusiness,
  Contact,
  FileText,
  SquareTerminal,
  History,
  ListChecks,
  Sparkles,
  Settings2,
  MessageSquare,
  Info,
  RotateCw,
  Play,
  Check,
  ArrowUpRight,
  MapPin,
  X,
  CircleAlert,
  Clock,
  FilePenLine,
  PanelTopOpen,
  Globe,
  UserCircle,
} from "lucide-react";
import {
  day,
  config,
  split,
  selected,
  roleKey,
  taskKey,
  isOA,
  tokens,
  category,
  dueSoon,
  inList,
  without,
  taskKeys,
  levelPreset,
  validURL,
  rank,
  tailor,
} from "./core.cjs";
const bridge = window.scout;
const call = async (...args) => {
  const r = await bridge.call(...args);
  if (r.error) throw Error(r.error);
  return r.value;
};
let toast;
window.addEventListener("unhandledrejection", (e) =>
  toast?.(e.reason?.message || "Something went wrong. Try again."),
);
const openURL = (u) => call("open", u);
const copy = async (t) => {
  await call("copy", t);
  toast("Copied. Scout clears this copy in two minutes.");
};
const platforms = {
  none: "No AI (fastest)",
  claude: "Claude Code",
  codex: "Codex",
  alternate: "Alternate Claude and Codex",
  ollama: "Ollama",
  studio: "LM Studio",
  hosted: "Hosted API",
};
const levels = {
  student: "Student",
  graduate: "Graduate",
  junior: "Junior",
  mid: "Mid-level",
  senior: "Senior",
  any: "Any level",
};
const boards = {
  simplify: "Simplify’s new-grad list (graduate roles, worldwide)",
  gradireland: "GradIreland (graduate jobs in Ireland)",
  arbeitnow: "Arbeitnow (jobs across Europe)",
  remotive: "Remotive (remote jobs)",
  remoteok: "RemoteOK (remote jobs)",
  himalayas: "Himalayas (remote jobs)",
  jobicy: "Jobicy (remote jobs)",
  workingnomads: "Working Nomads (remote jobs)",
  linkedin: "LinkedIn (slower)",
};
const stages = ["Saved", "Applied", "Interview", "Offer", "Rejected"];
const labels = {
  first: "First name",
  last: "Last name",
  name: "Full name",
  email: "Email",
  phone: "Phone",
  address: "Address",
  city: "City / town",
  postcode: "Postcode",
  country: "Country",
  linkedin: "LinkedIn",
  github: "GitHub",
  portfolio: "Portfolio",
  website: "Website",
  university: "University",
  degree: "Degree",
  graduation: "Graduation date",
  right_to_work: "Right to work",
  notice: "Notice period",
};
const nav = [
  ["Today", Network],
  ["Applications", BriefcaseBusiness],
  ["Application Kit", Contact],
  ["Scans"],
  ["Report", FileText],
  ["Ask agent", SquareTerminal],
  ["History", History],
  [],
  ["Setup", ListChecks],
  ["AI", Sparkles],
  ["Settings", Settings2],
  ["Feedback", MessageSquare],
  ["About", Info],
];
function Btn({ primary, children, ...p }) {
  return (
    <button className={primary ? "primary" : ""} {...p}>
      {children}
    </button>
  );
}
function Link({ url, children }) {
  return validURL(url) ? (
    <button className="link" onClick={() => openURL(url)}>
      {children} <ArrowUpRight size={13} />
    </button>
  ) : null;
}
function Field({ label, value, set, area, placeholder, type = "text", ...p }) {
  const Tag = area ? "textarea" : "input";
  return (
    <label className={area ? "block" : "field"}>
      {label && <span>{label}</span>}
      <Tag
        aria-label={label || placeholder}
        placeholder={placeholder}
        value={value ?? ""}
        type={type}
        onChange={(e) =>
          set(type === "number" ? Number(e.target.value) : e.target.value)
        }
        rows={area}
        {...p}
      />
    </label>
  );
}
function ListField({ obj, k, change, ...p }) {
  const [raw, set] = useState(obj[k].join(", "));
  useEffect(() => {
    if (JSON.stringify(split(raw)) !== JSON.stringify(obj[k]))
      set(obj[k].join(", "));
  }, [obj[k]]);
  return (
    <Field
      {...p}
      value={raw}
      set={(v) => {
        set(v);
        change({ [k]: split(v) });
      }}
    />
  );
}
function Toggle({ label, value, set }) {
  return (
    <label className="toggle">
      <input
        type="checkbox"
        checked={!!value}
        onChange={(e) => set(e.target.checked)}
      />
      {label}
    </label>
  );
}
function Select({ label, options, value, set, inline }) {
  return (
    <label className={inline ? "field inline" : "field"}>
      {label && <span>{label}</span>}
      <select
        aria-label={label}
        value={value}
        onChange={(e) => set(e.target.value)}
      >
        {Object.entries(options).map(([v, n]) => (
          <option key={v} value={v}>
            {n}
          </option>
        ))}
      </select>
    </label>
  );
}
function Tabs({ names, value, set, counts = {} }) {
  return (
    <div className="tabs">
      {names.map((n) => (
        <button
          key={n}
          aria-pressed={value === n}
          className={value === n ? "chosen" : ""}
          onClick={() => set(n)}
        >
          {n}
          {counts[n] > 0 && <small>{counts[n]}</small>}
        </button>
      ))}
    </div>
  );
}
function Panel({ title, children }) {
  return (
    <section>
      {title && <h3>{title}</h3>}
      <div className="panel">{children}</div>
    </section>
  );
}
function Dialog({ title, close, children, wide = false }) {
  const ref = useRef();
  const headingId = useId();
  useEffect(() => {
    const dialog = ref.current;
    const opener = document.activeElement;
    dialog.showModal();
    return () => {
      if (dialog.open) dialog.close();
      if (opener?.isConnected) opener.focus({ preventScroll: true });
    };
  }, []);
  return (
    <dialog
      aria-labelledby={headingId}
      ref={ref}
      onCancel={close}
      className={wide ? "wide" : ""}
    >
      <div className="row dialogHead">
        <h2 id={headingId}>{title}</h2>
        <i />
        <button aria-label="Close" onClick={close}>
          <X />
        </button>
      </div>
      <div className="dialogBody">{children}</div>
    </dialog>
  );
}
function Extension() {
  return (
    <>
      <h3>
        <Globe /> Scout for Chrome and Edge
      </h3>
      <p>
        Fill empty contact fields on Greenhouse, Lever and Ashby. You review and
        submit each form yourself.
      </p>
      <p>1. Open the extension folder and leave File Explorer open.</p>
      <Btn onClick={() => call("folder", "extension")}>
        Show extension folder
      </Btn>
      <p>
        2. Copy your browser’s extensions address and paste it into the address
        bar.
      </p>
      <div className="row">
        <Btn onClick={() => copy("chrome://extensions")}>
          Copy Chrome address
        </Btn>
        <Btn onClick={() => copy("edge://extensions")}>Copy Edge address</Btn>
      </div>
      <p>
        3. Turn on Developer mode, select Load unpacked and choose the
        ScoutExtension folder. Pin Scout from the Extensions menu.
      </p>
      <p>
        4. Copy your details from Application Kit. Paste into Scout on the job
        form and preview the fields before filling.
      </p>
    </>
  );
}
async function importCV() {
  const file = await call("import");
  if (!file) return;
  let text = file.text;
  if (file.pdf) {
    const pdf = await import("pdfjs-dist");
    pdf.GlobalWorkerOptions.workerSrc = new URL(
      "./pdf.worker.mjs",
      location.href,
    ).href;
    const loading = pdf.getDocument({
      data: new Uint8Array(file.pdf),
      isEvalSupported: false,
      useSystemFonts: true,
      standardFontDataUrl: new URL("standard_fonts/", location.href).href,
    });
    const doc = await loading.promise;
    text = "";
    try {
      for (let i = 1; i <= Math.min(doc.numPages, 40); i++) {
        const page = await doc.getPage(i),
          content = await page.getTextContent();
        text +=
          content.items
            .map((item) => (item.str || "") + (item.hasEOL ? "\n" : ""))
            .join("") + "\n";
      }
    } finally {
      await loading.destroy();
    }
  }
  if (!text?.trim())
    throw Error("No readable text. Paste your CV or choose a text-based PDF.");
  return cvTools.clean(text).slice(0, 80000);
}
function AI({ c, change, brief, full = false, usage = [] }) {
  const [status, setStatus] = useState({}),
    [key, setKey] = useState(""),
    [models, setModels] = useState([]);
  const check = async () => setStatus(await call("status"));
  useEffect(() => {
    check();
  }, []);
  const a = c.ai,
    set = (v) => change({ ai: { ...a, ...v } });
  return (
    <>
      <p>Pick one, or carry on without AI. You can change this later.</p>
      {brief && <Btn onClick={brief}>Describe your search or import a CV…</Btn>}
      <div className="columns">
        {["claude", "codex"].map((k) => (
          <Panel key={k}>
            <div className="row">
              <h3>{platforms[k]}</h3>
              <i />
              <small>{status[k] || "Checking…"}</small>
            </div>
            <p className="muted">
              {k === "claude"
                ? "Needs a Claude plan or an API key."
                : "Needs a ChatGPT plan or an API key."}
            </p>
            <div className="row">
              {status[k] === "Ready" ? (
                <Btn onClick={() => set({ mode: k })}>
                  {a.mode === k ? "Selected" : "Use " + platforms[k]}
                </Btn>
              ) : status[k] === "Sign in" ? (
                <Btn onClick={() => call("login", k)}>Sign in</Btn>
              ) : (
                <Link
                  url={
                    k === "claude"
                      ? "https://docs.claude.com/en/docs/claude-code/setup"
                      : "https://github.com/openai/codex"
                  }
                >
                  How to install
                </Link>
              )}
              <Btn
                onClick={async () => {
                  await call("locate", k);
                  check();
                }}
              >
                Locate…
              </Btn>
            </div>
          </Panel>
        ))}
      </div>
      <Btn onClick={check}>Check again</Btn>
      <Select
        label="Runs the scan"
        options={platforms}
        value={a.mode}
        set={(mode) => set({ mode, model: "" })}
      />
      {a.mode === "none" ? (
        <p className="muted">
          Free and local. Your filters do the matching. Some unsuitable roles
          may slip through.
        </p>
      ) : (
        <>
          <p>
            Review sends your search criteria and matching job descriptions to{" "}
            {platforms[a.mode]}. Plan limits or API fees may apply. CV text is
            only sent when you request AI search setup with it.
          </p>
          {["claude", "codex", "alternate"].includes(a.mode) ? (
            <Toggle
              label="Ask the other agent for a second check"
              value={a.second_check}
              set={(second_check) => set({ second_check })}
            />
          ) : (
            <Panel title="Model">
              {a.mode === "hosted" && (
                <>
                  <Field
                    label="API base URL"
                    placeholder="https://example.com/v1"
                    value={a.endpoint}
                    set={(endpoint) => set({ endpoint })}
                  />
                  <Field
                    type="password"
                    label="API key"
                    value={key}
                    set={setKey}
                  />
                  <Btn
                    disabled={!key}
                    onClick={async () => {
                      await call("key", a, key);
                      setKey("");
                      toast("Encrypted key saved for this endpoint.");
                    }}
                  >
                    Save key
                  </Btn>{" "}
                  <Btn
                    onClick={() =>
                      call("key", a, "").then(() => toast("Key removed."))
                    }
                  >
                    Remove key
                  </Btn>
                </>
              )}
              <Field
                label="Model"
                list="models"
                value={a.model}
                set={(model) => set({ model })}
              />
              <datalist id="models">
                {models.map((m) => (
                  <option key={m}>{m}</option>
                ))}
              </datalist>
              <Btn
                onClick={async () => {
                  const m = await call("models", a);
                  setModels(m);
                  if (m.length) set({ model: m[0] });
                  toast(m.length + " models available.");
                }}
              >
                Find models
              </Btn>
            </Panel>
          )}
          <Toggle
            label="Quick review with shorter descriptions"
            value={a.quick_review}
            set={(quick_review) => set({ quick_review })}
          />
        </>
      )}
      {full && (
        <Panel title="Recent usage">
          {!usage.length && <p>No requests yet.</p>}
          {usage.slice(0, 40).map((u, i) => (
            <div className="row line" key={i}>
              {platforms[u.agent]} · {u.purpose}
              <i />
              <small>
                {new Date(u.time).toLocaleString()} ·{" "}
                {u.failed
                  ? "Failed"
                  : u.tokens
                    ? u.tokens + " tokens"
                    : "Completed"}{" "}
                {u.cost ? "$" + u.cost.toFixed(3) : ""}
              </small>
            </div>
          ))}
        </Panel>
      )}
    </>
  );
}
function Search({ c, change, brief, step }) {
  const profile = (k, v) => change({ profile: { ...c.profile, [k]: v } });
  const src = (v) => change({ sources: { ...c.sources, ...v } });
  const list = (k, label, area, placeholder = "None") => (
    <ListField {...{ k, label, area, placeholder, obj: c, change }} />
  );
  const level = (
    <Select
      label="Level"
      options={levels}
      value={c.profile.level}
      set={(level) => {
        change({ profile: { ...c.profile, level }, ...levelPreset(level) });
      }}
    />
  );
  const posted = (
    <Select
      label="Posted within"
      options={{
        0: "Any time",
        1: "Last day",
        3: "3 days",
        7: "Last week",
        14: "2 weeks",
        30: "Last month",
      }}
      value={c.posted_within_days}
      set={(v) => change({ posted_within_days: +v })}
    />
  );
  const remote = (
    <Toggle
      label="Include remote roles"
      value={c.remote_ok}
      set={(remote_ok) => change({ remote_ok })}
    />
  );
  const feeds = (
    <>
      <h3>Job boards Scout reads</h3>
      {Object.entries(boards).map(([k, label]) => (
        <Toggle
          key={k}
          label={label}
          value={c.sources[k]}
          set={(v) => src({ [k]: v })}
        />
      ))}
      {c.sources.linkedin && (
        <>
          <small>
            LinkedIn doesn’t allow apps to read its jobs, so use it at your own
            risk. It sometimes blocks Scout for a while.
          </small>
          <Toggle
            label="Show LinkedIn counts when available"
            value={c.sources.linkedin_counts}
            set={(linkedin_counts) => src({ linkedin_counts })}
          />
          {c.sources.linkedin_counts && (
            <>
              <Toggle
                label="Show fewest applicants first"
                value={c.sources.linkedin_sort}
                set={(linkedin_sort) => src({ linkedin_sort })}
              />
              <Toggle
                label="Alert me to fewer than 25 applicants"
                value={c.sources.linkedin_alert}
                set={(linkedin_alert) => src({ linkedin_alert })}
              />
              <small>
                Most listings omit counts. You can paste a label from LinkedIn.
                Low means up to 25, moderate 26–75 and high 76+. Sorting and
                alerts use exact applicant counts from the last 24 hours. Clicks
                are separate.
              </small>
            </>
          )}
          <Field
            label="LinkedIn location"
            placeholder="Your first location"
            value={c.sources.linkedin_location}
            set={(linkedin_location) => src({ linkedin_location })}
          />
        </>
      )}
    </>
  );
  if (step === 3)
    return (
      <>
        {list("field_keywords", "Job titles or keywords", 2)}
        <small>
          For example “Primary Teacher”. Separate titles with commas.
        </small>
        <Field
          label="Describe your ideal role (optional)"
          area={2}
          placeholder="I’d like to teach in a primary school in Leeds, ideally with younger children."
          value={c.profile.looking_for}
          set={(v) => profile("looking_for", v)}
        />
        <Btn onClick={brief}>AI search setup & CV…</Btn>{" "}
        <small>Review changes before applying.</small>
        {level}
      </>
    );
  if (step === 4)
    return (
      <>
        {list("locations", "Locations", 1)}
        {remote}
        {posted}
        {feeds}
      </>
    );
  return (
    <>
      <Panel title="Search">
        {list("field_keywords", "Job titles")}
        <Field
          label="Ideal role"
          value={c.profile.looking_for}
          set={(v) => profile("looking_for", v)}
        />
        <div className="row">
          Set up with AI
          <i />
          <Btn onClick={brief}>Describe your search or add a CV…</Btn>
        </div>
      </Panel>
      <Panel title="You">
        {level}
        <Field
          label="Graduating"
          placeholder="Month and year"
          value={c.profile.graduation}
          set={(v) => profile("graduation", v)}
        />
        <Field
          label="Available from"
          placeholder="Month and year"
          value={c.profile.available_from}
          set={(v) => profile("available_from", v)}
        />
        <small>
          Changing the level also updates the title words and experience below.
        </small>
      </Panel>
      <Panel title="Location">
        {list("locations", "Locations")}
        {list("exclude_locations", "Exclude")}
        {remote}
      </Panel>
      <Panel title="Filters">
        {list("title_include", "Level words")}
        {list("title_exclude", "Skip titles containing")}
        <Field
          label="Maximum years required"
          type="number"
          min={0}
          value={c.max_years_experience}
          set={(max_years_experience) => change({ max_years_experience })}
        />
        {posted}
        <Toggle
          label="Include internships on GradIreland"
          value={c.big_firm_internships}
          set={(big_firm_internships) => change({ big_firm_internships })}
        />
        {list("exclude_rules", "AI exclusions")}
        <Field
          label="Extra review instructions"
          area={3}
          value={c.extra_instructions}
          set={(extra_instructions) => change({ extra_instructions })}
        />
      </Panel>
      <Panel>
        {feeds}
        <ListField
          obj={c.sources}
          k="agent_sites"
          label="Extra sites for Claude or Codex"
          change={src}
        />
      </Panel>
    </>
  );
}

function Brief({ c, change, close, cv }) {
  const [text, set] = useState(c.profile.looking_for),
    [resume, attach] = useState(""),
    [proposal, review] = useState(),
    [busy, wait] = useState(false),
    [error, fail] = useState("");
  const generate = async () => {
    wait(true);
    fail("");
    try {
      const p = await call(
        "ask",
        "Search",
        'Suggest search filters based only on what the applicant requests and evidence in the CV. Return only JSON {"summary":"","titles":["job title"],"locations":[],"level":"graduate","question":""}. Use short field keywords. Ask about missing location or field instead of guessing. Request: ' +
          text +
          "\nCV: " +
          resume,
        false,
        c.ai,
      );
      if (
        ![p.locations, p.titles].every(
          (a) => Array.isArray(a) && a.every((s) => typeof s === "string"),
        ) ||
        typeof p.summary !== "string"
      )
        throw Error("Try a more specific description.");
      review({
        summary: p.summary,
        titles: p.titles.join(", "),
        locations: p.locations.join(", "),
        level: Object.keys(levels).includes(p.level)
          ? p.level
          : c.profile.level,
        question: typeof p.question === "string" ? p.question : "",
      });
    } catch (e) {
      fail(e.message);
    } finally {
      wait(false);
    }
  };
  return (
    <Dialog title="Describe your search" close={close}>
      <Field
        label="What kind of job would suit you?"
        area={4}
        value={text}
        set={set}
      />
      <div className="row">
        <Btn onClick={async () => attach((await importCV()) || resume)}>
          Import CV…
        </Btn>
        {cv && <Btn onClick={() => attach(cv)}>Use Application Kit CV</Btn>}
        {resume && <Btn onClick={() => attach("")}>Remove CV</Btn>}
      </div>
      {resume && (
        <Field
          area={5}
          label="CV text to include"
          value={resume}
          set={attach}
        />
      )}
      {c.ai.mode === "none" ? (
        <Select
          label="Choose an agent"
          options={platforms}
          value="none"
          set={(mode) => change({ ai: { ...c.ai, mode } })}
        />
      ) : (
        <p>
          The text above goes to {platforms[selected(c)]}. Check the suggested
          filters before applying.
        </p>
      )}
      <Btn
        primary
        disabled={busy || (!text && !resume) || c.ai.mode === "none"}
        onClick={generate}
      >
        {busy ? "Preparing suggestions…" : "Suggest filters"}
      </Btn>
      {error && <p>{error}</p>}
      {proposal && (
        <Panel title="Review your search">
          <strong>
            {proposal.question ||
              (!proposal.locations
                ? "Which locations should Scout search?"
                : "")}
          </strong>
          {["summary", "titles", "locations"].map((k) => (
            <Field
              key={k}
              label={k}
              value={proposal[k]}
              set={(v) => review({ ...proposal, [k]: v })}
            />
          ))}
          <Select
            label="Level"
            options={levels}
            value={proposal.level}
            set={(level) => review({ ...proposal, level })}
          />
          <Btn
            primary
            disabled={!proposal.titles.trim() || !proposal.locations.trim()}
            onClick={() => {
              change({
                profile: {
                  ...c.profile,
                  level: proposal.level,
                  looking_for: proposal.summary,
                },
                locations: split(proposal.locations),
                field_keywords: split(proposal.titles),
              });
              close();
            }}
          >
            Apply to search
          </Btn>
        </Panel>
      )}
    </Dialog>
  );
}
function Settings({ c, change, packs, sharing, setSharing }) {
  const s = c.sources,
    src = (v) => change({ sources: { ...s, ...v } }),
    [company, edit] = useState({ name: "", ats: "greenhouse", id: "" });
  return (
    <>
      <Panel title="Company lists">
        {packs.map((p) => (
          <Toggle
            key={p.id}
            label={p.title + " (" + p.companies.length + ")"}
            value={s.packs.includes(p.id)}
            set={(v) =>
              src({
                packs: v
                  ? [...s.packs, p.id]
                  : s.packs.filter((id) => id !== p.id),
              })
            }
          />
        ))}
      </Panel>
      <Panel title="Extra companies">
        {s.companies.map((a, i) => (
          <div className="row line" key={i}>
            {a.name} · {a.ats} · {a.id}
            <i />
            <Btn
              onClick={() => {
                edit(a);
                src({ companies: s.companies.filter((m) => m !== a) });
              }}
            >
              Edit
            </Btn>
            <Btn
              onClick={() =>
                src({ companies: s.companies.filter((m) => m !== a) })
              }
            >
              Remove
            </Btn>
          </div>
        ))}
        <Field
          label="Company"
          value={company.name}
          set={(name) => edit({ ...company, name })}
        />
        <Select
          label="Job board"
          options={{
            greenhouse: "Greenhouse",
            ashby: "Ashby",
            lever: "Lever",
            workable: "Workable",
            smartrecruiters: "SmartRecruiters",
            workday: "Workday",
          }}
          value={company.ats}
          set={(ats) => edit({ ...company, ats })}
        />
        <Field
          label="Board ID"
          placeholder={
            company.ats === "workday" ? "company.wd1/Careers" : "company"
          }
          value={company.id}
          set={(id) => edit({ ...company, id })}
        />
        <Btn
          disabled={!company.name || !company.id}
          onClick={() => {
            src({ companies: [...s.companies, company] });
            edit({ ...company, name: "", id: "" });
          }}
        >
          Add company
        </Btn>
      </Panel>
      <Panel title="Daily scan">
        <Toggle
          label="Start Scout when I sign in to Windows"
          value={c.login}
          set={(login) => change({ login })}
        />
        <Toggle
          label="Scan automatically each day"
          value={c.schedule.enabled}
          set={(enabled) => change({ schedule: { ...c.schedule, enabled } })}
        />
        <Field
          label="Scan at"
          type="time"
          required
          disabled={!c.schedule.enabled}
          value={[c.schedule.earliest_hour, c.schedule.earliest_minute]
            .map((n) => String(n).padStart(2, "0"))
            .join(":")}
          set={(v) => {
            const [earliest_hour, earliest_minute] = v.split(":").map(Number);
            if (v)
              change({
                schedule: { ...c.schedule, earliest_hour, earliest_minute },
              });
          }}
        />
        <small>
          If your PC is off or asleep then, Scout scans when you're back.
        </small>
        <small>
          Closing the window keeps Scout in your system tray. Quit from the tray
          to stop scheduled scans.
        </small>
      </Panel>
      <Panel title="Privacy">
        <Toggle label="Share usage totals" value={sharing} set={setSharing} />
        <small>
          Sends a count of your scans and saved roles. No IDs or job details.
        </small>
      </Panel>
      <Panel title="Notifications">
        {Object.entries({
          summary_popup: "Scan summary",
          error_popup: "Scan errors",
          sound: "Sound",
          reminders: "Deadline reminders",
          muteEmpty: "Silence empty scans",
        }).map(([k, label]) => (
          <Toggle
            key={k}
            label={label}
            value={c.notify[k]}
            set={(v) => change({ notify: { ...c.notify, [k]: v } })}
          />
        ))}
      </Panel>
      <Panel title="Links">
        <Field
          label="Gmail account"
          value={c.gmail_account}
          set={(gmail_account) => change({ gmail_account })}
        />
        <Field
          label="Portfolio"
          value={c.portfolio}
          set={(portfolio) => change({ portfolio })}
        />
        <Btn onClick={() => call("folder")}>Show Scout data</Btn>
      </Panel>
      <Panel title="Scanner">
        <p>{c.workspace || "Built in"}</p>
        <small>
          Advanced option for trusted morning.sh scanners with Windows Subsystem
          for Linux. Saving writes scanner settings. Scheduled scans are off
          when first connecting.
        </small>
        <p>
          <Btn
            onClick={async () => {
              const v = await call("workspace");
              if (v) change(v);
            }}
          >
            Choose workspace…
          </Btn>{" "}
          {c.workspace && (
            <Btn onClick={() => change({ workspace: "" })}>Use built in</Btn>
          )}
        </p>
      </Panel>
    </>
  );
}
function Onboard({ c, change, brief, finish }) {
  const [step, go] = useState(0);
  return (
    <div className="welcome">
      <header>
        <img src="icon.png" />
        <h1>
          {
            [
              "Welcome to Scout",
              "AI setup (optional)",
              "Browser extension (optional)",
              "What are you looking for?",
              "Where?",
              "You’re set",
            ][step]
          }
        </h1>
        <div className="steps">
          {[0, 1, 2, 3, 4, 5].map((i) => (
            <b className={i <= step ? "on" : ""} key={i} />
          ))}
        </div>
      </header>
      <article key={step}>
        {step === 0 ? (
          <>
            <p>
              Every morning, Scout checks job boards for roles that fit you and
              shows what’s new, with links and upcoming deadlines, in your
              system tray.
            </p>
            <p>
              <UserCircle /> No account needed.
            </p>
            <p>
              <Globe /> Free, and your results stay on this PC.
            </p>
            <p>
              <Sparkles /> Claude Code or Codex can check the results if you
              have them.
            </p>
          </>
        ) : step === 1 ? (
          <AI {...{ c, change, brief }} />
        ) : step === 2 ? (
          <Extension />
        ) : step === 5 ? (
          <>
            <p>You can change all of this later in Settings.</p>
            <p className="muted">
              Run your first scan now? You can keep using Scout while it runs.
            </p>
          </>
        ) : (
          <Search {...{ step, c, change, brief }} />
        )}
      </article>
      <footer>
        {step > 0 && <Btn onClick={() => go(step - 1)}>Back</Btn>}
        <i />
        {[1, 2].includes(step) && (
          <Btn
            onClick={() => {
              if (step === 1) change({ ai: { ...c.ai, mode: "none" } });
              go(step + 1);
            }}
          >
            Skip for now
          </Btn>
        )}
        {step === 5 && <Btn onClick={() => finish(false)}>Later</Btn>}
        <Btn
          primary
          disabled={step === 3 && !c.field_keywords.length}
          onClick={() => (step === 5 ? finish(true) : go(step + 1))}
        >
          {step === 0
            ? "Get started"
            : step === 5
              ? "Run first scan"
              : "Continue"}
        </Btn>
      </footer>
    </div>
  );
}
function Chat({ close, c, live }) {
  const [tab, setTab] = useState("Ask"),
    [include, toggle] = useState(true),
    [messages, set] = useState([]),
    [question, type] = useState(""),
    [busy, wait] = useState(false),
    bottom = useRef(),
    [following, follow] = useState(true);
  const name = platforms[selected(c)];
  useEffect(() => {
    if (following) bottom.current?.scrollIntoView({ block: "end" });
  }, [messages, tab, live.message, following]);
  async function send() {
    if (!question.trim() || busy) return;
    const next = [
      ...messages,
      { who: "You", text: question.replace(/^\/btw\s*/, "") },
    ];
    set(next);
    type("");
    wait(true);
    try {
      const answer = await call(
        "ask",
        "Chat",
        next
          .slice(-8)
          .map((x) => x.who + ": " + x.text)
          .join("\n")
          .slice(-18000),
        include,
      );
      set([...next, { who: name, text: answer }]);
    } catch (e) {
      set([...next, { who: "Scout", text: e.message }]);
    } finally {
      wait(false);
    }
  }
  return (
    <Dialog
      wide
      title={
        <>
          <SquareTerminal /> {name}
        </>
      }
      close={() => {
        call("cancel");
        close();
      }}
    >
      <div className="row">
        <Tabs
          names={["Ask", "Scan log"]}
          value={tab}
          set={(v) => {
            follow(true);
            setTab(v);
          }}
        />
        <i />
        <Btn disabled={busy} onClick={() => set([])}>
          Clear chat
        </Btn>
      </div>
      <div
        className="conversation"
        tabIndex={0}
        aria-label={tab}
        onScroll={(e) => {
          const box = e.currentTarget;
          follow(box.scrollHeight - box.scrollTop - box.clientHeight < 32);
        }}
      >
        {tab === "Scan log" ? (
          <pre>{live.log?.join("\n") || "No scans in this session."}</pre>
        ) : messages.length ? (
          messages.map((x, i) => (
            <div key={i}>
              <strong>{x.who}</strong>
              <p className="answer">{x.text}</p>
            </div>
          ))
        ) : (
          <>
            <h2>Ask a question</h2>
            <p>Always in /btw mode. Questions can’t change your scan.</p>
            {[
              "What should I apply for first?",
              "Why were roles ruled out?",
              "Did anything go wrong in this scan?",
            ].map((q) => (
              <p key={q}>
                <Btn onClick={() => type(q)}>{q}</Btn>
              </p>
            ))}
          </>
        )}
        <div ref={bottom} />
      </div>
      {!following && <Btn onClick={() => follow(true)}>Jump to latest</Btn>}
      {tab === "Ask" && (
        <>
          <Toggle
            value={include}
            set={toggle}
            label={
              "Let it read this scan" +
              (live.running
                ? " · " +
                  (live.pace
                    ? live.pace.words.toLowerCase()
                    : live.percent + "% complete") +
                  " · " +
                  live.matches +
                  " matches"
                : "")
            }
          />
          <div className="row">
            <b>/btw</b>
            <input
              aria-label="Ask agent"
              placeholder={"Ask " + name + "…"}
              value={question}
              onChange={(e) => type(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === "Enter") send();
              }}
            />
            {busy ? (
              <Btn onClick={() => call("cancel")}>Cancel</Btn>
            ) : (
              <Btn
                primary
                disabled={!question.trim() || c.ai.mode === "none"}
                onClick={send}
              >
                Ask
              </Btn>
            )}
          </div>
          <small>
            {c.ai.mode === "none"
              ? "Choose an agent on the AI page to ask questions."
              : "Sends this conversation" +
                (include ? " and recent results" : "") +
                " to " +
                name +
                ". Uses your plan."}
          </small>
        </>
      )}
    </Dialog>
  );
}
// What Scout took from the CV, so anything it missed can be put right.
function CVRead({ cv, update }) {
  const d = useMemo(() => cvTools.digest(cv), [cv]);
  return (
    <div className="panel cv-read">
      {cv && <b>What Scout read from your CV</b>}
      {cv && !cvTools.has(d) && (
        <p className="muted">
          Scout couldn't find your experience. Put a heading like Experience or
          Projects above each part in the text below.
        </p>
      )}
      {[
        ["experience", "Experience"],
        ["projects", "Projects"],
        ["education", "Education"],
      ].map(([kind, label]) => {
        const list = d.entries.filter((e) => e.kind === kind);
        return (
          list.length > 0 && (
            <details key={kind}>
              <summary>
                {label} · {list.length}
              </summary>
              {list.map((e, i) => (
                <div key={i}>
                  <p>
                    <b>{e.title || "Untitled"}</b>{" "}
                    <small>
                      {[e.detail, e.dates].filter(Boolean).join(" · ")}
                    </small>
                  </p>
                  {e.points.length > 0 && (
                    <ul>
                      {e.points.map((p, n) => (
                        <li key={n}>{p}</li>
                      ))}
                    </ul>
                  )}
                </div>
              ))}
            </details>
          )
        );
      })}
      {d.skills.length > 0 && (
        <details>
          <summary>Skills · {d.skills.length}</summary>
          <p>{d.skills.join(", ")}</p>
        </details>
      )}
      <details>
        <summary>{cv ? "Edit the text" : "Paste your CV instead"}</summary>
        <Field
          area={10}
          label="CV text"
          value={cv}
          set={(cv) => update({ cv })}
        />
      </details>
    </div>
  );
}
function Kit({ kit, update, studio }) {
  const [custom, name] = useState("");
  const { fields, cv } = kit;
  const set = (v) => update({ fields: { ...fields, ...v } });
  async function load() {
    const text = await importCV();
    if (!text) return;
    const full = text.split("\n")[0].trim(),
      parts = full.split(/\s+/),
      values = {
        name: full.length < 60 ? full : "",
        first: parts[0],
        last: parts.slice(1).join(" "),
        email: text.match(/[\w.+-]+@[\w.-]+\.\w+/)?.[0],
        phone: text.match(/\+?\d[\d ()-]{7,}\d/)?.[0],
        github: text.match(/https?:\/\/(?:www\.)?github\.com\/[\w-]+/i)?.[0],
        linkedin: text.match(
          /https?:\/\/(?:www\.)?linkedin\.com\/in\/[\w-]+/i,
        )?.[0],
      };
    update({
      cv: text,
      fields: {
        ...Object.fromEntries(Object.entries(values).filter(([, v]) => v)),
        ...fields,
      },
    });
  }
  return (
    <>
      <details>
        <summary>Install the browser extension</summary>
        <Extension />
      </details>
      <p>
        Import your details from your CV or type them in. Check each field.
        These details clear when you quit.
      </p>
      <div className="row">
        <Btn onClick={load}>Import CV…</Btn>
        <Btn onClick={studio}>Tailor CV</Btn>
        <Btn onClick={() => update({ fields: {}, cv: "", drafts: {} })}>
          Clear CV and fields
        </Btn>
        <i />
        <Btn
          primary
          disabled={!Object.values(fields).some(Boolean)}
          onClick={() => copy(JSON.stringify({ scout: 1, fields }))}
        >
          Copy for extension
        </Btn>
      </div>
      <CVRead {...{ cv, update }} />
      <section>
        {Object.entries({
          ...labels,
          ...Object.fromEntries(
            Object.keys(fields)
              .filter((k) => k.startsWith("custom:"))
              .map((k) => [k, k.slice(7)]),
          ),
        }).map(([k, label]) => (
          <div className="row kit" key={k}>
            <Field
              {...{ label }}
              placeholder={label}
              value={fields[k]}
              set={(v) => set({ [k]: v })}
            />
            <Btn disabled={!fields[k]} onClick={() => copy(fields[k])}>
              Copy
            </Btn>
          </div>
        ))}
      </section>
      <div className="row">
        <input
          placeholder="Custom field name"
          value={custom}
          onChange={(e) => name(e.target.value)}
        />
        <Btn
          disabled={!custom.trim()}
          onClick={() => {
            set({ ["custom:" + custom.trim()]: "" });
            name("");
          }}
        >
          Add field
        </Btn>
      </div>
    </>
  );
}
const google = (q) =>
  "https://www.google.com/search?q=" + encodeURIComponent(q);
function Studio({ kit, update, roles, close }) {
  const { cv, drafts } = kit,
    [which, choose] = useState(""),
    [school, uni] = useState(kit.fields.university || "");
  const matches = rank(cv, roles),
    m = matches.find((x) => x.id === which) || matches[0];
  const draft = m ? (drafts[m.id] ?? tailor(cv, m)) : "";
  return (
    <Dialog wide title="Tailor CV" close={close}>
      <p>
        Rank up to ten matches by shared skills. Drafts reorder your own skills
        and bullets locally. Check every line before exporting.
      </p>
      <Btn
        onClick={async () => {
          const v = await importCV();
          if (v) update({ cv: v, drafts: {} });
        }}
      >
        Import CV…
      </Btn>
      <details open={!cv}>
        <summary>Original CV</summary>
        <Field
          label="Paste or edit your CV"
          area={6}
          value={cv}
          set={(v) => update({ cv: v, drafts: {} })}
        />
      </details>
      {m ? (
        <>
          <Select
            label="Top matches"
            options={Object.fromEntries(
              matches.map((x) => [
                x.id,
                x.score + "% · " + x.role.title + " · " + x.role.company,
              ]),
            )}
            value={m.id}
            set={choose}
          />
          <p>Shared skills · {m.shared.join(", ")}</p>
          {!!m.missing.length && (
            <p>Not found in CV · {m.missing.join(", ")}</p>
          )}
          <Field
            label="Tailored draft"
            area={10}
            value={draft}
            set={(v) => update({ drafts: { ...drafts, [m.id]: v } })}
          />
          <div className="row">
            {["pdf", "tex", "txt"].map((f) => (
              <Btn
                key={f}
                primary={f === "pdf"}
                onClick={async () => {
                  if (await call("export", f, draft)) toast("Draft saved.");
                }}
              >
                Export {f === "tex" ? "LaTeX" : f.toUpperCase()}
              </Btn>
            ))}
            <Btn onClick={() => copy(draft)}>Copy</Btn>
          </div>
          <Field label="University" value={school} set={uni} />
          <div className="row">
            <Link
              url={google(
                'site:linkedin.com/in "' +
                  m.role.company +
                  '" "' +
                  school +
                  '"',
              )}
            >
              Find alumni
            </Link>
            <Link
              url={google(
                'site:linkedin.com/in "' +
                  m.role.company +
                  '" ("hiring manager" OR recruiter)',
              )}
            >
              Find hiring team
            </Link>
          </div>
        </>
      ) : (
        <p>
          {cv
            ? "No shared skills found yet. Run a scan or add saved roles."
            : "Import a CV or paste text above to start."}
        </p>
      )}
    </Dialog>
  );
}

import interest from "./interest.cjs";
function Interest({ r, tracker, track, s }) {
  const [edit, toggle] = useState(false),
    [label, set] = useState("");
  if (!interest.enabled(s) || !interest.source(r.linkedinUrl)) return null;
  const v = interest.read(r, tracker, s),
    parsed = interest.parse(label);
  function save(remove) {
    const next = { ...tracker.interest };
    if (remove) delete next[r.linkedinUrl];
    else next[r.linkedinUrl] = { label: parsed.label, at: Date.now() };
    track({ interest: next });
    toggle(false);
    set("");
  }
  return (
    <div className="interest">
      <div className="row">
        <Link url={r.linkedinUrl}>LinkedIn</Link>
        {v && (
          <span>
            {v.range && <b data-range={v.range}>{v.range} · </b>}
            {v.label} · {v.manual ? "Entered" : "Checked"}{" "}
            {new Date(v.at).toLocaleString()}
          </span>
        )}
        <button onClick={() => toggle(!edit)}>
          {edit ? "Cancel" : v ? "Update count" : "Add count"}
        </button>
      </div>
      {edit && (
        <div>
          <small>
            Paste the label on this job. Apply clicks are not submitted
            applications. Only exact applicant counts under 24 hours old affect
            sorting.
          </small>
          <div className="row">
            <input
              aria-label="LinkedIn label"
              placeholder="12 applicants or 35 people clicked apply"
              maxLength={100}
              value={label}
              onChange={(e) => set(e.target.value)}
            />
            <Btn disabled={!parsed} onClick={() => save(false)}>
              Save count
            </Btn>
            {tracker.interest?.[r.linkedinUrl] && (
              <Btn onClick={() => save(true)}>Remove</Btn>
            )}
          </div>
          {label && !parsed && (
            <small>
              Use the full count label, for example “Over 100 applicants”.
            </small>
          )}
        </div>
      )}
    </div>
  );
}
function Roles({
  roles,
  tracker,
  track,
  modal,
  sources,
  filter = true,
  query = "",
  type = () => {},
}) {
  const [undo, hide] = useState(),
    [priorStage, rememberStage] = useState();
  const visible = interest
    .order(roles, tracker, sources)
    .filter(
      (r) =>
        !tracker.hidden.includes(roleKey(r)) &&
        [r.title, r.company, r.location]
          .join(" ")
          .toLowerCase()
          .includes(query.toLowerCase()),
    );
  return (
    <>
      {priorStage && (
        <div className="row">
          Stage changed{" "}
          <Btn
            onClick={async () => {
              const entries = { ...tracker.entries };
              if (priorStage.entry) entries[priorStage.key] = priorStage.entry;
              else delete entries[priorStage.key];
              await track({ entries });
              rememberStage(null);
            }}
          >
            Undo stage change
          </Btn>
        </div>
      )}
      {filter && (
        <>
          <h4>
            <BriefcaseBusiness /> New roles ({visible.length})
          </h4>
          <input
            placeholder="Filter by title, company or location"
            value={query}
            onChange={(e) => type(e.target.value)}
          />
        </>
      )}
      {undo && (
        <div className="row">
          Role hidden
          <Btn
            onClick={() => {
              track({ hidden: tracker.hidden.filter((k) => k !== undo) });
              hide(null);
            }}
          >
            Undo
          </Btn>
        </div>
      )}
      {!visible.length && <p className="muted">No roles to show here yet.</p>}
      {visible.map((r) => {
        const k = roleKey(r),
          entry = tracker.entries[k];
        return (
          <div key={k} className="role">
            <div className="row">
              <button
                className="title"
                onClick={() => modal(entry ? { research: r } : { role: r })}
              >
                {r.title}
              </button>
              <i />
              {filter && !entry && (
                <button
                  aria-label="Hide role"
                  onClick={() => {
                    track({ hidden: [...tracker.hidden, k] });
                    hide(k);
                  }}
                >
                  <X size={13} />
                </button>
              )}
            </div>
            <div>{r.company}</div>
            <div className="muted">
              <MapPin size={13} /> {r.location || "Location not listed"}
            </div>
            {factList(r.facts).length > 0 && (
              <div className="muted">
                {factList(r.facts).slice(0, 2).join(" · ")}
              </div>
            )}
            <Interest r={r} s={sources} tracker={tracker} track={track} />
            {r.unchecked && <small>Not checked by AI</small>}
            {r.flags?.length > 0 && <div className="warning">{r.flags[0]}</div>}
            <div className="row actions">
              <select
                aria-label={"Stage for " + r.title}
                value={entry?.stage || ""}
                onChange={async (e) => {
                  const entries = { ...tracker.entries },
                    stage = e.target.value;
                  if (stage)
                    entries[k] = { role: r, stage, updated: Date.now() };
                  else delete entries[k];
                  await track({ entries });
                  rememberStage({ key: k, entry });
                }}
              >
                <option value="">{entry ? "Remove" : "Save…"}</option>
                {stages.map((x) => (
                  <option key={x}>{x}</option>
                ))}
              </select>
              <Btn onClick={() => modal({ draft: r })}>Recruiter draft…</Btn>
              <i />
              {entry?.stage === "Interview" && (
                <Btn onClick={() => modal({ research: r, tab: "Interview" })}>
                  Prepare
                </Btn>
              )}
              <Btn onClick={() => modal({ research: r })}>
                Company & interview
              </Btn>
              {entry && entry.stage !== "Saved" ? (
                <Btn onClick={() => openURL(r.url)}>
                  Open posting <ArrowUpRight size={13} />
                </Btn>
              ) : (
                <Btn primary onClick={() => openURL(r.url)}>
                  Apply <ArrowUpRight size={13} />
                </Btn>
              )}
            </div>
          </div>
        );
      })}
    </>
  );
}
const factNames = {
  pay: "Pay",
  office: "Where you work",
  contract: "Contract",
  holiday: "Time off",
};
const factList = (f) => Object.keys(factNames).flatMap((k) => f?.[k] || []);
// What the post says about pay, office days, contract and time off.
function JobFacts({ r }) {
  const [f, set] = useState(factList(r.facts).length ? r.facts : null);
  const [failed, fail] = useState(false);
  useEffect(() => {
    let active = true;
    fail(false);
    set(factList(r.facts).length ? r.facts : null);
    if (!factList(r.facts).length)
      call("facts", r).then(
        (v) => {
          if (active) set(v);
        },
        () => {
          if (active) fail(true);
        },
      );
    return () => {
      active = false;
    };
  }, [r.url]);
  return (
    <div className="panel facts">
      {failed ? (
        <p role="status">Scout couldn’t read the job post.</p>
      ) : !f ? (
        <p className="muted" role="status">
          Reading the job post…
        </p>
      ) : factList(f).length ? (
        Object.entries(factNames).map(
          ([k, name]) =>
            f[k] && (
              <div className="row" key={k}>
                <span className="muted">{name}</span>
                <span>{f[k]}</span>
              </div>
            ),
        )
      ) : (
        <p className="muted">The post doesn’t give pay or office days.</p>
      )}
      {f && !f.pay && r.company && (
        <p>
          <Link
            url={google(
              'site:glassdoor.com "' +
                r.company +
                '" ' +
                (r.title || "") +
                " salary",
            )}
          >
            Salaries people report on Glassdoor
          </Link>
        </p>
      )}
    </div>
  );
}
import guideTools from "./guides.cjs";
import cvTools from "./cv.cjs";
// Which of your own projects to talk about. Matching lines are picked on this PC; the AI only writes when asked.
function FromCV({ r, g, cv, has, ai, saved, busy, look }) {
  const picks = guideTools.fromCV(cv, r, g, tokens);
  return (
    <div className="panel">
      <p>
        <b>From your CV</b>
      </p>
      {saved ? (
        saved.yours.map(([what, how]) => (
          <p key={what}>
            <b>Talk about {what}</b>
            <br />
            <span className="muted">{how}</span>
          </p>
        ))
      ) : picks.length ? (
        picks.map((p) => (
          <p key={p.title + p.line}>
            <b>Talk about {p.title}</b>
            <br />
            {p.line}
            {p.shared.length > 0 && (
              <>
                <br />
                <small>Matches {p.shared.join(", ")}</small>
              </>
            )}
          </p>
        ))
      ) : (
        <p className="muted">
          {has
            ? "Nothing in your CV clearly matches yet."
            : "Import your CV in Application Kit to see which of your projects to talk about."}
        </p>
      )}
      {has && ai && (
        <p>
          <Btn disabled={!!busy} onClick={() => look("prep", g)}>
            {busy === "prep"
              ? "Writing…"
              : saved
                ? "Rewrite with AI"
                : "Help me tell it with AI"}
          </Btn>{" "}
          <small>
            Your AI gets your CV without your name or contact details.
          </small>
        </p>
      )}
    </div>
  );
}
// The stages of an interview process, what to prepare, and who says so.
function InterviewSteps({ g, title }) {
  return (
    <div className="guide">
      <p>
        {title && <b>{title} </b>}
        <span className="kind">{guideTools.origin(g)}</span>
      </p>
      {g.takes && <p className="muted">{g.takes}</p>}
      <ol>
        {g.stages.map(([name, detail], i) => (
          <li key={i}>
            <b>{name}</b>
            {detail && <div className="muted">{detail}</div>}
          </li>
        ))}
      </ol>
      {!!g.prepare?.length && (
        <>
          <b>How to prepare</b>
          <ul>
            {g.prepare.map((x) => (
              <li key={x}>{x}</li>
            ))}
          </ul>
        </>
      )}
      <p className="sources">
        <small>Sources</small>
        {(g.sources || [])
          .filter(validURL)
          .slice(0, 4)
          .map((u) => (
            <Link key={u} url={u}>
              {new URL(u).hostname.replace("www.", "")}
            </Link>
          ))}
      </p>
    </div>
  );
}
// Company, interview and recruiter info. The ready-made guide shows at once, and the AI only looks further when asked.
function CompanyTabs({ r: role, c, cv = "", school, start = "Company" }) {
  const [terms, learn] = useState(role.jobTerms || []),
    r = { ...role, jobTerms: terms };
  const [tab, go] = useState(start),
    [d, set] = useState(),
    [busy, wait] = useState(""),
    [error, fail] = useState("");
  useEffect(() => {
    call("guide", r).then(set, (e) => fail(e.message));
    // Roles saved without their text: read the post once for the skills it asks for.
    if (!terms.length)
      call("facts", r).then(
        (f) => f.terms && learn(f.terms),
        () => {},
      );
  }, []);
  const ai = ["claude", "codex"].includes(selected(c));
  const look = async (kind, g) => {
    wait(kind);
    fail("");
    try {
      const v = await call(
        "research",
        kind,
        g ? { ...r, stages: g.stages } : r,
        ["prep", "recruiter"].includes(kind) ? cv : "",
      );
      set((x) => ({ ...x, found: { ...x.found, [kind]: v } }));
    } catch (e) {
      fail(e.message.replace(/^Error invoking.*?Error: /, ""));
    } finally {
      wait("");
    }
  };
  const button = (kind, has, none, more = "Find out more with AI") =>
    ai ? (
      <Btn primary={!has} disabled={!!busy} onClick={() => look(kind)}>
        {busy === kind
          ? "Searching… this can take a minute or two"
          : has
            ? more
            : none}
      </Btn>
    ) : (
      !has && (
        <p className="muted">
          Choose Claude Code or Codex on the AI page and it can look this up.
        </p>
      )
    );
  const people = (q) => google('site:linkedin.com/in "' + r.company + '" ' + q);
  if (!d) return <p className="muted">{error || "Loading…"}</p>;
  const { guide: g, found, interviews: iv } = d,
    co = found.company,
    steps = found.interview || iv.best,
    rec = found.recruiter;
  return (
    <>
      <Tabs
        names={["The job", "Company", "Interview", "Recruiter"]}
        value={tab}
        set={(t) => {
          go(t);
          fail("");
        }}
      />
      {tab === "The job" && <JobFacts r={r} />}
      {tab === "Company" && (
        <>
          {co || g ? (
            <p>{co?.summary || g.summary}</p>
          ) : (
            <p className="muted">No guide for {r.company} yet.</p>
          )}
          {co?.builds && <p>{co.builds}</p>}
          <div className="links">
            {(co?.website || g?.website) && (
              <Link url={co?.website || g.website}>Website</Link>
            )}
            {(co?.careers || g?.jobs) && (
              <Link url={co?.careers || g.jobs}>All open jobs</Link>
            )}
            {!co && g?.credit && <Link url={g.credit}>From Wikipedia</Link>}
            {!co && !g && (
              <Link url={google('"' + r.company + '" company careers')}>
                Search the web
              </Link>
            )}
          </div>
          {button("company", co || g, "Find company info with AI")}
        </>
      )}
      {tab === "Interview" && (
        <>
          {steps ? (
            <InterviewSteps g={steps} title={steps.role || "How it works"} />
          ) : (
            <p className="muted">
              {iv.others.length
                ? "No guide for this kind of role yet, but there’s one for others at " +
                  r.company +
                  "."
                : "No interview guide for " + r.company + " yet."}
            </p>
          )}
          <FromCV
            {...{ r, cv, ai, busy, look }}
            g={steps}
            has={!!(cv || c.portfolio)}
            saved={found.prep}
          />
          {iv.others.map((o) => (
            <details key={o.role || "other"}>
              <summary>{o.role || "Other roles"}</summary>
              <InterviewSteps g={o} />
            </details>
          ))}
          <details>
            <summary>Practice questions</summary>
            <p className="muted">
              Practice prompts based on this role. These are not reported
              interview questions.
            </p>
            {guideTools.practice(r).map(([, q, h]) => (
              <details key={q}>
                <summary>{q}</summary>
                <p>{h}</p>
              </details>
            ))}
          </details>
          {r.company && (
            <>
              <p>Candidate experiences{r.location ? " · " + r.location : ""}</p>
              <div className="links">
                {guideTools.searches(r).map(([label, query]) => (
                  <Link key={label} url={google(query)}>
                    {label}
                  </Link>
                ))}
              </div>
              <small>
                Search the web using the company, role and location. Check the
                date and team before relying on a report.
              </small>
            </>
          )}
          {button("interview", steps, "Find interview info with AI")}
        </>
      )}
      {tab === "Recruiter" && (
        <>
          {r.contact && (
            <div className="row">
              <div>
                <b>{r.contact}</b>
                <div className="muted">Named in the job post</div>
              </div>
              <i />
              <Btn onClick={() => copy(r.contact)}>Copy</Btn>
            </div>
          )}
          {rec && (
            <>
              {rec.confidence === "none" ? (
                <p>Your AI couldn’t find a recruiter for this one.</p>
              ) : (
                <p>
                  <b>{rec.name}</b>{" "}
                  {rec.confidence === "unconfirmed" && (
                    <span className="kind">Unconfirmed</span>
                  )}
                  <br />
                  <span className="muted">{rec.title}</span>
                </p>
              )}
              <div className="links">
                {validURL(rec.profile_url) && (
                  <Link url={rec.profile_url}>Open profile</Link>
                )}
                {validURL(rec.source) && (
                  <Link url={rec.source}>Where this came from</Link>
                )}
              </div>
              {rec.dm && (
                <>
                  <p>{rec.dm}</p>
                  <Btn onClick={() => copy(rec.dm)}>Copy message</Btn>
                </>
              )}
            </>
          )}
          <p>Find people at {r.company}</p>
          <div className="links">
            <Link url={people('(recruiter OR "talent acquisition")')}>
              Recruiters
            </Link>
            <Link url={people('"hiring manager"')}>Hiring managers</Link>
            {school && (
              <Link url={people('"' + school + '"')}>{school} alumni</Link>
            )}
          </div>
          {button(
            "recruiter",
            rec,
            "Find a recruiter with AI",
            "Search again with AI",
          )}
          {ai && cv && (
            <p>
              <small>
                Your AI gets your CV without your name or contact details.
              </small>
            </p>
          )}
        </>
      )}
      {error && <p className="muted">{error}</p>}
    </>
  );
}
function Outreach({ item, tracker, track, c, close, school, cv }) {
  const r = item.draft || item.research || item.role,
    k = roleKey(r);
  const [v, set] = useState(
    tracker.contacts[k] || {
      name: "",
      contact: "",
      message:
        "Hi, I’m interested in the " +
        r.title +
        " position at " +
        r.company +
        ". Could you share what the team values most in applicants?" +
        (c.portfolio ? "\n" + c.portfolio : ""),
      note: "",
      contacted: false,
    },
  );
  return (
    <Dialog title={r.company} close={close}>
      <h3>{r.title}</h3>
      <p>
        {[r.location].filter(Boolean).join()}{" "}
        {r.location && validURL(r.url) && "· "}
        {validURL(r.url) && <Link url={r.url}>Open job</Link>}
      </p>
      {item.role ? (
        <>
          <p>{r.note}</p>
          {[...(r.why || []), ...(r.flags || [])].map((s, i) => (
            <p key={i}>{s}</p>
          ))}
          {r.also?.map((a) => (
            <Link key={a.url} url={a.url}>
              Also listed here
            </Link>
          ))}
          <p>{r.description}</p>
        </>
      ) : item.draft ? (
        <>
          {["name", "contact", "message", "note"].map((f) => (
            <Field
              key={f}
              label={
                {
                  name: "Recruiter",
                  contact: "Email or profile URL",
                  message: "Draft message",
                  note: "Private notes",
                }[f]
              }
              area={f === "message" ? 6 : f === "note" ? 2 : undefined}
              value={v[f]}
              set={(x) => set({ ...v, [f]: x })}
            />
          ))}
          <Toggle
            label="Contacted"
            value={v.contacted}
            set={(contacted) => set({ ...v, contacted })}
          />
          <div className="row">
            <Btn onClick={() => copy(v.message)}>Copy message</Btn>
            <Link url={v.contact}>Open profile</Link>
            <i />
            <Btn
              primary
              onClick={() => {
                track({ contacts: { ...tracker.contacts, [k]: v } });
                close();
              }}
            >
              Save draft
            </Btn>
          </div>
        </>
      ) : (
        <CompanyTabs r={r} c={c} cv={cv} school={school} start={item.tab} />
      )}
    </Dialog>
  );
}
function Tasks({ tasks, tracker, track, c, kind, modal, seeAll }) {
  const [tab, set] = useState("To do");
  const assess = kind === "Assessment" || kind === "Interview";
  const mine = tasks.filter(
      (t) =>
        (!kind || category(t) === kind) &&
        !inList(tracker.dismissed, t) &&
        inList(tracker.completed, t) === (tab === "Completed"),
    ),
    list = kind ? mine : dueSoon(mine),
    late = mine.filter((t) => t.due < day()).length;
  const [last, remember] = useState(),
    [menu, open] = useState();
  useEffect(() => {
    if (!menu) return;
    const shut = (e) => (e.type !== "keydown" || e.key === "Escape") && open();
    const events = ["click", "keydown", "scroll", "blur"];
    events.forEach((n) => addEventListener(n, shut, n === "scroll"));
    return () =>
      events.forEach((n) => removeEventListener(n, shut, n === "scroll"));
  }, [menu]);
  const reopen = (t) => {
    track({
      completed: without(tracker.completed, t),
      dismissed: without(tracker.dismissed, t),
    });
    remember();
  };
  const put = (field, t) => {
    track({ [field]: [...without(tracker[field], t), ...taskKeys(t)] });
    remember({ t, done: field === "completed" });
  };
  if (!assess && !mine.length && !last) return null;
  return (
    <section>
      {assess ? (
        <div className="row">
          <Tabs names={["To do", "Completed"]} value={tab} set={set} />
          <i />
          <Btn
            onClick={() =>
              modal({
                task: {
                  company: "",
                  what: "",
                  due: day(),
                  url: "",
                  gmail: "",
                  kind: kind.toLowerCase(),
                },
              })
            }
          >
            Add {kind.toLowerCase()}…
          </Btn>
        </div>
      ) : (
        <div className="row">
          <h2>{kind ? "Closing dates" : "Due soon"}</h2>
          <i />
          {!kind && mine.length > list.length && (
            <Btn onClick={() => seeAll(category(list[0] || mine[0]) + "s")}>
              See all {mine.length}
              {late ? ", " + late + " overdue" : ""}
            </Btn>
          )}
        </div>
      )}
      {last && (
        <p className="muted">
          {last.t.company} {last.done ? "marked complete" : "dismissed"}{" "}
          <Btn onClick={() => reopen(last.t)}>Undo</Btn>
        </p>
      )}
      {assess && !list.length && (
        <p className="muted">
          {tab === "Completed"
            ? "Nothing completed yet."
            : "No " +
              kind.toLowerCase() +
              "s yet. Add one or check back after a scan."}
        </p>
      )}
      {list.map((t) => {
        const k = taskKey(t),
          days = (Date.parse(t.due) - Date.parse(day())) / 86400000;
        const gmail = validURL(t.gmail)
          ? t.gmail
          : "https://mail.google.com/mail/u/" +
            encodeURIComponent(c.gmail_account || "0") +
            "/#search/" +
            encodeURIComponent(t.company + " " + t.what);
        return (
          <div
            className="task"
            key={k}
            tabIndex={0}
            title="Right-click to mark complete or dismiss"
            onContextMenu={(e) => {
              e.preventDefault();
              const box = e.currentTarget.getBoundingClientRect();
              // The menu key has no pointer position, so open beside the row.
              open({
                t,
                x: Math.min(e.clientX || box.left + 90, innerWidth - 170),
                y: Math.min(e.clientY || box.top + 30, innerHeight - 125),
              });
            }}
          >
            <div className="row">
              <b
                className={
                  "badge " + (days < 2 ? "red" : days < 5 ? "orange" : "")
                }
              >
                {days < 0
                  ? "Overdue"
                  : days === 0
                    ? "TODAY"
                    : days === 1
                      ? "1 day"
                      : days + "d"}
              </b>
              <div>
                <button
                  className="title"
                  onClick={() =>
                    modal({
                      research: {
                        company: t.company,
                        title: t.what,
                        url: t.url,
                      },
                    })
                  }
                >
                  {t.company}
                </button>{" "}
                {!kind && <span className="kind">{category(t)}</span>}
                <div className="muted">{t.what}</div>
              </div>
              <i />
              <div className="right">
                {t.due}
                <div className="row">
                  {isOA(t) && t.company && (
                    <Btn
                      onClick={() =>
                        modal({
                          research: {
                            company: t.company,
                            title: t.what,
                            url: t.url,
                          },
                          tab: "Interview",
                        })
                      }
                    >
                      Prepare
                    </Btn>
                  )}
                  <Btn
                    aria-label={"Actions for " + t.company + " " + t.what}
                    onClick={(e) => {
                      const box = e.currentTarget.getBoundingClientRect();
                      open({
                        t,
                        x: Math.min(box.left, innerWidth - 170),
                        y: Math.min(box.bottom, innerHeight - 125),
                      });
                    }}
                  >
                    Actions
                  </Btn>
                  <Link url={t.url}>Open link</Link>
                  <Link url={gmail}>
                    {t.gmail ? "Open Gmail" : "Search Gmail"}
                  </Link>
                </div>
              </div>
            </div>
          </div>
        );
      })}
      {menu && (
        <div
          className="menu"
          role="group"
          aria-label="Deadline actions"
          style={{ left: menu.x, top: menu.y }}
          ref={(node) => {
            if (node && !node.contains(document.activeElement))
              node.querySelector("button")?.focus({ preventScroll: true });
          }}
        >
          {(tab === "Completed"
            ? [["Reopen", () => reopen(menu.t)]]
            : [
                ["Mark complete", () => put("completed", menu.t)],
                ["Dismiss", () => put("dismissed", menu.t)],
                ...(tracker.tasks[taskKey(menu.t)]
                  ? [["Edit", () => modal({ task: menu.t })]]
                  : []),
              ]
          ).map(([label, act], i) => (
            <button role="menuitem" key={label} autoFocus={!i} onClick={act}>
              {label}
            </button>
          ))}
        </div>
      )}
      {assess && !!tracker.dismissed?.length && (
        <p>
          <Btn
            onClick={() => {
              track({ dismissed: [] });
              remember();
            }}
          >
            Restore everything you dismissed
          </Btn>
        </p>
      )}
    </section>
  );
}
function TaskForm({ t, tracker, track, close }) {
  const [v, set] = useState(t);
  function save(remove) {
    const tasks = { ...tracker.tasks },
      k = taskKey(t);
    delete tasks[k];
    if (!remove) tasks[taskKey(v)] = v;
    track({
      tasks,
      completed: tracker.completed.filter((x) => !taskKeys(t).includes(x)),
    });
    close();
  }
  return (
    <Dialog title={category(t)} close={close}>
      {Object.entries({
        company: "Company",
        what:
          t.kind === "interview" ? "Which interview" : "What you have to do",
        due: "Due date",
        url: "Link (optional)",
        gmail: "Gmail link (optional)",
      }).map(([k, label]) => (
        <Field
          key={k}
          label={label}
          type={k === "due" ? "date" : "text"}
          value={v[k]}
          set={(x) => set({ ...v, [k]: x })}
        />
      ))}
      <div className="row">
        {tracker.tasks[taskKey(t)] && (
          <Btn onClick={() => save(true)}>Remove</Btn>
        )}
        <i />
        <Btn
          primary
          disabled={
            !v.company ||
            !v.what ||
            !v.due ||
            (v.url && !validURL(v.url)) ||
            (v.gmail && !/^https:\/\/mail\.google\.com\//.test(v.gmail))
          }
          onClick={() => save(false)}
        >
          Save assessment
        </Btn>
      </div>
    </Dialog>
  );
}
function Progress({ l, chat }) {
  const [pending, setPending] = useState("");
  useEffect(() => {
    setPending("");
  }, [l.paused, l.reviewing]);
  const control = async (action) => {
    if (pending) return;
    setPending(action);
    try {
      await call("control", action);
    } catch (error) {
      setPending("");
      throw error;
    }
  };
  return (
    <Panel>
      <div className="row">
        <Clock />
        <strong>{l.paused ? "Scan paused" : l.message}</strong>
        <i />
        {l.pace?.percent ?? l.percent}%
      </div>
      <progress
        aria-label="Scan progress"
        max="100"
        value={
          l.pace?.percent ?? (l.total || l.workspace ? l.percent : undefined)
        }
      />
      <p>
        {l.pace ? l.pace.words : "Time left will show from your next scan."}
      </p>
      <p>
        {l.workspace ? (
          "Workspace scan"
        ) : (
          <>
            {l.done} of {l.total} sources checked · {l.found.toLocaleString()}{" "}
            listings read · {l.matches} matches
          </>
        )}
      </p>
      {l.recent.slice(0, 3).map((r) => (
        <p className="muted" key={r.url}>
          {r.title} · {r.company}
        </p>
      ))}
      {pending && (
        <p role="status">
          {
            {
              pause: "Pausing…",
              resume: "Resuming…",
              stop: "Stopping…",
              skip: "Skipping review…",
            }[pending]
          }
        </p>
      )}
      <div className="row">
        {(!l.workspace || l.canControl) && (
          <>
            <Btn
              disabled={!!pending}
              onClick={() => control(l.paused ? "resume" : "pause")}
            >
              {l.paused ? "Resume" : "Pause"}
            </Btn>
            <Btn disabled={!!pending} onClick={() => control("stop")}>
              Stop
            </Btn>
          </>
        )}
        {l.reviewing && (!l.workspace || l.canSkip) && (
          <Btn disabled={!!pending} onClick={() => control("skip")}>
            Skip review
          </Btn>
        )}
        <i />
        <Btn onClick={chat}>Ask agent</Btn>
      </div>
    </Panel>
  );
}
function Report({ r }) {
  if (!r) return <p>Run a scan to see your report here.</p>;
  return (
    <>
      <h2>{r.date}</h2>
      <p>
        {r.state} · {r.headline}
      </p>
      <p>
        {r.found} listings read {r.reviewer && " · Reviewed by " + r.reviewer}
      </p>
      {r.agentProblem && <p>{r.agentProblem}</p>}
      <h3>Matches</h3>
      {r.roles.map((v) => (
        <div className="line" key={v.url}>
          <strong>{v.company} · </strong>
          <Link url={v.url}>{v.title}</Link>
          <p>
            {v.location} · {v.note}
          </p>
          {[...v.why, ...v.flags].map((x, i) => (
            <div key={i}>{x}</div>
          ))}
        </div>
      ))}
      {!!r.deadlines.length && <h3>Deadlines</h3>}
      {r.deadlines.map((t) => (
        <p key={taskKey(t)}>
          {t.due} · {t.company} · {t.what}
        </p>
      ))}
      <details>
        <summary>Ruled out ({r.excluded.length})</summary>
        {r.excluded.map((v, i) => (
          <div className="line" key={i}>
            <Link url={v.url}>{v.title}</Link> · {v.company}
            <div>{v.reason}</div>
          </div>
        ))}
      </details>
      <details>
        <summary>Source problems ({r.errors.length})</summary>
        {r.errors.map((e, i) => (
          <p key={i}>{e}</p>
        ))}
      </details>
    </>
  );
}
function Feedback() {
  const [text, set] = useState(""),
    [subject, choose] = useState("Suggestion");
  return (
    <>
      <Select
        inline
        label="Topic"
        value={subject}
        set={choose}
        options={{
          Suggestion: "Suggestion",
          Problem: "Report a problem",
          Other: "Other",
        }}
      />
      <Field
        label="Your feedback"
        area={9}
        placeholder="What could we improve?"
        value={text}
        set={set}
        maxLength={1500}
      />
      <p>
        Opens a draft to scoutmacfeedback@gmail.com. Review it in your mail app
        before sending. No files are attached.
      </p>
      <div className="row">
        <Btn onClick={() => copy("scoutmacfeedback@gmail.com")}>
          Copy address
        </Btn>
        <Btn onClick={() => copy(text)}>Copy feedback</Btn>
        <i />
        <Btn
          primary
          disabled={!text.trim()}
          onClick={() => call("feedback", subject, text)}
        >
          Open email draft
        </Btn>
      </div>
    </>
  );
}

function App() {
  const article = useRef(null),
    positions = useRef({});
  const [results, setResults] = useState(null),
    [waitingResults, setWaitingResults] = useState(false);
  const [queries, setQueries] = useState({});

  const [sharing, setSharing] = useState(false);
  useEffect(() => {
    call("sharing").then(setSharing);
  }, []);
  const [d, update] = useState(),
    [c, set] = useState(),
    [page, go] = useState("Today"),
    [modal, show] = useState(),
    [msg, say] = useState(""),
    [stage, filter] = useState("All"),
    [part, setPart] = useState("Applications"),
    [past, browse] = useState(),
    [kit, kitSet] = useState({ cv: "", fields: {}, drafts: {} }),
    [tip, setTip] = useState(""),
    [, setToday] = useState(day());
  // Scout stays open for days, so redraw when the date changes.
  useEffect(() => {
    const t = setInterval(() => setToday(day()), 30000);
    return () => clearInterval(t);
  }, []);
  const timer = useRef();
  toast = (m) => {
    say(m);
    clearTimeout(timer.current);
    timer.current = setTimeout(() => say(""), 5500);
  };
  useEffect(() => {
    call("init")
      .then((x) => {
        update(x);
        set(x.config);
      })
      .catch((e) => say(e.message));
    return bridge.subscribe((x) => {
      if (x.page) go(x.page);
      if (x.confirmRun) show({ run: true });
      if (x.error) toast(x.error);
      update((old) => ({ ...old, ...x }));
    });
  }, []);
  useEffect(() => {
    if (article.current)
      article.current.scrollTop = positions.current[page] || 0;
  }, [page, d?.ready]);
  useEffect(() => {
    const roles = d?.summary?.roles;
    if (!roles) return;
    const visible = new Set((results || []).map(roleKey));
    const hasNew = roles.some((role) => !visible.has(roleKey(role)));
    if (
      results &&
      hasNew &&
      page === "Today" &&
      (modal || queries.Today || (article.current?.scrollTop || 0) > 32)
    ) {
      setWaitingResults(true);
    } else {
      setResults(roles);
      setWaitingResults(false);
    }
  }, [d?.summary]);
  if (!d || !c) return <p>{msg || "Opening Scout…"}</p>;
  const { tracker, live, summary: r, history, packs } = d;
  const change = (v) => set({ ...c, ...v }),
    track = (v) => call("track", { ...tracker, ...v }),
    close = () => show(null),
    brief = () => show({ brief: true }),
    studio = () => show({ studio: true }),
    chat = () => show({ chat: true });
  const roles = r?.roles || [],
    entries = Object.values(tracker.entries).sort(
      (a, b) => b.updated - a.updated,
    ),
    props = {
      tracker,
      track,
      modal: show,
      sources: d.config.sources,
      query: queries[page] || "",
      type: (value) => setQueries((q) => ({ ...q, [page]: value })),
    },
    tasks = [...Object.values(tracker.tasks), ...(r?.deadlines || [])].sort(
      (a, b) => a.due.localeCompare(b.due),
    );
  const settings = { c, change, brief, packs },
    kitProps = { kit, update: (v) => kitSet({ ...kit, ...v }), studio };
  const save = async () => {
    await call("save", c, true);
    toast("Settings saved.");
  };
  const navigate = (p) => {
    if (p === "Ask agent") return chat();
    go(p);
  };
  const finish = async (run) => {
    if (run) {
      const feeds = Object.keys(boards).some((key) => c.sources[key]);
      if (
        !feeds &&
        !(
          c.sources.agent_sites.length &&
          ["claude", "codex", "alternate"].includes(c.ai.mode)
        ) &&
        !c.workspace &&
        !c.sources.packs.length &&
        !c.sources.companies.length
      ) {
        toast("Choose a job board or company source before running a scan.");
        return;
      }
    }
    await call("save", c, true);
    go("Today");
    if (run) await call("run");
  };
  const run = (
    <Btn
      primary
      style={{ minWidth: 132 }}
      disabled={live.running}
      onClick={() => show({ run: true })}
    >
      {live.running ? <Clock /> : r ? <RotateCw /> : <Play />}
      {live.running ? "Scanning…" : r ? "Run Scan Again" : "Run Scan"}
    </Btn>
  );
  const titles = {
    Today: new Date().toLocaleDateString(undefined, {
      weekday: "long",
      day: "numeric",
      month: "long",
    }),
    Applications: "Everything you’ve applied for, and what’s next",
    "Application Kit": "Review your contact details before filling a form",
    Setup: "Get Scout ready",
    Settings: "What Scout looks for each day",
    History: history.length + " saved runs",
    Report: (past || r)?.date || "Your latest scan",
    AI: "Choose who checks your matches",
    Feedback: "Tell us how Scout could work better",
    About: "Scout for Windows",
  };
  const content = () => {
    switch (page) {
      case "Today":
        return (
          <>
            {live.running ? (
              <Progress l={live} chat={chat} />
            ) : r ? (
              <Panel>
                <div className="row">
                  <span
                    className={
                      "icon " +
                      (r.errors.length ||
                      r.agentProblem ||
                      /stopped|partial/i.test(r.state)
                        ? "amber"
                        : "")
                    }
                  >
                    {r.errors.length ||
                    r.agentProblem ||
                    /stopped|partial/i.test(r.state) ? (
                      <CircleAlert />
                    ) : (
                      <Check />
                    )}
                  </span>
                  <div>
                    <strong>{r.state}</strong>
                    <div className="muted">
                      {r.headline}
                      {r.date !== day() ? " · " + r.date : ""}
                    </div>
                  </div>
                </div>
                {r.agentProblem && (
                  <p>
                    {r.agentProblem}{" "}
                    <Btn onClick={() => call("run", true)}>Retry review</Btn>
                  </p>
                )}
                {!!r.errors.length && (
                  <details>
                    <summary>{r.errors.length} sources unavailable</summary>
                    {r.errors.map((e, i) => (
                      <div key={i}>{e}</div>
                    ))}
                  </details>
                )}
              </Panel>
            ) : (
              <Panel>
                <h2>Find your first matches</h2>
                <p>
                  Use Run Scan above to check job boards with your saved search.
                </p>
                <Btn onClick={() => navigate("Settings")}>Review search</Btn>
              </Panel>
            )}
            <Btn onClick={studio}>
              <FilePenLine /> Tailor CV
            </Btn>
            {waitingResults && (
              <div className="row" role="status">
                New scan matches available{" "}
                <Btn
                  onClick={() => {
                    setResults(roles);
                    setWaitingResults(false);
                  }}
                >
                  Show new matches
                </Btn>
              </div>
            )}
            {live.running && r && (
              <p className="muted">Saved results · {r.date}</p>
            )}
            {r && <Roles {...props} roles={results || roles} />}
            <Tasks
              {...props}
              tasks={tasks}
              c={c}
              seeAll={(p) => {
                setPart(p);
                navigate("Applications");
              }}
            />
          </>
        );
      case "Applications": {
        const open = tasks.filter(
            (t) =>
              !inList(tracker.completed, t) && !inList(tracker.dismissed, t),
          ),
          n = (k) => open.filter((t) => category(t) === k).length,
          // Roles at the Interview stage that don't have a date yet.
          waiting = entries.filter(
            (e) =>
              e.stage === "Interview" &&
              !tasks.some(
                (t) =>
                  category(t) === "Interview" &&
                  (t.company || "").toLowerCase() ===
                    (e.role.company || "").toLowerCase(),
              ),
          ),
          counts = {
            Applications: entries.length,
            Assessments: n("Assessment"),
            Interviews: n("Interview") + waiting.length,
          };
        return (
          <>
            <Tabs
              names={Object.keys(counts)}
              counts={counts}
              value={part}
              set={setPart}
            />
            {part === "Applications" ? (
              <>
                <Tasks
                  key="a"
                  {...props}
                  tasks={tasks}
                  c={c}
                  kind="Application"
                />
                <Select
                  inline
                  label="Stage"
                  options={Object.fromEntries(
                    ["All", ...stages].map((x) => [x, x]),
                  )}
                  value={stage}
                  set={filter}
                />
                <Roles
                  {...props}
                  roles={entries
                    .filter((e) => stage === "All" || e.stage === stage)
                    .map((e) => e.role)}
                  filter={false}
                />
              </>
            ) : (
              <>
                <Tasks
                  key={part}
                  {...props}
                  tasks={tasks}
                  c={c}
                  kind={part.slice(0, -1)}
                />
                {part === "Interviews" && !!waiting.length && (
                  <>
                    <h2>No date yet</h2>
                    <Roles
                      {...props}
                      roles={waiting.map((e) => e.role)}
                      filter={false}
                    />
                  </>
                )}
              </>
            )}
          </>
        );
      }
      case "Application Kit":
        return <Kit {...kitProps} />;
      case "Settings":
        return (
          <>
            <Search {...settings} />
            <Settings
              {...settings}
              sharing={sharing}
              setSharing={async (v) => {
                await call("consent", v);
                setSharing(v);
                toast(
                  v ? "Usage sharing turned on." : "Usage sharing turned off.",
                );
              }}
            />
            {!!tracker.hidden.length && (
              <Btn onClick={() => track({ hidden: [] })}>
                Restore hidden roles
              </Btn>
            )}
          </>
        );
      case "AI":
        return <AI {...settings} full usage={d.usage} />;
      case "Setup":
        return (
          <>
            <Panel>
              <h3>
                <Check /> Open Scout
              </h3>
              <p>
                Find Scout in Start. Right-click Scout to pin it to the taskbar.
              </p>
            </Panel>
            <Panel title="Connect an AI · Optional">
              <AI {...settings} />
            </Panel>
            <Panel title="Add the browser extension · Optional">
              <Extension />
            </Panel>
            <Panel title="Your search">
              <Search {...settings} step={3} />
              <Search {...settings} step={4} />
            </Panel>
          </>
        );
      case "History":
        return (
          <>
            {!history.length && <p>Scans you run will appear here.</p>}
            {history.map((h) => (
              <div className="line row" key={h}>
                <Btn onClick={async () => browse(await call("report", h))}>
                  {h}
                </Btn>
                <i />
                <Btn
                  onClick={async () => {
                    browse(await call("report", h));
                    go("Report");
                  }}
                >
                  Open report
                </Btn>
              </div>
            ))}
            {(past || r) && (
              <>
                <h3>{(past || r).headline}</h3>
                <Btn onClick={() => call("folder")}>Show folder</Btn>
                <Roles {...props} roles={(past || r).roles} />
              </>
            )}
          </>
        );
      case "Report":
        return (
          <>
            <div className="row">
              <Btn disabled={!past} onClick={() => browse(null)}>
                Latest
              </Btn>
              <Btn onClick={() => navigate("History")}>Browse past scans</Btn>
            </div>
            <Report r={past || r} />
          </>
        );
      case "Feedback":
        return <Feedback />;
      case "About":
        return (
          <>
            <img className="logo" src="icon.png" />
            <h1>Scout</h1>
            <p>Version {d.version} · Windows</p>
            <p>
              Scout checks public job boards and keeps your matches and
              applications on this PC. Only optional AI features share your
              prompts with the selected provider.
            </p>
            <Btn
              onClick={async () => {
                setTip("Checking…");
                try {
                  const v = await call("updates");
                  setTip(v ? "" : "Scout is up to date.");
                } catch (e) {
                  setTip(e.message);
                }
              }}
            >
              Check for updates
            </Btn>
            <p>{tip}</p>
            <p className="row">
              <Link url="https://usescout.pages.dev/">Website</Link>
              <Link url="https://github.com/Joeal64/scout">GitHub</Link>
              <Link url="https://github.com/Joeal64/scout/releases">
                Releases
              </Link>
            </p>
          </>
        );
    }
  };
  return (
    <>
      {!d.ready ? (
        <Onboard {...settings} finish={finish} />
      ) : (
        <div className="layout">
          <aside>
            {nav.map(([label, Icon], i) =>
              !label ? (
                <i key={i} />
              ) : !Icon ? (
                <small key={i}>{label}</small>
              ) : (
                <button
                  key={i}
                  className={page === label ? "active" : ""}
                  onClick={() => navigate(label)}
                >
                  <Icon />
                  {label}
                  {label === "Ask agent" && <PanelTopOpen className="pop" />}
                </button>
              ),
            )}
          </aside>
          <main>
            {d.update && (
              <div className="update">
                <div>
                  <strong>Scout {d.update.version} is available</strong>
                  {d.update.notes && (
                    <details>
                      <summary>What's new</summary>
                      <pre>{d.update.notes}</pre>
                    </details>
                  )}
                </div>
                <i />
                <Btn
                  disabled={d.updating}
                  onClick={async () => {
                    try {
                      await call("install");
                    } catch (e) {
                      setTip(e.message);
                      navigate("About");
                    }
                  }}
                >
                  {d.updating ? "Downloading…" : "Install and restart"}
                </Btn>
              </div>
            )}
            <header>
              <div>
                <h1>{page === "Report" ? "Scan report" : page}</h1>
                <div className="muted">{titles[page]}</div>
              </div>
              <i />
              {page === "Today" && r && (
                <Btn className="pill" onClick={() => navigate("Report")}>
                  View report
                </Btn>
              )}
              {run}
            </header>
            <article
              key={page}
              ref={article}
              onScroll={(e) => {
                positions.current[page] = e.currentTarget.scrollTop;
              }}
            >
              {content()}
            </article>
            {["Settings", "Setup", "AI"].includes(page) && (
              <footer>
                <small>
                  {JSON.stringify(d.config) !== JSON.stringify(c) &&
                    "Unsaved changes. Scans use your saved settings."}
                </small>
                <i />
                <Btn onClick={() => set(d.config)}>Revert</Btn>
                <Btn primary onClick={save}>
                  Save
                </Btn>
              </footer>
            )}
          </main>
        </div>
      )}
      {modal?.run && (
        <Dialog
          title={r ? "Run another scan?" : "Run your search?"}
          close={close}
        >
          <p>
            Scout will check your saved sources
            {d.config.ai.mode !== "none"
              ? " and use " +
                platforms[selected(d.config)] +
                " for review. Your plan limits apply."
              : "."}{" "}
            {d.config.workspace
              ? "This runs scripts in your trusted WSL workspace and archives today's previous run."
              : "You can pause or stop at any time."}
          </p>
          <div className="row">
            <i />
            <Btn onClick={close}>Cancel</Btn>
            <Btn
              primary
              onClick={() => {
                close();
                navigate("Today");
                call("run");
              }}
            >
              Start scan
            </Btn>
          </div>
        </Dialog>
      )}
      {modal?.chat && <Chat {...{ close, c: d.config, live }} />}
      {modal?.task && (
        <TaskForm t={modal.task} {...{ tracker, track, close }} />
      )}
      {modal?.brief && <Brief {...{ c, change, close, cv: kit.cv }} />}
      {modal?.studio && (
        <Studio
          {...kitProps}
          roles={[...roles, ...entries.map((e) => e.role)]}
          close={close}
        />
      )}
      {(modal?.role || modal?.draft || modal?.research) && (
        <Outreach
          item={modal}
          school={kit.fields.university}
          cv={kit.cv}
          {...{ tracker, track, c, close }}
        />
      )}
      {msg && (
        <button className="toast" onClick={() => say("")}>
          {msg}
        </button>
      )}
    </>
  );
}
createRoot(document.getElementById("root")).render(<App />);
