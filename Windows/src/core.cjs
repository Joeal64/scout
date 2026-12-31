const terms = require("./terms.json");
const day = (d = new Date()) =>
  [
    d.getFullYear(),
    String(d.getMonth() + 1).padStart(2, "0"),
    String(d.getDate()).padStart(2, "0"),
  ].join("-");
const defaults = () => ({
  version: 1,
  profile: {
    looking_for: "",
    level: "graduate",
    graduation: "",
    available_from: "",
  },
  locations: [],
  exclude_locations: [],
  remote_ok: true,
  title_include: [
    "graduate",
    "junior",
    "entry",
    "new grad",
    "associate",
    "trainee",
    "early career",
  ],
  field_keywords: [],
  title_exclude: [
    "senior",
    "staff",
    "principal",
    "lead",
    "manager",
    "director",
    "head of",
  ],
  exclude_rules: ["roles that need 2+ years experience"],
  max_years_experience: 2,
  posted_within_days: 0,
  big_firm_internships: false,
  sources: {
    arbeitnow: true,
    gradireland: true,
    remotive: false,
    remoteok: false,
    himalayas: false,
    jobicy: false,
    workingnomads: false,
    linkedin: false,
    linkedin_counts: true,
    linkedin_sort: false,
    linkedin_alert: false,
    linkedin_days: 2,
    linkedin_location: "",
    simplify: false,
    agent_sites: [],
    packs: ["big-tech", "ai-companies", "fintech-banking"],
    companies: [],
  },
  schedule: { enabled: true, earliest_hour: 7, earliest_minute: 0 },
  login: false,
  ai: {
    mode: "none",
    second_check: false,
    model: "",
    endpoint: "",
    quick_review: true,
  },
  notify: {
    summary_popup: true,
    error_popup: true,
    sound: true,
    reminders: true,
    muteEmpty: false,
  },
  gmail_account: "",
  portfolio: "",
  extra_instructions: "",
  deadlines: [],
  workspace: "",
});
const clamp = (n, max) => Math.min(Math.max(Math.trunc(n) || 0, 0), max);
// Minutes after midnight when the daily scan starts.
const startsAt = (s) =>
  clamp(s.earliest_hour, 23) * 60 + clamp(s.earliest_minute, 59);
const minuteOf = (d) => d.getHours() * 60 + d.getMinutes();
const due = (s, now = new Date()) => s.enabled && minuteOf(now) >= startsAt(s);
const split = (s) =>
  s
    .split(",")
    .map((x) => x.trim())
    .filter(Boolean);
function config(raw = {}) {
  const c = defaults();
  for (const key of Object.keys(c)) {
    const valid = (def, v) =>
      Array.isArray(def)
        ? Array.isArray(v)
        : typeof def === typeof v && v != null;
    if (!valid(c[key], raw[key])) continue;
    if (typeof c[key] === "object" && !Array.isArray(c[key])) {
      for (const k in c[key])
        if (valid(c[key][k], raw[key][k])) c[key][k] = raw[key][k];
    } else c[key] = raw[key];
  }
  return c;
}
const escape = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const patterns = new Map();
function word(text, words) {
  return words.some((w) => {
    if (!w) return false;
    if (!patterns.has(w))
      patterns.set(
        w,
        new RegExp("(?<![a-z0-9])" + escape(w) + "(?![a-z0-9])", "i"),
      );
    return patterns.get(w).test(text);
  });
}
function spell(s) {
  switch (s.trim().toLowerCase()) {
    case "uk":
    case "united kingdom":
    case "great britain":
    case "britain":
    case "u.k.":
      return terms.britain;
    case "ireland":
    case "republic of ireland":
      return ["Ireland", "IRL"];
    case "western europe":
      return [...terms.westernEurope, ...terms.britain];
    case "europe":
    case "eu":
    case "european union":
      return [
        ...terms.westernEurope,
        ...terms.britain,
        ...split(
          "Europe,EU,EMEA,Poland,Czech Republic,Czechia,Hungary,Romania,Greece,Estonia,Latvia,Lithuania,Croatia,Slovenia,Slovakia,Bulgaria,Cyprus,Malta,Warsaw,Krakow,Prague,Budapest,Bucharest,Athens",
        ),
      ];
    case "usa":
    case "united states":
    case "us":
    case "u.s.":
    case "america":
      return ["United States", "USA", "US", "U.S."];
    case "canada":
      return split(
        "Canada,Ontario,Quebec,Québec,British Columbia,Alberta,Manitoba,Nova Scotia",
      );
    default:
      return [s];
  }
}
const abroad =
  /,\s*(AL|AK|AZ|AR|CA|CO|CT|FL|GA|HI|IA|ID|IL|IN|KS|KY|LA|MA|MD|ME|MI|MN|MO|MS|MT|NC|ND|NE|NH|NJ|NM|NV|NY|OH|OK|OR|PA|RI|SC|SD|TN|TX|UT|VA|VT|WA|WI|WV|WY|ON|BC|QC|AB)\b|\b(United States|USA|California|Ohio|Ontario|Canada|Texas|Georgia|Kentucky|Indiana)\b/;
// Cities that share a name with one in North America. "Dublin, CA" isn't Dublin, but "Toronto, ON" is Toronto.
const twins = split(
  "Dublin,Belfast,Waterford,Limerick,London,Manchester,Birmingham,Cambridge,Oxford,Bristol,Glasgow,Edinburgh,Aberdeen,Newcastle,Durham,York,Worcester,Plymouth,Portsmouth,Bath,Reading,Lincoln,Richmond,Lancaster,Chester,Cork,Paris,Berlin,Hamburg,Frankfurt,Rome,Milan,Athens,Vienna,Geneva,Madrid,Lisbon,Warsaw,Naples,Florence,Venice,Dresden,Melbourne,Sydney",
).map((x) => x.toLowerCase());
const states =
  /,\s*(AL|AK|AZ|AR|CA|CO|CT|FL|GA|HI|IA|ID|IL|IN|KS|KY|LA|MA|MD|ME|MI|MN|MO|MS|MT|NC|ND|NE|NH|NJ|NM|NV|NY|OH|OK|OR|PA|RI|SC|SD|TN|TX|UT|VA|VT|WA|WI|WV|WY)\b/;
function inCountry(part, wanted) {
  const country = spell(wanted)[0];
  if (country === "United States")
    return (
      states.test(part) &&
      !word(
        part,
        split(
          "India,Israel,Bangalore,Bengaluru,Hyderabad,Mumbai,Pune,Delhi,New Delhi,Chennai,Gurgaon,Gurugram,Noida,Tel Aviv",
        ),
      )
    );
  return country === "Canada" && /,\s*(ON|BC|QC|AB|MB|NS|SK|NB)\b/.test(part);
}
function place(loc, wanted) {
  return wanted.find((w) => {
    const names = spell(w),
      low = w.trim().toLowerCase(),
      european =
        (names.length > 1 && !["United States", "Canada"].includes(names[0])) ||
        twins.includes(low) ||
        terms.westernEurope.some((x) => x.toLowerCase() === low);
    return loc
      .split(/[;|/]/)
      .some(
        (p) =>
          inCountry(p, w) || (word(p, names) && (!european || !abroad.test(p))),
      );
  });
}
function years(text) {
  let best = 0;
  for (const m of text.matchAll(
    /(\d{1,2})\s*\+?\s*(?:-\s*\d{1,2}\s*)?(?:years?|yrs?)['’]?\s+(?:of\s+)?(?:[a-z/ -]{0,40})?experience/gi,
  )) {
    if (
      !/prefer|nice to have|bonus|plus/i.test(
        text.slice(Math.max(0, m.index - 40), m.index + m[0].length + 40),
      )
    )
      best = Math.max(best, +m[1]);
  }
  return best;
}
// Same presets as the Mac app (SearchProposal.levels).
const levelPreset = (level) => {
  const words = {
    student:
      "intern,internship,placement,student,working student,apprentice,apprenticeship",
    graduate: defaults().title_include.join(","),
    junior: "junior,associate,entry,entry level,graduate,trainee,assistant",
    mid: "",
    senior: "senior,lead,staff,principal",
    any: "",
  }[level];
  if (words === undefined) return {};
  return {
    title_include: split(words),
    title_exclude: ["any", "senior"].includes(level)
      ? []
      : defaults().title_exclude,
    max_years_experience: {
      student: 1,
      graduate: 2,
      junior: 3,
      mid: 5,
      senior: 15,
      any: 15,
    }[level],
  };
};
// "Staff Engineer" is senior, but "Staff Nurse" and "Bar Staff" aren't.
function ruledOut(title, words) {
  return words.some((w) => {
    if (!word(title, [w])) return false;
    switch (w.toLowerCase()) {
      case "staff":
        return word(
          title,
          split(
            "engineer,developer,scientist,designer,architect,researcher,programmer,product,technical,engineering,software",
          ),
        );
      case "lead":
        return !/\blead[- ]gen/i.test(title);
      case "manager":
        return !/^(graduate|trainee|junior)\b(?!.*(recruit|program|talent|scheme)).*\bmanager\b/i.test(
          title,
        );
      default:
        return true;
    }
  });
}
const levelWords = new Set(
  split(
    "graduate,junior,senior,trainee,intern,internship,student,entry,level,entry-level,lead,mid,mid-level",
  ),
);
// "Primary Teacher" also finds "Primary School Teacher".
function titled(title, wanted) {
  return (
    word(title, wanted) ||
    wanted.some((w) => {
      const parts = w
        .toLowerCase()
        .split(/[ /]+/)
        .filter((x) => x && !levelWords.has(x));
      return (
        parts.length && w.includes(" ") && parts.every((x) => word(title, [x]))
      );
    })
  );
}
function match(p, c, today = day()) {
  const { title: t, location: l = "", description: d = "" } = p,
    fields = c.field_keywords.join(" ");
  if (!t || ruledOut(t, c.title_exclude)) return null;
  if (
    !(
      p.provider === "GradIreland" &&
      ["student", "graduate"].includes(c.profile.level)
    ) &&
    c.title_include.length &&
    !word(t, c.title_include)
  )
    return null;
  const scheme =
    word(fields, ["software", "developer", "data"]) &&
    word(
      t,
      split(
        "technology graduate,graduate technology,technology graduates,IT graduate,graduate IT,technology early careers,digital graduate,graduate digital,technology & data,technology and data",
      ),
    );
  if (!scheme && c.field_keywords.length && !titled(t, c.field_keywords))
    return null;
  if (
    c.posted_within_days &&
    p.posted &&
    Date.parse(today) - Date.parse(p.posted) > 86400000 * c.posted_within_days
  )
    return null;
  if (p.closes && p.closes < today) return null;
  if (
    word(fields, ["software", "developer", "data", "AI", "machine learning"]) &&
    !word(t, ["software", "data", "ai", "developer", "cloud", "cyber", "IT"])
  ) {
    const other = terms.otherEngineering.find(
      (x) => word(t, [x]) && !word(fields, [x]),
    );
    if (other) return "A different kind of engineering (" + other + ")";
  }
  // "Remote" in your locations means remote jobs you can take, not any listing with the word in it.
  const places = c.locations.filter((x) => x.trim().toLowerCase() !== "remote");
  const where = place(l, places);
  if (
    (place(l, c.exclude_locations) && !where) ||
    place(l.split(";")[0], c.exclude_locations)
  )
    return "Location is on your exclude list (" + l + ")";
  if (c.locations.length && !where) {
    if (
      !(c.remote_ok || places.length < c.locations.length) ||
      !(p.remote || word(l, ["remote"]))
    )
      return "Not in your locations (" + (l || "location not given") + ")";
    if (
      l
        .toLowerCase()
        .replaceAll("remote", "")
        .replace(/[^a-z]/g, "") &&
      !word(l, [
        "anywhere",
        "worldwide",
        "global",
        ...(places.some((x) =>
          [
            "Europe",
            "EU",
            ...terms.westernEurope,
            ...terms.britain,
            ...twins.slice(0, 26),
          ].some((y) => y.toLowerCase() === x.trim().toLowerCase()),
        )
          ? ["Europe", "EU", "EMEA"]
          : []),
      ])
    )
      return "Remote, but only for " + l;
  }
  const y = years(d);
  if (y > c.max_years_experience)
    return (
      "Asks for " +
      y +
      "+ years of experience (your limit is " +
      c.max_years_experience +
      ")"
    );
  const words = [...c.title_include, ...c.field_keywords]
    .filter((x) => word(t, [x]))
    .slice(0, 2);
  const why = [
    words.length
      ? "Title mentions " + words.map((w) => "“" + w + "”").join(" and ")
      : "",
    where ? "In " + where : p.remote ? "Remote" : "",
    y ? "Asks for " + y + " years, within your limit" : "",
  ]
    .filter(Boolean)
    .slice(0, 2);
  const flags = terms.flags.flatMap(([pattern, label]) => {
    const hit = d.match(new RegExp(pattern, "i"));
    return hit ? [label + " · “" + hit[0].slice(0, 90) + "”"] : [];
  });
  const openings = d.match(
    /(?:hiring|recruiting|looking for|taking on|filling|offering|have)\s+(?:up to\s+|around\s+|approximately\s+)?(\d{1,3})\s+(?:new )?(?:graduates|positions|openings|roles)/i,
  );
  return {
    why,
    flags,
    jobTerms: tokens(d),
    contact: require("./guides.cjs").contact(d),
    facts: require("./facts.cjs").facts(d, l),
    note: [
      "via " + p.provider,
      p.posted && "posted " + p.posted,
      openings && "hiring " + openings[1],
      !d && "description not checked",
    ]
      .filter(Boolean)
      .join(" · "),
  };
}
const roleKey = (r) => r.url || [r.company, r.title, r.location].join("|");
const taskKey = (t) => [t.company, t.what, t.due, t.url].join("|");
// Scans sometimes reword the same deadline, so it's remembered by company and date as well as by its text.
const taskKeys = (t) => [
  taskKey(t),
  (t.company || "").toLowerCase() + "|" + t.due,
];
// Takes it off a list under any earlier wording too: same company, same date.
const without = (list, t) => {
  const company = (t.company || "").toLowerCase() + "|";
  return (list || []).filter(
    (k) =>
      !taskKeys(t).includes(k) &&
      !(
        company !== "|" &&
        k.toLowerCase().startsWith(company) &&
        (k + "|").includes("|" + t.due + "|")
      ),
  );
};
const inList = (list, t) => taskKeys(t).some((k) => list?.includes(k));
// Applications closing, tests to take, and interviews to attend. Same rules as Deadline.category on Mac.
const category = (t) => {
  if (t.kind === "interview") return "Interview";
  if (t.kind === "application") return "Application";
  const has = (p) => new RegExp("\\b(" + p + ")\\b", "i").test(t.what || "");
  if (
    has(
      "assessments?|tests?|task|assignment|challenge|case study|codility|hackerrank|maptq|aptitude|psychometric|exercise|quiz",
    )
  )
    return "Assessment";
  if (
    has(
      "interviews?|call|follow[- ]?(?:on|up)|onsite|on-site|screening|superday|panel|hirevue|video",
    )
  )
    return "Interview";
  return t.kind === "assessment" ? "Assessment" : "Application";
};
const isOA = (t) => category(t) !== "Application";
// Today only shows the three things due soonest. Overdue ones stay on the Applications page.
const dueSoon = (tasks, today = day()) =>
  tasks
    .filter((t) => t.due >= today)
    .sort((a, b) => (a.due < b.due ? -1 : a.due > b.due ? 1 : 0))
    .slice(0, 3);
const validURL = (s) => {
  try {
    const u = new URL(s);
    return (
      ["http:", "https:"].includes(u.protocol) && !u.username && !u.password
    );
  } catch {
    return false;
  }
};
const selected = (c, date = day()) =>
  c.ai.mode === "alternate"
    ? ["claude", "codex"][(Date.parse(date) / 86400000 + 719163) % 2]
    : c.ai.mode;
const skillSet = new Set(terms.skills);
function tokens(text) {
  const names = {
    nodejs: "node.js",
    nextjs: "next.js",
    dotnet: ".net",
    engineer: "engineering",
    developer: "programming",
    analyst: "analysis",
    apis: "api",
  };
  return [
    ...new Set(
      text
        .toLowerCase()
        .replaceAll("power bi", "powerbi")
        .replaceAll("node.js", "nodejs")
        .replaceAll("next.js", "nextjs")
        .replaceAll(".net", "dotnet")
        .split(/[^\p{L}\d+#]+/u)
        .map((t) => names[t] || t)
        .filter((t) => skillSet.has(t)),
    ),
  ].sort();
}
function rank(cv, roles) {
  const profile = new Set(tokens(cv)),
    seen = new Set(),
    out = [];
  for (const role of roles) {
    const id = roleKey(role);
    if (seen.has(id)) continue;
    seen.add(id);
    const title = tokens(role.title || ""),
      all = [
        ...new Set([
          ...title,
          ...(role.jobTerms || tokens((role.why || []).join(" "))),
        ]),
      ];
    const shared = all.filter((t) => profile.has(t)).sort(),
      missing = all.filter((t) => !profile.has(t)).sort();
    if (!shared.length) continue;
    const score =
      Math.floor(
        (70 *
          (shared.length + 2 * title.filter((t) => profile.has(t)).length)) /
          (all.length + 2 * title.length),
      ) + Math.min(30, shared.length * 6);
    out.push({ role, shared, missing, score, id });
  }
  return out
    .sort(
      (a, b) =>
        b.score - a.score ||
        b.shared.length - a.shared.length ||
        a.id.localeCompare(b.id),
    )
    .slice(0, 10);
}
const heading = (s) =>
  /^(?:experience|work experience|professional experience|employment|projects|selected projects|technical skills|skills|education|certifications|awards|profile|summary|languages|interests|volunteering|publications):?$/i.test(
    s.trim(),
  );
function tailor(cv, { role, shared }) {
  const score = (s) => tokens(s).filter((t) => shared.includes(t)).length,
    lines = cv.trim().split(/\r?\n/),
    out = [];
  const sort = (arr) => arr.sort((a, b) => score(b) - score(a));
  let bullets = [];
  for (const line of lines) {
    if (/^\s*[-•*–] /.test(line)) {
      bullets.push(line);
      continue;
    }
    const skills = line.match(
      /^(skills|technical skills|technologies|tools|languages|frameworks):\s*(.+)$/i,
    );
    out.push(
      ...(!line.trim() || heading(line) || skills ? sort(bullets) : bullets),
    );
    bullets = [];
    out.push(
      skills ? skills[1] + ": " + sort(split(skills[2])).join(", ") : line,
    );
  }
  out.push(...sort(bullets));
  out.splice(
    1,
    0,
    "Application for " +
      [role.title, role.company]
        .filter(Boolean)
        .join(" · ")
        .replace(/[\r\n]/g, " "),
  );
  return out.join("\n");
}
function latex(cv) {
  const esc = (s) =>
    s.replace(
      /[\\{}%&#_$~^•]/g,
      (c) =>
        ({
          "\\": "\\textbackslash{}",
          "~": "\\textasciitilde{}",
          "^": "\\textasciicircum{}",
          "•": "\\textbullet{} ",
        })[c] || "\\" + c,
    );
  return [
    "% Compile with XeLaTeX or LuaLaTeX",
    "\\documentclass[a4paper,11pt]{article}",
    "\\usepackage[margin=18mm]{geometry}",
    "\\usepackage{fontspec}",
    "\\setsansfont{Latin Modern Sans}",
    "\\renewcommand{\\familydefault}{\\sfdefault}",
    "\\setlength{\\parindent}{0pt}",
    "\\setlength{\\parskip}{4pt}",
    "\\pagestyle{empty}",
    "\\begin{document}",
    "\\raggedright",
    ...cv
      .split("\n")
      .map((line, i) =>
        !i
          ? "{\\LARGE\\bfseries " + esc(line) + "\\par}"
          : heading(line)
            ? "\\medskip\\textbf{" + esc(line) + "}\\par\\nopagebreak"
            : esc(line) + "\\par",
      ),
    "\\end{document}",
  ].join("\n");
}
module.exports = {
  levelPreset,
  day,
  due,
  startsAt,
  minuteOf,
  defaults,
  config,
  split,
  word,
  years,
  place,
  match,
  roleKey,
  taskKey,
  taskKeys,
  inList,
  without,
  isOA,
  category,
  dueSoon,
  selected,
  validURL,
  tokens,
  rank,
  tailor,
  latex,
  heading,
};
