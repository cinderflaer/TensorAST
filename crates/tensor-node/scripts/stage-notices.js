"use strict";

// npm only packs files inside the package. Stage from the repository on every
// pack, never from a possibly outdated copy in a previous tarball.
const { copyFileSync, existsSync, mkdirSync, readFileSync, rmSync } = require("node:fs");
const { dirname, join, resolve } = require("node:path");
const root = resolve(__dirname, "../../..");
const licenses = resolve(__dirname, "../licenses");

function stage(file) {
  const target = join(licenses, file);
  mkdirSync(dirname(target), { recursive: true });
  copyFileSync(join(root, file), target);
}

for (const file of ["LICENSE", "NOTICE.md", "THIRD-PARTY-GRAMMARS.md"]) stage(file);

// Keep the path cited by NOTICE.md when the iterator is vendored. A checkout
// without the adaptation must not retain a stale copy from an earlier pack.
const iterator = "crates/tensor-syntax/src/streaming_iterator.LICENSE";
if (existsSync(join(root, "crates/tensor-syntax/src/streaming_iterator.rs")) ||
    readFileSync(join(root, "NOTICE.md"), "utf8").includes(iterator)) {
  stage(iterator);
} else {
  rmSync(join(licenses, iterator), { force: true });
}
