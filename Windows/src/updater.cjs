// In-app updates for Windows. Checks the latest GitHub release once a day or when asked,
// downloads this PC's installer, checks it against the published SHA-256, then runs it
// silently. The installer waits for Scout to close and opens the new version.
const fs = require("node:fs"),
  path = require("node:path"),
  crypto = require("node:crypto"),
  { spawn } = require("node:child_process");
const api =
  process.env.SCOUT_UPDATE_API ||
  "https://api.github.com/repos/Joeal64/scout/releases/latest";
function newer(a, b) {
  const x = String(a).split(".").map(Number),
    y = String(b).split(".").map(Number);
  for (let i = 0; i < Math.max(x.length, y.length); i++)
    if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) > (y[i] || 0);
  return false;
}
async function check(current, arch, get = fetch) {
  const r = await get(api, {
    headers: { "User-Agent": "Scout/" + current },
    signal: AbortSignal.timeout(20000),
  });
  if (!r.ok) throw Error("Couldn't reach the update server. Try again later.");
  const d = await r.json(),
    version = String(d.tag_name || "").replace(/^v/, ""),
    base = "Scout-" + version + "-windows-" + arch,
    asset = (n) => (d.assets || []).find((a) => a.name === n);
  const setup = asset(base + "-Setup.exe"),
    sums = asset(base + "-SHA256SUMS.txt");
  if (!version || !newer(version, current) || !setup || !sums) return null;
  return {
    version,
    notes: String(d.body || "").slice(0, 4000),
    name: setup.name,
    setup: setup.browser_download_url,
    sums: sums.browser_download_url,
  };
}
function expected(sums, name) {
  for (const line of String(sums).split(/\r?\n/)) {
    const [hash, file] = line.trim().split(/\s+/);
    if (
      file &&
      file.replace(/^\*/, "") === name &&
      /^[a-f0-9]{64}$/i.test(hash)
    )
      return hash.toLowerCase();
  }
  return null;
}
async function download(u, dir, get = fetch) {
  if (!u) throw Error("No update is ready.");
  const body = async (url) => {
    if (!/^https:\/\//.test(url) && !process.env.SCOUT_UPDATE_API)
      throw Error("The download link isn't secure.");
    const r = await get(url, { signal: AbortSignal.timeout(900000) });
    if (!r.ok) throw Error("The download failed. Try again later.");
    return Buffer.from(await r.arrayBuffer());
  };
  const [exe, sums] = await Promise.all([body(u.setup), body(u.sums)]);
  const want = expected(sums.toString("utf8"), u.name),
    got = crypto.createHash("sha256").update(exe).digest("hex");
  if (!want || want !== got)
    throw Error(
      "The download didn't match its checksum, so Scout didn't install it.",
    );
  const folder = path.join(dir, crypto.randomUUID());
  fs.mkdirSync(folder, { recursive: true });
  const file = path.join(folder, path.basename(u.name));
  fs.writeFileSync(file, exe);
  return file;
}
function launch(file) {
  spawn(file, ["/S", "/RELAUNCH"], { detached: true, stdio: "ignore" }).unref();
}
module.exports = { newer, check, expected, download, launch };
