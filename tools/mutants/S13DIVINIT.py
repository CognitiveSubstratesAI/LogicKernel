# ORIGINAL: S13DIVINIT's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVINIT.py - the `-x` file of PL_initialise (src/pl-init.jl). NOT run.
T = ["test/core_lang/test_s13divinit_swipl.jl"]
TARGETS = T
I = "src/pl-init.jl"

MUTANTS = [
    dict(id='S13DIVINIT-1 the -x file is not looked at', file=I,
         old='_open_boot_from!(gd, ld) || return false',
         new='nothing',
         targets=T),
    dict(id='S13DIVINIT-2 an -x file that does not open does not end the start', file=I,
         old='z === nothing && return false\n    zip_close_archive(z)',
         new='z === nothing && return true\n    zip_close_archive(z)',
         targets=T),
    dict(id='S13DIVINIT-3 an -x file that opens ends the start', file=I,
         old='zip_close_archive(z)\n    return true',
         new='zip_close_archive(z)\n    return false',
         targets=T),
]
