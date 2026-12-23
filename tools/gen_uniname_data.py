#!/usr/bin/env python3
"""Generate packages/utf8proc/uniname_data.bin from the C tables of swipl-devel packages/utf8proc/uniname_data.c.

Usage: python3 -I tools/gen_uniname_data.py [<swipl-devel>/packages/utf8proc [commit]]

Format (little endian): four u32 (words bytes, prefixes bytes, range count, names bytes), then uniname_words,
uniname_prefixes, the ranges (u32 start, u32 end, u16 prefix, u8 kind, u8 0) and uniname_names.
The ranges are copied as the C has them, row for row.
"""
import os
import re
import struct
import subprocess
import sys

COMMIT = "670634305216cb0c8e85812d3b4972fb65d5b93b"


def c_strings(body):
    out = bytearray()
    for lit in re.findall(r'"((?:[^"\\]|\\.)*)"', body):
        assert re.fullmatch(r'(?:[^\\]|\\0)*', lit), "unexpected escape: " + lit
        out += lit.replace(r"\0", "\0").encode("ascii")
    return bytes(out)


def initializer(text, name):
    m = re.search(r"\b%s\b[^=;]*=(.*?);\n" % name, text, re.S)
    assert m, name
    return m.group(1)


def main():
    default = os.path.expanduser("~/dev-zone/swipl-devel/packages/utf8proc")
    repo = sys.argv[1] if len(sys.argv) > 1 else default
    commit = sys.argv[2] if len(sys.argv) > 2 else COMMIT

    def show(path):
        return subprocess.run(["git", "-C", repo, "show", commit + ":" + path],
                              check=True, capture_output=True).stdout.decode("ascii")

    src, hdr = show("uniname_data.c"), show("uniname_data.h")

    def define(name):
        return int(re.search(r"#define %s\s+(\d+)" % name, hdr).group(1))

    words = c_strings(initializer(src, "uniname_words"))
    words_len = define("UNINAME_WORDS_LEN")
    assert len(words) in (words_len, words_len - 1), len(words)
    words = words.ljust(words_len, b"\0")
    assert words.count(b"\0") == define("UNINAME_WORD_COUNT")
    prefixes = c_strings(initializer(src, "uniname_prefixes")) + b"\0"
    ranges = [tuple(int(x, 0) for x in row) for row in re.findall(
        r"\{\s*(0x[0-9a-f]+),\s*(0x[0-9a-f]+),\s*(\d+),\s*(\d+)\s*\}",
        initializer(src, "uniname_ranges") + ";")]
    assert len(ranges) == define("UNINAME_RANGE_COUNT"), len(ranges)
    names = bytes(int(x) for x in re.findall(r"\d+", initializer(src, "uniname_names")))
    assert len(names) == define("UNINAME_NAMES_LEN"), len(names)

    blob = struct.pack("<4I", len(words), len(prefixes), len(ranges), len(names)) + words + prefixes
    blob += b"".join(struct.pack("<IIHBB", s, e, p, k, 0) for s, e, p, k in ranges) + names
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "packages", "utf8proc", "uniname_data.bin")
    with open(out, "wb") as f:
        f.write(blob)
    print("%s: %d bytes" % (os.path.normpath(out), len(blob)))


if __name__ == "__main__":
    main()
