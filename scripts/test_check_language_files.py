#!/usr/bin/env python3
"""Exercise the shipped-image check with two tiny catalog rows and no Rust build."""

import gzip
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class ImageCheck(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        scripts = self.root / "scripts"
        scripts.mkdir()
        for name in ("check_language_files.sh", "regenerate-language-files.sh"):
            shutil.copy(Path(__file__).with_name(name), scripts)
        src = self.root / "crates/tensor-syntax/src"
        self.images = src / "languages"
        self.images.mkdir(parents=True)
        (self.images / "receipts.tsv").write_text("# keep this file\n")
        (src / "facade").mkdir()
        (src / "facade/catalog.rs").write_text('A "a" "a"\nB "b" "b"\n')
        (self.root / "rust-toolchain.toml").write_text('channel = "stable"\n')
        (self.root / "recipes").mkdir()
        for name in ("a", "b"):
            (self.root / f"recipes/{name}.recipe").touch()
            source = self.root / f"grammars/{name}/grammar.json"
            source.parent.mkdir(parents=True)
            source.write_text(name)
            (self.images / f"{name}.tlang.gz").write_bytes(gzip.compress(name.encode()))
        self.first = self.images / "a.tlang.gz"
        # Stand in only for compilation and validation. The real scripts still
        # run the catalog, gzip, hashing, comparison, and publication paths.
        self.writer = self.root / "dump"
        self.writer.write_text('#!/bin/sh\n[ "$#" = 2 ] || cp "grammars/$1/grammar.json" "$3"\n')
        self.writer.chmod(0o755)

    def check(self, expected):
        def snapshot():
            return {p.name: p.read_bytes() for p in self.images.iterdir()}

        before = snapshot()
        result = subprocess.run(
            ["sh", "scripts/check_language_files.sh"],
            cwd=self.root,
            env=dict(
                os.environ,
                TENSORAST_DUMP=str(self.writer),
                TENSORAST_RECEIPTS=shutil.which("true"),
                CARGO_TARGET_DIR=str(self.root / "target"),
            ),
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
        self.assertEqual(snapshot(), before, "verification changed the shipped files")

    def test_matching(self):
        self.check(0)

    def test_bad_crc_after_complete_payload(self):
        packed = bytearray(self.first.read_bytes())
        packed[-8] ^= 1
        self.first.write_bytes(packed)
        self.check(1)

    def test_missing_trailer(self):
        self.first.write_bytes(self.first.read_bytes()[:-8])
        self.check(1)

    def test_wrong_payload(self):
        self.first.write_bytes(gzip.compress(b"stale"))
        self.check(1)

    def test_missing_image(self):
        self.first.unlink()
        self.check(1)

    def test_no_images(self):
        self.first.unlink()
        (self.images / "b.tlang.gz").unlink()
        self.check(1)

    def test_failure_during_regeneration(self):
        self.writer.write_text('#!/bin/sh\n[ "$1" != b ] || exit 17\n[ "$#" = 2 ] || echo x >"$3"\n')
        self.check(17)

    def test_extra_image(self):
        shutil.copy(self.first, self.images / "extra.tlang.gz")
        self.check(1)


if __name__ == "__main__":
    unittest.main()
