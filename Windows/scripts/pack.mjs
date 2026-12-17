import "./build.mjs";
import fs from "node:fs";
import { resolve } from "node:path";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { downloadArtifact } from "@electron/get";
import * as ResEdit from "resedit";
import * as PE from "pe-library";
import { unzipSync, zipSync } from "fflate";
const pkg = JSON.parse(fs.readFileSync("package.json"));
const arch = process.argv[2] || "x64";
if (!["x64", "arm64"].includes(arch)) throw Error("Choose x64 or arm64");
const dir = "dist/win-" + arch,
  base = `Scout-${pkg.version}-windows-${arch}`;
const path = await downloadArtifact({
  version: pkg.devDependencies.electron,
  artifactName: "electron",
  platform: "win32",
  arch,
});
const files = unzipSync(fs.readFileSync(path));
fs.rmSync(dir, { recursive: true, force: true });
for (const [key, data] of Object.entries(files)) {
  if (
    key.endsWith("/") ||
    key === "resources/default_app.asar" ||
    key === "electron.exe"
  )
    continue;
  if (
    !resolve(dir, key).startsWith(
      resolve(dir) + (process.platform === "win32" ? "\\" : "/"),
    )
  )
    throw Error("Invalid archive");
  fs.mkdirSync(resolve(dir, key, ".."), { recursive: true });
  fs.writeFileSync(dir + "/" + key, data);
}
const exe = PE.NtExecutable.from(files["electron.exe"], { ignoreCert: true }),
  res = PE.NtExecutableResource.from(exe);
const icon = ResEdit.Data.IconFile.from(fs.readFileSync("dist/app/Scout.ico"));
for (const group of ResEdit.Resource.IconGroupEntry.fromEntries(res.entries))
  ResEdit.Resource.IconGroupEntry.replaceIconsForResource(
    res.entries,
    group.id,
    group.lang,
    icon.icons.map((i) => i.data),
  );
for (const vi of ResEdit.Resource.VersionInfo.fromEntries(res.entries)) {
  const [a, b, c] = pkg.version.split(".").map(Number);
  vi.setFileVersion(a, b, c, 0, 1033);
  vi.setProductVersion(a, b, c, 0, 1033);
  for (const lang of vi.getAllLanguagesForStringValues())
    vi.setStringValues(lang, {
      FileDescription: "Scout",
      ProductName: "Scout",
      OriginalFilename: "Scout.exe",
      InternalName: "Scout",
      CompanyName: "Scout",
      LegalCopyright: "Scout contributors, MIT licence",
    });
  vi.outputToResourceEntries(res.entries);
}
res.outputResource(exe);
fs.writeFileSync(dir + "/Scout.exe", Buffer.from(exe.generate()));
fs.cpSync("dist/app", dir + "/resources/app", { recursive: true });
const archive = {};
for (const key of fs.readdirSync(dir, { recursive: true })) {
  if (fs.statSync(dir + "/" + key).isFile())
    archive["Scout/" + key.replaceAll("\\", "/")] = fs.readFileSync(
      dir + "/" + key,
    );
}
fs.writeFileSync("dist/" + base + ".zip", zipSync(archive, { level: 4 }));
const opt = process.platform === "win32" ? "/" : "-";
execFileSync(
  process.env.MAKENSIS || "makensis",
  [
    opt + "V2",
    opt + "DARCH=" + arch,
    opt + "DVERSION=" + pkg.version,
    opt + "DOUT=" + base + "-Setup.exe",
    "scripts/installer.nsi",
  ],
  { stdio: "inherit" },
);
const sums = [base + ".zip", base + "-Setup.exe"]
  .map(
    (f) =>
      createHash("sha256")
        .update(fs.readFileSync("dist/" + f))
        .digest("hex") +
      "  " +
      f +
      "\n",
  )
  .join("");
fs.writeFileSync("dist/" + base + "-SHA256SUMS.txt", sums);
console.log(sums);
