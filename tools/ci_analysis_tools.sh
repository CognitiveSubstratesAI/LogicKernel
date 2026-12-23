#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — the ANALYSIS TOOLS at CI's revisions (audit D-1618 part A). The list is READ
# from .github/workflows/CI.yml, the first step named "Install the analysis tools into the default environment", so
# there is one place to move a revision: LoweredCodeUtils, JET and Aqua at CI's commit SHAs, AllocCheck, LLVM.
#
# Locally they go into an environment of their OWN, ~/.julia/environments/lk-analysis-<julia version> (the set does not
# fit the shared @v<major>.<minor> environment, which is not written). tools/warm.sh puts it on the daemon's load path.
#
#   tools/ci_analysis_tools.sh           install: Pkg.add CI's set into that environment, and into no other
#   tools/ci_analysis_tools.sh --check   each package, wanted against installed; exit 1 on a difference
#   tools/ci_analysis_tools.sh --print   the Julia program, as CI runs it
#
# The julia is the pin's (tools/WARM_JULIA_VERSION) when it is installed, else the one on PATH (a fresh machine).
# Exit 1, nothing installed: the step is not found, a tool is missing from it, or one URL has two revisions in CI.yml.
# Test seams: LOGICKERNEL_CI_YML=<file> is the workflow read, LOGICKERNEL_ANALYSIS_ENV=<dir> the environment.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
YML="${LOGICKERNEL_CI_YML:-$ROOT/.github/workflows/CI.yml}"
# shellcheck source=/dev/null
. "$ROOT/tools/lib_julia.sh"
mode="${1:-install}"
case "$mode" in install | --check | --print) ;; *) echo "usage: tools/ci_analysis_tools.sh [--check | --print]" >&2; exit 64 ;; esac

# read_ci program | wanted — the step's Julia program, or one `name|field|value` line per PackageSpec of it
read_ci() {
    python3 -I - "$YML" "$1" <<'PYEOF'
import re
import sys

text = open(sys.argv[1], encoding="utf-8").read()
head = "- name: Install the analysis tools into the default environment"
m = re.search(re.escape(head) + r"\n\s*run: \|\n\s*julia -e '([^']*)'", text)
if not m:
    sys.exit("ci_analysis_tools: %s has no step '%s' with a julia -e program" % (sys.argv[1], head[8:]))
prog = m.group(1)
for tool in ("LoweredCodeUtils", "JET", "Aqua", "AllocCheck"):
    if tool not in prog:
        sys.exit("ci_analysis_tools: the step does not install %s" % tool)
revs = {}
for url, rev in re.findall(r'PackageSpec\(url="([^"]+)", rev="([^"]+)"\)', text):
    revs.setdefault(url, set()).add(rev)
split = sorted(u for u, r in revs.items() if len(r) > 1)
if split:
    sys.exit("ci_analysis_tools: two revisions in %s for %s" % (sys.argv[1], ", ".join(split)))
if sys.argv[2] == "program":
    print("\n".join(line.strip() for line in prog.splitlines()))
    sys.exit(0)
for spec in re.findall(r"PackageSpec\(([^()]*)\)", prog):
    kv = dict(re.findall(r'(\w+)="([^"]*)"', spec))
    name = kv.get("name") or re.sub(r"\.jl(\.git)?/?$", "", kv.get("url", "")).rsplit("/", 1)[-1]
    if not name:
        sys.exit("ci_analysis_tools: a PackageSpec with neither name nor url: %s" % spec)
    field = "rev" if "rev" in kv else "version" if "version" in kv else "any"
    print("%s|%s|%s" % (name, field, kv.get(field, "")))
PYEOF
}

prog="$(read_ci program)" || exit 1
if [ "$mode" = --print ]; then
    printf '%s\n' "$prog"
    exit 0
fi

envdir="${LOGICKERNEL_ANALYSIS_ENV:-}"
if [ -z "$envdir" ] || [ "$mode" = install ]; then
    if ! _julia_pin_apply "$ROOT" ci_analysis_tools 2> /dev/null; then
        echo "ci_analysis_tools: the pinned Julia is not installed; using the one on PATH" >&2
    fi
fi
if [ -z "$envdir" ]; then
    ver="$(_julia_version_of)"
    [ -n "$ver" ] || { echo "ci_analysis_tools: no julia on PATH" >&2; exit 1; }
    envdir="$(_analysis_env_dir "$ver")"
fi

if [ "$mode" = install ]; then
    echo "ci_analysis_tools: installing CI's set into $envdir"
    mkdir -p "$envdir"
    exec julia --startup-file=no --project="$envdir" -e "$prog"
fi

wanted="$(read_ci wanted)" || exit 1
python3 -I - "$envdir" "$wanted" <<'PYEOF'
import os
import sys
import tomllib

envdir, wanted = sys.argv[1], sys.argv[2]
try:
    with open(os.path.join(envdir, "Manifest.toml"), "rb") as f:
        deps = tomllib.load(f).get("deps", {})
    with open(os.path.join(envdir, "Project.toml"), "rb") as f:
        direct = tomllib.load(f).get("deps", {})
except OSError:
    deps, direct = {}, {}
    print("ci_analysis_tools: no environment at %s" % envdir)
print("ci_analysis_tools: %s" % envdir)
bad = 0
for line in wanted.splitlines():
    name, field, want = line.split("|")
    entry = deps.get(name, [{}])[0] if name in direct else {}
    have = entry.get("repo-rev" if field == "rev" else "version")
    ok = have is not None and (field == "any" or have == want)
    bad += not ok
    shown = "any version" if field == "any" else "%s %s" % (field, want)
    got = "not installed" if not entry else have or "version %s, no revision" % entry.get("version")
    print("  %-4s %-17s wanted %s, installed %s" % ("ok" if ok else "DIFF", name, shown, got))
sys.exit(1 if bad else 0)
PYEOF
