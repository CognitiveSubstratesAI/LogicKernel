#!/bin/sh
# ORIGINAL: writes test_s13qlfhome_swipl.out, one swipl process for each variant of test_s13qlfhome_swipl.pl.
# Run: sh test/library/s13qlfhome_gen.sh <swipl 11.1.0 (af9e2e7e)>
set -eu
swipl=$1
cd "$(dirname "$0")"
for variant in none use import_list empty_list autoload autoload_list in_module; do
    for o in false true; do
        "$swipl" -f none -F none -q -g "consult('test_s13qlfhome_swipl.pl'), forall(v($variant, $o, L), writeln(L))" \
            -t halt </dev/null
    done
done >test_s13qlfhome_swipl.out
