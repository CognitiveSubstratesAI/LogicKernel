#!/bin/sh
# ORIGINAL: writes every test_s13oddlib_K_source_swipl.out (s13oddlib_src.pl), from an empty scratch directory; a chunk
# without a differing line has no file. Run: sh test/library/s13oddlib_src.sh <swipl 11.1.0 (af9e2e7e)>
set -eu
swipl=$1
here=$(cd "$(dirname "$0")" && pwd)
scratch=$(mktemp -d)
for out in "$here"/test_s13oddlib_*_swipl.out; do
    case $out in *_source_swipl.out) continue ;; esac
    k=${out##*/test_s13oddlib_}
    k=${k%_swipl.out}
    mkdir "$scratch/$k"
    second="$here/test_s13oddlib_${k}_source_swipl.out"
    # the modules of the chunk, from the names `Module:Name/Arity` of its lines
    modules=$(awk '{ split($2, a, ":"); if (!(a[1] in seen)) { seen[a[1]] = 1; printf "%s\047%s\047", sep, a[1]; sep = "," } }' "$out")
    (cd "$scratch/$k" &&
        TZ=UTC timeout 300 "$swipl" -D source=true -f none -F none -q -g "srcrows($k, [$modules])" -t halt "$here/s13oddlib_src.pl" \
            </dev/null >"$second" 2>"$scratch/$k.err") || echo "chunk $k: status $? $(head -3 "$scratch/$k.err" | cut -c1-200)"
    [ -s "$second" ] || rm -f "$second"
done
rm -rf "$scratch"
