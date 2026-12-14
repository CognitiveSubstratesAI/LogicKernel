#!/bin/bash
cd /home/shivaji1012/code/lk-lane-s02 || exit 2
S=/home/shivaji1012/code/lk-lane-s02/.warm
OUT=/home/shivaji1012/code/lk-lane-s02/evidence/THREAD8/perfile.tsv
while read -r f; do
  t0=$(date +%s)
  LOGICKERNEL_WARM_SECOND=1 tools/warm.sh file "$f" --summary > $S/run_cur.out 2>&1
  rc=$?
  cp .warm/summary_file_$(basename $f .jl).log evidence/THREAD8/log_$(basename $f .jl).txt 2>/dev/null
  printf '%s\t%s\t%ss\t%s\n' "$f" "$rc" "$(( $(date +%s) - t0 ))" "$(head -c 300 $S/run_cur.out | tr '\n' ' ')" >> $OUT
done < /home/shivaji1012/code/lk-lane-s02/evidence/THREAD8/tools/files.txt
echo done >> $OUT
