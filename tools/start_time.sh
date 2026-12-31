#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — the time of a start of this kernel's command (S13START3).
#
# tools/start_time.sh [RUNS] — runs `bin/swipl -g halt` RUNS times (default 5), prints each wall time and the median, in
# seconds. It measures what is there: the package image as it was built, and a system image where bin/swipl takes one
# (LOGICKERNEL_SYSIMAGE=off to leave it out). Run one start before it where the package may still need compiling: the first
# run below is that start and is not counted. A run that fails ends the script with its status.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
runs="${1:-5}"

"$root/bin/swipl" -g halt < /dev/null
times=()
for ((i = 1; i <= runs; i++)); do
    before="$(date +%s%N)"
    "$root/bin/swipl" -g halt < /dev/null
    after="$(date +%s%N)"
    ms=$(((after - before) / 1000000))
    printf 'run %d: %d.%03d s\n' "$i" $((ms / 1000)) $((ms % 1000))
    times+=("$ms")
done
mapfile -t sorted < <(printf '%s\n' "${times[@]}" | sort -n)
median=$(((sorted[(runs - 1) / 2] + sorted[runs / 2]) / 2))
printf 'median of %d starts: %d.%03d s\n' "$runs" $((median / 1000)) $((median % 1000))
