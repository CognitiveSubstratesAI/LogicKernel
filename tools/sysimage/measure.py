#!/usr/bin/env python3
# ORIGINAL: no swipl-devel counterpart — what the start of the kernel costs, with and without the system image (S13SYSIMG).
#
#   tools/sysimage/measure.py [--runs 5] [--modes none,cache,image,swipl] [--out FILE.tsv]
#
# The starts are the rows of tools/sysimage/cases.tsv, each a process of its own from its start to its end:
#   halt      `halt.` read from standard input: start to first answer
#   consult   a small file is loaded, a goal run, the process halts
#   error     the first query raises: the message is printed, then `halt.`
# The modes:
#   none      no compiled code of the package at all (`julia --compiled-modules=no`): every method is compiled in the process
#   cache     Julia's package cache, what a start without an image uses
#   image     the system image tools/sysimage/image.sh finds for this checkout; stops when there is none
#   swipl     the reference, when `swipl` is on the PATH
# One start of each mode and case goes unrecorded before the others (it fills the package cache and the file cache). The rounds are
# interleaved: a load on the machine meets every mode. A start with another answer than swipl's stops the measurement, so a
# start that fails early is never a fast one. The table: median wall seconds, and in brackets the median processor seconds.
# Each time holds bin/swipl's own work (it finds the Julia program; with `image`, its version and git too).
# --out: every recorded run, one a line. A `none` start takes minutes: leave the mode out with --modes where that is known already.
import argparse
import os
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.realpath(__file__))
MODES = ("none", "cache", "image", "swipl")


def cases():
    def text(field):
        return "" if field == "-" else field.replace("\\n", "\n")

    rows = []
    with open(os.path.join(HERE, "cases.tsv"), encoding="utf-8") as f:
        for line in f:
            if not line.startswith("#"):
                name, args, given, output, message = line.rstrip("\n").split("\t")
                words = args.replace("{dir}", HERE).split(" ")
                rows.append((name, words, text(given), text(output), text(message)))
    return rows


def command(mode, words):
    """The program and the variables it is given on top of this process's."""
    if mode == "swipl":
        return ["swipl"] + words, {}
    extra = {"LOGICKERNEL_SYSIMAGE": "" if mode == "image" else "off", "LOGICKERNEL_JULIA_FLAGS": ""}
    if mode == "none":
        extra["LOGICKERNEL_JULIA_FLAGS"] = "--compiled-modules=no"
    return [os.path.join(HERE, "..", "..", "bin", "swipl")] + words, extra


def start(mode, case, warm_up):
    """Run one start; (wall seconds, processor seconds). Raises SystemExit on another answer than swipl's."""
    name, words, given, output, message = case
    argv, extra = command(mode, words)
    with tempfile.TemporaryFile() as inp, tempfile.TemporaryFile() as out, tempfile.TemporaryFile() as err:
        inp.write(given.encode())
        inp.seek(0)
        t0 = time.monotonic()
        p = subprocess.Popen(argv, stdin=inp, stdout=out, stderr=err, env={**os.environ, **extra})
        _, status, usage = os.wait4(p.pid, 0)
        wall = time.monotonic() - t0
        p.returncode = os.waitstatus_to_exitcode(status)  # reaped here: Popen must not wait for it again
        out.seek(0)
        err.seek(0)
        got, said = out.read().decode(errors="replace"), err.read().decode(errors="replace")
    good = p.returncode == 0 and got == output and (message in said if message or warm_up else said == "")  # a warm-up may tell of precompiling
    if not good:
        sys.exit(f"measure: {mode}/{name} ended with {p.returncode} and answered\n{got}\nand on standard error\n{said[-2000:]}")
    return wall, usage.ru_utime + usage.ru_stime


def table(rows, modes, results):
    lines = ["| start | " + " | ".join(modes) + " |", "|---|" + "---|" * len(modes)]
    for name in rows:
        cells = []
        for mode in modes:
            runs = results[(mode, name)]
            wall, cpu = (statistics.median(r[i] for r in runs) for i in (0, 1))
            cells.append(f"{wall:.2f} ({cpu:.2f})")
        lines.append(f"| {name} | " + " | ".join(cells) + " |")
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser(description="the start of the kernel, timed with and without the system image")
    ap.add_argument("--runs", type=int, default=5)
    ap.add_argument("--modes", default=None, help="of none,cache,image,swipl, with commas")
    ap.add_argument("--out", default=None, help="write every run to this file")
    a = ap.parse_args()
    if a.runs < 1:
        ap.error("--runs must be at least 1")
    if a.modes is None:
        modes = [m for m in MODES if m != "swipl" or shutil.which("swipl")]
    else:
        modes = a.modes.split(",")
        if unknown := [m for m in modes if m not in MODES]:
            ap.error(f"unknown mode {unknown[0]}")
    rows = cases()
    if "image" in modes:
        # bin/swipl would start without one and say nothing: say it before anything is timed
        pin = subprocess.run([os.path.join(HERE, "..", "julia_pin.sh"), "want"], capture_output=True, text=True, check=True)
        found = subprocess.run([os.path.join(HERE, "image.sh"), "pick", pin.stdout.strip()], capture_output=True, text=True)
        if found.returncode != 0:
            sys.exit(f"measure: no image to measure: {found.stderr.strip()}")
        print(f"image: {found.stdout.strip()}")
    results = {(m, c[0]): [] for m in modes for c in rows}
    for n in range(a.runs + 1):
        for case in rows:
            for mode in modes:
                run = start(mode, case, n == 0)
                print(f"{'warm-up' if n == 0 else n} {mode} {case[0]} {run[0]:.2f} s", file=sys.stderr, flush=True)
                if n > 0:
                    results[(mode, case[0])].append(run)
    if a.out:
        with open(a.out, "w", encoding="utf-8") as f:
            f.write("mode\tstart\trun\twall_s\tcpu_s\n")
            for (mode, name), runs in results.items():
                for n, (wall, cpu) in enumerate(runs, 1):
                    f.write(f"{mode}\t{name}\t{n}\t{wall:.3f}\t{cpu:.3f}\n")
    print(f"median of {a.runs} runs: wall seconds (processor seconds); load now {os.getloadavg()[0]:.1f}")
    print(table([c[0] for c in rows], modes, results))


if __name__ == "__main__":
    main()
