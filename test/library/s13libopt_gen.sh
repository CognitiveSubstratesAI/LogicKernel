#!/bin/sh
# ORIGINAL: writes the two expected files of test_s13libopt_swipl.jl: test_s13libopt_swipl.out (swipl's installed .qlf
# library, a home with .qlf files) and test_s13libopt_source_swipl.out (the same rows with the flag `source` true before the
# program is loaded, a home without). Run: sh test/library/s13libopt_gen.sh <swipl 11.1.0 (af9e2e7e)>
set -eu
swipl=$1
cd "$(dirname "$0")"
rows="consult('test_s13libopt_swipl.pl'), forall(t(N, L), format('~w ~w~n', [N, L]))"
"$swipl" -f none -F none -q -g "$rows" -t halt </dev/null >test_s13libopt_swipl.out
"$swipl" -f none -F none -q -g "set_prolog_flag(source, true), $rows" -t halt </dev/null >test_s13libopt_source_swipl.out
