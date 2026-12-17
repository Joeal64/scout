function events(t, scan, date) {
  if (!t.enabled) return [];
  const first = scan ? "first_scan" : "first_save",
    out = [];
  if (!t[first]) {
    t[first] = true;
    out.push(first);
  }
  if (scan && t.day !== date) {
    t.day = date;
    out.push("scan_day");
  }
  return out;
}
module.exports = { events };
