#!/usr/bin/env python3
# ORIGINAL: no swipl-devel counterpart — what a system image that is passed on must not contain (S13SYSIMG2).
#
#   tools/sysimage/check_image.py [--forbid DIR]... [--allow DIR]... FILE...
#
# Fails (status 1) when a FILE holds (a) a credential: a GitHub or AWS token, a private key block, or the value of the variable
# LK_SECRET (the release job hands its own token there); (b) a path under a --forbid folder (the home of the build machine) that
# is not under an --allow folder (the checkout and the package depot: Julia records the source file of every method there).
# A credential is named by its kind and never printed.
import argparse
import mmap
import os
import re
import sys

SECRETS = {
    "GitHub token": rb"gh[pousr]_[A-Za-z0-9]{36}",
    "GitHub fine-grained token": rb"github_pat_[A-Za-z0-9_]{60,}",
    "AWS access key": rb"AKIA[0-9A-Z]{16}",
    "private key": rb"-----BEGIN [A-Z ]*PRIVATE KEY-----\s+[A-Za-z0-9+/]{40}",
}
PATH_END = rb"[^\x00-\x20\"'`<>:,()\[\]]*"


def under(path, folder):
    return path == folder or path.startswith(folder + b"/")


def findings(data, forbid, allow, secret):
    """The lines that say what `data` must not hold."""
    found = [f"a {kind}" for kind, pattern in SECRETS.items() if re.search(pattern, data)]
    if secret and data.find(secret) >= 0:
        found.append("the value of LK_SECRET")
    paths = set()
    for folder in forbid:
        for m in re.finditer(re.escape(folder) + PATH_END, data):
            path = m.group(0)
            if under(path, folder) and not any(under(path, a) for a in allow):
                paths.add(path)
    found += [f"the path {p.decode(errors='replace')}" for p in sorted(paths)[:20]]
    if len(paths) > 20:
        found.append(f"and {len(paths) - 20} paths more")
    return found


def main():
    ap = argparse.ArgumentParser(description="what a system image that is passed on must not contain")
    ap.add_argument("--forbid", action="append", default=[])
    ap.add_argument("--allow", action="append", default=[])
    ap.add_argument("files", nargs="+")
    a = ap.parse_args()
    folders = [[os.fsencode(d.rstrip("/")) for d in ds if d.rstrip("/")] for ds in (a.forbid, a.allow)]
    secret = os.fsencode(os.environ.get("LK_SECRET", ""))
    bad = False
    for name in a.files:
        with open(name, "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as data:
            for line in findings(data, *folders, secret):
                print(f"check_image: {name} holds {line}")
                bad = True
    if not bad:
        print(f"check_image: {len(a.files)} file(s), nothing found")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
