# ORIGINAL: S13GCREF's mutant list — the foreign frame round the messages of an uncaught exception (src/pl-wam.jl `_vmh_b_throw_debug!`).
# Format: tools/mutate_drive.py's. Verdicts: the battery has not run; M1 is KILLED here (one process, reference term type).
# No row for the line that closes the frame: tried, it survives without the tracer. The unwinding that follows drops every foreign frame above
# the frame it leaves (`_vmh_b_throw_unwind!`, `while ld.fli_context != 0 && ...base > ld.frames[FR].base`), and `_vmh_b_throw_resume!` sets
# `mark_bar` from the query's own mark.
F = 'src/pl-wam.jl'
TARGETS = ['test/core_lang/test_s13gcref_wb.jl']
MUTANTS = [
    dict(id='S13GCREF-M1 the messages of an uncaught exception have no frame of their own (KILL: the size of the frame below the query)', file=F,
         old='            bt_mfid = if has_emergency_space_local(ld, SIZEOF_LOCALFRAME)\n                open_foreign_frame(ld)\n            else\n                0\n            end\n',
         new='            bt_mfid = 0\n'),
]
