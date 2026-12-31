#!/usr/bin/env python3
# ORIGINAL: records what swipl 11.1.0 prints for the programs of test_s13errtxt_swipl.in (compiler, loader, goals) and of
# test_s13errtxt_lib_swipl.in (each library of the home loaded alone). One swipl process a row and a mode: `q` with -q, `v` without.
# Every row is also run with `-D source=true` (the libraries from source, not from .qlf); where that differs, a second line
# `name/mode+src` keeps it and the test accepts either. MASKS, the same as `_et_norm` of s13errtxt_common.jl: the row's
# directory, swipl's home (and a package's `library/ext/P/` in it), variable names, addresses, times, thread numbers.
# Usage: s13errtxt_gen.py SWIPL            writes the .out files beside itself
#        s13errtxt_gen.py --libs HOME      writes test_s13errtxt_lib_swipl.in from the .pl files of the home HOME
import concurrent.futures, os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CHUNK = 60


def cases(path):
    """(name, args, files) of a table."""
    out = []
    cur = None
    for line in open(path, encoding="utf-8").read().split("\n")[:-1]:
        if line.startswith("="):
            out.append((line[1:], [], {}))
            cur = None
        elif line.startswith("#file "):
            cur = line[6:]
            out[-1][2][cur] = ""
        elif cur is None:
            out[-1][1].extend(c for c in line.split("\t") if c)
        else:
            out[-1][2][cur] += line + "\n"
    return out


def libs(home):
    specs = []
    top = os.path.join(home, "library")
    for d, _, names in os.walk(top):
        for n in names:
            if n.endswith(".pl") and n != "INDEX.pl":
                spec = os.path.relpath(os.path.join(d, n[:-3]), top)
                specs.append(re.sub(r"^ext/[^/]+/", "", spec))
    with open(os.path.join(HERE, "test_s13errtxt_lib_swipl.in"), "w", encoding="utf-8") as f:
        for s in sorted(set(specs)):
            for mode, first in (("on", ""), ("off", "-g\tset_prolog_flag(autoload,false)\n")):
                f.write(f"=lib-{s}-{mode}\n{first}-g\tuse_module(library({s}))\n-g\tensure_loaded(library({s}))\n-t\thalt\n")


def esc(s):
    return s.replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t").replace("\r", "\\r")


def norm(s, d, home):
    s = s.replace(d, "<dir>").replace(home, "<home>")
    s = re.sub(r"<home>/library/ext/[^/]+/", "<home>/library/", s)
    s = re.sub(r"_[GL]?\d+", "_N", s)
    s = re.sub(r"0x[0-9a-f]+", "0xN", s)
    s = re.sub(r"\d+\.\d+ sec", "T sec", s)
    s = re.sub(r"([Tt]hread>?[ (]+)\d+", r"\1N", s)
    return s


def run(swipl, home, args, files, flags):
    with tempfile.TemporaryDirectory() as d:
        d = os.path.realpath(d)
        for n, text in files.items():
            with open(os.path.join(d, n), "w", encoding="utf-8") as f:
                f.write(text)
        env = {"HOME": d, "TZ": "UTC", "LANG": "C.UTF-8", "TERM": "dumb", "PATH": "/usr/bin:/bin"}
        argv = [swipl] + flags + ["-f", "none", "-F", "none"] + (args or ["-t", "halt", "a.pl"])
        try:
            p = subprocess.run(argv, cwd=d, env=env, input=b"", capture_output=True, timeout=30)
            st, o, e = p.returncode & 0xFF, p.stdout, p.stderr
        except subprocess.TimeoutExpired as t:
            st, o, e = "timeout", t.stdout or b"", t.stderr or b""
        return "\t".join([str(st)] + [esc(norm(b.decode("utf-8", "replace"), d, home)) for b in (o, e)])


def main(swipl):
    swipl = os.path.realpath(swipl)
    v = subprocess.run([swipl, "--dump-runtime-variables"], capture_output=True, text=True).stdout
    home = re.search(r'PLBASE="(.*)";', v).group(1)
    table = cases(os.path.join(HERE, "test_s13errtxt_swipl.in")) + cases(os.path.join(HERE, "test_s13errtxt_lib_swipl.in"))
    jobs = []
    for name, args, files in table:
        for mode, q in (("q", ["-q"]), ("v", [])):
            jobs.append((name, mode, args, files, q))

    def one(j):
        name, mode, args, files, q = j
        a = run(swipl, home, args, files, q)
        b = run(swipl, home, args, files, q + ["-D", "source=true"])
        lines = f"{name}/{mode}\t{a}\n"
        if a != b:
            lines += f"{name}/{mode}+src\t{b}\n"
        return lines

    with concurrent.futures.ThreadPoolExecutor(2) as ex:
        res = list(ex.map(one, jobs))
    for k in range((len(table) + CHUNK - 1) // CHUNK):
        with open(os.path.join(HERE, f"test_s13errtxt_{k + 1}_swipl.out"), "w", encoding="utf-8") as f:
            f.write("".join(res[2 * CHUNK * k: 2 * CHUNK * (k + 1)]))
    print(len(table), "programs", len(jobs), "results", sum("+src\t" in r for r in res), "differ from source")


if __name__ == "__main__":
    if sys.argv[1] == "--libs":
        libs(sys.argv[2])
    else:
        main(sys.argv[1])
