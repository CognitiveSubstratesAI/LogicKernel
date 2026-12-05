#!/usr/bin/env bash
# ORIGINAL: LogicKernel's own mutation tooling; no swipl-devel counterpart.
# tools/mutants/checks/thash1_m110.sh [ROW [CONTROL CONTROL]]: THASH1-M110's mechanical equivalence check (audit D-1249 (3)c; ROW
# defaults to THASH1-M110, the controls to M105 and M109; THASH1-M56 takes the controls THASH1-M57 THASH1-M52, which change the
# cyclic variant digest). Runs thash1_cyclic_check.jl on the warm daemon (reference type) with the unmutated src, with ROW
# applied, and with two POSITIVE CONTROLS (mutants of the same code that the pins kill), then prints every shape's hash
# unmutated vs mutated. The src is restored after every run (trap); the check refuses a dirty src. Exit 0 = M110 gives
# the same answers on every shape AND both controls differ (the check can fail); 1 = M110 differs (a real survivor);
# 2 = a control did not differ (the check proves nothing) or a run had no verdict.
set -uo pipefail
cd "$(dirname "$0")/../../.."
ROOT=$PWD
W=.warm
CHECK=tools/mutants/checks/thash1_cyclic_check.jl
LIST=tools/mutants/THASH1.py
ROW=${1:-THASH1-M110}
C1=${2:-THASH1-M105}
C2=${3:-THASH1-M109}
[ -z "$(git diff --name-only -- src)" ] || { echo "src is not clean: refusing"; exit 2; }
restore() { python3 -I tools/mutants/checks/apply_row.py "$ROOT" $LIST "$1" restore >/dev/null 2>&1; }
run() {   # label, row id or "-"
    local label=$1 row=$2
    if [ "$row" != "-" ]; then python3 -I tools/mutants/checks/apply_row.py "$ROOT" $LIST "$row" apply || return 2; fi
    echo "$label" > $W/thash1_cyclic_label
    local rc=0
    WARM_TIMEOUT_S=${WARM_TIMEOUT_S:-3600} bash tools/warm.sh file $CHECK reference > $W/thash1_cyclic_$label.log 2>&1 || rc=$?
    [ "$row" != "-" ] && restore "$row"
    echo "run $label: exit $rc"
    return $rc
}
trap 'for r in $ROW $C1 $C2; do restore $r; done' EXIT
mkdir -p $W
rc_all=0
run unmutated - || rc_all=2
run mutant $ROW || rc_all=2
run ctl1 $C1 || rc_all=2
run ctl2 $C2 || rc_all=2
[ -z "$(git diff --name-only -- src)" ] || { echo "src NOT restored"; rc_all=2; }
python3 -I - "$W" "$ROW" "$C1" "$C2" <<'PY'
import sys
w, row, c1, c2 = sys.argv[1:5]
verdict = 0
def load(l):
    d = {}
    for ln in open("%s/thash1_cyclic_%s.tsv" % (w, l)):
        if ln.startswith("#"):
            print("  %-10s %s" % (l, ln.strip()))
            continue
        s, o, a = ln.rstrip("\n").split("\t")
        d[(s, o)] = a
    return d
base = load("unmutated")
for l in ("mutant", "ctl1", "ctl2"):
    m = load(l)
    diff = [k for k in base if base[k] != m.get(k)]
    print("\n== %s (%s) vs unmutated: %d of %d cells differ ==" % (l, {"mutant": row, "ctl1": c1, "ctl2": c2}[l], len(diff), len(base)))
    if l == "mutant" and diff:
        verdict = max(verdict, 1)
    if l != "mutant" and not diff:
        verdict = 2
    if l == "mutant":
        for k in base:
            print("%-26s %-15s unmutated=%-18s mutated=%-18s %s" % (k[0], k[1], base[k][-24:], m.get(k, "-")[-24:], "SAME" if base[k] == m.get(k) else "DIFFERS"))
    else:
        for k in diff[:6]:
            print("   %s %s unmutated=%s mutated=%s" % (k[0], k[1], base[k][-24:], m[k][-24:]))
print("\nVERDICT:", {0: "the mutant SAME on every cell, both controls differ: equivalent on the hash", 1: "the mutant DIFFERS: a REAL survivor", 2: "a control did not differ: the check proves nothing"}[verdict])
sys.exit(verdict)
PY
vrc=$?
echo "rc_all=$rc_all verdict_rc=$vrc"
[ $rc_all -ne 0 ] && exit 2
exit $vrc
