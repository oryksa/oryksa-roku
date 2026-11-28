#!/usr/bin/env node
// Runs the off-device tests of the pure logic with a community BrightScript interpreter
// (brs-node, a dev tool only: it is not a Roku and nothing here runs on one).
// Exit code 1 when a check fails or the summary line is missing.
"use strict";

const { spawnSync } = require("child_process");
const path = require("path");

const root = path.resolve(__dirname, "..");
const cli = require.resolve("brs-node/bin/brs.cli.js", { paths: [root] });
const files = [
  "tests/harness.brs",
  "tests/test_logic.brs",
  "tests/test_config.brs",
  "tests/test_presenter.brs",
  "tests/test_phone.brs",
  "tests/test_fake.brs",
  "tests/test_demo.brs",
  "lib/components/oryksa/OryksaTvLogic.brs",
  "lib/components/oryksa/OryksaTvFake.brs",
  "demo/components/DemoStrings.brs",
];

const r = spawnSync(process.execPath, [cli, "--no-sg", ...files], { cwd: root, encoding: "utf8", maxBuffer: 64 * 1024 * 1024 });
const out = `${r.stdout || ""}${r.stderr || ""}`
  .split(/\r?\n/)
  // Noise of the interpreter about the network of this PC, not about the tests.
  .filter((l) => !/wmic|Network Gateway|operable program|^\s*$|internal or external command/i.test(l));

// A failed check, or an error of the interpreter (a crash of the BrightScript code).
const isFailure = (l) => /^\s*FAILED:/.test(l) || /BRIGHTSCRIPT: ERROR|Runtime Error|Syntax Error|STOP|EXIT_BRIGHTSCRIPT_CRASH/.test(l);
const failed = out.filter(isFailure);
const verbose = process.argv.includes("--verbose");
for (const l of out) {
  if (verbose || isFailure(l) || /ORYKSA_TESTS|Finished/.test(l)) console.log(l);
}
const summary = out.find((l) => l.startsWith("ORYKSA_TESTS "));
if (!summary) {
  console.error("No summary line: the tests did not finish (see the output above, or run with --verbose).");
  process.exit(1);
}
const m = /tests=(\d+) checks_passed=(\d+) checks_failed=(\d+)/.exec(summary);
const tests = Number(m[1]);
const passed = Number(m[2]);
const fails = Number(m[3]);
console.log(`\n${tests} tests, ${passed} checks passed, ${fails} checks failed.`);
if (fails > 0 || failed.length > 0) process.exit(1);
