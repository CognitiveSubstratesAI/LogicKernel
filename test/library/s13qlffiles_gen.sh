#!/bin/sh
# ORIGINAL: writes test_s13qlffiles_swipl.out, the .qlf files of swipl's installation, relative to its home directory, as swipl
# itself lists them. Run: sh test/library/s13qlffiles_gen.sh <swipl 11.1.0 (af9e2e7e), installed with its .qlf files>
set -eu
swipl=$1
cd "$(dirname "$0")"
"$swipl" -f none -F none -q -g "current_prolog_flag(home, H), atom_concat(H, '/', Dir),
    forall(directory_member(H, F, [recursive(true), extensions([qlf])]),
           (atom_concat(Dir, Rel, F), writeln(Rel)))" -t halt </dev/null | LC_ALL=C sort >test_s13qlffiles_swipl.out
