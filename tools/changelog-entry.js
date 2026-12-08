// Prints one version's section of CHANGELOG.md (without its heading), for the CurseForge file's changelog.
//   node tools/changelog-entry.js 0.1.1 > dist/Opportunist-0.1.1-changelog.md
// With no version: the newest released entry. Exits 1 if the version has no entry.
const fs = require("fs"), path = require("path");
const md = fs.readFileSync(path.join(__dirname, "..", "CHANGELOG.md"), "utf8").replace(/\r\n/g, "\n");
const want = process.argv[2];
const all = [...md.matchAll(/^## \[([^\]]+)\][^\n]*\n/gm)];
let heads = all.filter((m) => m[1] !== "Unreleased");
let i = want ? heads.findIndex((m) => m[1] === want) : 0;
// An alpha ships before its version's entry is written: it carries the Unreleased section.
if (i < 0 && (process.env.CF_RELEASE_TYPE || "").trim() === "alpha") { heads = all; i = all.findIndex((m) => m[1] === "Unreleased"); }
if (i < 0 || !heads[i]) { console.error(`changelog-entry: no "## [${want}]" entry in CHANGELOG.md`); process.exit(1); }
const start = heads[i].index + heads[i][0].length;
const end = heads[i + 1] ? heads[i + 1].index : md.length;
process.stdout.write(md.slice(start, end).trim() + "\n");
