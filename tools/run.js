// Opportunist's offline checks (no Lua interpreter needed: fengari runs Lua 5.3 in node, close enough for logic).
//   node tools/run.js           everything: block/bracket balance, specs, smoke scenarios. Ends with GREEN or RED.
//   node tools/run.js check     block/bracket balance of every Lua file, and every .lua listed in the .toc
//   node tools/run.js specs     Opportunist/Tests/**/*_spec.lua, busted style, against Opportunist/Core
//   node tools/run.js smoke     loads the addon in a Lua VM with stubbed WoW API and drives it (tools/smoke.lua)
// VERBOSE=1 prints every smoke line. Setup once: (cd tools && npm install)
const fs = require("fs"), path = require("path"), { execFileSync } = require("child_process");
let fengari;
try { fengari = require("fengari"); } catch (e) { console.log("fengari missing: run (cd tools && npm install)"); process.exit(2); }
const { lua, lauxlib, lualib, to_luastring } = fengari;

const ROOT = path.join(__dirname, "..");
const ADDON = path.join(ROOT, "Opportunist");
const what = process.argv[2] || "all";

function walk(dir, test) {
  const out = [];
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) { if (e.name !== "node_modules") out.push(...walk(p, test)); } else if (test(p)) out.push(p);
  }
  return out.sort();
}
const tocFiles = () => fs.readFileSync(path.join(ADDON, "Opportunist.toc"), "utf8").split(/\r?\n/)
  .map((l) => l.trim()).filter((l) => l && !l.startsWith("#"));

function vm() {
  const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
  const run = (src, name, ...args) => {
    if (lauxlib.luaL_loadbuffer(L, to_luastring(src), null, to_luastring("@" + name)) !== 0) {
      const e = lua.lua_tojsstring(L, -1); lua.lua_pop(L, 1); return e;
    }
    for (const a of args) lua.lua_pushstring(L, to_luastring(a));
    if (lua.lua_pcall(L, args.length, 0, 0) !== 0) { const e = lua.lua_tojsstring(L, -1); lua.lua_pop(L, 1); return e; }
    return null;
  };
  const getString = (expr) => {
    run("__OUT = tostring(" + expr + ")", "get");
    lua.lua_getglobal(L, to_luastring("__OUT")); const s = lua.lua_tojsstring(L, -1); lua.lua_pop(L, 1); return s;
  };
  return { run, getString };
}

function check() {
  let ok = true;
  for (const f of walk(ROOT, (p) => p.endsWith(".lua"))) {
    try { execFileSync(process.execPath, [path.join(__dirname, "check.js"), f], { stdio: "pipe" }); }
    catch (e) { ok = false; console.log("FAIL  " + path.relative(ROOT, f) + "\n" + e.stderr + e.stdout); }
  }
  const listed = tocFiles().map((f) => f.replace(/\\/g, "/"));
  for (const f of listed) if (!fs.existsSync(path.join(ADDON, f))) { ok = false; console.log("FAIL  .toc lists a missing file: " + f); }
  const shipped = walk(ADDON, (p) => /\.(lua|xml)$/.test(p) && !p.includes(path.sep + "Tests" + path.sep) && !p.endsWith("Bindings.xml"))
    .map((p) => path.relative(ADDON, p).split(path.sep).join("/"));
  for (const f of shipped) if (!listed.includes(f)) { ok = false; console.log("FAIL  not in the .toc (never loads): " + f); }
  if (!/^## Version: @project-version@$/m.test(fs.readFileSync(path.join(ADDON, "Opportunist.toc"), "utf8"))) {
    ok = false; console.log("FAIL  .toc must say ## Version: @project-version@");
  }
  // A bare | in chat text is a WoW escape: a literal bar must be written ||.
  for (const f of walk(ADDON, (p) => p.endsWith(".lua") && !p.includes("Tests"))) {
    fs.readFileSync(f, "utf8").split(/\r?\n/).forEach((line, i) => {
      if (!/(Print|Log|AddLine|AddMessage|AddCommand)\(/.test(line) || /pipes:ok/.test(line)) return;
      for (const str of line.match(/"(?:[^"\\]|\\.)*"/g) || []) {
        const bare = str.replace(/\|\|/g, "").replace(/\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\|H[^|]*\|h|\|h|\|n/g, "");
        if (bare.includes("|")) { ok = false; console.log("FAIL  bare | in chat text: " + path.relative(ROOT, f) + ":" + (i + 1)); }
      }
    });
  }
  console.log(ok ? "check: all Lua files balance, .toc complete" : "check: FAILED");
  return ok;
}

function specs() {
  const modules = walk(path.join(ADDON, "Core"), (p) => p.endsWith(".lua"))
    .map((p) => [path.relative(ADDON, p).replace(/\.lua$/, "").split(path.sep).join("."), fs.readFileSync(p, "utf8")]);
  const files = walk(path.join(ADDON, "Tests"), (p) => p.endsWith("_spec.lua"));
  let passed = 0, failed = 0;
  for (const f of files) {
    const v = vm();
    v.run(fs.readFileSync(path.join(__dirname, "busted.lua"), "utf8"), "busted");
    v.run("MODULES = {}", "modules");
    for (const [name, src] of modules) v.run("MODULES[...] = select(2, ...)", "modules", name, src);
    const err = v.run(fs.readFileSync(f, "utf8"), path.relative(ROOT, f));
    v.run("__LINES = table.concat(RESULTS.lines, '\\n')", "out");
    const out = v.getString("__LINES");
    const lines = out ? out.split("\n") : [];
    for (const l of (process.env.VERBOSE ? lines : lines.filter((l) => !l.startsWith("pass")))) console.log(l);
    passed += Number(v.getString("RESULTS.passed")); failed += Number(v.getString("RESULTS.failed"));
    if (err) { failed++; console.log("FAIL  " + path.relative(ROOT, f) + " didn't load: " + err); }
  }
  console.log(`specs: ${passed} passed, ${failed} failed`);
  return failed === 0 && (passed > 0 || files.length === 0);
}

function smoke() {
  const scenarios = (fs.readFileSync(path.join(__dirname, "smoke.lua"), "utf8").match(/^-- scenarios: (.+)$/m) || [, "basic"])[1].split(/\s+/);
  let ok = true;
  for (const sc of scenarios) {
    const v = vm(); const lines = [];
    const add = (e, what) => { if (e) lines.push("ERROR " + what + ": " + e); };
    add(v.run("SCENARIO = ...", "scenario", sc), "scenario");
    add(v.run(fs.readFileSync(path.join(__dirname, "wowstub.lua"), "utf8"), "wowstub"), "wowstub");
    for (const f of tocFiles()) {
      add(v.run("LOADFILE(...)", "load", fs.readFileSync(path.join(ADDON, ...f.split("\\")), "utf8"), "Opportunist/" + f.replace(/\\/g, "/")), f);
    }
    add(v.run(fs.readFileSync(path.join(__dirname, "smoke.lua"), "utf8"), "smoke"), "smoke");
    v.run("__LOG = table.concat(LOG, '\\n')", "out");
    const log = v.getString("__LOG");
    const all = (log ? log.split("\n") : []).concat(lines);
    const bad = all.filter((l) => /^(ERROR|FAIL|UNDEFINED)/.test(l));
    console.log(`--- smoke: ${sc}` + (bad.length ? ` (${bad.length} problems)` : ` (ok, ${all.filter((l) => l.startsWith("ok")).length} checks)`));
    for (const l of (process.env.VERBOSE ? all : bad)) console.log("  " + l);
    if (bad.length) ok = false;
  }
  console.log(ok ? "smoke: all scenarios ok" : "smoke: FAILED");
  return ok;
}

const steps = { check, specs, smoke };
const order = what === "all" ? ["check", "specs", "smoke"] : [what];
let green = true;
for (const s of order) {
  if (!steps[s]) { console.log("unknown step " + s); process.exit(2); }
  console.log(`== ${s}`);
  if (!steps[s]()) green = false;
}
if (what === "all") console.log(green ? "\nGREEN" : "\nRED");
process.exit(green ? 0 : 1);
