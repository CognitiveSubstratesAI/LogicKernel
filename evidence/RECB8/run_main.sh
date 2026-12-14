#!/usr/bin/env bash
# sequential pkgtest_way runs in the lane tree, three term types
cd /home/shivaji1012/code/lk-lane-recb5 || exit 1
out=/tmp/claude-1000/s/999818198650/scratchpad/recb8/main_results.tsv
: > $out
for f in test/db/test_recb.jl test/db/test_rec_helpers.jl test/core_lang/test_zero_exports.jl; do
  for t in reference alt alt_interned; do
    LOGICKERNEL_TERM=$t LOGICKERNEL_INERT_MEM_MAX=5G tools/pkgtest_way.sh $f > /tmp/claude-1000/s/999818198650/scratchpad/recb8/run_$(basename $f .jl)_$t.log 2>&1
    rc=$?
    cp .warm/pkgtest_way/$(basename $f .jl).out /tmp/claude-1000/s/999818198650/scratchpad/recb8/out_$(basename $f .jl)_$t.txt 2>/dev/null
    cp .warm/pkgtest_way/$(basename $f .jl).err /tmp/claude-1000/s/999818198650/scratchpad/recb8/err_$(basename $f .jl)_$t.txt 2>/dev/null
    echo -e "$f\t$t\t$rc" >> $out
  done
done
echo DONE >> $out
