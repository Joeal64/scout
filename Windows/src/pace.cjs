// How long a scan has left, learned from the last few scans. Same rules as Pace.swift on Mac.
const middle = (v) => {
  const s = [...v].sort((a, b) => a - b),
    h = s.length >> 1;
  return s.length % 2 ? s[h] : (s[h - 1] + s[h]) / 2;
};
const before = (r, mark) => r.points.findLast((p) => p[0] <= mark)?.[1] ?? 0;
// `mark` is how far the scan has got, `inMark` how many seconds it has been there.
function estimate(runs, mark, inMark, elapsed, shown = 0) {
  if (!runs?.length) return null;
  const spans = runs.map((r) => {
    const start = before(r, mark),
      next = r.points.find((p) => p[0] > mark)?.[1] ?? r.total;
    return {
      left: Math.max(0, r.total - start - Math.min(inMark, next - start)),
      span: next - start,
    };
  });
  const left = middle(spans.map((s) => s.left)),
    part =
      elapsed + left > 0 ? Math.floor((100 * elapsed) / (elapsed + left)) : 0;
  return {
    left,
    percent: Math.min(99, Math.max(shown, part)),
    late: inMark > middle(spans.map((s) => s.span)) + 60,
  };
}
// When a past scan got this far.
const usual = (runs, mark) =>
  runs?.length
    ? runs.map((r) => before(r, mark)).sort((a, b) => a - b)[runs.length >> 1]
    : 0;
function words(e) {
  const m = Math.round(e.left / 60),
    r = Math.round(e.left / 300) * 5;
  let s =
    e.left < 45
      ? "less than a minute left"
      : m < 60
        ? "about " + Math.max(1, m) + " min left"
        : "about " +
          Math.floor(r / 60) +
          " hr" +
          (r % 60 ? " " + (r % 60) + " min" : "") +
          " left";
  if (e.late) s = "Taking longer than usual" + (e.left < 45 ? "" : " · " + s);
  return s[0].toUpperCase() + s.slice(1);
}
// Watches one scan, works out the time left, and returns its timings at the end.
function watch(runs, clock = () => Date.now() / 1000) {
  let points = null,
    elapsed = 0,
    last = clock(),
    mark = 0,
    since = 0,
    shown = 0,
    whole = true;
  return {
    observe(m, paused, stopping) {
      const now = clock();
      if (!points) {
        mark = m;
        whole = m < 5;
        elapsed = whole ? 0 : usual(runs, m);
        points = [[m, elapsed]];
        last = now;
      }
      const step = Math.min(60, Math.max(0, now - last));
      last = now;
      if (!paused) {
        elapsed += step;
        since += step;
      }
      if (stopping) whole = false;
      if (m > mark) {
        mark = m;
        since = 0;
        points.push([m, elapsed]);
      }
      const e = estimate(runs, mark, since, elapsed, shown);
      shown = e?.percent ?? 0;
      return e;
    },
    finish: () =>
      points && whole && elapsed > 5 ? { points, total: elapsed } : null,
  };
}
module.exports = { estimate, usual, words, watch };
