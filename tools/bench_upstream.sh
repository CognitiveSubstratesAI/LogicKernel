#!/usr/bin/env bash
# ORIGINAL: runs swipl-devel's bench/run.pl with this kernel (bin/swipl) and with swipl and prints both times (S13FOLD2) — no swipl-devel counterpart.
#   tools/bench_upstream.sh [--speedup=N] [DIR]
# DIR is a clone of https://github.com/SWI-Prolog/bench (35 programs); without it vendor/swipl-bench, the 15 programs whose own text gives a BSD
# licence or the public domain. --speedup=N divides run.pl's counts by N (default 10; upstream's counts take swipl about a second a program).
# swipl is $SWIPL or the one of PATH. The times are run.pl's: CPU seconds, for this kernel with the time Julia takes to compile. One Julia process.
# A measurement by hand, no gate: allocations and bench/README.md's method decide about speed.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
speedup=10
case "${1:-}" in
--speedup=*) speedup="${1#--speedup=}"; shift ;;
esac
dir="${1:-$root/vendor/swipl-bench}"
[[ "$speedup" =~ ^[0-9]+$ && -f "$dir/run.pl" ]] || { sed -n '3p' "${BASH_SOURCE[0]}" >&2; exit 2; }
swipl="${SWIPL:-swipl}"
command -v "$swipl" > /dev/null || { echo "bench_upstream: no swipl (set SWIPL)" >&2; exit 2; }
cd "$dir"
theirs="$("$swipl" run.pl --csv --speedup="$speedup" < /dev/null)"
ours="$("$root/bin/swipl" run.pl --csv --speedup="$speedup" < /dev/null)"
awk -F, 'BEGIN { printf "%-18s %10s %10s %8s\n", "Program", "swipl", "kernel", "ratio" }
    $1 == "program" { file++; next }
    file == 1 { t[$1] = $2; order[++n] = $1; next }
    { k[$1] = $2 }
    END { for (i = 1; i <= n; i++) { p = order[i]
              printf "%-18s %10.3f %10s %8s\n", p, t[p], (p in k) ? k[p] : "none", (p in k && t[p] > 0) ? sprintf("%.1f", k[p] / t[p]) : "-" } }' \
    <(echo "$theirs") <(echo "$ours")
