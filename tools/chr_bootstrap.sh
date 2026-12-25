#!/usr/bin/env bash
# Regenerates packages/chr/chr_translate.pl and packages/chr/guard_entailment.pl (S13CHR), which upstream generates in
# its build: the eight commands of packages/chr/CMakeLists.txt (function chr_bootstrap and its custom commands, at
# c2d3ccbf3ec0), run by swipl 10.1.20 (the pin) on the vendored sources. `.chr` and `.pl` names are given relative to a
# scratch copy, so that the generated "From:" lines name no local directory; the "Date:" lines are those of the run.
#
#   usage: tools/chr_bootstrap.sh <empty work directory>
#
# In the work directory, for FILE/STEP in the order below, with SRC=BIN=the work directory:
#   swipl -f none --no-packs --nopce -q -s chr_swi_bootstrap.pl -p "chr=BIN:SRC" \
#         -g "chr_compile_step<STEP>('<FILE>.chr','<FILE>.pl')" -t halt
# Compared at S13CHR with ~/.local/lib/swipl/library/ext/chr/chr: both generated files equal the installed ones in every
# line but "From:" and "Date:".
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=${1:?usage: tools/chr_bootstrap.sh <empty work directory>}
swipl=${SWIPL:-$HOME/.local/bin/swipl}
mkdir -p "$work"
[ -z "$(ls -A "$work")" ] || { echo "chr_bootstrap.sh: $work is not empty" >&2; exit 1; }
cp "$root"/packages/chr/*.pl "$root"/packages/chr/*.chr "$work"/
rm -f "$work"/chr_translate.pl "$work"/guard_entailment.pl
cd "$work"
for s in 1:chr_translate_bootstrap1 2:chr_translate_bootstrap1 \
         2:chr_translate_bootstrap2 3:chr_translate_bootstrap2 \
         3:guard_entailment \
         3:chr_translate 4:guard_entailment 4:chr_translate; do
    step=${s%%:*}
    file=${s#*:}
    "$swipl" -f none --no-packs --nopce -q -s "$work/chr_swi_bootstrap.pl" -p "chr=$work:$work" \
        -g "chr_compile_step${step}('${file}.chr','${file}.pl')" -t halt </dev/null
done
cp "$work"/chr_translate.pl "$work"/guard_entailment.pl "$root"/packages/chr/
