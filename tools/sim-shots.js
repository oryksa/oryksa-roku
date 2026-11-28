#!/usr/bin/env node
// Runs the SIMULATED demo zip in brs-node, a COMMUNITY BrightScript/SceneGraph simulator (a dev
// tool: it is NOT a Roku, and nothing it shows proves a real Roku), drives it with ECP key
// presses on 127.0.0.1:8060 like a remote, and saves a PNG of the screen after each step into
// build/sim/. The simulator's text log (the demo's ORYKSA_TV_DEMO lines) goes to build/sim/log.txt.
//
//   npm run package && node tools/sim-shots.js
"use strict";

const fs = require("fs");
const http = require("http");
const path = require("path");

const root = path.resolve(__dirname, "..");
const outDir = path.join(root, "build", "sim");
fs.mkdirSync(outDir, { recursive: true });
for (const f of fs.readdirSync(outDir)) fs.rmSync(path.join(outDir, f), { force: true });
const zip = path.join(root, "dist", `oryksa-tv-roku-demo-${require(path.join(root, "package.json")).version}.zip`);
if (!fs.existsSync(zip)) {
  console.error("Run npm run package first.");
  process.exit(1);
}
const shot = path.join(outDir, "frame.png");

// The simulator saves a PNG on Ctrl+S only when stdin is a terminal: pretend it is one.
process.stdin.isTTY = true;
process.stdin.setRawMode = () => process.stdin;

function key(name) {
  return new Promise((resolve) => {
    const req = http.request({ host: "127.0.0.1", port: 8060, method: "POST", path: `/keypress/${name}` }, (res) => {
      res.resume();
      res.on("end", resolve);
    });
    req.on("error", resolve);
    req.end();
  });
}

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

async function snap(name) {
  process.stdin.emit("keypress", "\u0013", { ctrl: true, name: "s", sequence: "\u0013" });
  await wait(700);
  if (fs.existsSync(shot)) {
    fs.renameSync(shot, path.join(outDir, `${name}.png`));
    console.log(`saved build/sim/${name}.png`);
  } else {
    console.log(`no frame for ${name}`);
  }
}

async function press(name, ms = 500) {
  await key(name);
  await wait(ms);
}

async function script() {
  await wait(7000);
  await snap("01-home");
  await press("Select", 1200); // Hear the host
  await snap("02-presenter-subtitles");
  await press("Select", 1200); // OK stops her; the focus goes back to the button
  await snap("03-ok-stopped-her");
  await press("Right");
  await press("Right");
  await press("Select", 2500); // Talk on your phone
  await snap("04-pairing-qr");
  await press("Info", 2500); // * : the simulated phone connects
  await press("Info", 3000); // * : the simulated phone says a sentence
  await snap("05-pairing-phone-said");
  await press("Back", 1000);
  await snap("06-home-phone-text");
  await press("Left");
  await press("Select", 2500); // Open the assistant
  await snap("07-assistant");
  await press("Select", 2500); // the first suggested question; the presenter reads the reply
  await snap("08-assistant-reply");
  await press("Select", 1200); // OK stops her reading
  await snap("09-assistant-ok-stopped-her");
  await press("Right");
  await press("Right");
  await press("Right");
  await press("Select", 2500); // Type a message: the Roku keyboard
  await snap("10-keyboard");
  await press("Back", 1200); // closes the keyboard, nothing sent
  await press("Back", 1200); // closes the panel
  await snap("11-panel-closed");
  await press("Right");
  await press("Right");
  await press("Select", 1500); // Change the language (en-GB)
  await press("Select", 2500); // Change the language (pt-BR)
  await snap("12-pt-BR");
  await press("Right");
  await press("Select", 1500); // Subtitles only
  await snap("13-subtitles-only-pt-BR");
  await wait(6000);
  process.exit(0);
}

process.argv = [process.argv[0], require.resolve("brs-node/bin/brs.cli.js", { paths: [root] }), zip, "-e", "-s", shot, "-l", path.join(outDir, "log.txt"), "-c", "0"];
script();
require(process.argv[1]);
