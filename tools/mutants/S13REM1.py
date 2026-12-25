# ORIGINAL: S13REM1's mutant list: no swipl-devel counterpart.
# Mutation battery of '$track_atom'/2 (src/pl-fli.jl pl_track_atom2_va). Format: tools/mutate_drive.py's. NOT RUN: every KILL
# is an EXPECTATION read off test/core_lang/test_s13rem1_swipl.jl, none observed.
T = "test/core_lang/test_s13rem1_swipl.jl"
TARGETS = [T]
FLI = "src/pl-fli.jl"
MUTANTS = [
    dict(id="S13REM1-TR1 the old name is not forgotten first (KILL: the `[]` case)",
         file=FLI, targets=TARGETS,
         old="    atoms.t_tracking = nothing\n    atoms.atomLogFd = nothing\n",
         new="    atoms.atomLogFd = nothing\n"),
    dict(id="S13REM1-TR2 the old stream is not forgotten first (KILL: the `[]` case)",
         file=FLI, targets=TARGETS,
         old="    atoms.t_tracking = nothing\n    atoms.atomLogFd = nothing\n",
         new="    atoms.t_tracking = nothing\n"),
    dict(id="S13REM1-TR3 an atom is accepted as the text (KILL: the atom case)",
         file=FLI, targets=TARGETS,
         old="UInt32(CVT_LIST | CVT_STRING | CVT_EXCEPTION))\n    s === nothing && return FFALSE\n    fd = PL_get_stream_handle",
         new="UInt32(CVT_ATOM | CVT_LIST | CVT_STRING | CVT_EXCEPTION))\n    s === nothing && return FFALSE\n    fd = PL_get_stream_handle"),
    dict(id="S13REM1-TR4 the stream is not stored (KILL: the first case)",
         file=FLI, targets=TARGETS,
         old="    atoms.atomLogFd = fd\n",
         new="    atoms.atomLogFd = nothing\n"),
    dict(id="S13REM1-TR5 the name is not stored (KILL: the first case)",
         file=FLI, targets=TARGETS,
         old="    atoms.t_tracking = store_string(s)\n",
         new="    atoms.t_tracking = nothing\n"),
]
