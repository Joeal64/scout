import fs from "node:fs";
import { build } from "esbuild";
import pngToIco from "png-to-ico";
const dist = "dist/app";
fs.mkdirSync(dist, { recursive: true });
const packageInfo = JSON.parse(fs.readFileSync("package.json"));
const { name, version, productName, main, license } = packageInfo;
fs.writeFileSync(
  dist + "/package.json",
  JSON.stringify({ name, version, productName, license, main: "main.cjs" }),
);
for (const [a, b] of Object.entries({
  "../Extension": "ScoutExtension",
  "../LICENSE": "LICENSE",
  "../docs/assets/icon.png": "icon.png",
  "../Engine/packs.json": "packs.json",
  "../Engine/guides.json": "guides.json",
  "src/index.html": "index.html",
  "src/styles.css": "styles.css",
  "src/preload.cjs": "preload.cjs",
  "node_modules/pdfjs-dist/build/pdf.worker.min.mjs": "pdf.worker.mjs",
  "node_modules/pdfjs-dist/standard_fonts": "standard_fonts",
}))
  fs.cpSync(a, dist + "/" + b, { recursive: true });
fs.writeFileSync(
  dist + "/Scout.ico",
  await pngToIco("../docs/assets/icon.png"),
);
await build({
  entryPoints: ["src/main.cjs"],
  bundle: true,
  platform: "node",
  external: ["electron"],
  outfile: dist + "/main.cjs",
  target: "node24",
});
await build({
  entryPoints: ["src/app.jsx"],
  bundle: true,
  platform: "browser",
  format: "esm",
  minify: true,
  target: "chrome140",
  outfile: dist + "/app.js",
  define: { "process.env.NODE_ENV": '"production"' },
});
