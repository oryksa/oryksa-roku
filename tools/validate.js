#!/usr/bin/env node
// Validates every .brs and .xml of the library and of the demo channel with the BrighterScript
// compiler (bsc, a community dev tool: it checks the syntax, the component XML, the script
// paths, and calls to functions that do not exist). It does not run the code.
"use strict";

const { spawnSync } = require("child_process");
const path = require("path");
const { root, libFiles, demoFiles, stage } = require("./stage");

const bsc = require.resolve("brighterscript/dist/cli.js", { paths: [root] });
let failed = false;
for (const [name, files] of [["stage-lib", libFiles()], ["stage-demo", demoFiles(null)]]) {
  const dir = stage(name, files);
  const n = Object.keys(files).filter((f) => /\.(brs|xml)$/.test(f)).length;
  console.log(`\n== bsc: ${name} (${n} .brs/.xml files) ==`);
  const r = spawnSync(process.execPath, [bsc, "--cwd", dir, "--root-dir", dir, "--create-package", "false", "--copy-to-staging", "false", "--diagnostic-level", "hint"], { cwd: dir, encoding: "utf8" });
  const out = `${r.stdout || ""}${r.stderr || ""}`.trim();
  console.log(out || "(no output)");
  if (r.status !== 0 || /error/i.test(out.replace(/0 errors?/gi, ""))) failed = true;
}
console.log(failed ? "\nVALIDATION FAILED" : "\nVALIDATION OK: bsc found no error.");
process.exit(failed ? 1 : 0);
