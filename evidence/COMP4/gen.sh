#!/bin/bash
# one swipl process per case, 20 s limit: probe_<id>.pl (the program and the case), probe_<id>.out (driver.pl's line), probe_<id>.err
cd "$(dirname "$0")" || exit 1
while IFS=$'\t' read -r id goal; do
  [ -z "$id" ] && continue
  { cat program.pl; echo "t_$id(R) :- catch(($goal), error(SsuE, _), R = raised(SsuE))."; } > probe_$id.pl
  LC_ALL=C timeout 20 swipl -q -g "fz_run('probe_$id.pl', [t_$id]), halt" -t halt driver.pl < /dev/null > probe_$id.out 2> probe_$id.err
done < cases.tsv
