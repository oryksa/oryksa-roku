// Copies the library and the demo channel into build/ the way they go into their zips.
// Library: lib/manifest + lib/components. Demo: demo/* + the library's components (so the demo
// sideloads alone, without a hosted ComponentLibrary).
"use strict";

const fs = require("fs");
const path = require("path");

const root = path.resolve(__dirname, "..");

function walk(dir, base = dir, out = []) {
  for (const name of fs.readdirSync(dir).sort()) {
    const full = path.join(dir, name);
    const st = fs.statSync(full);
    if (st.isDirectory()) walk(full, base, out);
    else out.push(path.relative(base, full).split(path.sep).join("/"));
  }
  return out;
}

function copyInto(srcDir, files, destDir, prefix = "") {
  for (const f of files) {
    const dest = path.join(destDir, prefix, f);
    fs.mkdirSync(path.dirname(dest), { recursive: true });
    fs.copyFileSync(path.join(srcDir, f), dest);
  }
}

// The files of the library zip: {zipPath: sourcePath}.
function libFiles() {
  const out = { manifest: path.join(root, "lib", "manifest") };
  for (const f of walk(path.join(root, "lib", "components"))) out[`components/${f}`] = path.join(root, "lib", "components", f);
  return out;
}

// The files of the demo zip. [withConfig]: the local chat token file (never committed).
function demoFiles(withConfig) {
  const out = {};
  const demo = path.join(root, "demo");
  for (const f of walk(demo)) {
    if (f === "config.local.json") continue;
    out[f] = path.join(demo, f);
  }
  for (const [k, v] of Object.entries(libFiles())) if (k !== "manifest") out[k] = v;
  if (withConfig) out["config.local.json"] = withConfig;
  return out;
}

function stage(name, files) {
  const dir = path.join(root, "build", name);
  fs.rmSync(dir, { recursive: true, force: true });
  for (const [rel, src] of Object.entries(files)) {
    const dest = path.join(dir, rel);
    fs.mkdirSync(path.dirname(dest), { recursive: true });
    fs.copyFileSync(src, dest);
  }
  return dir;
}

module.exports = { root, walk, libFiles, demoFiles, stage, copyInto };
