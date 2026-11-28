#!/usr/bin/env node
// Makes the zips under dist/ and prints the sha256 of each:
//   oryksa-tv-roku-lib-<v>.zip    the ComponentLibrary "OryksaTV" (host it, load it with a
//                                  ComponentLibrary node; or copy its components/ into a channel)
//   oryksa-tv-roku-demo-<v>.zip   the demo channel, SIMULATED (sideload it on a Roku in developer mode)
//   oryksa-tv-roku-demo-REAL-<v>.zip  only when ORYKSA_CHAT_TOKEN (or demo/config.local.json)
//                                  is there: the demo on the real server. It holds a token: never
//                                  commit or share it.
// The zips are reproducible: sorted files, fixed dates.
"use strict";

const crypto = require("crypto");
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const { root, libFiles, demoFiles } = require("./stage");

const version = JSON.parse(fs.readFileSync(path.join(root, "package.json"), "utf8")).version;
const logic = fs.readFileSync(path.join(root, "lib", "components", "oryksa", "OryksaTvLogic.brs"), "utf8");
const inCode = /function OryksaTv_Version\(\) as string\s+return "([^"]+)"/.exec(logic);
if (!inCode || inCode[1] !== version) {
  console.error(`The version in OryksaTvLogic.brs (${inCode && inCode[1]}) is not package.json's (${version}).`);
  process.exit(1);
}
for (const m of ["lib/manifest", "demo/manifest"]) {
  const t = fs.readFileSync(path.join(root, m), "utf8");
  const [maj, min, build] = version.split(".");
  if (!t.includes(`major_version=${maj}`) || !t.includes(`minor_version=${min}`) || !t.includes(`build_version=${build}`)) {
    console.error(`${m} does not say version ${version}.`);
    process.exit(1);
  }
}

const CRC_TABLE = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

// A plain zip (deflate), with the date fixed to 2026-11-27 00:00 so the bytes are reproducible.
function zip(entries) {
  const dosTime = 0;
  const dosDate = ((2026 - 1980) << 9) | (11 << 5) | 27;
  const locals = [];
  const centrals = [];
  let offset = 0;
  for (const [name, data] of entries) {
    const nameBuf = Buffer.from(name, "utf8");
    const comp = zlib.deflateRawSync(data, { level: 9 });
    const crc = crc32(data);
    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0x0800, 6); // UTF-8 names
    local.writeUInt16LE(8, 8);
    local.writeUInt16LE(dosTime, 10);
    local.writeUInt16LE(dosDate, 12);
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(comp.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(nameBuf.length, 26);
    local.writeUInt16LE(0, 28);
    locals.push(local, nameBuf, comp);
    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(0x0800, 8);
    central.writeUInt16LE(8, 10);
    central.writeUInt16LE(dosTime, 12);
    central.writeUInt16LE(dosDate, 14);
    central.writeUInt32LE(crc, 16);
    central.writeUInt32LE(comp.length, 20);
    central.writeUInt32LE(data.length, 24);
    central.writeUInt16LE(nameBuf.length, 28);
    central.writeUInt32LE(offset, 42);
    centrals.push(central, nameBuf);
    offset += local.length + nameBuf.length + comp.length;
  }
  const cd = Buffer.concat(centrals);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(cd.length, 12);
  end.writeUInt32LE(offset, 16);
  return Buffer.concat([...locals, cd, end]);
}

function build(name, files) {
  const entries = Object.keys(files)
    .sort()
    .map((k) => [k, fs.readFileSync(files[k])]);
  const buf = zip(entries);
  const out = path.join(root, "dist", name);
  fs.mkdirSync(path.dirname(out), { recursive: true });
  fs.writeFileSync(out, buf);
  const sha = crypto.createHash("sha256").update(buf).digest("hex");
  console.log(`${name}\n  files: ${entries.length}  bytes: ${buf.length}\n  sha256: ${sha}`);
  return { name, sha, bytes: buf.length, files: entries.length };
}

console.log(`ORYKSA TV SDK for Roku ${version}\n`);
build(`oryksa-tv-roku-lib-${version}.zip`, libFiles());
build(`oryksa-tv-roku-demo-${version}.zip`, demoFiles(null));

// The REAL demo: the chat token from the environment or from demo/config.local.json (both never
// committed). Only its length is printed.
let token = (process.env.ORYKSA_CHAT_TOKEN || "").trim();
const localCfg = path.join(root, "demo", "config.local.json");
if (!token && fs.existsSync(localCfg)) {
  try {
    token = String(JSON.parse(fs.readFileSync(localCfg, "utf8")).chat_token || "").trim();
  } catch (_) {
    token = "";
  }
}
if (token) {
  const tmp = path.join(root, "build", "config.local.json");
  fs.mkdirSync(path.dirname(tmp), { recursive: true });
  fs.writeFileSync(tmp, JSON.stringify({ chat_token: token }));
  console.log(`\nA chat token was given (length ${token.length}); building the REAL demo. Never commit or share this zip.`);
  build(`oryksa-tv-roku-demo-REAL-${version}.zip`, demoFiles(tmp));
  fs.rmSync(tmp, { force: true });
} else {
  console.log("\nNo ORYKSA_CHAT_TOKEN: only the SIMULATED demo was built.");
}
