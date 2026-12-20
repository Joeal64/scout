// Pay, office days, contract and holiday, read from the job post itself. Same rules as JobFacts.swift.
// Only what the post says: if it isn't written there, nothing is shown.
const MONEY =
  "(?:US\\$|CA\\$|C\\$|A\\$|S\\$|[£€$]|\\b(?:USD|GBP|EUR|CAD|AUD|SGD|CHF|PLN|SEK|DKK|NOK) ?)";
const AMOUNT =
  "\\d{1,3}(?:[,.' ]\\d{3})+(?:\\.\\d{2})?|\\d{2,3}(?:\\.\\d)? ?[kK]\\b|\\d{4,6}|\\d{1,3}(?:\\.\\d{1,2})?";
const CODE = "(?: ?(?:USD|GBP|EUR|CAD|AUD|SGD|CHF|PLN|SEK|DKK|NOK)\\b)?";
const RANGE = new RegExp(
  "(" +
    MONEY +
    ") ?(" +
    AMOUNT +
    ")" +
    CODE +
    "(?: ?(?:-|–|—|to|and) ?(?:" +
    MONEY +
    ")? ?(" +
    AMOUNT +
    ")(" +
    CODE +
    "))?",
  "g",
);
const number = (s) => {
  if (/k$/i.test(s)) return parseFloat(s) * 1000;
  const cents = s.match(/[.,]\d{2}$/) && !/[,.' ]\d{3}$/.test(s);
  return cents
    ? parseFloat(s.replace(/[,' ](?=\d{3})/g, "").replace(",", "."))
    : parseFloat(s.replace(/[,.' ](?=\d{3})/g, ""));
};
const tidy = (s) => s.replace(/\s+/g, " ").trim();

// Posts often list pay for several countries. Only money that fits this job's own place counts.
const UK =
    /\b(UK|United Kingdom|England|Scotland|Wales|Northern Ireland|London|Manchester|Leeds|Birmingham|Bristol|Edinburgh|Glasgow|Cardiff|Belfast|Cambridge|Oxford|Liverpool|Sheffield|Nottingham)\b/,
  EURO =
    /\b(Ireland|Dublin|Cork|Galway|Germany|Berlin|Munich|Hamburg|Cologne|Frankfurt|Stuttgart|France|Paris|Lyon|Spain|Madrid|Barcelona|Italy|Milan|Rome|Netherlands|Amsterdam|Rotterdam|Belgium|Brussels|Austria|Vienna|Portugal|Lisbon|Porto|Finland|Helsinki|Greece|Athens|Estonia|Tallinn)\b/,
  ABROAD =
    /,\s*[A-Z]{2}\b(?!.*\b(UK|Ireland)\b)|\b(United States|USA|US|Canada)\b/,
  OTHER =
    /\b(India|Bangalore|Bengaluru|Singapore|Japan|Tokyo|Australia|Sydney|Melbourne|Poland|Warsaw|Krakow|Sweden|Stockholm|Denmark|Copenhagen|Norway|Oslo|Switzerland|Zurich|Geneva|Israel|Tel Aviv|Brazil|São Paulo|Mexico|Hong Kong|China|Shanghai|Romania|Bucharest|Serbia|Belgrade|Hungary|Budapest|Turkey|Istanbul)\b/;
function fits(money, location) {
  const dollars = /\$|USD|CAD/.test(money);
  if (/\b(US|United States|USA|Canada)\b/.test(location)) return dollars;
  if (UK.test(location) && !/,\s*(ON|MA|NH|AL|CT|OH|KY)\b/.test(location))
    return /£|GBP/.test(money);
  if (EURO.test(location) && !/,\s*(CA|OH|GA|TX|TN|ON)\b/.test(location))
    return /€|EUR/.test(money);
  if (OTHER.test(location)) return !/^(US\$|[$£€]|USD|GBP|EUR) ?$/.test(money);
  return ABROAD.test(location) ? dollars : true;
}
// "GBP 68000" reads better as "£68,000".
const nice = (s) =>
  s
    .replace(
      /\b(GBP|EUR|USD) ?(?=\d)/g,
      (_, c) => ({ GBP: "£", EUR: "€", USD: "$" })[c],
    )
    .replace(/(?<![\d.,])(\d{2,3})(\d{3})(?![\d.,])/g, "$1,$2");
function pay(text, location = "") {
  const found = [];
  for (const m of text.matchAll(RANGE)) {
    const before = text
        .slice(Math.max(0, m.index - 110), m.index)
        .toLowerCase(),
      after = text
        .slice(m.index + m[0].length, m.index + m[0].length + 45)
        .toLowerCase(),
      low = number(m[2]),
      high = m[3] ? number(m[3]) : null;
    if (
      /^\s?(m|mn|bn|b|million|billion|trillion|\+? ?(customers|users|companies))\b/.test(
        after,
      )
    )
      continue;
    const hourly =
      /^[^.;]{0,14}\b(per hour|an hour|\/ ?(hr|hour|h)\b|hourly|p\/h|ph\b)/.test(
        after,
      ) ||
      (high !== null && high < 300 && /hourly|per hour/.test(before));
    const monthly =
      /^[^.;]{0,14}\b(per month|a month|\/ ?month|monthly|gross\/month)/.test(
        after,
      );
    const word =
      /\b(salary|salaries|compensation|pay|base|ote|on-target|annual|annually|per annum|p\.a|wage|earn|remuneration|package|range)\b/;
    if (
      /\b(bonus|referral|allowance|budget|stipend|raised|funding|revenue|valued|valuation|voucher|credit|insurance|assets|worth of|up to)\b[^.]{0,40}$/.test(
        before,
      ) &&
      high === null
    )
      continue;
    const top = high ?? low;
    const ok = hourly
      ? low >= 5 && top <= 400
      : monthly
        ? low >= 400 && top <= 40000
        : low >= 10000 && top <= 900000;
    if (!ok || (high !== null && (high < low || high > low * 4))) continue;
    if (
      high === null &&
      !word.test(before.slice(-70)) &&
      !word.test(after) &&
      !hourly
    )
      continue;
    if (!fits(m[1], location)) continue;
    const label =
      tidy(m[0])
        .replace(/ ?(–|—|-) ?/, " to ")
        .replace(/\.00\b/g, "") +
      (hourly ? " an hour" : monthly ? " a month" : "");
    if (!found.includes(nice(label))) found.push(nice(label));
  }
  // Several amounts usually mean several places or levels, so say so.
  return found.length > 1 ? found[0] + " (varies)" : found[0] || "";
}
const DAYS = { one: 1, two: 2, three: 3, four: 4, five: 5 };
function office(text) {
  const n =
      "(one|two|three|four|five|[1-5])(?: ?(?:-|–|/|to|or) ?(one|two|three|four|five|[1-5]))?",
    place =
      "(?:the |our |your |an? )?(?:[A-Z]?[a-z]+ )?(?:office|offices|on-?site|in-person|hub|in person)";
  for (const p of [
    n +
      "\\+? (?:days?|x)(?: ?/ ?week| per week| a week| each week| every week| weekly)?,? (?:\\w+ ){0,3}?(?:in|at|from|on) ?" +
      place,
    n +
      "\\+? (?:days?)(?: ?/ ?week| per week| a week| each week| weekly)? (?:on-?site|in-office|in-person|in person)",
    "(?:office|on-?site|in-person|in person)[^.;]{0,45}?\\b" +
      n +
      "\\+? (?:days?|times) (?:per|a|each|every) week",
    "(?:office|on-?site)[^.;]{0,25}?\\b" + n + "\\+? days\\b",
  ]) {
    const m = text.match(new RegExp("\\b" + p, "i"));
    if (!m) continue;
    const a = DAYS[m[1].toLowerCase()] || +m[1],
      b = m[2] && (DAYS[m[2].toLowerCase()] || +m[2]);
    return (
      (b && b > a ? a + " to " + b : a) +
      (a === 1 && !b ? " day" : " days") +
      " a week in the office"
    );
  }
  if (
    /\bhybrid (work|working|role|position|model|schedule|set-?up|environment|policy|approach)|\b(role|position|this is a|work model:|workplace type:) ?(is )?(a )?hybrid\b/i.test(
      text,
    )
  )
    return "Hybrid";
  if (
    /(?<!not |n't )\b(fully|100%|completely)[- ]remote (role|position|job|opportunity|team member)|\b(role|position|job) is (a )?(fully |100% |completely )?remote\b(?! ?-? ?(first|friendly))|\bwork from anywhere in\b/i.test(
      text,
    )
  )
    return "Remote";
  if (
    /\b(fully|100%) (on-?site|in[- ](office|person))\b|\bin[- ]person (role|position)\b|\b(role|position) is (based )?(on-?site|in[- ]person|in[- ]office)\b/i.test(
      text,
    )
  )
    return "In the office";
  return "";
}
function contract(text) {
  const m = text.match(
    /\b(\d{1,2})[- ]?(?:month|mth)s?[- ](?:fixed[- ]term|contract|ftc|internship|placement|temporary)/i,
  );
  if (m)
    return (
      m[1] +
      "-month " +
      (/intern/i.test(m[0])
        ? "internship"
        : /placement/i.test(m[0])
          ? "placement"
          : "contract")
    );
  if (
    /\b(fixed[- ]term (contract|position|role|appointment)|\bFTC\b)/.test(text)
  )
    return "Fixed-term contract";
  if (/\bmaternity (cover|leave cover)/i.test(text)) return "Maternity cover";
  if (
    /\b(part[- ]time) (role|position|contract|job|basis|hours)|employment type:? ?part[- ]time/i.test(
      text,
    )
  )
    return "Part-time";
  return "";
}
function holiday(text) {
  const m = text.match(
    /\b(\d{2})(?:\.\d)? ?\+? (?:working |paid |vacation |annual leave |business )?days?['’]?(?: of)?,? ?(?:paid |annual )?(?:holidays?|annual leave|vacation|leave|pto|paid time off)\b/i,
  );
  if (m && +m[1] >= 10 && +m[1] <= 45) return m[1] + " days' holiday";
  return /\bunlimited (pto|paid time off|holiday|vacation|annual leave)\b/i.test(
    text,
  )
    ? "Unlimited holiday"
    : "";
}
function facts(text = "", location = "") {
  const t = tidy(text);
  return Object.fromEntries(
    Object.entries({
      pay: pay(t, location),
      office: office(t),
      contract: contract(t),
      holiday: holiday(t),
    }).filter(([, v]) => v),
  );
}
// From the posting page itself, for roles that were saved without their text.
function page(html, location = "") {
  let text = "",
    pay = "",
    remote = false;
  for (const m of html.matchAll(
    /<script[^>]*application\/ld\+json[^>]*>([\s\S]*?)<\/script>/gi,
  )) {
    let d;
    try {
      d = JSON.parse(m[1]);
    } catch {
      continue;
    }
    const job = [
      d,
      ...(Array.isArray(d) ? d : []),
      ...(d["@graph"] || []),
    ].find((x) => x?.["@type"] === "JobPosting");
    if (!job) continue;
    text = strip(String(job.description || ""));
    remote = job.jobLocationType === "TELECOMMUTE";
    const b = job.baseSalary,
      v = b?.value,
      low = +(v?.minValue ?? v?.value ?? v),
      high = +(v?.maxValue ?? low);
    if (low > 0 && b.currency) {
      const unit = { HOUR: " an hour", MONTH: " a month" }[v?.unitText] || "",
        n = (x) => b.currency + " " + Math.round(x).toLocaleString("en-US");
      pay = nice(n(low) + (high > low ? " to " + n(high) : "")) + unit;
    }
  }
  const f = facts(text || strip(html), location);
  if (!f.pay && pay) f.pay = pay;
  if (!f.office && remote) f.office = "Remote";
  return f;
}
function strip(html) {
  const names = {
    lt: "<",
    gt: ">",
    quot: '"',
    nbsp: " ",
    pound: "£",
    euro: "€",
    ndash: "–",
    mdash: "—",
    rsquo: "’",
    amp: "&",
  };
  const decode = (x) =>
    x
      .replace(
        /&(lt|gt|quot|nbsp|pound|euro|ndash|mdash|rsquo|amp);/g,
        (_, k) => names[k],
      )
      .replace(/&#(\d+);/g, (_, n) =>
        String.fromCodePoint(Math.min(+n, 0x10ffff)),
      );
  return decode(decode(html))
    .replace(/<(script|style|nav|footer)\b[\s\S]*?<\/\1>/gi, " ")
    .replace(/<[^>]+>/g, " ")
    .replace(/\s+/g, " ");
}
// These don't let apps read them, so their pages are left alone.
const closed = (u) =>
  /\b(linkedin|indeed|glassdoor|irishjobs|jobs)\.(com|ie|co\.uk)\b/i.test(u);
module.exports = { facts, page, closed, strip };
