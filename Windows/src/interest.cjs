// Only accept a complete source label. A click is never an application.
const enabled = (s) => s.linkedin && s.linkedin_counts;
function parse(label) {
  if (typeof label !== "string" || label.length > 100) return null;
  label = label.trim().replace(/\s+/g, " ");
  const hit =
    /^(over )?(\d{1,3}(?:,\d{3})+|\d{1,7})(\+)? (applicants?|(?:(?:people|person) )?clicked apply)$/i.exec(
      label,
    );
  if (!hit || (hit[1] && hit[3])) return null;
  const n = Number(hit[2].replaceAll(",", ""));
  const clicks = /clicked/i.test(hit[4]),
    bound = !!(hit[1] || hit[3]);
  const range =
    clicks || (bound && n <= 75)
      ? ""
      : n <= 25
        ? "Low"
        : n <= 75
          ? "Moderate"
          : "High";
  return { label, n, clicks, bound, range };
}
function observation(card) {
  const labels = Array.from(
    card.matchAll(/<(?:span|div|strong|p)\b[^>]*>\s*([^<>]{1,100})\s*<\//gi),
    (m) => parse(m[1].replace(/&nbsp;|&#160;/g, " ")),
  ).filter(Boolean);
  return labels.length === 1
    ? { label: labels[0].label, at: Date.now() }
    : undefined;
}
const source = (url) =>
  /^https:\/\/(?:[a-z]+\.)?linkedin\.com\/jobs\/view\/[^/?#]+/i.test(url);
function read(r, t, s) {
  if (!enabled(s) || !source(r.linkedinUrl)) return;
  const own = t.interest?.[r.linkedinUrl];
  const item =
    own && (!r.interest || own.at >= r.interest.at) ? own : r.interest;
  const p = parse(item?.label);
  if (!p || !Number.isFinite(item.at)) return;
  const age = Date.now() - item.at;
  return {
    ...p,
    at: item.at,
    manual: item === own,
    exact: !p.clicks && !p.bound && age >= 0 && age < 86400000,
  };
}
function order(roles, t, s) {
  if (!enabled(s) || !s.linkedin_sort) return roles;
  const score = (r) => {
    const p = read(r, t, s);
    return p?.exact ? p.n : Infinity;
  };
  return [...roles].sort((a, b) => score(a) - score(b));
}
function attach(roles, posts) {
  for (const r of roles) {
    const candidates = posts.filter(
      (p) =>
        p.url === r.url ||
        (r.company &&
          r.location &&
          ["company", "title", "location"].every(
            (k) => p[k]?.trim().toLowerCase() === r[k].trim().toLowerCase(),
          )),
    );
    const p =
      candidates.find((p) => p.url === r.url) ||
      (new Set(candidates.map((x) => x.url)).size === 1 ? candidates[0] : null);
    if (p) {
      r.linkedinUrl = p.url;
      r.interest = p.interest;
    }
  }
}
module.exports = { enabled, parse, observation, source, read, order, attach };
