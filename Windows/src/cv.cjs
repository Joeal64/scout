// Reads a CV into jobs, projects, education and skills. Same rules as CVDigest.swift on Mac.
const BULLET =
  /^\s*(?:[●•▪▫◦‣⁃∙·○■□◆◇➢➤➔►▶✓✔✦★*\uf0b7\uf0a7\uf076]|[-–—](?=\s)|o(?=\s+[A-Z]))\s*/u;
const HEADS = [
  [
    "experience",
    /^(?:(?:work|professional|relevant|clinical|employment|career|industry|teaching|other|volunteer(?:ing)?|voluntary|additional|internship) )*(?:experience|employment|work history|employment history|career history|internships?|placements?|volunteering|voluntary work|berufserfahrung|praktika|experiencia(?: laboral| profesional)?|exp[ée]riences?(?: professionnelles?)?)$/i,
  ],
  [
    "projects",
    /^(?:(?:personal|academic|selected|key|university|side|technical|relevant|notable) )*(?:projects?|portfolio|projekte|proyectos|projets)$/i,
  ],
  [
    "education",
    /^(?:education(?: (?:and|&) (?:training|qualifications))?|academic (?:background|history|qualifications)|qualifications|training|ausbildung|studium|formaci[óo]n(?: acad[ée]mica)?|formation|[ée]ducation)$/i,
  ],
  [
    "skills",
    /^(?:(?:technical|key|core|professional|clinical|relevant|it|computer) )*(?:skills?|competenc(?:ies|es)|technologies|tools|expertise|kenntnisse|f[äa]higkeiten|habilidades|comp[ée]tences)(?: (?:and|&) \w+)*$/i,
  ],
  [
    "summary",
    /^(?:(?:personal|professional|career|executive) )?(?:summary|profile|statement|objective|about(?: me)?|profil|perfil)$/i,
  ],
  [
    "other",
    /^(?:(?:honou?rs|awards?|achievements?|certifications?|certificates?|licen[cs]es|interests|hobbies|languages|activities|societies|references|referees|publications|memberships|leadership|extracurricular(?: activities)?|additional information|sprachen|idiomas|langues)(?: ?(?:,|and|&|\/) ?\w+)*)$/i,
  ],
];
const MONTH =
  "(?:jan|feb|mar|m[äa]r|apr|may|mai|jun|jul|aug|sep|sept|oct|okt|nov|dec|dez)[a-zé]*\\.?";
const POINT =
  "(?:(?:" +
  MONTH +
  ",? ?|\\d{1,2}[/.])?(?:19|20)\\d\\d|" +
  MONTH +
  "(?= ?(?:-|–|—|to)))";
const DATES = new RegExp(
  "\\(?\\b" +
    POINT +
    "\\s*(?:-|–|—|to|until|bis)\\s*(?:" +
    POINT +
    "|present|now|current(?:ly)?|today|ongoing|heute)\\b\\)?|\\(?\\b(?:since |expected )?(?:" +
    MONTH +
    ",? )?(?:19|20)\\d\\d\\b(?: ?(?:-|–|—) ?(?:\\d\\d\\b|present|current))?\\)?",
  "i",
);
const PRIVATE =
  /\S+@\S+\.\S+|(?:https?:\/\/|www\.)\S+|\b(?:linkedin|github|gitlab)\.com\/\S*|(?<![\w.])(?!(?:19|20)\d\d ?- ?(?:19|20)\d\d\b)\+?\d[\d ()-]{8,}\d(?!\w)|\b[A-Z]{1,2}\d[A-Z\d]? \d[A-Z]{2}\b/g;
// Lines that belong to the course above them, not a new one.
const GRADE =
  /^(?:expected|predicted|current|final|graduat|grade|gpa|result|modules|relevant)/i;
const squeeze = (s) => s.replace(/[\u00a0\t ]+/g, " ").trim();

function heading(line) {
  const t = squeeze(
    line.replace(/[:_|–—-]+\s*$/, "").replace(/^[^\p{L}]+/u, ""),
  );
  if (!t || t.length > 46) return null;
  // "S K I L L S"
  const plain = /^(?:\p{L} ){3,}\p{L}$/u.test(t)
    ? t
        .replace(/ /g, "")
        .replace(
          /(?<=.)(experience|history|skills|projects|summary|statement|profile|background)$/i,
          " $1",
        )
    : t;
  for (const [kind, p] of HEADS) if (p.test(plain)) return kind;
  return null;
}
// One idea per line: bullets all start "- ", and sentences that wrapped onto the next line are joined back up.
function clean(text = "") {
  const raw = text
    .replace(/\r/g, "")
    .replace(/\u00ad/g, "")
    .split("\n")
    .map((l) => l.replace(/[\u00a0\t]+/g, " ").trimEnd())
    .filter((l, i, a) => l.trim() || (a[i - 1] || "").trim());
  const widest =
      raw.map((l) => l.trim().length).sort((a, b) => b - a)[
        Math.floor(raw.length / 12)
      ] || 0,
    wide = Math.max(55, widest * 0.72);
  const out = [];
  let last = 0, // length of the previous line as it was printed
    blank = true,
    open = false, // a bullet with no words yet
    section = "";
  for (const line of raw) {
    const t = squeeze(line);
    if (!t) {
      blank = true;
      if (!open && out.length && out[out.length - 1] !== "") out.push("");
      continue;
    }
    const mark = t.match(BULLET);
    if (mark) {
      const rest = squeeze(t.slice(mark[0].length));
      open = !rest;
      if (rest) out.push("- " + rest);
      last = t.length;
      blank = false;
      continue;
    }
    if (open) {
      while (out[out.length - 1] === "") out.pop();
      out.push("- " + t);
      open = false;
      last = t.length;
      blank = false;
      continue;
    }
    const kind = heading(t);
    if (kind) {
      section = kind;
      if (out.length && out[out.length - 1] !== "") out.push("");
      out.push(t.replace(/:\s*$/, ""));
      last = 0;
      blank = false;
      continue;
    }
    const prev = out[out.length - 1] || "",
      ended = /[.!?:;]$/.test(prev),
      header =
        DATES.test(t) ||
        / \| /.test(t) ||
        (section === "skills" && /^[^,]{2,32}:/.test(t)),
      joins =
        !blank &&
        last > 0 &&
        prev &&
        (prev.startsWith("- ") || last >= wide || section === "skills") &&
        ((/^[\p{Ll}(&,]/u.test(t) && !ended) ||
          /[,–-]$/.test(prev) ||
          (!ended && !header && last >= wide));
    if (joins)
      out[out.length - 1] = /\p{L}-$/u.test(prev) ? prev + t : prev + " " + t;
    else out.push(t);
    last = t.length;
    blank = false;
  }
  return out
    .join("\n")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}
// What's left of a line once its dates are gone: no empty or half-open brackets, no trailing separators.
const tidy = (s) =>
  squeeze(
    s
      .replace(/\(\s*\)/g, " ")
      .replace(/\(([^()]*)$/, (m, x) =>
        /[,\s]$/.test(x) || !x.trim()
          ? "(" + x.replace(/[,\s]+$/, "") + ")"
          : m,
      )
      .replace(/\(([^()]*?)[,\s]+\)/g, "($1)")
      .replace(/\(\)/g, ""),
  ).replace(/[\s|,·–—-]+$/, "");
const PLACE =
  /^(?:remote|[\p{L} .'-]+,\s*(?:ireland|uk|united kingdom|england|scotland|wales|germany|france|spain|italy|netherlands|usa|us|canada|india|[A-Z]{2}))$/iu;
// "Software Intern | IBM, Dublin Mar 2026 – Sept 2026" → "Software Intern, IBM"
function name(line, kind) {
  const bare = line.split(/ [●•▪] /)[0].replace(DATES, " "),
    parts = bare
      .split(/ ?\| ?| {2,}/)
      .map(tidy)
      .filter(Boolean),
    first = parts[0] || tidy(bare);
  if (
    kind === "projects" ||
    !parts[1] ||
    PLACE.test(parts[1]) ||
    / [–—-] | at /.test(first)
  )
    return first;
  return first + ", " + parts[1].split(",")[0].trim();
}
function skills(lines) {
  const out = [];
  for (const line of lines) {
    let depth = 0,
      word = "";
    const body = line.replace(/^- /, "").replace(/^[^,:()]{2,40}:\s*/, "");
    for (const ch of body + ",") {
      if (ch === "(") depth++;
      if (ch === ")") depth--;
      if (depth <= 0 && /[,;|•·]/.test(ch)) {
        const s = squeeze(word).replace(/\.$/, "");
        if (
          (s.length > 1 || /^[CRD]$/.test(s)) &&
          s.length < 60 &&
          !out.some((x) => x.toLowerCase() === s.toLowerCase())
        )
          out.push(s);
        word = "";
        depth = 0;
      } else word += ch;
    }
  }
  return out.slice(0, 60);
}
function digest(text = "") {
  const entries = [],
    skill = [],
    summary = [];
  let section = "",
    entry = null,
    gap = false;
  const strip = (s) =>
    squeeze(s.replace(PRIVATE, " "))
      .replace(/(?: ?\| ?)+$/, "")
      .replace(/^(?: ?\| ?)+/, "");
  for (const line of clean(text).split("\n")) {
    if (!line) {
      gap = true;
      continue;
    }
    const kind = heading(line);
    if (kind) {
      section = kind;
      entry = null;
      gap = false;
      continue;
    }
    const t = strip(line);
    if (!t || t === "-") continue;
    // "Skills: Excel, Sage" on one line. "Tools: Python" under a project stays with the project.
    const inline =
      section === "skills" ? null : t.match(/^(?:- )?([^:]{3,30}): *(.+)$/);
    if (
      inline &&
      heading(inline[1]) === "skills" &&
      (!entry || /skill/i.test(inline[1]))
    ) {
      section = "skills";
      entry = null;
      skill.push(inline[2]);
      continue;
    }
    if (section === "skills") skill.push(t);
    else if (section === "summary") summary.push(t.replace(/^- /, ""));
    else if (["experience", "projects", "education"].includes(section)) {
      const dates =
          t
            .match(DATES)?.[0]
            .replace(/^\(|\)$/g, "")
            .trim() || "",
        only =
          dates &&
          squeeze(t.replace(DATES, " ")).replace(/[()|, –-]/g, "") === "";
      if (t.startsWith("- ")) {
        if (!entry)
          entries.push(
            (entry = {
              kind: section,
              title: "",
              detail: "",
              dates: "",
              points: [],
            }),
          );
        entry.points.push(t.slice(2));
      } else if (entry && only) entry.dates = entry.dates || dates;
      else if (entry && section === "education" && GRADE.test(t))
        entry.detail = [entry.detail, t].filter(Boolean).join(" · ");
      else if (entry && t.length > 90 && !dates) entry.points.push(t);
      else if (
        entry &&
        !entry.points.length &&
        !(entry.dates && dates) &&
        !(gap && (entry.dates || section === "projects")) &&
        !(section === "education" && / \| /.test(t))
      ) {
        entry.detail = [entry.detail, tidy(t.replace(DATES, " "))]
          .filter(Boolean)
          .join(" · ");
        entry.dates = entry.dates || dates;
      } else {
        const title = name(t, section),
          rest = t
            .split(/ ?\| ?/)
            .slice(1)
            .join(", ");
        entry = {
          kind: section,
          title,
          detail: section === "projects" ? tidy(rest.replace(DATES, " ")) : "",
          dates,
          points: [],
        };
        entries.push(entry);
      }
    }
    gap = false;
  }
  return {
    entries: entries.filter((e) => e.title || e.points.length).slice(0, 40),
    skills: skills(skill),
    summary: summary.join(" ").slice(0, 900),
  };
}
const has = (d) => !!d && (d.entries?.length > 0 || d.skills?.length > 0);
// The CV as the AI gets it. The header with the name and contact details is never kept.
function asText(d) {
  if (!has(d)) return "";
  const block = (kind, label) => {
    const e = d.entries.filter((x) => x.kind === kind);
    return e.length
      ? label +
          ":\n" +
          e
            .map(
              (x) =>
                [x.title || "Untitled", x.detail, x.dates]
                  .filter(Boolean)
                  .join(" · ") + x.points.map((p) => "\n  - " + p).join(""),
            )
            .join("\n")
      : "";
  };
  return [
    d.summary && "Summary: " + d.summary,
    block("experience", "Experience"),
    block("projects", "Projects"),
    block("education", "Education"),
    d.skills.length && "Skills: " + d.skills.join(", "),
  ]
    .filter(Boolean)
    .join("\n")
    .slice(0, 12000);
}
const DULL = new Set(
  "communication leadership management project product research support customer engineering software data machine learning testing analysis design programming cloud".split(
    " ",
  ),
);
// The jobs and projects that fit this role best, each with its strongest line. Picked on this computer.
function picks(d, r, g, tokens) {
  if (!has(d)) return [];
  const wanted = new Set([
      ...(r.jobTerms || []),
      ...tokens(
        [
          r.title || "",
          ...(g?.prepare || []),
          ...(g?.stages || []).flat(),
        ].join(" "),
      ),
    ]),
    worth = (s) => s.reduce((n, t) => n + (DULL.has(t) ? 1 : 3), 0),
    shared = (s) =>
      tokens(s)
        .filter((t) => wanted.has(t))
        .sort();
  const work = d.entries.filter(
    (e) => e.kind !== "education" && e.points.length,
  );
  const best = work
    .map((e, i) => {
      const all = shared([e.title, e.detail, ...e.points].join(" ")),
        line = [...e.points].sort(
          (a, b) => worth(shared(b)) - worth(shared(a)),
        )[0];
      return {
        title: e.title || "Your experience",
        line,
        shared: all,
        score: worth(all),
        i,
      };
    })
    .filter((x) => x.score > 0)
    .sort((a, b) => b.score - a.score || a.i - b.i)
    .slice(0, 3);
  // Nothing in common on paper: the latest job is still worth talking about.
  if (!best.length && work[0])
    best.push({
      title: work[0].title || "Your experience",
      line: work[0].points[0],
      shared: [],
      score: 0,
      i: 0,
    });
  return best.map(({ title, line, shared }) => ({ title, line, shared }));
}
// Word files as HTML, so list items keep their bullets.
const fromHTML = (h) =>
  h
    .replace(/<\/p>\s*<\/t[dh]>/g, "  ")
    .replace(/<li>/g, "\n- ")
    .replace(/<br ?\/?>|<\/(?:p|h\d|li|tr|ul|ol)>/g, "\n")
    .replace(/<[^>]+>/g, "")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&nbsp;/g, " ")
    .replace(/&amp;/g, "&")
    .replace(/\n{2,}/g, "\n");
module.exports = { fromHTML, clean, digest, asText, picks, has };
