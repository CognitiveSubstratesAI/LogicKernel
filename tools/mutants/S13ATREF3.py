# ORIGINAL: S13ATREF3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13ATREF3.py — the mutex and the data of a memory file, JPL's atom references. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13atref3_wb.jl"]
TM = T + ["test/library/test_s13cmemf_swipl.jl", "test/library/test_s13sockgc_wb.jl"]
TJ = ["test/foreign/test_s13atref3_jpl.jl", "test/foreign/test_jpl_convert.jl", "test/foreign/test_s13jpl10_wb.jl"]
TARGETS = TM + TJ
M = 'packages/clib/memfile.jl'

MUTANTS = [
    dict(id='ATREF3-memfile-lock', file=M, targets=TM,
         old='        lock(mf.mutex)                                          # LOCK(mf)\n', new=''),
    dict(id='ATREF3-memfile-unlock-freed', file=M, targets=TM,
         old='        unlock(mf.mutex)                                        # UNLOCK(mf)\n', new=''),
    dict(id='ATREF3-memfile-release', file=M, targets=TM,
         old='    unlock(mf.mutex)                                            # UNLOCK(mf)\n', new=''),
    dict(id='ATREF3-memfile-empty-atom', file=M, targets=TM,
         old='    isempty(m.data) && m.atom == 0 &&\n', new='    isempty(m.data) &&\n'),
    dict(id='ATREF3-jpl-string-unreg', file='packages/jpl/jpl_convert.jl', targets=TJ,
         old='        return a !== nothing && PL_unify_atom(ld, t, a)\n',
         new='        a === nothing || PL_unregister_atom(ld, a)\n        return a !== nothing && PL_unify_atom(ld, t, a)\n'),
    dict(id='ATREF3-jpl-new-atom', file='packages/jpl/jpl_fli.jl', targets=TJ,
         old='        PL_register_atom(ld, atom)      # C\'s PL_new_atom_wchars', new='        # C\'s PL_new_atom_wchars'),
]
