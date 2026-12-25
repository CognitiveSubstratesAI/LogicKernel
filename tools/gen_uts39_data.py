#!/usr/bin/env python3
"""Vendor the tables of swipl-devel packages/utf8proc/uts39_data.c as packages/utf8proc/uts39_data.bin.

Usage: python3 -I tools/gen_uts39_data.py [--swipl DIR] [--out FILE]

The C file is read from the utf8proc submodule of the swipl-devel checkout DIR at the pinned commit, so the
checked-out state of the tree does not matter. Every array is checked against its declared `..._count`.

Format, all integers little-endian: the magic b"UTS39\\1"; the Unicode version, NUL terminated; u32 script count;
u32 words of a script set; the short script names, then the long ones, each NUL terminated; then, each as a u32
element count followed by the elements: the script ranges (u32 start, u16 len, u16 value), the script-extension
sets (words x u64), the script-extension ranges, the identifier-status ranges, the identifier-type ranges, the
skeleton entries (u32 src, u32 offset, u16 length), the skeleton code points (u32), the intentional pairs (u32, u32).
"""

import argparse
import os
import re
import struct
import subprocess

PIN = "670634305216cb0c8e85812d3b4972fb65d5b93b"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def source(swipl, name):
    repo = os.path.join(swipl, "packages", "utf8proc")
    return subprocess.run(["git", "-C", repo, "show", f"{PIN}:{name}"], check=True,
                          capture_output=True).stdout.decode("utf-8")


def body(c, decl):
    """The text between `{` and `};` of the array whose declaration matches `decl`."""
    found = re.findall(r"^const [^\n=]*\b" + decl + r"\[[^\n=]*=\s*\{(.*?)^\};", c, re.M | re.S)
    assert len(found) == 1, (decl, len(found))
    return found[0]


def number(text):
    return int(text.rstrip("UuLl"), 0)


def records(c, name, width):
    """The `{ a, b, ... }` records of the array `name`."""
    out = []
    for inner in re.findall(r"\{([^{}]*)\}", body(c, name)):
        fields = [number(f.strip()) for f in inner.split(",") if f.strip()]
        assert len(fields) == width, (name, inner)
        out.append(fields)
    return out


def strings(c, name, count):
    pairs = re.findall(r"\[(\d+)\]\s*=\s*\"([^\"\\]*)\"", body(c, name))
    assert [int(i) for i, _ in pairs] == list(range(count)), name
    return [s for _, s in pairs]


def declared(c, name):
    found = re.findall(r"^const size_t " + name + r"_count\s*=\s*(\d+);", c, re.M)
    assert len(found) == 1, name
    return int(found[0])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--swipl", default=os.path.expanduser("~/dev-zone/swipl-devel"))
    ap.add_argument("--out", default=os.path.join(ROOT, "packages", "utf8proc", "uts39_data.bin"))
    args = ap.parse_args()

    c = source(args.swipl, "uts39_data.c")
    h = source(args.swipl, "uts39_data.h")

    def define(name):
        found = re.findall(r"^#define " + name + r"\s+\"?([^\s\"]+)\"?\s*$", h, re.M)
        assert len(found) == 1, name
        return found[0]

    version = define("UTS39_UNICODE_VERSION")
    nscripts = int(define("UTS39_SCRIPT_COUNT"))
    words = int(define("UTS39_SCRIPT_BITSET_WORDS"))

    out = bytearray(b"UTS39\x01")
    out += version.encode() + b"\0"
    out += struct.pack("<II", nscripts, words)
    for name in ("uts39_script_short", "uts39_script_long"):
        for s in strings(c, name, nscripts):
            out += s.encode("ascii") + b"\0"

    def emit(name, fmt, rows):
        assert len(rows) == declared(c, name), (name, len(rows))
        out.extend(struct.pack("<I", len(rows)))
        for row in rows:
            out.extend(struct.pack(fmt, *row))

    emit("uts39_script_ranges", "<IHH", records(c, "uts39_script_ranges", 3))
    emit("uts39_scx_sets", "<" + "Q" * words, records(c, "uts39_scx_sets", words))
    emit("uts39_scx_ranges", "<IHH", records(c, "uts39_scx_ranges", 3))
    emit("uts39_idstatus_ranges", "<IHH", records(c, "uts39_idstatus_ranges", 3))
    emit("uts39_idtype_ranges", "<IHH", records(c, "uts39_idtype_ranges", 3))
    emit("uts39_skeleton_entries", "<IIH", records(c, "uts39_skeleton_entries", 3))
    chars = [number(t.strip()) for t in body(c, "uts39_skeleton_chars").split(",") if t.strip()]
    out += struct.pack("<I", len(chars))
    out += struct.pack(f"<{len(chars)}I", *chars)
    emit("uts39_intentional", "<II", records(c, "uts39_intentional", 2))

    with open(args.out, "wb") as f:
        f.write(out)
    print(f"{args.out}: {len(out)} bytes, Unicode {version}")


if __name__ == "__main__":
    main()
