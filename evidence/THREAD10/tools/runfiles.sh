#!/bin/bash
# THREAD10: one file at a time on the S02 daemon; a verdict line, the log, and the Warning/SKIP/PIN lines per file.
cd /home/shivaji1012/code/lk-lane-s02 || exit 2
S=/home/shivaji1012/code/lk-lane-s02/.warm
OUT=/home/shivaji1012/code/lk-lane-s02/evidence/THREAD10/perfile.tsv
while read -r f; do
  t0=$(date +%s)
  LOGICKERNEL_WARM_SECOND=1 tools/warm.sh file "$f" --summary > $S/run_cur.out 2>&1
  rc=$?
  n=$(basename $f .jl)
  cp .warm/summary_file_$n.log evidence/THREAD10/log_$n.txt 2>/dev/null
  w=$(grep -cE "Warning|SKIP" evidence/THREAD10/log_$n.txt 2>/dev/null)
  grep -E "^PIN|PIN \(" evidence/THREAD10/log_$n.txt > evidence/THREAD10/pin_$n.txt 2>/dev/null
  printf '%s\t%s\t%ss\twarn/skip=%s\t%s\n' "$f" "$rc" "$(( $(date +%s) - t0 ))" "$w" "$(grep -E '^(file:|[0-9]+ file run)' $S/run_cur.out | tr '\n' ' ' | head -c 300)" >> $OUT
done < /home/shivaji1012/code/lk-lane-s02/evidence/THREAD10/tools/files.txt
echo done >> $OUT
