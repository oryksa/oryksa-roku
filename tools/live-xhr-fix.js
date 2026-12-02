// Preloaded (node -r) only by tools/run-live.js. brs-node 2.6.2, the community interpreter, sends the body
// file of AsyncPostFromFileToFile wrong: its XMLHttpRequest polyfill puts the body in the script of a child
// process with JSON.stringify(body).slice(1, -1), which only works for text; the file comes as a Buffer and
// goes out as `"type":"Buffer","data":[...]` (found on 02/12/2026: the server answered 422). A Roku sends
// the file's bytes. With this, a Buffer serializes as its UTF-8 text, so the interpreter sends the file's
// JSON as a Roku does. The SDK's code is not changed; this file is not part of the library.
"use strict";

Buffer.prototype.toJSON = function toJSON() {
  return this.toString("utf8");
};
