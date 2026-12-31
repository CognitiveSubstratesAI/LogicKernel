# ORIGINAL: the writer of the test_s13xrows_*_swipl.out and .jl files, run on the reference (swipl with xpce):
#   python3 -I s13xrows_gen.py --swipl <reference swipl> --private <folder outside the repository> [--only reflect,objects]
# A chunk is the rows of one class (the whole section for goals), in a process of its own, two chunks at a time; a row keeps
# what the rows before it in its process left behind, so a chunk is small. A row that ends the reference, or gives no answer within
# the time limit, is named in <private>/rows_left_out.txt and the chunk starts again; after RESTARTS restarts the chunk is left
# out. Each chunk runs twice; a row whose two answers differ is named in <private>/rows_differing.txt and not written.
import argparse
import concurrent.futures
import pathlib
import subprocess
import tempfile
import time

HERE = pathlib.Path(__file__).resolve().parent
ROWS = HERE / "s13xrows_rows.pl"
SECTIONS = ("reflect", "objects", "calls", "goals")
PER_FILE = 1500
ROW_SECONDS = 5
CALLS_PER_CLASS = 40
RESTARTS = 10
DEADLINE_SECONDS = 20 * 60
HEADER = """# ORIGINAL: rows {name} of xpce (s13xrows_common.jl, s13xrows_rows.pl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13xrows_common.jl"))

@testset "S13XROWS {name}: xpce == swipl" begin
    _xr_check("test_s13xrows_{name}_swipl")
end
"""

# the driver: the flag of upstream's tests (no Defaults file), then the rows program
PRELUDE = (
    "create_prolog_flag(xpce_defaults, none, []),"
    "consult('{rows}'),"
)
LIST = (
    "s13xrows_rows:section_keys({section},1,1,Keys),"
    "open('{out}',write,S,[encoding(utf8)]),"
    "forall(member(K,Keys),(write(S,K),nl(S))),close(S),halt"
)
RUN = (
    "open('{keys}',read,I,[encoding(utf8)]),read_string(I,_,T),close(I),"
    "split_string(T,'\\n','',Ls0),exclude(==(\"\"),Ls0,Ls),"
    "open('{out}',write,O,[encoding(utf8)]),open('{now}',write,N,[encoding(utf8)]),"
    "forall(member(L,Ls),(atom_string(K,L),format(N,'~w~n',[K]),flush_output(N),"
    "s13xrows_rows:row(K,R),format(O,'~w\\t~w~n',[K,R]),flush_output(O))),"
    "close(O),close(N),halt"
)


def environment(tmp):
    return {
        "PATH": "/usr/bin:/bin",
        "HOME": str(tmp),
        "XDG_CONFIG_HOME": str(tmp),
        "XDG_DATA_HOME": str(tmp),
        "SDL_VIDEODRIVER": "dummy",
        "TZ": "UTC",
        "LANG": "C.UTF-8",
    }


def swipl(exe, goal, tmp, progress=None):
    """Run `goal`; returns (ended well, last row started). The child is stopped when a row takes too long."""
    # no -F none: it leaves out swipl.rc, and library(pce) is not found then
    cmd = [exe, "-q", "-f", "none", "-g", PRELUDE.format(rows=ROWS) + goal, "-t", "halt(3)"]
    child = subprocess.Popen(
        cmd, cwd=tmp, env=environment(tmp), stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    last_size, waited = -1, 0
    while True:
        try:
            child.wait(timeout=1)
            break
        except subprocess.TimeoutExpired:
            size = progress.stat().st_size if progress and progress.exists() else -1
            waited = waited + 1 if size == last_size else 0
            last_size = size
            if waited >= (600 if not progress else ROW_SECONDS if size > 0 else 60):
                child.kill()
                child.wait()
                break
    started = progress.read_text(encoding="utf-8").splitlines() if progress and progress.exists() else []
    return child.returncode == 0, (started[-1] if started else None)


def list_keys(exe, section, work):
    out = work / f"keys_{section}"
    ok, _ = swipl(exe, LIST.format(section=section, out=out), work)
    if not ok or not out.exists():
        raise SystemExit(f"listing the keys of {section} failed")
    return out.read_text(encoding="utf-8").splitlines()


def run_chunk(exe, name, keys, work, deadline):
    """(bytes of the chunk's answers or None when the chunk is left, keys of the rows that ended the reference)."""
    bad = []
    while True:
        if time.monotonic() > deadline:
            return None, bad
        with tempfile.TemporaryDirectory(dir=work) as d:
            d = pathlib.Path(d)
            kf, out, now = d / "keys", d / "out", d / "now"
            kf.write_text("".join(k + "\n" for k in keys if k not in bad), encoding="utf-8")
            ok, last = swipl(exe, RUN.format(keys=kf, out=out, now=now), d, progress=now)
            if ok:
                return out.read_bytes(), bad
            done = out.read_bytes().count(b"\n") if out.exists() else 0
            started = now.read_text(encoding="utf-8").count("\n") if now.exists() else 0
            if last is None or started == done:
                print(f"{name}: the reference ended outside a row (after {done} rows)", flush=True)
                return None, bad
            bad.append(last)
            if len(bad) > RESTARTS:
                return None, bad


def both_runs(exe, name, keys, work, deadline):
    """The rows of one chunk that answer the same twice: (lines, rows left out, rows differing, chunk left)."""
    one, bad = run_chunk(exe, name, keys, work, deadline)
    if one is None:
        return [], bad, [], True
    keys = [k for k in keys if k not in bad]
    two, bad2 = run_chunk(exe, name, keys, work, deadline)
    if two is None:
        return [], bad + bad2, [], True
    second = {x.split(b"\t")[0]: x for x in two.split(b"\n") if x}
    lines, differing = [], []
    for x in one.split(b"\n"):
        if x:
            key = x.split(b"\t")[0]
            if second.get(key) == x:
                lines.append(x + b"\n")
            else:
                differing.append(key.decode("utf-8"))
    return lines, bad + bad2, differing, False


def chunks_of(section, keys):
    """[(chunk name, keys)]: by class for objects and calls, the calls of a class cut to CALLS_PER_CLASS evenly spaced rows."""
    if section not in ("objects", "calls"):
        return [(section, keys)]
    by_class = {}
    for k in keys:
        by_class.setdefault(k[2 : k.index(",")], []).append(k)
    out = []
    for c, ks in by_class.items():
        if section == "calls" and len(ks) > CALLS_PER_CLASS:
            ks = [ks[i * len(ks) // CALLS_PER_CLASS] for i in range(CALLS_PER_CLASS)]
        out.append((f"{section} {c}", ks))
    return out


def write_files(section, chunks):
    """Whole chunks in order into files of about PER_FILE rows."""
    files, current = [], []
    for lines in chunks:
        if current and len(current) + len(lines) > PER_FILE:
            files.append(current)
            current = []
        current += lines
    if current:
        files.append(current)
    for k, lines in enumerate(files, 1):
        name = f"{section}_{k}"
        (HERE / f"test_s13xrows_{name}_swipl.out").write_bytes(b"".join(lines))
        (HERE / f"test_s13xrows_{name}_swipl.jl").write_text(HEADER.format(name=name), encoding="utf-8")
    return len(files), sum(map(len, files))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--swipl", required=True)
    ap.add_argument("--private", required=True, type=pathlib.Path)
    ap.add_argument("--only", default=",".join(SECTIONS))
    a = ap.parse_args()
    exe = str(pathlib.Path(a.swipl).expanduser())
    private = a.private.expanduser().resolve()
    private.mkdir(parents=True, exist_ok=True)
    deadline = time.monotonic() + DEADLINE_SECONDS
    with tempfile.TemporaryDirectory() as w, concurrent.futures.ThreadPoolExecutor(2) as pool:
        work = pathlib.Path(w)
        for section in a.only.split(","):
            chunks = chunks_of(section, list_keys(exe, section, work))
            print(f"{section}: {sum(len(k) for _, k in chunks)} rows in {len(chunks)} chunks", flush=True)
            results = list(pool.map(lambda c: both_runs(exe, c[0], c[1], work, deadline), chunks))
            with (private / "rows_left_out.txt").open("a", encoding="utf-8") as f:
                f.writelines(k + "\n" for r in results for k in r[1])
            with (private / "rows_differing.txt").open("a", encoding="utf-8") as f:
                f.writelines(k + "\n" for r in results for k in r[2])
            left = [c[0] for c, r in zip(chunks, results) if r[3]]
            (private / f"chunks_left_{section}.txt").write_text("".join(x + "\n" for x in left), encoding="utf-8")
            files, rows = write_files(section, [r[0] for r in results])
            print(
                f"{section}: {rows} rows in {files} files, {sum(len(r[1]) for r in results)} left out, "
                f"{sum(len(r[2]) for r in results)} differing, {len(left)} chunks left",
                flush=True,
            )


if __name__ == "__main__":
    main()
