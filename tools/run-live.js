#!/usr/bin/env node
// Opt-in live test of the presenter against the REAL ORYKSA server, OFF the Roku (brs-node, a community
// dev tool: NOT a Roku). It spends interactions of a TEST account, so it runs only with:
//   ORYKSA_LIVE=1 ORYKSA_TV_TOKEN_FILE=<file with the TEST public chat token> node tools/run-live.js [--config-only]
// The token never goes on a command line or in a log: it is copied to a new temporary folder that the
// interpreter mounts as ext1:, and the folder is deleted at the end. --config-only opens the public
// session and reads the configuration (nothing charged).
"use strict";

const { spawnSync } = require("child_process");
const fs = require("fs");
const os = require("os");
const path = require("path");

const root = path.resolve(__dirname, "..");
if (process.env.ORYKSA_LIVE !== "1" || !process.env.ORYKSA_TV_TOKEN_FILE) {
  console.log("Skipped: the live test needs ORYKSA_LIVE=1 and ORYKSA_TV_TOKEN_FILE (a TEST account).");
  process.exit(0);
}
const token = fs.readFileSync(process.env.ORYKSA_TV_TOKEN_FILE, "utf8").trim();
if (!token) {
  console.error("ORYKSA_TV_TOKEN_FILE is empty.");
  process.exit(2);
}
const vol = fs.mkdtempSync(path.join(os.tmpdir(), "oryksa-roku-live-"));
let code = 1;
try {
  fs.writeFileSync(path.join(vol, "token.txt"), token, { mode: 0o600 });
  fs.writeFileSync(path.join(vol, "mode.txt"), process.argv.includes("--config-only") ? "config" : "say");
  const cli = require.resolve("brs-node/bin/brs.cli.js", { paths: [root] });
  const files = [
    "tests/live/live_presenter.brs",
    "lib/components/oryksa/OryksaTvLogic.brs",
    "lib/components/oryksa/OryksaTvHttp.brs",
    "lib/components/oryksa/OryksaTvFake.brs",
    "lib/components/OryksaPresenterTask.brs",
  ];
  // live-xhr-fix.js: brs-node 2.6.2 sends a body file as a serialized Buffer; a Roku sends its bytes (see the file).
  const fix = path.join(__dirname, "live-xhr-fix.js");
  const r = spawnSync(process.execPath, ["-r", fix, cli, "--no-sg", "--ext-vol", vol, ...files], { cwd: root, encoding: "utf8", maxBuffer: 64 * 1024 * 1024 });
  const out = `${r.stdout || ""}${r.stderr || ""}`.split(/\r?\n/)
    .filter((l) => !/wmic|Network Gateway|operable program|^\s*$|internal or external command/i.test(l));
  for (const l of out) console.log(l.split(token).join("<token>"));
  const crashed = out.some((l) => /BRIGHTSCRIPT: ERROR|Runtime Error|Syntax Error|EXIT_BRIGHTSCRIPT_CRASH/.test(l));
  code = !crashed && out.some((l) => l.startsWith("ORYKSA_LIVE END")) ? 0 : 1;
} finally {
  fs.rmSync(vol, { recursive: true, force: true });
  console.log("temporary token folder deleted: " + !fs.existsSync(vol));
}
process.exit(code);
