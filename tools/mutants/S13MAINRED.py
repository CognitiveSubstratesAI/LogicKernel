# ORIGINAL: S13MAINRED's mutant list: the allocation pin of test_zero_exports.jl takes the least of five warm calls, and a real
# allocation the call makes each time is still caught.
# Format: tools/mutate_drive.py's. Verdicts: see the step's handoff file.
TARGETS = ['test/core_lang/test_zero_exports.jl']
MUTANTS = [
    dict(id='S13MAINRED-M1 every PL_discard_foreign_frame allocates 16 bytes (KILL: each warm call of the three programs allocates)',
         file='src/pl-wam.jl', targets=TARGETS,
         old='function PL_discard_foreign_frame(ld::PL_local_data{T}, id::Int)::Nothing where {T}\n    fr = fliFrameOfFid(ld, id)\n',
         new='function PL_discard_foreign_frame(ld::PL_local_data{T}, id::Int)::Nothing where {T}\n    global _S13MAINRED_SINK = Ref{Int}(id)\n    fr = fliFrameOfFid(ld, id)\n'),
]
